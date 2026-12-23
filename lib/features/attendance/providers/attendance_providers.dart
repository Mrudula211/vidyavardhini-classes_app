import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/geofence_service.dart';
import '../../../shared/models/attendance_model.dart';
import '../../auth/providers/auth_providers.dart';
import '../repository/attendance_repository.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository();
});

final selectedAttendanceDateProvider = StateProvider<String>((ref) {
  return DateTime.now().toIso8601String().split('T').first;
});

final selectedAttendanceBoardProvider = StateProvider<String>((ref) => 'SSC');
final selectedAttendanceStandardProvider = StateProvider<String>((ref) => '10th');

// autoDispose: the admin can assign a class at any time, so re-opening Mark
// Attendance must re-read the assignments instead of using a cached list.
final teacherAssignedClassesProvider = FutureProvider.autoDispose.family<List<Map<String, String>>, String>((ref, teacherId) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  return repo.fetchTeacherAssignedClasses(teacherId);
});

// Admin: every class with active students (students change at any time).
final adminAttendanceClassesProvider =
    FutureProvider.autoDispose<List<Map<String, String>>>((ref) {
  return ref.watch(attendanceRepositoryProvider).fetchClassesWithActiveStudents();
});

// Admin: all teachers with their attendance for the given date.
final teachersForAttendanceProvider = FutureProvider.autoDispose
    .family<List<AdminTeacherAttendanceRow>, String>((ref, date) {
  return ref.watch(attendanceRepositoryProvider).fetchTeachersForAttendance(date);
});

final teacherAssignmentListProvider = FutureProvider.autoDispose
    .family<List<({String board, String standard, String subject})>, String>(
        (ref, teacherId) {
  return ref.watch(attendanceRepositoryProvider).fetchTeacherAssignments(teacherId);
});

final studentsForAttendanceProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  final board = ref.watch(selectedAttendanceBoardProvider);
  final standard = ref.watch(selectedAttendanceStandardProvider);
  final date = ref.watch(selectedAttendanceDateProvider);

  return repo.fetchStudentsForAttendance(
    board: board,
    standard: standard,
    date: date,
  );
});

final studentAttendanceMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

final studentAttendanceHistoryProvider =
    FutureProvider.family<List<StudentAttendanceModel>, String>((ref, studentId) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  final month = ref.watch(studentAttendanceMonthProvider);
  return repo.fetchStudentAttendanceHistory(studentId: studentId, month: month);
});

final adminAttendanceOverviewProvider = FutureProvider<List<StudentAttendanceModel>>((ref) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  final date = ref.watch(selectedAttendanceDateProvider);
  final board = ref.watch(selectedAttendanceBoardProvider);
  final standard = ref.watch(selectedAttendanceStandardProvider);

  return repo.fetchAdminAttendanceOverview(
    date: date,
    board: board,
    standard: standard,
  );
});

final geofenceSettingsProvider = FutureProvider<GeofenceSettingsModel?>((ref) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  return repo.fetchGeofenceSettings();
});

final geofenceServiceProvider = Provider<GeofenceService>((ref) {
  return GeofenceService();
});

final todayTeacherAttendanceProvider =
    FutureProvider.autoDispose.family<TeacherAttendanceModel?, String>((ref, teacherId) {
  return ref.watch(attendanceRepositoryProvider).fetchTodayTeacherAttendance(teacherId);
});

/// Automatic geofence attendance. While the teacher dashboard is open this
/// watches the GPS and asks the server (`mark_teacher_present`) at most every
/// 30 s; as soon as a fix is inside the radius the teacher is marked present
/// and watching stops. The server, not the phone, decides range. Emits each
/// server answer so the My Attendance screen can show the distance.
final teacherAutoCheckInProvider =
    StreamProvider.autoDispose<TeacherCheckInResult>((ref) async* {
  final user = ref.read(currentUserProvider);
  if (user == null) return;
  final repo = ref.read(attendanceRepositoryProvider);
  final today = await repo.fetchTodayTeacherAttendance(user.id);
  if (today?.status == 'present') return;

  DateTime? lastAsk;
  await for (final pos in ref.read(geofenceServiceProvider).watchPositions()) {
    final now = DateTime.now();
    if (lastAsk != null && now.difference(lastAsk) < const Duration(seconds: 30)) {
      continue;
    }
    lastAsk = now;
    try {
      final r = await repo.teacherCheckIn(lat: pos.latitude, lng: pos.longitude);
      yield r;
      if (r.inRange) {
        ref.invalidate(todayTeacherAttendanceProvider(user.id));
        return;
      }
    } catch (_) {
      // Offline or server hiccup: try again on the next position fix.
    }
  }
});
