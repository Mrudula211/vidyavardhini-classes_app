class HomeworkModel {
  final String id;
  final String teacherId;
  final String academicYearId;
  final String board;
  final String standard;
  final String subject;
  final String title;
  final String? description;
  final String dueDate;
  final bool isActive;
  final String createdAt;
  final String? teacherName;
  final List<AttachmentModel> attachments;

  const HomeworkModel({
    required this.id,
    required this.teacherId,
    required this.academicYearId,
    required this.board,
    required this.standard,
    required this.subject,
    required this.title,
    this.description,
    required this.dueDate,
    required this.isActive,
    required this.createdAt,
    this.teacherName,
    this.attachments = const [],
  });

  factory HomeworkModel.fromJson(Map<String, dynamic> json) {
    final tProfile = json['teacher_profiles'] as Map<String, dynamic>?;
    final attsList = json['homework_attachments'] as List?;

    return HomeworkModel(
      id: json['id'] as String,
      teacherId: json['teacher_id'] as String? ?? '',
      academicYearId: json['academic_year_id'] as String? ?? '',
      board: json['board'] as String? ?? '',
      standard: json['standard'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      dueDate: json['due_date'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] as String? ?? '',
      teacherName: tProfile != null ? tProfile['full_name'] as String? : null,
      attachments: attsList != null
          ? attsList
              .map((a) => AttachmentModel.fromJson(a, bucket: AttachmentModel.homeworkBucket))
              .toList()
          : const [],
    );
  }
}

class ClassworkModel {
  final String id;
  final String teacherId;
  final String academicYearId;
  final String board;
  final String standard;
  final String subject;
  final String title;
  final String? description;
  final bool isActive;
  final String createdAt;
  final String? teacherName;
  final List<AttachmentModel> attachments;

  const ClassworkModel({
    required this.id,
    required this.teacherId,
    required this.academicYearId,
    required this.board,
    required this.standard,
    required this.subject,
    required this.title,
    this.description,
    required this.isActive,
    required this.createdAt,
    this.teacherName,
    this.attachments = const [],
  });

  factory ClassworkModel.fromJson(Map<String, dynamic> json) {
    final tProfile = json['teacher_profiles'] as Map<String, dynamic>?;
    final attsList = json['classwork_attachments'] as List?;

    return ClassworkModel(
      id: json['id'] as String,
      teacherId: json['teacher_id'] as String? ?? '',
      academicYearId: json['academic_year_id'] as String? ?? '',
      board: json['board'] as String? ?? '',
      standard: json['standard'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] as String? ?? '',
      teacherName: tProfile != null ? tProfile['full_name'] as String? : null,
      attachments: attsList != null
          ? attsList
              .map((a) => AttachmentModel.fromJson(a, bucket: AttachmentModel.classworkBucket))
              .toList()
          : const [],
    );
  }
}

class AttachmentModel {
  static const homeworkBucket = 'homework-attachments';
  static const classworkBucket = 'classwork-attachments';

  /// Students' uploaded homework (migration 030).
  static const submissionBucket = 'homework-submissions';

  final String id;
  final String bucket;
  final String fileUrl;
  final String fileType;
  final String fileName;
  final int? fileSize;

  const AttachmentModel({
    required this.id,
    required this.bucket,
    required this.fileUrl,
    required this.fileType,
    required this.fileName,
    this.fileSize,
  });

  /// [fileUrl] is the object path inside [bucket] (private bucket; view via a
  /// signed URL).
  factory AttachmentModel.fromJson(Map<String, dynamic> json, {required String bucket}) {
    return AttachmentModel(
      id: json['id'] as String,
      bucket: bucket,
      fileUrl: json['file_url'] as String? ?? '',
      fileType: json['file_type'] as String? ?? 'text',
      fileName: json['file_name'] as String? ?? '',
      fileSize: json['file_size'] as int?,
    );
  }
}

/// A student's uploaded homework. Its existence means "homework done";
/// [isLate] is set by the database when uploaded after the due date.
class HomeworkSubmissionModel {
  final String id;
  final String homeworkId;
  final String studentId;
  final String? note;

  /// UTC ISO timestamp from the database; call `.toLocal()` to display.
  final String submittedAt;
  final bool isLate;
  final List<AttachmentModel> files;

  const HomeworkSubmissionModel({
    required this.id,
    required this.homeworkId,
    required this.studentId,
    this.note,
    required this.submittedAt,
    required this.isLate,
    this.files = const [],
  });

  factory HomeworkSubmissionModel.fromJson(Map<String, dynamic> json) {
    final files = json['homework_submission_files'] as List?;
    return HomeworkSubmissionModel(
      id: json['id'] as String,
      homeworkId: json['homework_id'] as String? ?? '',
      studentId: json['student_id'] as String? ?? '',
      note: json['note'] as String?,
      submittedAt: json['submitted_at'] as String? ?? '',
      isLate: json['is_late'] as bool? ?? false,
      files: files != null
          ? files
              .map((f) => AttachmentModel.fromJson(
                    Map<String, dynamic>.from(f as Map),
                    bucket: AttachmentModel.submissionBucket,
                  ),)
              .toList()
          : const [],
    );
  }
}

/// One student of the class on the teacher's submissions screen.
class SubmissionStatusRow {
  final String studentId;
  final String name;
  final String? code;

  /// Null when the student has not uploaded.
  final HomeworkSubmissionModel? submission;

  const SubmissionStatusRow({
    required this.studentId,
    required this.name,
    this.code,
    this.submission,
  });

  bool get isDone => submission != null;
}
