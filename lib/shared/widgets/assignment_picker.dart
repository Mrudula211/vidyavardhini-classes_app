import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/attendance/providers/attendance_providers.dart';
import 'empty_state.dart';

typedef Assignment = ({String board, String standard, String subject});

/// Dropdown of the signed-in teacher's own class + subject assignments
/// (e.g. "SSC - 8th - Mathematics"). Used by homework and classwork so a
/// teacher can only publish for a class and subject the admin assigned.
class AssignmentPicker extends ConsumerStatefulWidget {
  const AssignmentPicker({
    super.key,
    required this.teacherId,
    required this.onChanged,
  });

  final String teacherId;
  final ValueChanged<Assignment> onChanged;

  @override
  ConsumerState<AssignmentPicker> createState() => _AssignmentPickerState();
}

class _AssignmentPickerState extends ConsumerState<AssignmentPicker> {
  Assignment? _selected;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(teacherAssignmentListProvider(widget.teacherId));
    return async.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, __) => const Text('Error loading assigned classes'),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.class_outlined,
            message: 'No classes assigned to you.',
          );
        }
        final current = _selected != null && list.contains(_selected)
            ? _selected!
            : list.first;
        if (_selected != current) {
          _selected = current;
          WidgetsBinding.instance
              .addPostFrameCallback((_) => widget.onChanged(current));
        }
        return DropdownButtonFormField<Assignment>(
          initialValue: current,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Class and subject *',
            prefixIcon: Icon(Icons.class_),
            border: OutlineInputBorder(),
          ),
          items: [
            for (final a in list)
              DropdownMenuItem(
                value: a,
                child: Text('${a.board} • ${a.standard} • ${a.subject}'),
              ),
          ],
          onChanged: (a) {
            if (a == null) return;
            setState(() => _selected = a);
            widget.onChanged(a);
          },
        );
      },
    );
  }
}
