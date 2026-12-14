import '../../../core/data/json.dart';
import '../../../core/data/mappers/mappers.dart';
import '../domain/journey.dart';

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
