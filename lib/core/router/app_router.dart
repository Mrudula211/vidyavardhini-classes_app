import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/routes.dart';
import '../../features/admin/salary/screens/admin_salary_screen.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/new_password_screen.dart';
import '../../features/auth/screens/otp_screen.dart';
import '../../features/auth/screens/pending_approval_screen.dart';
import '../../features/admin/screens/admin_dashboard_screen.dart';
import '../../features/admin/students/screens/student_list_screen.dart';
import '../../features/admin/students/screens/add_student_screen.dart';
import '../../features/admin/students/screens/student_approval_screen.dart';
import '../../features/admin/students/screens/student_detail_screen.dart';
import '../../features/admin/teachers/screens/teacher_list_screen.dart';
import '../../features/admin/teachers/screens/add_teacher_screen.dart';
import '../../features/admin/teachers/screens/teacher_detail_screen.dart';
import '../../features/admin/attendance/screens/admin_attendance_screen.dart';
import '../../features/admin/attendance/screens/admin_teacher_attendance_screen.dart';
import '../../features/admin/fees/screens/fee_overview_screen.dart';
import '../../features/admin/revenue/screens/revenue_screen.dart';
import '../../features/admin/settings/geofence_settings_screen.dart';
import '../../features/admin/audit_logs/screens/audit_logs_screen.dart';
import '../../features/admin/backup/screens/backup_screen.dart';
import '../../features/admin/settings/admin_security_screen.dart';
import '../../features/admin/promotion/screens/promotion_screen.dart';
import '../../features/teacher/attendance/screens/teacher_checkin_screen.dart';
import '../../features/admin/announcements/screens/announcement_create_screen.dart';
import '../../features/admin/timetable/screens/admin_timetable_screen.dart';
import '../../features/announcements/screens/announcement_list_screen.dart';
import '../../features/timetable/screens/user_timetable_screen.dart';
import '../../features/chat/screens/chat_list_screen.dart';
import '../../features/notifications/screens/notification_list_screen.dart';
import '../../features/chat/screens/chat_room_screen.dart';
import '../../features/teacher/screens/teacher_dashboard_screen.dart';
import '../../features/teacher/attendance/screens/attendance_mark_screen.dart';
import '../../features/teacher/homework/screens/homework_create_screen.dart';
import '../../features/teacher/homework/screens/teacher_homework_list_screen.dart';
import '../../features/teacher/homework/screens/homework_submissions_screen.dart';
import '../../shared/models/content_model.dart';
import '../../features/teacher/classwork/screens/classwork_create_screen.dart';
import '../../features/teacher/classwork/screens/teacher_classwork_list_screen.dart';
import '../../features/teacher/salary/screens/teacher_salary_screen.dart';
import '../../features/student/screens/student_dashboard_screen.dart';
import '../../features/student/attendance/screens/student_attendance_screen.dart';
import '../../features/student/fees/screens/student_fees_screen.dart';
import '../../features/student/homework/screens/student_homework_list_screen.dart';
import '../../features/student/classwork/screens/student_classwork_list_screen.dart';

