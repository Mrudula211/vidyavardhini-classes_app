import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/models/chat_model.dart';

class ChatRepository {
  final SupabaseClient _client;

  /// Max messages kept in the realtime stream window (UI + memory).
  static const String _selectWithDirectory =
      '*, student_profiles:student_directory(full_name), teacher_profiles:teacher_directory(full_name)';
  static const String _selectLegacy =
      '*, student_profiles(*), teacher_profiles:teacher_directory(full_name)';

  static const int messageWindowSize = AppConstants.pageSize * 4;

  ChatRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<List<ChatRoomModel>> fetchUserChatRooms({
    required String userId,
    required String role,
  }) async {
    Future<dynamic> run(String select) {
      dynamic query = _client.from('chat_rooms').select(select);
      if (role == 'student') {
        query = query.eq('student_id', userId);
      } else if (role == 'teacher') {
        query = query.eq('teacher_id', userId);
      }
      return query.order('last_message_at', ascending: false);
    }

    dynamic data;
    try {
      data = await run(_selectWithDirectory);
    } on PostgrestException {
      // Migration 028 (student_directory) not applied yet: old behaviour.
      data = await run(_selectLegacy);
    }
    return (data as List).map((j) => ChatRoomModel.fromJson(j)).toList();
  }

  /// Active teachers (id + name only) a student can start a chat with.
  Future<List<({String id, String name})>> fetchTeacherDirectory() async {
    final data = await _client
        .from('teacher_directory')
        .select('id, full_name')
        .eq('is_active', true)
        .order('full_name');
    return (data as List)
        .map((j) => (id: j['id'] as String, name: j['full_name'] as String))
        .toList();
  }

  Future<String> getOrCreateChatRoom({
    required String studentId,
    required String teacherId,
  }) async {
    final existing = await _client
        .from('chat_rooms')
        .select('id')
        .eq('student_id', studentId)
        .eq('teacher_id', teacherId)
        .maybeSingle();

    if (existing != null) {
      return existing['id'] as String;
    }

    final inserted = await _client
        .from('chat_rooms')
        .insert({
          'student_id': studentId,
          'teacher_id': teacherId,
          'last_message_at': DateTime.now().toIso8601String(),
        })
        .select('id')
        .single();

    return inserted['id'] as String;
  }

  Future<void> sendMessage({
    required String roomId,
    required String senderId,
    required String content,
    String messageType = 'text',
    String? fileUrl,
  }) async {
    final now = DateTime.now().toIso8601String();

    await _client.from('chat_messages').insert({
      'room_id': roomId,
      'sender_id': senderId,
      'content': content,
      'message_type': messageType,
      'file_url': fileUrl,
      'is_read': false,
    });

    await _client.from('chat_rooms').update({
      'last_message': content,
      'last_message_at': now,
    }).eq('id', roomId);
  }

  /// Calls [onInsert] whenever a message is added to one of this user's
  /// rooms (Realtime applies RLS, so other rooms are never delivered).
  RealtimeChannel subscribeToNewMessages(void Function() onInsert) {
    return _client
        .channel('chat-list-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          callback: (_) => onInsert(),
        )
        .subscribe();
  }

  Future<void> unsubscribe(RealtimeChannel channel) =>
      _client.removeChannel(channel);

  Stream<List<ChatMessageModel>> streamMessages(String roomId) {
    return _client
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('room_id', roomId)
        .order('created_at', ascending: true)
        .map((data) {
          final all = data.map(ChatMessageModel.fromJson).toList();
          if (all.length <= messageWindowSize) return all;
          return all.sublist(all.length - messageWindowSize);
        });
  }

  Future<ChatRoomModel?> fetchChatRoomById(String roomId) async {
    dynamic res;
    try {
      res = await _client
          .from('chat_rooms')
          .select(_selectWithDirectory)
          .eq('id', roomId)
          .maybeSingle();
    } on PostgrestException {
      res = await _client
          .from('chat_rooms')
          .select(_selectLegacy)
          .eq('id', roomId)
          .maybeSingle();
    }

    if (res == null) return null;
    return ChatRoomModel.fromJson(res);
  }
}
