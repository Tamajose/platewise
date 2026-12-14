import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/core_providers.dart';
import '../domain/journey.dart';

/// Overridden by the composition root with the demo or live implementation.
final journeyRepositoryProvider = Provider<JourneyRepository>(
  (ref) => throw StateError('Journey repository initialization required'),
);

/// The person's burn log, weight check-ins and goals.
final journeyProvider = FutureProvider<Journey>((ref) async {
  await ref.watch(sessionRepositoryProvider).bootstrap();
  return ref.watch(journeyRepositoryProvider).load();
});