/// Tells go_router to re-run its redirect rules without rebuilding the router.
class _RouterRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// The router is built ONCE. Rebuilding it (as happened when the providers
/// were watched here) resets the navigation stack to the splash screen on every
/// token refresh and loses whatever form the user was filling in. Changes in
/// login state only trigger a re-check of the redirect rules.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.onDispose(refresh.dispose);

  void ping(Object? previous, Object? next) => refresh.ping();
  ref.listen(authStateProvider, ping);
  ref.listen(currentUserRoleProvider, ping);
  ref.listen(currentStudentStatusProvider, ping);
  ref.listen(passwordRecoveryProvider, ping);

  return GoRouter(
    initialLocation: Routes.splash,
    debugLogDiagnostics: kDebugMode,
    refreshListenable: refresh,
    redirect: (context, state) async {
      final authState = ref.read(authStateProvider);
      final userRole = ref.read(currentUserRoleProvider);
      final studentStatus = ref.read(currentStudentStatusProvider);
      final session = authState.valueOrNull;
      final decision = decideRedirect(
        uri: state.uri.toString(),
        authLoading: authState.isLoading,
        hasSession: session != null,
        roleLoading: userRole.isLoading,
        role: userRole.valueOrNull,
        statusLoading: studentStatus.isLoading,
        status: studentStatus.valueOrNull,
        recovering: ref.read(passwordRecoveryProvider),
      );
      if (kDebugMode) {
        debugPrint(
          '[redirect] uri=${state.uri} session=${session != null} '
          'authLoading=${authState.isLoading} roleLoading=${userRole.isLoading} '
          'role=${userRole.valueOrNull} roleError=${userRole.hasError} '
          'statusLoading=${studentStatus.isLoading} status=${studentStatus.valueOrNull} '
          '-> ${decision.location} signOut=${decision.signOut}',
        );
      }
      if (decision.signOut) {
        ref.read(accessBlockedProvider.notifier).state = true;
        // Through the repository so the local cache and remembered role/status
        // are cleared as well.
        await ref.read(authRepositoryProvider).signOut();
      }
      return decision.location;
    },
    routes: [
      // Auth
      GoRoute(
        path: Routes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.roleSelect,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.newPassword,
        builder: (context, state) => const NewPasswordScreen(),
      ),
      GoRoute(
        path: Routes.otp,
        builder: (context, state) => const OtpScreen(),
      ),
      GoRoute(
        path: Routes.pendingApproval,
        builder: (context, state) => const PendingApprovalScreen(),
      ),

      // Role dashboards
      GoRoute(
        path: Routes.adminDashboard,
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: Routes.adminStudents,
        builder: (context, state) => const StudentListScreen(),
      ),
      GoRoute(
        path: Routes.adminStudentAdd,
        builder: (context, state) => const AddStudentScreen(),
      ),
      GoRoute(
        path: Routes.adminStudentApprove,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return StudentApprovalScreen(studentId: id);
        },
      ),
      GoRoute(
        path: Routes.adminStudentDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return StudentDetailScreen(studentId: id);
        },
      ),
      GoRoute(
        path: Routes.adminTeachers,
        builder: (context, state) => const TeacherListScreen(),
      ),
      GoRoute(
        path: Routes.adminTeacherAdd,
        builder: (context, state) => const AddTeacherScreen(),
      ),
      GoRoute(
        path: Routes.adminTeacherDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return TeacherDetailScreen(teacherId: id);
        },
      ),
      GoRoute(
        path: Routes.adminFees,
        builder: (context, state) => const FeeOverviewScreen(),
      ),
      GoRoute(
        path: Routes.adminSalary,
        builder: (context, state) => const AdminSalaryScreen(),
      ),
      GoRoute(
        path: Routes.adminRevenue,
        builder: (context, state) => const RevenueScreen(),
      ),
      GoRoute(
        path: Routes.adminAttendance,
        builder: (context, state) => const AdminAttendanceScreen(),
      ),
      GoRoute(
        path: Routes.adminMarkStudentAttendance,
        builder: (context, state) => const AttendanceMarkScreen(asAdmin: true),
      ),
      GoRoute(
        path: Routes.adminTeacherAttendance,
        builder: (context, state) => const AdminTeacherAttendanceScreen(),
      ),
      GoRoute(
        path: Routes.adminGeofence,
        builder: (context, state) => const GeofenceSettingsScreen(),
      ),
      GoRoute(
        path: Routes.adminAuditLogs,
        builder: (context, state) => const AuditLogsScreen(),
      ),
      GoRoute(
        path: Routes.adminAcademicYear,
        builder: (context, state) => const PromotionScreen(),
      ),
      GoRoute(
        path: Routes.adminSecurity,
        builder: (context, state) => const AdminSecurityScreen(),
      ),
      GoRoute(
        path: Routes.adminBackup,
        builder: (context, state) => const BackupScreen(),
      ),
      GoRoute(
        path: Routes.adminAnnouncementCreate,
        builder: (context, state) => const AnnouncementCreateScreen(),
      ),
      GoRoute(
        path: Routes.adminTimetable,
        builder: (context, state) => const AdminTimetableScreen(),
      ),
      GoRoute(
        path: Routes.teacherTimetableEdit,
        builder: (context, state) =>
            const AdminTimetableScreen(asTeacher: true),
      ),
      GoRoute(
        path: Routes.announcementList,
        builder: (context, state) => const AnnouncementListScreen(),
      ),
      GoRoute(
        path: Routes.notifications,
        builder: (context, state) => const NotificationListScreen(),
      ),
      GoRoute(
        path: Routes.userTimetable,
        builder: (context, state) => const UserTimetableScreen(),
      ),
      GoRoute(
        path: Routes.chatList,
        builder: (context, state) => const ChatListScreen(),
      ),
      GoRoute(
        path: Routes.chatRoom,
        builder: (context, state) {
          final roomId = state.pathParameters['roomId'] ?? '';
          return ChatRoomScreen(roomId: roomId);
        },
      ),
      GoRoute(
        path: Routes.teacherDashboard,
        builder: (context, state) => const TeacherDashboardScreen(),
      ),
      GoRoute(
        path: Routes.teacherCheckIn,
        builder: (context, state) => const TeacherCheckInScreen(),
      ),
      GoRoute(
        path: Routes.teacherAttendance,
        builder: (context, state) => const AttendanceMarkScreen(),
      ),
      GoRoute(
        path: Routes.teacherHomework,
        builder: (context, state) => const TeacherHomeworkListScreen(),
      ),
      GoRoute(
        path: Routes.teacherHomeworkCreate,
        builder: (context, state) => const HomeworkCreateScreen(),
      ),
      GoRoute(
        path: Routes.teacherHomeworkSubmissions,
        builder: (context, state) {
          final hw = state.extra;
          // Without the homework (e.g. app restored on this page) fall back
          // to the homework list.
          return hw is HomeworkModel
              ? HomeworkSubmissionsScreen(homework: hw)
              : const TeacherHomeworkListScreen();
        },
      ),
      GoRoute(
        path: Routes.teacherClasswork,
        builder: (context, state) => const TeacherClassworkListScreen(),
      ),
      GoRoute(
        path: Routes.teacherClassworkCreate,
        builder: (context, state) => const ClassworkCreateScreen(),
      ),
      GoRoute(
        path: Routes.teacherSalary,
        builder: (context, state) => const TeacherSalaryScreen(),
      ),
      GoRoute(
        path: Routes.studentDashboard,
        builder: (context, state) => const StudentDashboardScreen(),
      ),
      GoRoute(
        path: Routes.studentAttendance,
        builder: (context, state) => const StudentAttendanceScreen(),
      ),
      GoRoute(
        path: Routes.studentFees,
        builder: (context, state) => const StudentFeesScreen(),
      ),
      GoRoute(
        path: Routes.studentHomework,
        builder: (context, state) => const StudentHomeworkListScreen(),
      ),
      GoRoute(
        path: Routes.studentClasswork,
        builder: (context, state) => const StudentClassworkListScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Page not found: ${state.uri}'),
      ),
    ),
  );
});

