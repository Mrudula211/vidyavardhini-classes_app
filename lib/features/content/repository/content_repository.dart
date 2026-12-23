import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/utils/online_cache_fetch.dart';
import '../../../shared/models/content_model.dart';

class ContentRepository {
  ContentRepository({SupabaseClient? client, StorageService? storage})
      : _client = client ?? Supabase.instance.client,
        _storage = storage ?? StorageService(client: client);

  final SupabaseClient _client;
  final StorageService _storage;

  // ── Homework Operations ──────────────────────────────────────────
  Future<void> createHomework({
    required String teacherId,
    required String board,
    required String standard,
    required String subject,
    required String title,
    String? description,
    required String dueDate,
    List<PickedAttachment> attachments = const [],
  }) async {
    final currentYearRes = await _client
        .from('academic_years')
        .select('id')
        .eq('is_current', true)
        .maybeSingle();

    final academicYearId =
        currentYearRes != null ? currentYearRes['id'] as String? : null;
    if (academicYearId == null) {
      throw Exception('No active academic year found');
    }

    await _insertWithAttachments(
      table: 'homework',
      attachmentTable: 'homework_attachments',
      foreignKey: 'homework_id',
      bucket: AttachmentModel.homeworkBucket,
      teacherId: teacherId,
      files: attachments,
      row: {
        'teacher_id': teacherId,
        'academic_year_id': academicYearId,
        'board': board,
        'standard': standard,
        'subject': subject,
        'title': title,
        'description': description,
        'due_date': dueDate,
        'is_active': true,
      },
    );
  }

  /// Uploads files, inserts the parent row, then the attachment rows. If the
  /// database writes fail, the uploaded objects are removed again.
  Future<void> _insertWithAttachments({
    required String table,
    required String attachmentTable,
    required String foreignKey,
    required String bucket,
    required String teacherId,
    required List<PickedAttachment> files,
    required Map<String, dynamic> row,
  }) async {
    final uploaded = await _storage.uploadAll(
      bucket: bucket,
      ownerId: teacherId,
      files: files,
    );
    try {
      final inserted =
          await _client.from(table).insert(row).select('id').single();
      if (uploaded.isNotEmpty) {
        await _client.from(attachmentTable).insert([
          for (final u in uploaded)
            {
              foreignKey: inserted['id'],
              'file_url': u.path,
              'file_type': u.fileType,
              'file_name': u.name,
              'file_size': u.size,
            },
        ]);
      }
    } catch (_) {
      await _storage.removeAll(bucket, uploaded.map((u) => u.path).toList());
      rethrow;
    }
  }

  /// Deletes the teacher's own homework (RLS: teacher_id = auth.uid()).
  /// Attachment rows go with it (ON DELETE CASCADE).
  Future<void> deleteHomework(String id) async {
    await _client.from('homework').delete().eq('id', id);
  }

  Future<void> deleteClasswork(String id) async {
    await _client.from('classwork').delete().eq('id', id);
  }

  Future<List<HomeworkModel>> fetchTeacherHomeworkList(String teacherId) {
    return fetchWithCacheFallback<HomeworkModel>(
      cacheKey: 'homework_teacher_$teacherId',
      ttlMinutes: AppConstants.homeworkCacheMins,
      fromJson: HomeworkModel.fromJson,
      load: () async {
        final data = await _client
            .from('homework')
            .select('*, teacher_profiles:teacher_directory(full_name), homework_attachments(*)')
            .eq('teacher_id', teacherId)
            .order('created_at', ascending: false)
            .limit(AppConstants.pageSize);
        return normalizeCacheRows(data as List);
      },
    );
  }

  Future<List<HomeworkModel>> fetchStudentHomeworkList(String studentId) {
    return fetchWithCacheFallback<HomeworkModel>(
      cacheKey: 'homework_student_$studentId',
      ttlMinutes: AppConstants.homeworkCacheMins,
      fromJson: HomeworkModel.fromJson,
      load: () async {
        final profile = await _client
            .from('student_profiles')
            .select('board, standard')
            .eq('id', studentId)
            .single();

        final board = profile['board'] as String;
        final standard = profile['standard'] as String;

        final data = await _client
            .from('homework')
            .select('*, teacher_profiles:teacher_directory(full_name), homework_attachments(*)')
            .eq('board', board)
            .eq('standard', standard)
            .eq('is_active', true)
            .order('due_date', ascending: true)
            .limit(AppConstants.pageSize);
        return normalizeCacheRows(data as List);
      },
    );
  }

  // ── Homework submissions (migration 030) ─────────────────────────

  static const _submissionSelect = '*, homework_submission_files(*)';

  /// The student's own submissions, keyed by homework id.
  Future<Map<String, HomeworkSubmissionModel>> fetchMySubmissions(
    String studentId,
  ) async {
    final data = await _client
        .from('homework_submissions')
        .select(_submissionSelect)
        .eq('student_id', studentId);
    return {
      for (final row in data as List)
        row['homework_id'] as String: HomeworkSubmissionModel.fromJson(
          Map<String, dynamic>.from(row as Map),
        ),
    };
  }

