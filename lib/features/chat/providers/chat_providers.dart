import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/chat_model.dart';
import '../../auth/providers/auth_providers.dart';
import '../repository/chat_repository.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

final teacherDirectoryProvider =
    FutureProvider.autoDispose<List<({String id, String name})>>((ref) {
  return ref.watch(chatRepositoryProvider).fetchTeacherDirectory();
});

// autoDispose + a Realtime listener: the list (and each room's last-message
// preview) reloads when the screen opens and whenever a new message arrives,
// instead of showing the copy loaded at app start.
final userChatRoomsProvider =
    FutureProvider.autoDispose<List<ChatRoomModel>>((ref) async {
  final repo = ref.watch(chatRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final role = ref.watch(currentUserRoleProvider).value;

  if (user == null || role == null) return [];

  // The sender writes the message first and the room's preview just after,
  // so wait briefly before reloading to pick up the new preview.
  Timer? reload;
  final channel = repo.subscribeToNewMessages(() {
    reload?.cancel();
    reload = Timer(const Duration(milliseconds: 1200), ref.invalidateSelf);
  });
  ref.onDispose(() {
    reload?.cancel();
    repo.unsubscribe(channel);
  });

  return repo.fetchUserChatRooms(
    userId: user.id,
    role: role,
  );
});

final chatMessagesStreamProvider =
    StreamProvider.family<List<ChatMessageModel>, String>((ref, roomId) {
  final repo = ref.watch(chatRepositoryProvider);
  return repo.streamMessages(roomId);
});

final chatRoomDetailProvider =
    FutureProvider.family<ChatRoomModel?, String>((ref, roomId) async {
  final repo = ref.watch(chatRepositoryProvider);
  return repo.fetchChatRoomById(roomId);
});
