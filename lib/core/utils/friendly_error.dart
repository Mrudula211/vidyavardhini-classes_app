import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns any thrown error into a short, plain message that is safe to show.
///
/// Network failures never leak the server address or table names. Messages
/// raised on purpose by our own database functions (PostgrestException /
/// AuthException) are kept because they are written for people.
String friendlyError(Object error) {
  if (error is SocketException || error is TimeoutException) {
    return _offlineMessage;
  }
  if (error is PostgrestException) {
    // 42501 = permission denied, which includes row-level security refusals.
    // Their raw text names tables and policies, so never show it.
    if (error.code == '42501' ||
        error.message.contains('row-level security')) {
      return _notAllowedMessage;
    }
    return error.message;
  }
  if (error is AuthException) return error.message;

  final text = error.toString();
  if (text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('ClientException') ||
      text.contains('Connection') ||
      text.contains('TimeoutException') ||
      text.contains('HandshakeException')) {
    return _offlineMessage;
  }
  return 'Something went wrong. Please try again.';
}

const _notAllowedMessage =
    'You are not allowed to make this change. If it needs correcting, '
    'ask the admin.';

const _offlineMessage =
    'Could not reach the server. Check your internet and try again.';
