import 'dart:math' as math;

import '../../core/models.dart';

enum BudgetFit {
  fits('Fits budget'),
  overlaps('Range overlaps budget'),
  above('Above budget'),
  noBudget('No budget set');

  const BudgetFit(this.label);
  final String label;
  static BudgetFit fromWire(String value) =>
      value == 'no_budget' ? noBudget : values.byName(value);
}

BudgetFit budgetFit(CalorieRange range, int? budget) {
  if (budget == null) return BudgetFit.noBudget;
  if (range.high <= budget) return BudgetFit.fits;
  if (range.low <= budget) return BudgetFit.overlaps;
  return BudgetFit.above;
}

int compareFit(
  CalorieRange a,
  Confidence ac,
  CalorieRange b,
  Confidence bc,
  int? budget,
) {
  List<int> score(CalorieRange range, Confidence confidence) => [
    budgetFit(range, budget).index,
    budget == null ? 0 : math.max(0, range.low - budget),
    Confidence.high.index - confidence.index,
    (1000 * (range.high - range.low) / math.max(1, range.low + range.high))
        .round(),
  ];
  final x = score(a, ac);
  final y = score(b, bc);
  for (var i = 0; i < x.length; i++) {
    final order = x[i].compareTo(y[i]);
    if (order != 0) return order;
  }
  return 0;
}

String fitReason(BudgetFit fit) => switch (fit) {
  BudgetFit.fits =>
    'The full estimated range fits this budget at the stated portion.',
  BudgetFit.overlaps =>
    'The range crosses your budget. The actual portion can change the fit.',
  BudgetFit.above =>
    'The lower end of the range exceeds this budget at the stated portion.',
  BudgetFit.noBudget => 'Set a meal budget to check fit.',
};

class MenuOption {
  const MenuOption(this.name, {this.portion, this.kcal});
  final String name;
  final String? portion;
  final int? kcal;
  factory MenuOption.fromJson(Json json) => MenuOption(
    json['name'] as String,
    portion: json['portion'] as String?,
    kcal: json['printed_kcal'] as int?,
  );
  Json toJson() => {'name': name, 'portion': portion, 'printed_kcal': kcal};
}

class DecisionOption {
  const DecisionOption.photo(this.key, this.path)
    : menu = null,
      language = 'en';
  const DecisionOption.menu(this.key, this.menu, {this.language = 'en'})
    : path = null;
  final String key, language;
  final String? path;
  final MenuOption? menu;
  Json toJson() => menu == null
      ? {'kind': 'photo', 'key': key, 'image_storage_path': path}
      : {'kind': 'menu', 'key': key, ...menu!.toJson(), 'language': language};
}

class RankedMeal {
  const RankedMeal(this.key, this.draft, this.rank, this.fit, this.reason);
  final String key, reason;
  final MealDraft draft;
  final BudgetFit fit;
  final int rank;
}

typedef DecisionFailure = ({String key, String message, bool retryable});

class DecisionResult {
  const DecisionResult(this.meals, this.failures);
  final List<RankedMeal> meals;
  final List<DecisionFailure> failures;
}

class NearbyMeal {
  const NearbyMeal({
    required this.id,
    required this.restaurantId,
    required this.restaurant,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.portion,
    required this.range,
    required this.nutrients,
    required this.distance,
    required this.fit,
  });
  final String id, restaurantId, restaurant, name, portion;
  final double latitude, longitude, distance;
  final CalorieRange range;
  final Map<Nutrient, double?> nutrients;
  final BudgetFit fit;
  factory NearbyMeal.fromJson(Json row) {
    final venue = row['restaurant'] as Map;
    return NearbyMeal(
      id: row['id'] as String,
      restaurantId: venue['id'] as String,
      restaurant: venue['name'] as String,
      name: row['name'] as String,
      latitude: (venue['latitude'] as num).toDouble(),
      longitude: (venue['longitude'] as num).toDouble(),
      portion: row['portion'] as String,
      range: CalorieRange(
        row['calorie_low'] as int,
        row['calorie_high'] as int,
      ),
      nutrients: {
        for (final n in Nutrient.values) n: (row[n.key] as num?)?.toDouble(),
      },
      distance: (row['distance_km'] as num).toDouble(),
      fit: BudgetFit.fromWire(row['fit'] as String),
    );
  }
  FoodItem get food => FoodItem(
    name: name,
    quantity: 1,
    unit: 'serving',
    range: range,
    nutrients: nutrients,
    provenance: 'demo',
    nutrientSource: nutrients.values.any((v) => v != null)
        ? 'seeded'
        : 'unavailable',
  );
}

double distanceKm(double aLat, double aLon, double bLat, double bLon) {
  const rad = math.pi / 180;
  final a =
      math.pow(math.sin((bLat - aLat) * rad / 2), 2) +
      math.cos(aLat * rad) *
          math.cos(bLat * rad) *
          math.pow(math.sin((bLon - aLon) * rad / 2), 2);
  return 6371 * 2 * math.asin(math.sqrt(math.min(1, a)));
}
