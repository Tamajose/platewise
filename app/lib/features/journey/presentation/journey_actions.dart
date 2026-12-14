import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/session_state.dart';
import '../data/journey_providers.dart';
import '../domain/journey.dart';

/// Saves and removes journey entries. Each call returns null on success or
/// the message to show, and refreshes the journey either way.
class JourneyActions {
  JourneyActions(this._ref);
  final Ref _ref;

  Future<String?> _run(Future<void> Function(JourneyRepository) action) async {
    try {
      await action(_ref.read(journeyRepositoryProvider));
      return null;
    } on Object catch (e) {
      return failureMessage(e);
    } finally {
      _ref.invalidate(journeyProvider);
      // Today and Progress show the burn too.
      _ref.invalidate(overviewProvider);
    }
  }

  Future<String?> addActivity(ActivityEntry entry) =>
      _run((r) => r.saveActivity(entry));
  Future<String?> removeActivity(String id) =>
      _run((r) => r.removeActivity(id));
  Future<String?> addWeight(WeightEntry entry) =>
      _run((r) => r.saveWeight(entry));
  Future<String?> removeWeight(String id) => _run((r) => r.removeWeight(id));
  Future<String?> setGoal(JourneyGoal goal) => _run((r) => r.saveGoal(goal));
}

final journeyActionsProvider = Provider<JourneyActions>(JourneyActions.new);