  /// Uploads the files and records the submission, which marks the homework
  /// done. The database sets the time and the late flag. On any failure the
  /// uploaded files and the half-written row are removed again.
  Future<void> submitHomework({
    required String homeworkId,
    required String studentId,
    String? note,
    required List<PickedAttachment> files,
  }) async {
    if (files.isEmpty) throw ArgumentError('No files to submit');
    const bucket = AttachmentModel.submissionBucket;
    final uploaded = await _storage.uploadAll(
      bucket: bucket,
      ownerId: studentId,
      files: files,
    );
    String? submissionId;
    try {
      final inserted = await _client
          .from('homework_submissions')
          .insert({
            'homework_id': homeworkId,
            'student_id': studentId,
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          })
          .select('id')
          .single();
      submissionId = inserted['id'] as String;
      await _client.from('homework_submission_files').insert([
        for (final u in uploaded)
          {
            'submission_id': submissionId,
            'file_url': u.path,
            'file_type': u.fileType,
            'file_name': u.name,
            'file_size': u.size,
          },
      ]);
    } catch (_) {
      if (submissionId != null) {
        try {
          await _client.from('homework_submissions').delete().eq('id', submissionId);
        } catch (_) {
          // Best effort; the row has no files and the student can retry.
        }
      }
      await _storage.removeAll(bucket, uploaded.map((u) => u.path).toList());
      rethrow;
    }
  }

  /// Takes back a submission so the student can upload again. Allowed by the
  /// database only until the due date.
  Future<void> undoSubmission(HomeworkSubmissionModel submission) async {
    await _client.from('homework_submissions').delete().eq('id', submission.id);
    await _storage.removeAll(
      AttachmentModel.submissionBucket,
      submission.files.map((f) => f.fileUrl).toList(),
    );
  }

  /// Every active student of the homework's class, with their submission if
  /// they uploaded. Done students first, then by name.
  Future<List<SubmissionStatusRow>> fetchSubmissionStatus({
    required String homeworkId,
    required String board,
    required String standard,
  }) async {
    final students = await _client
        .from('student_profiles')
        .select('id, full_name, student_id')
        .eq('board', board)
        .eq('standard', standard)
        .eq('status', 'active')
        .order('full_name');
    final subs = await _client
        .from('homework_submissions')
        .select(_submissionSelect)
        .eq('homework_id', homeworkId);
    final byStudent = {
      for (final s in subs as List)
        s['student_id'] as String: HomeworkSubmissionModel.fromJson(
          Map<String, dynamic>.from(s as Map),
        ),
    };
    final rows = [
      for (final st in students as List)
        SubmissionStatusRow(
          studentId: st['id'] as String,
          name: st['full_name'] as String? ?? 'Student',
          code: st['student_id'] as String?,
          submission: byStudent[st['id'] as String],
        ),
    ];
    rows.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return rows;
  }

  /// For the teacher's homework cards: submitted count and class size per
  /// homework id, in two queries.
  Future<Map<String, ({int submitted, int total})>> fetchSubmissionCounts(
    List<HomeworkModel> homework,
  ) async {
    if (homework.isEmpty) return {};
    final subs = await _client
        .from('homework_submissions')
        .select('homework_id')
        .filter('homework_id', 'in', homework.map((h) => h.id).toList());
    final submitted = <String, int>{};
    for (final s in subs as List) {
      final id = s['homework_id'] as String;
      submitted[id] = (submitted[id] ?? 0) + 1;
    }

    final classes = homework.map((h) => h.board).toSet().toList();
    final students = await _client
        .from('student_profiles')
        .select('board, standard')
        .eq('status', 'active')
        .filter('board', 'in', classes);
    final classSize = <String, int>{};
    for (final st in students as List) {
      final key = '${st['board']}_${st['standard']}';
      classSize[key] = (classSize[key] ?? 0) + 1;
    }

    return {
      for (final h in homework)
        h.id: (
          submitted: submitted[h.id] ?? 0,
          total: classSize['${h.board}_${h.standard}'] ?? 0,
        ),
    };
  }

  // ── Classwork Operations ─────────────────────────────────────────
  Future<void> createClasswork({
    required String teacherId,
    required String board,
    required String standard,
    required String subject,
    required String title,
    String? description,
    List<PickedAttachment> attachments = const [],
  }) async {
    final currentYearRes = await _client
        .from('academic_years')
        .select('id')
        .eq('is_current', true)
        .maybeSingle();

    final academicYearId =
        currentYearRes != null ? currentYearRes['id'] as String? : null;
    if (academicYearId == null) {
      throw Exception('No active academic year found');
    }

    await _insertWithAttachments(
      table: 'classwork',
      attachmentTable: 'classwork_attachments',
      foreignKey: 'classwork_id',
      bucket: AttachmentModel.classworkBucket,
      teacherId: teacherId,
      files: attachments,
      row: {
        'teacher_id': teacherId,
        'academic_year_id': academicYearId,
        'board': board,
        'standard': standard,
        'subject': subject,
        'title': title,
        'description': description,
        'is_active': true,
      },
    );
  }

  Future<List<ClassworkModel>> fetchTeacherClassworkList(
    String teacherId,
  ) async {
    final data = await _client
        .from('classwork')
        .select('*, teacher_profiles:teacher_directory(full_name), classwork_attachments(*)')
        .eq('teacher_id', teacherId)
        .order('created_at', ascending: false)
        .limit(AppConstants.pageSize);

    return (data as List).map((j) => ClassworkModel.fromJson(j)).toList();
  }

  Future<List<ClassworkModel>> fetchStudentClassworkList(
    String studentId,
  ) async {
    final profile = await _client
        .from('student_profiles')
        .select('board, standard')
        .eq('id', studentId)
        .single();

    final board = profile['board'] as String;
    final standard = profile['standard'] as String;

    final data = await _client
        .from('classwork')
        .select('*, teacher_profiles:teacher_directory(full_name), classwork_attachments(*)')
        .eq('board', board)
        .eq('standard', standard)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(AppConstants.pageSize);

    return (data as List).map((j) => ClassworkModel.fromJson(j)).toList();
  }
}
