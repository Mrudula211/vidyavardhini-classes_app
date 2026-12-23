import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/models/content_model.dart';
import '../../../../shared/widgets/attachment_list.dart';
import '../../../content/providers/content_providers.dart';

/// Teacher view of one homework: every student of the class, Done (with the
/// uploaded files, and Late if after the due date) or Not submitted.
/// Done is automatic: it means the student uploaded.
class HomeworkSubmissionsScreen extends ConsumerWidget {
  const HomeworkSubmissionsScreen({super.key, required this.homework});

  final HomeworkModel homework;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (
      homeworkId: homework.id,
      board: homework.board,
      standard: homework.standard,
    );
    final rowsAsync = ref.watch(homeworkSubmissionStatusProvider(key));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submissions'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(homeworkSubmissionStatusProvider(key)),
          ),
        ],
      ),
      body: rowsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load submissions: ${friendlyError(e)}'),
          ),
        ),
        data: (rows) {
          final done = rows.where((r) => r.isDone).length;
          final late = rows.where((r) => r.submission?.isLate ?? false).length;
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(homeworkSubmissionStatusProvider(key)),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  homework.title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${homework.board} • Standard ${homework.standard} • '
                  '${homework.subject} • Due ${homework.dueDate}',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                ),
                const SizedBox(height: 12),
                _summary(done, rows.length - done, late),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No active students in this class.')),
                  ),
                for (final r in rows) _studentTile(r),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _summary(int done, int pending, int late) {
    Widget box(String label, int value, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  '$value',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
                ),
                Text(label, style: TextStyle(fontSize: 12, color: color)),
              ],
            ),
          ),
        );
    return Row(
      children: [
        box('Done', done, Colors.green),
        const SizedBox(width: 8),
        box('Not submitted', pending, Colors.red),
        const SizedBox(width: 8),
        box('Late', late, Colors.orange),
      ],
    );
  }

  Widget _studentTile(SubmissionStatusRow r) {
    final s = r.submission;
    final subtitle = <String>[
      if (r.code != null) r.code!,
      if (s != null)
        'Uploaded ${DateFormat('d MMM, h:mm a').format(DateTime.parse(s.submittedAt).toLocal())}'
      else
        'Not submitted',
    ].join(' • ');

    final leading = CircleAvatar(
      backgroundColor: (s != null ? Colors.green : Colors.red).withValues(alpha: 0.12),
      child: Icon(
        s != null ? Icons.check : Icons.close,
        color: s != null ? Colors.green : Colors.red,
      ),
    );
    final title = Row(
      children: [
        Flexible(
          child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        if (s?.isLate ?? false) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Late',
              style: TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ],
    );

    if (s == null) {
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(leading: leading, title: title, subtitle: Text(subtitle)),
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        leading: leading,
        title: title,
        subtitle: Text(subtitle),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: AppColors.primary,
        children: [
          if (s.note != null && s.note!.isNotEmpty)
            Text('Note: ${s.note}', style: const TextStyle(fontSize: 13)),
          AttachmentList(attachments: s.files),
        ],
      ),
    );
  }
}
