import '../../../core/domain/dates.dart';
import '../../../core/domain/number_input.dart';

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

class WeightEntry {
  const WeightEntry(this.id, this.at, this.kg);
  final String id;
  final DateTime at;
  final double kg;
}

/// The person's own goals. Both are optional and neither is ever suggested.
class JourneyGoal {
  const JourneyGoal({this.weightKg, this.dailyBurn});
  final double? weightKg;
  final int? dailyBurn;
  bool get isEmpty => weightKg == null && dailyBurn == null;
}

class Journey {
  const Journey({
    this.goal = const JourneyGoal(),
    this.activities = const [],
    this.weights = const [],
  });
  final JourneyGoal goal;
  final List<ActivityEntry> activities;
  final List<WeightEntry> weights;

  /// Calories burned on a calendar [day], in the person's time [zone].
  int burnedOn(DateTime day, String zone) {
    final key = dayKey(day);
    return activities
        .where((a) => dayKey(localTime(a.at, zone)) == key)
        .fold(0, (sum, a) => sum + a.calories);
  }

  List<ActivityEntry> on(DateTime day, String zone) {
    final key = dayKey(day);
    return activities
        .where((a) => dayKey(localTime(a.at, zone)) == key)
        .toList();
  }

  WeightEntry? get latestWeight => weights.isEmpty ? null : weights.last;
}

/// A rough burn for walking [steps] steps at [weightKg]: about half a
/// calorie per thousand steps for each kilogram of body weight. It is an
/// estimate only, and the person can change it before saving.
int estimateStepCalories(int steps, double weightKg) =>
    (steps * weightKg * 0.0005).round().clamp(1, 10000);

const maxSteps = 100000;
const maxMinutes = 1440;
const maxBurn = 10000;

/// A whole number from typed text between [min] and [max], or null.
int? parseWhole(String text, {int min = 1, required int max}) {
  final value = int.tryParse(toAsciiDigits(text.trim()));
  return value == null || value < min || value > max ? null : value;
}

/// A weight in kilograms from text in the person's units ([us] for pounds),
/// kept to one decimal place, or null when it is outside 30–350 kg.
double? parseWeightKg(String text, {required bool us}) {
  final value = double.tryParse(
    toAsciiDigits(text.trim()).replaceAll(',', '.'),
  );
  if (value == null) return null;
  final kg = us ? value * 0.45359237 : value;
  final rounded = (kg * 10).round() / 10;
  return rounded < 30 || rounded > 350 ? null : rounded;
}

double displayWeight(double kg, {required bool us}) =>
    us ? kg / 0.45359237 : kg;

abstract interface class JourneyRepository {
  Future<Journey> load();

  /// Saving the same [entry] id twice keeps one entry, so a retry after a
  /// lost reply cannot count twice.
  Future<void> saveActivity(ActivityEntry entry);
  Future<void> removeActivity(String id);
  Future<void> saveWeight(WeightEntry entry);
  Future<void> removeWeight(String id);
  Future<void> saveGoal(JourneyGoal goal);
}
