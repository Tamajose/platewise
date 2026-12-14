import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/api/api_client.dart';
import '../../../core/data/json.dart';
import '../domain/journey.dart';
import 'journey_mapper.dart';

class LiveJourneyRepository implements JourneyRepository {
  LiveJourneyRepository(this._api);

  final ApiClient _api;

  @override
  Future<Journey> load() async => journeyFromJson(await _api.call('journey'));

  @override
  Future<void> saveActivity(ActivityEntry e) async {
    await _api.call('log_activity', {
      'id': e.id,
      'kind': e.kind.name,
      'steps': e.steps,
      'minutes': e.minutes,
      'calories': e.calories,
      'label': e.label,
    });
  }

  @override
  Future<void> removeActivity(String id) async {
    await _api.call('delete_activity', {'id': id});
  }

  @override
  Future<void> saveWeight(WeightEntry e) async {
    await _api.call('log_weight', {'id': e.id, 'weight_kg': e.kg});
  }

  @override
  Future<void> removeWeight(String id) async {
    await _api.call('delete_weight', {'id': id});
  }

  @override
  Future<void> saveGoal(JourneyGoal goal) async {
    await _api.call('set_journey_goal', goalToJson(goal));
  }
}

/// Keeps the demo journey in local preferences, apart from the meal log.
class DemoJourneyRepository implements JourneyRepository {
  DemoJourneyRepository(this._preferences);

  static const key = 'platewise.demo.journey.v1';

  final SharedPreferencesAsync _preferences;
  Journey? _state;
  Future<void> _pending = Future.value();

  Future<Journey> _read() async {
    if (_state != null) return _state!;
    try {
      final raw = await _preferences.getString(key);
      _state = raw == null
          ? const Journey()
          : journeyFromJson(Json.from(jsonDecode(raw) as Map));
    } on Object {
      _state = const Journey();
    }
    return _state!;
  }

  Future<void> _update(Journey Function(Journey current) change) {
    final next = _pending.then((_) async {
      final state = change(await _read());
      await _preferences.setString(key, jsonEncode(journeyToJson(state)));
      _state = state;
    });
    _pending = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<Journey> load() async {
    await _pending;
    return _read();
  }

  @override
  Future<void> saveActivity(ActivityEntry e) => _update(
    (j) => j.activities.any((a) => a.id == e.id)
        ? j
        : Journey(
            goal: j.goal,
            activities: [...j.activities, e]
              ..sort((a, b) => a.at.compareTo(b.at)),
            weights: j.weights,
          ),
  );

  @override
  Future<void> removeActivity(String id) => _update(
    (j) => Journey(
      goal: j.goal,
      activities: j.activities.where((a) => a.id != id).toList(),
      weights: j.weights,
    ),
  );

  @override
  Future<void> saveWeight(WeightEntry e) => _update(
    (j) => j.weights.any((w) => w.id == e.id)
        ? j
        : Journey(
            goal: j.goal,
            activities: j.activities,
            weights: [...j.weights, e]..sort((a, b) => a.at.compareTo(b.at)),
          ),
  );

  @override
  Future<void> removeWeight(String id) => _update(
    (j) => Journey(
      goal: j.goal,
      activities: j.activities,
      weights: j.weights.where((w) => w.id != id).toList(),
    ),
  );

  @override
  Future<void> saveGoal(JourneyGoal goal) => _update(
    (j) => Journey(goal: goal, activities: j.activities, weights: j.weights),
  );
}
