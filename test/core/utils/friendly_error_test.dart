import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vidyavardhini_classes/core/utils/friendly_error.dart';

void main() {
  group('friendlyError', () {
    test('hides row-level security refusals behind a plain message', () {
      const error = PostgrestException(
        message: 'new row violates row-level security policy (USING '
            'expression) for table "student_attendance"',
        code: '42501',
      );
      final text = friendlyError(error);
      expect(text, contains('not allowed'));
      expect(text, isNot(contains('student_attendance')));
      expect(text, isNot(contains('row-level')));
    });

    test('hides a permission error even without the 42501 code', () {
      const error = PostgrestException(
        message: 'new row violates row-level security policy for table "x"',
      );
      expect(friendlyError(error), contains('not allowed'));
    });

    test('keeps messages our own database functions raise on purpose', () {
      const error = PostgrestException(
        message: 'Incorrect admin password.',
        code: 'P0001',
      );
      expect(friendlyError(error), 'Incorrect admin password.');
    });

    test('turns network failures into the offline message', () {
      expect(
        friendlyError(const SocketException('Failed host lookup')),
        contains('internet'),
      );
    });

    test('never shows raw text for unknown errors', () {
      expect(
        friendlyError(StateError('secret internal detail')),
        'Something went wrong. Please try again.',
      );
    });
  });
}
