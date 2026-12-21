import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/friendly_error.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/chat_providers.dart';
import '../../../l10n/l10n_context.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final role = ref.watch(currentUserRoleProvider).value;
    final chatRoomsAsync = ref.watch(userChatRoomsProvider);

    if (user == null || role == null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.chatTitle)),
        body: Center(child: Text(context.l10n.userSessionMissing)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.chatTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(userChatRoomsProvider),
          ),
        ],
      ),
      body: chatRoomsAsync.when(
        loading: () => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: 6,
          itemBuilder: (context, index) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.lightSurfaceVariant.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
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
                  context.l10n.couldNotLoadChats,
                  textAlign: TextAlign.center,
                  style: AppTypography.poppins(fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => ref.invalidate(userChatRoomsProvider),
                  child: Text(context.l10n.retry),
                ),
              ],
            ),
          ),
        ),
        data: (rooms) {
          if (rooms.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chat_bubble_outline,
                        size: 48, color: AppColors.lightOutline,),
                    const SizedBox(height: 12),
                    Text(
                      role == 'student'
                          ? context.l10n.noChatsStudent
                          : context.l10n.noChatsTeacher,
                      textAlign: TextAlign.center,
                      style: AppTypography.poppins(
                          fontSize: 14, color: context.mutedTextColor,),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(userChatRoomsProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: rooms.length,
              itemBuilder: (context, index) {
                final room = rooms[index];
                final recipientName = role == 'student'
                    ? (room.teacherName ?? context.l10n.teacherFallback)
                    : (room.studentName ?? context.l10n.studentFallback);

                final dateStr = room.lastMessageAt != null &&
                        room.lastMessageAt!.contains('T')
                    ? room.lastMessageAt!.split('T').first
                    : '';

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                      child: Text(
                        recipientName.isNotEmpty
                            ? recipientName[0].toUpperCase()
                            : 'U',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.headingColor,),
                      ),
                    ),
                    title: Text(
                      recipientName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      room.lastMessage ?? context.l10n.noMessagesYet,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    trailing: Text(
                      dateStr,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    onTap: () => context.push('/chat/${room.id}'),
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: role == 'student'
          ? FloatingActionButton.extended(
              tooltip: context.l10n.askDoubt,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.question_answer),
              label: Text(context.l10n.askDoubt),
              onPressed: () => _showStartChatDialog(context, ref, user.id),
            )
          : null,
    );
  }

  void _showStartChatDialog(
      BuildContext context, WidgetRef ref, String studentId,) {
    // The sheet's own context/ref are disposed once it closes, so the tap
    // handler below must use the screen's (these two).
    final screenContext = context;
    final screenRef = ref;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, child) {
            final teachersAsync = ref.watch(teacherDirectoryProvider);

            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.selectTeacherToAsk,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold,),
                  ),
                  const SizedBox(height: 12),
                  teachersAsync.when(
                    data: (teachers) {
                      if (teachers.isEmpty) {
                        return Text(context.l10n.noActiveTeachers);
                      }

                      return ListView.builder(
                        shrinkWrap: true,
                        itemCount: teachers.length,
                        itemBuilder: (context, index) {
                          final teacher = teachers[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.1),
                              child: Text(teacher.name[0].toUpperCase()),
                            ),
                            title: Text(teacher.name),
                            onTap: () async {
                              Navigator.pop(ctx);
                              final messenger = ScaffoldMessenger.of(screenContext);
                              try {
                                final roomId = await screenRef
                                    .read(chatRepositoryProvider)
                                    .getOrCreateChatRoom(
                                      studentId: studentId,
                                      teacherId: teacher.id,
                                    );
                                screenRef.invalidate(userChatRoomsProvider);
                                if (screenContext.mounted) {
                                  await screenContext.push('/chat/$roomId');
                                }
                              } catch (e) {
                                messenger.showSnackBar(SnackBar(
                                  content: Text(
                                    'Could not start the chat: ${friendlyError(e)}',
                                  ),
                                ),);
                              }
                            },
                          );
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, stack) => Text(context.l10n.couldNotLoadChats),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
