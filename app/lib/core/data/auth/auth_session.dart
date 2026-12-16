import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/failure.dart';

/// The signed-in person's session, as far as data sources need to know it.
abstract interface class AuthSession {
  /// The user's ID, or null when no session exists.
  String? get userId;

  /// Opens an anonymous session when none exists.
  Future<void> ensureSession();

  /// A valid access token, refreshing an expired one.
  Future<String> bearer();
}

class SupabaseAuthSession implements AuthSession {
  SupabaseAuthSession(this.client);

  /// Exposed so account features can use the other auth operations.
  final SupabaseClient client;

  @override
  String? get userId => client.auth.currentUser?.id;

  @override
  Future<void> ensureSession() async {
    try {
      if (client.auth.currentSession != null) {
        // A saved token can outlive its account (deleted user, reset
        // project), so ask the server before trusting it. Only an answer that
        // says the login is no good ends it: an expired access token is
        // renewed first, and a server hiccup or a dropped connection keeps the
        // saved login so the person is not swapped for a new guest.
        try {
          await _verifySaved();
        } on Object {
          // Offline or slow: keep the saved session and let calls retry.
        }
      }
      if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously().timeout(
          const Duration(seconds: 12),
        );
      }
    } on Object {
      throw const Failure(
        'Could not open a private session. Check the connection or try again.',
        retryable: true,
      );
    }
  }

  /// Whether the auth service refused the login itself (a bad or expired
  /// token, a missing user or refresh token) rather than failing to answer.
  /// Server errors, rate limits and timeouts do not count.
  static bool loginRefused(AuthException error) {
    final status = int.tryParse(error.statusCode ?? '');
    if (status == null) return false;
    return status >= 400 && status < 500 && status != 408 && status != 429;
  }

  Future<void> _verifySaved() async {
    final auth = client.auth;
    Future<bool> renew() async {
      try {
        await auth.refreshSession().timeout(const Duration(seconds: 10));
        return true;
      } on AuthException catch (e) {
        if (loginRefused(e)) return false;
        rethrow;
      }
    }

    // Reopening after the access token's hour is up is the usual case.
    if (auth.currentSession?.isExpired ?? false) {
      if (!await renew()) {
        await auth.signOut(scope: SignOutScope.local);
        return;
      }
    }
    try {
      await auth.getUser().timeout(const Duration(seconds: 8));
    } on AuthException catch (e) {
      if (!loginRefused(e)) return;
      // Refused: try once with a fresh token before giving the login up.
      if (!await renew()) await auth.signOut(scope: SignOutScope.local);
    }
  }

  @override
  Future<String> bearer() async {
    final session = client.auth.currentSession;
    if (session != null && !session.isExpired) return session.accessToken;
    if (session != null) {
      try {
        final result = await client.auth.refreshSession().timeout(
          const Duration(seconds: 10),
        );
        if (result.session != null) return result.session!.accessToken;
      } on Object {
        throw const Failure(
          'Your private session could not be renewed. Check the connection and try again.',
          code: 'SESSION_REQUIRED',
          retryable: true,
        );
      }
    }
    throw const Failure(
      'Your private session expired. Open PlateWise to continue.',
      code: 'SESSION_REQUIRED',
      retryable: true,
    );
  }
}
