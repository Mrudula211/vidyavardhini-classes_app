import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../content/providers/content_providers.dart';

/// Teacher dashboard panel: the latest homework with how many students have
/// uploaded it (done is automatic on upload). Tap one to see who is missing.
class HomeworkStatusSection extends ConsumerWidget {
  const HomeworkStatusSection({super.key, this.maxItems = 5});

  final int maxItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();

    final listAsync = ref.watch(teacherHomeworkListProvider(user.id));
    final counts = ref.watch(teacherSubmissionCountsProvider(user.id)).valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Homework submissions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              onPressed: () => context.push(Routes.teacherHomework),
              child: const Text('See all'),
            ),
          ],
        ),
        listAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const Text('Could not load homework.'),
          data: (list) {
            if (list.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No homework yet. Students\' uploads will show here.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              );
            }
            return Card(
              child: Column(
                children: [
                  for (final hw in list.take(maxItems))
                    Builder(builder: (context) {
                      final c = counts?[hw.id];
                      final allDone = c != null && c.total > 0 && c.submitted >= c.total;
                      return ListTile(
                        onTap: () => context.push(
                          Routes.teacherHomeworkSubmissions,
                          extra: hw,
                        ),
                        title: Text(
                          hw.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${hw.board} ${hw.standard} • ${hw.subject} • Due ${hw.dueDate}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: (allDone ? Colors.green : AppColors.primary)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            c == null ? '…' : '${c.submitted}/${c.total} done',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: allDone ? Colors.green : AppColors.primary,
                            ),
                          ),
                        ),
                      );
                    },),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
