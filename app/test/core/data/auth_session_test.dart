import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/core/data/auth/auth_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('loginRefused', () {
    bool refused(String? status) => SupabaseAuthSession.loginRefused(
      AuthException('x', statusCode: status),
    );

    test('a bad, expired or missing login counts as refused', () {
      for (final status in ['400', '401', '403', '404', '422']) {
        expect(refused(status), isTrue, reason: status);
      }
    });

    test('server errors, rate limits and no answer keep the login', () {
      for (final status in ['500', '502', '503', '408', '429', null, 'abc']) {
        expect(refused(status), isFalse, reason: '$status');
      }
    });
  });
}
