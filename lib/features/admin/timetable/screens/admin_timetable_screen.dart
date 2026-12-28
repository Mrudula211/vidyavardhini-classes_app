import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/models/timetable_model.dart';
import '../../../../shared/widgets/offline_banner.dart';
import '../../../attendance/providers/attendance_providers.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../timetable/providers/timetable_providers.dart';
import '../widgets/add_timetable_slot_sheet.dart';

/// Weekly class timetable editor. The admin edits every class; with
/// [asTeacher] a teacher edits only the classes assigned to them.
class AdminTimetableScreen extends ConsumerStatefulWidget {
  const AdminTimetableScreen({super.key, this.asTeacher = false});

  final bool asTeacher;

  @override
  ConsumerState<AdminTimetableScreen> createState() => _AdminTimetableScreenState();
}

class _AdminTimetableScreenState extends ConsumerState<AdminTimetableScreen> {
  final List<String> _days = const [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final selectedBoard = ref.watch(selectedTimetableBoardProvider);
    final selectedStandard = ref.watch(selectedTimetableStandardProvider);
    final selectedDay = ref.watch(selectedTimetableDayProvider);
    final timetableAsync = ref.watch(adminClassTimetableProvider);

    // Teacher mode: only the classes assigned to this teacher.
    List<Map<String, String>>? myClasses;
    if (widget.asTeacher) {
      final user = ref.watch(currentUserProvider);
      final classesAsync = user == null
          ? const AsyncValue<List<Map<String, String>>>.data([])
          : ref.watch(teacherAssignedClassesProvider(user.id));
      if (classesAsync.isLoading) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Class Timetable')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      myClasses = classesAsync.valueOrNull ?? const [];
      if (myClasses.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Class Timetable')),
          body: const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No classes are assigned to you yet.\nAsk the admin to assign a class.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      }
      final inList = myClasses.any(
        (c) => c['board'] == selectedBoard && c['standard'] == selectedStandard,
      );
      if (!inList) {
        final first = myClasses.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(selectedTimetableBoardProvider.notifier).state = first['board']!;
          ref.read(selectedTimetableStandardProvider.notifier).state =
              first['standard']!;
        });
        return Scaffold(
          appBar: AppBar(title: const Text('Edit Class Timetable')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.asTeacher ? 'Edit Class Timetable' : 'Manage Class Timetable'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(adminClassTimetableProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          // Class Filter Dropdowns
          if (myClasses != null)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: DropdownButtonFormField<String>(
                key: ValueKey('$selectedBoard|$selectedStandard'),
                initialValue: '$selectedBoard|$selectedStandard',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Class'),
                items: [
                  for (final c in myClasses)
                    DropdownMenuItem(
                      value: '${c['board']}|${c['standard']}',
                      child: Text('${c['board']} • Standard ${c['standard']}'),
                    ),
                ],
                onChanged: (val) {
                  if (val == null) return;
                  final parts = val.split('|');
                  ref.read(selectedTimetableBoardProvider.notifier).state = parts[0];
                  ref.read(selectedTimetableStandardProvider.notifier).state = parts[1];
                },
              ),
            )
          else
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedBoard,
                    decoration: const InputDecoration(labelText: 'Board'),
                    items: const [
                      DropdownMenuItem(value: 'SSC', child: Text('SSC')),
                      DropdownMenuItem(value: 'CBSE', child: Text('CBSE')),
                    ],
                    onChanged: (val) {
                      if (val != null) ref.read(selectedTimetableBoardProvider.notifier).state = val;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedStandard,
                    decoration: const InputDecoration(labelText: 'Standard'),
                    items: const [
                      DropdownMenuItem(value: '1st', child: Text('1st Std')),
                      DropdownMenuItem(value: '2nd', child: Text('2nd Std')),
                      DropdownMenuItem(value: '3rd', child: Text('3rd Std')),
                      DropdownMenuItem(value: '4th', child: Text('4th Std')),
                      DropdownMenuItem(value: '5th', child: Text('5th Std')),
                      DropdownMenuItem(value: '6th', child: Text('6th Std')),
                      DropdownMenuItem(value: '7th', child: Text('7th Std')),
                      DropdownMenuItem(value: '8th', child: Text('8th Std')),
                      DropdownMenuItem(value: '9th', child: Text('9th Std')),
                      DropdownMenuItem(value: '10th', child: Text('10th Std')),
                    ],
                    onChanged: (val) {
                      if (val != null) ref.read(selectedTimetableStandardProvider.notifier).state = val;
                    },
                  ),
                ),
              ],
            ),
          ),

          // Day of Week Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: _days.map((day) {
                final isSelected = selectedDay == day;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    label: Text(day),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.black,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        ref.read(selectedTimetableDayProvider.notifier).state = day;
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // Timetable Slots List
          Expanded(
            child: timetableAsync.when(
              data: (slots) {
                if (slots.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(adminClassTimetableProvider),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 60),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.event_note_outlined,
                                    size: 48, color: AppColors.lightOutline,),
                                const SizedBox(height: 12),
                                Text(
                                  'No schedule slots for this day.',
                                  style: AppTypography.poppins(
                                    fontSize: 14,
                                    color: context.mutedTextColor,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: () => _openAddSlotSheet(
                                      context, selectedBoard, selectedStandard, selectedDay,),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Add Schedule Slot'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(adminClassTimetableProvider),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16.0),
                    itemCount: slots.length,
                    itemBuilder: (context, index) {
                      final slot = slots[index];
                      return _buildSlotTile(context, slot);
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          size: 40, color: AppColors.maroon,),
                      const SizedBox(height: 12),
                      Text(
                        'Could not load timetable.\n$err',
                        textAlign: TextAlign.center,
                        style: AppTypography.poppins(fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(adminClassTimetableProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Add Slot',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_alarm),
        label: const Text('Add Slot'),
        onPressed: () => _openAddSlotSheet(context, selectedBoard, selectedStandard, selectedDay),
      ),
    );
  }

  void _openAddSlotSheet(BuildContext context, String board, String standard, String day) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => AddTimetableSlotSheet(
        board: board,
        standard: standard,
        initialDay: day,
        asTeacher: widget.asTeacher,
      ),
    );
  }

  Widget _buildSlotTile(BuildContext context, TimetableSlotModel slot) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Text(
            slotsIndex(slot.startTime),
            style: TextStyle(fontWeight: FontWeight.bold, color: context.headingColor, fontSize: 12),
          ),
        ),
        title: Text(
          slot.subject,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Text(
          '${slot.startTime} - ${slot.endTime}\nTeacher: ${slot.teacherName ?? "Unassigned"} • ${slot.roomNumber ?? "No Room"}',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
        ),
        trailing: IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete Slot?'),
                content: Text('Remove ${slot.subject} slot from ${slot.dayOfWeek}?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
                ],
              ),
            );

            if (confirm != true || !context.mounted) return;
            if (!guardOnline(context, ref)) return;
            try {
              await ref.read(timetableRepositoryProvider).deleteTimetableSlot(slot.id);
              ref.invalidate(adminClassTimetableProvider);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not delete: ${friendlyError(e)}')),
                );
              }
            }
          },
        ),
      ),
    );
  }

  String slotsIndex(String time) {
    if (time.length >= 2) return time.substring(0, 2);
    return 'CL';
  }
}
