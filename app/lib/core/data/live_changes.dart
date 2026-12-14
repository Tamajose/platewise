import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Tables whose rows decide what Today and Progress show.
const watchedTables = ['meals', 'water_logs'];

/// A stream that emits each time one of the signed-in person's meals or water
/// entries is added, changed or removed, whichever device or service did it:
/// the app, or a meal saved from a text message.
///
/// It follows sign-in and sign-out, so it always watches the current person
/// and nobody else. Row-level security applies to the feed too.
Stream<void> liveDataChanges(SupabaseClient client) {
  late final StreamController<void> controller;
  StreamSubscription<AuthState>? auth;
  RealtimeChannel? channel;

  Future<void> watch(String? userId) async {
    final old = channel;
    channel = null;
    if (old != null) await client.removeChannel(old);
    if (userId == null || controller.isClosed) return;
    final next = client.channel('data-changes-$userId');
    for (final table in watchedTables) {
      next.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: userId,
        ),
        callback: (_) {
          if (!controller.isClosed) controller.add(null);
        },
      );
    }
    channel = next..subscribe();
  }

  controller = StreamController<void>(
    onListen: () {
      watch(client.auth.currentUser?.id);
      auth = client.auth.onAuthStateChange.listen(
        (change) => watch(change.session?.user.id),
      );
    },
    onCancel: () async {
      await auth?.cancel();
      await watch(null);
    },
  );
  return controller.stream;
}