/// Outcome of [decideRedirect]: where to go (null = stay) and whether the
/// session must be ended first.
class AuthRedirect {
  const AuthRedirect(this.location, {this.signOut = false});

  final String? location;
  final bool signOut;
}

/// Every navigation rule in one pure function (easy to test):
///  * no session -> only the login screens;
///  * session but unknown role -> never park on the splash, go to Welcome;
///  * students: new -> registration, pending -> waiting screen,
///    rejected/banned -> signed out, approved without email -> set password;
///  * role-prefixed routes are only for that role.
AuthRedirect decideRedirect({
  required String uri,
  required bool authLoading,
  required bool hasSession,
  required bool roleLoading,
  required String? role,
  required bool statusLoading,
  required String? status,
  bool recovering = false,
}) {
  final isAuthRoute = uri.startsWith('/auth') ||
      uri == Routes.roleSelect ||
      uri == Routes.splash;

  if (authLoading) return const AuthRedirect(Routes.splash);

  // Everything beyond the auth screens needs a real Supabase session: all
  // data access is enforced against it by row-level security.
  if (!hasSession) {
    return AuthRedirect(isAuthRoute ? null : Routes.roleSelect);
  }

  if (roleLoading) return const AuthRedirect(Routes.splash);

  // Forgot-password flow: stay on the code and new-password screens.
  if (recovering && (uri == Routes.otp || uri == Routes.newPassword)) {
    return const AuthRedirect(null);
  }

  if (role == null) {
    // Signed in but no account row could be read: do not leave the person
    // staring at the splash screen.
    if (uri == Routes.splash) return const AuthRedirect(Routes.roleSelect);
    return AuthRedirect(isAuthRoute ? null : Routes.roleSelect);
  }

  if (role == 'student') {
    if (statusLoading) return const AuthRedirect(Routes.splash);
    // Students exist only when the admin has created them. A login without a
    // student profile (or a rejected/banned one) gets no access.
    if (status == null || status == 'rejected' || status == 'banned') {
      return const AuthRedirect(Routes.roleSelect, signOut: true);
    }
    if (status == 'pending') {
      return AuthRedirect(
        uri == Routes.pendingApproval ? null : Routes.pendingApproval,
      );
    }
  }

  // Someone who just logged in with an emailed code (forgot their password)
  // may choose a new one before anything else.
  if (uri == Routes.newPassword) return const AuthRedirect(null);

  if (uri.startsWith('/admin') && role != 'admin') {
    return AuthRedirect(_getDashboardRoute(role));
  }
  if (uri.startsWith('/teacher') && role != 'teacher') {
    return AuthRedirect(_getDashboardRoute(role));
  }
  if (uri.startsWith('/student') && role != 'student') {
    return AuthRedirect(_getDashboardRoute(role));
  }

  // Signed-in people never need the login screens again.
  if (isAuthRoute && uri != Routes.pendingApproval) {
    return AuthRedirect(_getDashboardRoute(role));
  }

  return const AuthRedirect(null);
}

String _getDashboardRoute(String role) {
  switch (role) {
    case 'admin':
      return Routes.adminDashboard;
    case 'teacher':
      return Routes.teacherDashboard;
    case 'student':
      return Routes.studentDashboard;
    default:
      return Routes.roleSelect;
  }
}
