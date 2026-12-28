import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../features/attendance/providers/attendance_providers.dart';
import 'empty_state.dart';

typedef Assignment = ({String board, String standard, String subject});

/// Class + subject chooser for homework and classwork. The class list is the
/// signed-in teacher's assigned classes (a class covers all subjects); the
/// subject is picked from the common list or typed in ("Other").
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
  static const _other = 'Other';
  static final List<String> _subjects = [
    ...AppConstants.subjects.where((s) => s != 'All Subjects'),
    _other,
  ];

  ({String board, String standard})? _class;
  String _subject = _subjects.first;
  final _otherController = TextEditingController();

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  String get _subjectText =>
      _subject == _other ? _otherController.text.trim() : _subject;

  void _emit() {
    final c = _class;
    if (c == null) return;
    widget.onChanged(
      (board: c.board, standard: c.standard, subject: _subjectText),
    );
  }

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
        final current =
            _class != null && list.contains(_class) ? _class! : list.first;
        if (_class != current) {
          _class = current;
          WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<({String board, String standard})>(
              initialValue: current,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Class *',
                prefixIcon: Icon(Icons.class_),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in list)
                  DropdownMenuItem(
                    value: c,
                    child: Text('${c.board} • Standard ${c.standard}'),
                  ),
              ],
              onChanged: (c) {
                if (c == null) return;
                setState(() => _class = c);
                _emit();
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _subject,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Subject *',
                prefixIcon: Icon(Icons.menu_book),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final s in _subjects)
                  DropdownMenuItem(value: s, child: Text(s)),
              ],
              onChanged: (s) {
                if (s == null) return;
                setState(() => _subject = s);
                _emit();
              },
            ),
            if (_subject == _other) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _otherController,
                decoration: const InputDecoration(
                  labelText: 'Subject name *',
                  hintText: 'e.g. Sanskrit, Computer',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter the subject'
                    : null,
                onChanged: (_) => _emit(),
              ),
            ],
          ],
        );
      },
    );
  }
}
