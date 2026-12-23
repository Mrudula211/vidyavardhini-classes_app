import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/offline_banner.dart';
import '../../../attendance/providers/attendance_providers.dart';
import '../../../attendance/repository/attendance_repository.dart';
import '../../../auth/providers/auth_providers.dart';

/// Admin marks or corrects each teacher's attendance for a chosen day.
/// Normally teachers check in by GPS; this covers days the GPS check-in
/// failed, leave, or a teacher without the app.
class AdminTeacherAttendanceScreen extends ConsumerStatefulWidget {
  const AdminTeacherAttendanceScreen({super.key});

  @override
  ConsumerState<AdminTeacherAttendanceScreen> createState() =>
      _AdminTeacherAttendanceScreenState();
}

class _AdminTeacherAttendanceScreenState
    extends ConsumerState<AdminTeacherAttendanceScreen> {
  static const _statuses = ['present', 'absent', 'leave'];

  late String _date = _todayIst();

  /// Admin's choices on screen, by teacher id; not saved until Save.
  final Map<String, String> _chosen = {};
  bool _saving = false;

  static String _todayIst() => DateTime.now()
      .toUtc()
      .add(const Duration(hours: 5, minutes: 30))
      .toIso8601String()
      .split('T')
      .first;

  String _label(String status) => switch (status) {
        'present' => 'Present',
        'absent' => 'Absent',
        'leave' => 'Leave',
        'holiday' => 'Holiday',
        _ => status,
      };

  Color _color(String status) => switch (status) {
        'present' => Colors.green,
        'absent' => Colors.red,
        _ => Colors.orange,
      };

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_date),
      firstDate: DateTime(2025),
      lastDate: DateTime.parse(_todayIst()),
    );
    if (picked == null) return;
    setState(() {
      _date = picked.toIso8601String().split('T').first;
      _chosen.clear();
    });
  }

  Future<void> _submit(List<AdminTeacherAttendanceRow> rows) async {
    final admin = ref.read(currentUserProvider);
    if (admin == null) return;
    if (!guardOnline(context, ref)) return;

    // Save only what changed, plus teachers with no record for the day.
    final changes = <String, String>{};
    for (final r in rows) {
      final status = _chosen[r.teacherId] ?? r.status ?? 'present';
      if (status != r.status) changes[r.teacherId] = status;
    }
    if (changes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nothing to save: no changes.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(attendanceRepositoryProvider).adminMarkTeacherAttendance(
            date: _date,
            adminId: admin.id,
            statusByTeacher: changes,
          );
      _chosen.clear();
      ref.invalidate(teachersForAttendanceProvider(_date));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved attendance for ${changes.length} teacher(s).'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rowsAsync = ref.watch(teachersForAttendanceProvider(_date));
    final shownDate = DateFormat('EEE, d MMM yyyy').format(DateTime.parse(_date));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Attendance'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _chosen.clear();
              ref.invalidate(teachersForAttendanceProvider(_date));
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text('Date: $shownDate'),
                onPressed: _pickDate,
              ),
            ),
          ),
          Expanded(
            child: rowsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text('Could not load teachers: ${friendlyError(e)}'),
              ),
              data: (rows) {
                if (rows.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.person_off_outlined,
                    message: 'No teachers yet. Add teachers first.',
                  );
                }
                return Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: rows.length,
                        itemBuilder: (context, i) => _teacherCard(rows[i]),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _saving ? null : () => _submit(rows),
                          child: _saving
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text(
                                  'SAVE TEACHER ATTENDANCE',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _teacherCard(AdminTeacherAttendanceRow r) {
    final current = _chosen[r.teacherId] ?? r.status ?? 'present';
    final String recordNote;
    if (r.status == null) {
      recordNote = 'Not marked yet';
    } else if (r.checkInTime != null) {
      final t = DateFormat('h:mm a')
          .format(DateTime.parse(r.checkInTime!).toLocal());
      recordNote = 'Saved: ${_label(r.status!)} (GPS check-in $t)';
    } else {
      recordNote = 'Saved: ${_label(r.status!)}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              r.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 2),
            Text(
              [if (r.code != null) r.code!, recordNote].join(' • '),
              style: TextStyle(
                fontSize: 12,
                color: r.status == null ? Colors.grey.shade600 : _color(r.status!),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final s in _statuses)
                    ButtonSegment(value: s, label: Text(_label(s))),
                ],
                selected: {current},
                onSelectionChanged: (v) =>
                    setState(() => _chosen[r.teacherId] = v.first),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
