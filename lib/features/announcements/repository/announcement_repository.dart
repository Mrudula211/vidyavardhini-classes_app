import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/online_cache_fetch.dart';
import '../../../shared/models/announcement_model.dart';
import '../../notifications/repository/notification_repository.dart';

class AnnouncementRepository {
  AnnouncementRepository({
    SupabaseClient? client,
    NotificationRepository? notificationRepository,
  })  : _client = client ?? Supabase.instance.client,
        _notificationRepository =
            notificationRepository ?? NotificationRepository();

  final SupabaseClient _client;
  final NotificationRepository _notificationRepository;

  Future<void> createAnnouncement({
    required String title,
    required String content,
    required String priority,
    required String targetType,
    String? targetBoard,
    String? targetStandard,
    required String createdBy,
  }) async {
    await _client.from('announcements').insert({
      'title': title,
      'content': content,
      'priority': priority,
      'target_type': targetType,
      'target_board': targetBoard,
      'target_standard': targetStandard,
      'created_by': createdBy,
    });

    final recipients =
        await _notificationRepository.resolveAnnouncementRecipients(
      targetType: targetType,
      board: targetBoard,
      standard: targetStandard,
    );
    await _notificationRepository.notifyUsers(
      userIds: recipients,
      title: title,
      body: content,
      type: 'announcement',
    );
  }

  /// Admin only (RLS: announcements admin write).
  Future<void> deleteAnnouncement(String id) async {
    await _client.from('announcements').delete().eq('id', id);
  }

  Future<List<AnnouncementModel>> fetchUserAnnouncements({
    required String userId,
    required String role,
  }) {
    final cacheKey = 'announcements_${role}_$userId';

    return fetchWithCacheFallback<AnnouncementModel>(
      cacheKey: cacheKey,
      ttlMinutes: AppConstants.announcementCacheMins,
      fromJson: AnnouncementModel.fromJson,
      load: () async {
        final dynamic query = _client.from('announcements').select();

        if (role == 'admin') {
          final data = await query.order('created_at', ascending: false);
          return normalizeCacheRows(data as List);
        }

        if (role == 'teacher') {
          final data = await query
              .or('target_type.eq.all,target_type.eq.teachers')
              .order('created_at', ascending: false);
          return normalizeCacheRows(data as List);
        }

        if (role == 'student') {
          final profile = await _client
              .from('student_profiles')
              .select('board, standard')
              .eq('id', userId)
              .single();

          final board = profile['board'] as String?;
          final standard = profile['standard'] as String?;

          final data = await query
              .or(
                'target_type.eq.all,target_type.eq.students,and(target_type.eq.specific_class,target_board.eq.$board,target_standard.eq.$standard)',
              )
              .order('created_at', ascending: false);
          return normalizeCacheRows(data as List);
        }

        final data = await query
            .eq('target_type', 'all')
            .order('created_at', ascending: false);
        return normalizeCacheRows(data as List);
      },
    );
  }
}
