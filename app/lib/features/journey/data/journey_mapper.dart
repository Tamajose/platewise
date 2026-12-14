import '../../../core/data/json.dart';
import '../domain/journey.dart';

ActivityEntry activityFromJson(Json json) => ActivityEntry(
  id: json['id'] as String,
  at: DateTime.parse(json['logged_at'] as String),
  kind: json['kind'] == 'steps' ? ActivityKind.steps : ActivityKind.workout,
  calories: json['calories'] as int,
  steps: json['steps'] as int?,
  minutes: json['minutes'] as int?,
  label: json['label'] as String?,
);

Json activityToJson(ActivityEntry a) => {
  'id': a.id,
  'logged_at': a.at.toUtc().toIso8601String(),
  'kind': a.kind.name,
  'calories': a.calories,
  'steps': a.steps,
  'minutes': a.minutes,
  'label': a.label,
};

WeightEntry weightFromJson(Json json) => WeightEntry(
  json['id'] as String,
  DateTime.parse(json['logged_at'] as String),
  (json['weight_kg'] as num).toDouble(),
);

Json weightToJson(WeightEntry w) => {
  'id': w.id,
  'logged_at': w.at.toUtc().toIso8601String(),
  'weight_kg': w.kg,
};

JourneyGoal goalFromJson(Object? json) {
  if (json is! Map) return const JourneyGoal();
  return JourneyGoal(
    weightKg: (json['goal_weight_kg'] as num?)?.toDouble(),
    dailyBurn: json['daily_burn_kcal'] as int?,
  );
}

Json goalToJson(JourneyGoal g) => {
  'goal_weight_kg': g.weightKg,
  'daily_burn_kcal': g.dailyBurn,
};

Journey journeyFromJson(Json json) => Journey(
  goal: goalFromJson(json['goal']),
  activities: jsonRows(json['activities']).map(activityFromJson).toList(),
  weights: jsonRows(json['weights']).map(weightFromJson).toList(),
);

Json journeyToJson(Journey j) => {
  'goal': goalToJson(j.goal),
  'activities': j.activities.map(activityToJson).toList(),
  'weights': j.weights.map(weightToJson).toList(),
};
