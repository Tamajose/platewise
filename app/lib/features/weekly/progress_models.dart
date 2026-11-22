import '../../core/models.dart';

typedef EnergyEstimate = ({
  int resting,
  int total,
  double multiplier,
  bool canApply,
});
const energyMultipliers = {'low': 1.2, 'some': 1.4, 'regular': 1.6};

EnergyEstimate calculateEnergy(
  Profile profile,
  int age,
  String coefficient,
  String activity,
) {
  final rest =
      10 * profile.weight +
      6.25 * profile.height -
      5 * age +
      (coefficient == 'plus_5' ? 5 : -161);
  final multiplier = energyMultipliers[activity]!;
  final total = (rest * multiplier).round();
  return (
    resting: rest.round(),
    total: total,
    multiplier: multiplier,
    canApply: targetError(total) == null,
  );
}

class WeeklyReport {
  WeeklyReport(this.days);
  final List<DayLog> days;
  Iterable<DayLog> get logged => days.where((d) => d.logged);
  Iterable<DayLog> get paired => logged.where((d) => d.target != null);
  int get overlap => paired.where((d) => d.targetRelation == 'Overlaps').length;
  int? get average => logged.isEmpty
      ? null
      : (logged.fold(0, (sum, d) => sum + d.representative) / logged.length)
            .round();
  int? get targetAverage => paired.isEmpty
      ? null
      : (paired.fold(0, (sum, d) => sum + d.target!) / paired.length).round();
  Iterable<FoodItem> get items =>
      days.expand((d) => d.meals).expand((m) => m.draft.items);
  List<String> get facts => logged.length < 2
      ? []
      : [
          'You logged meals on ${logged.length} of 7 days.',
          'Logged intake averaged about $average kcal on those days.',
          if (paired.isNotEmpty)
            'The recorded calorie range overlapped the target on $overlap of ${paired.length} logged days with a target.',
          if (days.any((d) => d.waterMl > 0))
            'You logged water on ${days.where((d) => d.waterMl > 0).length} of 7 days.',
        ];
}

typedef WeeklySummary = ({String state, List<String> sentences});
typedef AccountInfo = ({
  bool guest,
  String? email,
  bool emailConfirmed,
  String? pendingEmail,
});
typedef Correction = ({String food, int grams, CalorieRange range});
