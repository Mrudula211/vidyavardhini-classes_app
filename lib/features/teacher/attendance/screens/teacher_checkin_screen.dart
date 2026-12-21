import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/geofence_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/attendance_model.dart';
import '../../../attendance/providers/attendance_providers.dart';
import '../../../auth/providers/auth_providers.dart';

/// Teacher's own attendance: checks the phone's GPS position against the
/// admin-configured geofence. The server decides whether it is in range.
class TeacherCheckInScreen extends ConsumerWidget {
  const TeacherCheckInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final today = user == null
        ? const AsyncValue<TeacherAttendanceModel?>.data(null)
        : ref.watch(todayTeacherAttendanceProvider(user.id));
    final present = today.valueOrNull?.status == 'present';
    // Automatic watcher (started from the dashboard); we only display it.
    final auto = ref.watch(teacherAutoCheckInProvider);
    final result = auto.valueOrNull;
    final error = auto.hasError
        ? (auto.error is LocationUnavailableException
            ? (auto.error as LocationUnavailableException).message
            : 'Automatic check-in could not start.')
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('My Attendance')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              present ? Icons.check_circle : Icons.location_searching,
              size: 88,
              color: present ? Colors.green : AppColors.primary,
            ),
            const SizedBox(height: 16),
            Text(
              present ? 'Marked present today' : 'Not marked yet today',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (present && today.value?.checkInTime != null) ...[
              const SizedBox(height: 4),
              Text(
                'Checked in at ${_time(today.value!.checkInTime!)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
            if (!present && result != null && !result.inRange)
              _Note(
                color: Colors.orange,
                text:
                    'You are ${result.distanceMeters.round()} m from the class '
                    '(limit ${result.radiusMeters} m). Attendance will be marked '
                    'automatically when you arrive.',
              ),
            if (!present && result != null && result.inRange)
              _Note(
                color: Colors.orange,
                text: 'You are in range, but today is already recorded as '
                    '"${result.status}". Ask the admin to correct it.',
              ),
            if (error != null) ...[
              _Note(color: AppColors.maroon, text: error),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => ref.invalidate(teacherAutoCheckInProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              present
                  ? 'Nothing more to do. Have a great day!'
                  : 'No need to tap anything. Attendance is marked automatically '
                      'as soon as you are inside the class radius while the app '
                      'is running.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.lightOutline),
            ),
          ],
        ),
      ),
    );
  }

  String _time(String iso) {
    final t = DateTime.tryParse(iso)?.toLocal();
    if (t == null) return '--';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(text, textAlign: TextAlign.center),
    );
  }
}
