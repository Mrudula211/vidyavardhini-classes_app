import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../attendance/providers/attendance_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../../../shared/widgets/notification_bell_button.dart';
import '../homework/widgets/homework_status_section.dart';

class TeacherDashboardScreen extends ConsumerWidget {
  const TeacherDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Silent once-per-session GPS check-in when the teacher opens the app.
    ref.watch(teacherAutoCheckInProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Dashboard'),
        actions: [
          const NotificationBellButton(iconColor: AppColors.parchment),
          IconButton(
            tooltip: 'Announcements',
            icon: const Icon(Icons.campaign_outlined, color: AppColors.parchment),
            onPressed: () => context.push(Routes.announcementList),
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded, color: AppColors.parchment),
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) context.go(Routes.roleSelect);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryVariant],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white,
                    child:
                        Icon(Icons.school, color: AppColors.primary, size: 32),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome, ${ref.watch(currentUserNameProvider).valueOrNull ?? 'Teacher'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Vidyavardhini Classes',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'Teacher Actions',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              // Taller tiles when the phone's font size is larger.
              childAspectRatio: 1 / (1 + (MediaQuery.textScalerOf(context).scale(14) / 14 - 1) * 0.8),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              children: [
                _buildCard(
                  context,
                  title: 'Mark Attendance',
                  subtitle: 'Daily student roll call',
                  icon: Icons.how_to_reg,
                  color: Colors.green,
                  onTap: () => context.push(Routes.teacherAttendance),
                ),
                _buildCard(
                  context,
                  title: 'My Attendance',
                  subtitle: 'GPS check-in',
                  icon: Icons.location_on,
                  color: Colors.redAccent,
                  onTap: () => context.push(Routes.teacherCheckIn),
                ),
                _buildCard(
                  context,
                  title: 'Homework',
                  subtitle: 'Upload assignments',
                  icon: Icons.assignment,
                  color: Colors.orange,
                  onTap: () => context.push(Routes.teacherHomework),
                ),
                _buildCard(
                  context,
                  title: 'Classwork',
                  subtitle: 'Notes & board photos',
                  icon: Icons.menu_book,
                  color: Colors.blue,
                  onTap: () => context.push(Routes.teacherClasswork),
                ),
                _buildCard(
                  context,
                  title: 'Salary & Earnings',
                  subtitle: 'Monthly pay details',
                  icon: Icons.account_balance_wallet,
                  color: Colors.purple,
                  onTap: () => context.push(Routes.teacherSalary),
                ),
                _buildCard(
                  context,
                  title: 'Private Chat',
                  subtitle: 'Doubt clearing',
                  icon: Icons.chat_bubble_outline_rounded,
                  color: Colors.teal,
                  onTap: () => context.push(Routes.chatList),
                ),
                _buildCard(
                  context,
                  title: 'Timetable',
                  subtitle: 'Class schedule',
                  icon: Icons.calendar_month,
                  color: Colors.indigo,
                  onTap: () => context.push(Routes.userTimetable),
                ),
                _buildCard(
                  context,
                  title: 'Announcements',
                  subtitle: 'Notices & alerts',
                  icon: Icons.campaign,
                  color: Colors.deepPurple,
                  onTap: () => context.push(Routes.announcementList),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Who has uploaded the latest homework (automatic on upload).
            const HomeworkStatusSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: title,
      hint: 'Navigate to $title',
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.1),
                  child: Icon(icon, color: color),
                ),
                const Spacer(),
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold,),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
