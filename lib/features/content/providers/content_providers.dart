import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/models/content_model.dart';
import '../repository/content_repository.dart';

final contentRepositoryProvider = Provider<ContentRepository>((ref) {
  return ContentRepository();
});

final teacherHomeworkListProvider =
    FutureProvider.family<List<HomeworkModel>, String>((ref, teacherId) async {
  final repo = ref.watch(contentRepositoryProvider);
  return repo.fetchTeacherHomeworkList(teacherId);
});

final studentHomeworkListProvider =
    FutureProvider.family<List<HomeworkModel>, String>((ref, studentId) async {
  final repo = ref.watch(contentRepositoryProvider);
  return repo.fetchStudentHomeworkList(studentId);
});

// ── Homework submissions ─────────────────────────────────────────
// All autoDispose: other users change these (students upload, teachers look).

/// The signed-in student's submissions, keyed by homework id.
final mySubmissionsProvider = FutureProvider.autoDispose
    .family<Map<String, HomeworkSubmissionModel>, String>((ref, studentId) {
  return ref.watch(contentRepositoryProvider).fetchMySubmissions(studentId);
});

/// Teacher view: every student of the class with their submission (if any).
final homeworkSubmissionStatusProvider = FutureProvider.autoDispose.family<
    List<SubmissionStatusRow>,
    ({String homeworkId, String board, String standard})>((ref, key) {
  return ref.watch(contentRepositoryProvider).fetchSubmissionStatus(
        homeworkId: key.homeworkId,
        board: key.board,
        standard: key.standard,
      );
});

/// Teacher view: "submitted / class size" for each of the teacher's homework.
final teacherSubmissionCountsProvider = FutureProvider.autoDispose
    .family<Map<String, ({int submitted, int total})>, String>(
        (ref, teacherId) async {
  final homework = await ref.watch(teacherHomeworkListProvider(teacherId).future);
  return ref.watch(contentRepositoryProvider).fetchSubmissionCounts(homework);
});

final teacherClassworkListProvider =
    FutureProvider.family<List<ClassworkModel>, String>((ref, teacherId) async {
  final repo = ref.watch(contentRepositoryProvider);
  return repo.fetchTeacherClassworkList(teacherId);
});

final studentClassworkListProvider =
    FutureProvider.family<List<ClassworkModel>, String>((ref, studentId) async {
  final repo = ref.watch(contentRepositoryProvider);
  return repo.fetchStudentClassworkList(studentId);
});

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService();
});

/// Signed URL for a private attachment, keyed by `bucket|path`.
final attachmentUrlProvider =
    FutureProvider.autoDispose.family<String, String>((ref, key) {
  final split = key.indexOf('|');
  return ref
      .watch(storageServiceProvider)
      .signedUrl(key.substring(0, split), key.substring(split + 1));
});
