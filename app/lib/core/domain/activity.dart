enum ActivityKind { steps, workout }

/// One calorie-burn entry the person typed in: a day's steps or a workout.
class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.at,
    required this.kind,
    required this.calories,
    this.steps,
    this.minutes,
    this.label,
  });
  final String id;
  final DateTime at;
  final ActivityKind kind;
  final int calories;
  final int? steps, minutes;
  final String? label;
}

/// A weight check-in, in kilograms.
class WeightEntry {
  const WeightEntry(this.id, this.at, this.kg);
  final String id;
  final DateTime at;
  final double kg;
}
