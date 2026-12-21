import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/friendly_error.dart';
import '../../../shared/widgets/confirm_delete.dart';
import '../../../shared/widgets/offline_banner.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/announcement_providers.dart';
import '../../../l10n/l10n_context.dart';

class AnnouncementListScreen extends ConsumerWidget {
  const AnnouncementListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserRoleProvider).value;
    final announcementsAsync = ref.watch(userAnnouncementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.announcementsFeed),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(userAnnouncementsProvider),
          ),
        ],
      ),
      body: announcementsAsync.when(
        data: (announcements) {
          if (announcements.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.campaign, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.noAnnouncements,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: announcements.length,
            itemBuilder: (context, index) {
              final item = announcements[index];

              Color priorityColor;
              IconData priorityIcon;
              switch (item.priority) {
                case 'emergency':
                  priorityColor = Colors.red;
                  priorityIcon = Icons.warning_amber_rounded;
                  break;
                case 'urgent':
                  priorityColor = Colors.orange;
                  priorityIcon = Icons.priority_high;
                  break;
                default:
                  priorityColor = AppColors.primary;
                  priorityIcon = Icons.campaign;
              }

              final dateStr = item.createdAt.contains('T')
                  ? item.createdAt.split('T').first
                  : item.createdAt;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(priorityIcon, color: priorityColor, size: 20),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: priorityColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: priorityColor),
                                ),
                                child: Text(
                                  item.priority.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: priorityColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            dateStr,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Text(
                        item.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),

                      Text(
                        item.content,
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                      const SizedBox(height: 8),

                      if (role == 'admin')
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              if (!guardOnline(context, ref)) return;
                              if (!await confirmDelete(context, 'announcement')) {
                                return;
                              }
                              try {
                                await ref
                                    .read(announcementRepositoryProvider)
                                    .deleteAnnouncement(item.id);
                                ref.invalidate(userAnnouncementsProvider);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Could not delete: ${friendlyError(e)}',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Delete'),
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Target: ${item.targetLabelText}',
                            style: const TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) =>
            Center(child: Text(context.l10n.couldNotLoadAnnouncements)),
      ),
      floatingActionButton: role == 'admin'
          ? FloatingActionButton.extended(
              tooltip: context.l10n.newAnnouncement,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_comment),
              label: Text(context.l10n.newAnnouncement),
              onPressed: () => context.push(Routes.adminAnnouncementCreate),
            )
          : null,
    );
  }
}
