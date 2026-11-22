import 'dart:math' as math;

import 'package:timezone/timezone.dart' as tz;

typedef Json = Map<String, dynamic>;

enum MealSource {
  photo('Photo'),
  text('Typed description'),
  voice('Voice transcript'),
  menu('Menu'),
  comparison('Comparison'),
  manual('Manual entry'),
  nearby('Nearby menu');

  const MealSource(this.label);
  final String label;
}

enum Confidence { low, medium, high }

enum Nutrient {
  protein('Protein', 'protein_g', 'g'),
  carbohydrate('Carbohydrate', 'carbohydrate_g', 'g'),
  fat('Fat', 'fat_g', 'g'),
  fiber('Fibre', 'fiber_g', 'g'),
  sodium('Sodium', 'sodium_mg', 'mg');

  const Nutrient(this.label, this.key, this.unit);
  final String label, key, unit;
}

const foodUnits = [
  'g',
  'ml',
  'cup',
  'piece',
  'serving',
  'tbsp',
  'tsp',
  'oz',
  'slice',
  'bowl',
];
const targetMinimum = 1200, targetMaximum = 5000;
const targetGuidance =
    'This pilot accepts 1,200–5,000 kcal. If your needs fall outside that range, you can keep logging without a target and speak with a qualified professional.';
String? targetError(int? target) =>
    target != null && (target < targetMinimum || target > targetMaximum)
    ? targetGuidance
    : null;
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime localTime(DateTime value, String zone) =>
    tz.TZDateTime.from(value, tz.getLocation(zone));
DateTime dayAt(DateTime local, [int offset = 0]) =>
    DateTime.utc(local.year, local.month, local.day + offset);
List<Json> jsonRows(Object? value) =>
    (value as List? ?? []).map((e) => Json.from(e as Map)).toList();

class CalorieRange {
  const CalorieRange(this.low, this.high);
  static const zero = CalorieRange(0, 0);
  final int low, high;
  int get midpoint => ((low + high) / 2).round();
  String get label => low == high ? '$low' : '$low–$high';
  CalorieRange operator +(CalorieRange other) =>
      CalorieRange(low + other.low, high + other.high);
  CalorieRange remaining(int target) =>
      CalorieRange(target - high, target - low);
}

class Profile {
  const Profile({
    required this.height,
    required this.weight,
    required this.target,
    this.waterGoal = 2000,
    this.zone = 'Asia/Dhaka',
    this.units = 'metric',
    this.language = 'en',
    this.correctionConsent = false,
  });
  final double height, weight;
  final int? target;
  final int waterGoal;
  final String zone, units, language;
  final bool correctionConsent;
  double get bmi => weight / math.pow(height / 100, 2);
  double get displayHeight => units == 'us' ? height / 2.54 : height;
  double get displayWeight => units == 'us' ? weight / 0.45359237 : weight;
  factory Profile.fromJson(Json json) => Profile(
    height: (json['height_cm'] as num).toDouble(),
    weight: (json['weight_kg'] as num).toDouble(),
    target: json['daily_calorie_target'] as int?,
    waterGoal: json['water_goal_ml'] as int? ?? 2000,
    zone: json['timezone'] as String,
    units: json['preferred_units'] as String,
    language: json['preferred_language'] as String? ?? 'en',
    correctionConsent: json['correction_consent'] as bool? ?? false,
  );
  Json toJson({bool confirmed = false, bool stored = false}) => {
    'height_cm': height,
    'weight_kg': weight,
    'daily_calorie_target': target,
    'water_goal_ml': waterGoal,
    'timezone': zone,
    'preferred_units': units,
    'preferred_language': language,
    if (stored)
      'correction_consent': correctionConsent
    else
      'target_confirmed': confirmed,
  };
}

class FoodItem {
  const FoodItem({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.range,
    this.grams,
    this.nutrients = const {},
    this.reference,
    this.nutrientSource = 'unavailable',
    this.provenance = 'manual',
  });
  final String name, unit, nutrientSource, provenance;
  final String? reference;
  final double quantity;
  final double? grams;
  final CalorieRange range;
  final Map<Nutrient, double?> nutrients;
  factory FoodItem.fromJson(Json json) => FoodItem(
    name: json['name'] as String,
    quantity: (json['quantity'] as num).toDouble(),
    unit: json['unit'] as String,
    range: CalorieRange(
      json['calorie_low'] as int,
      json['calorie_high'] as int,
    ),
    grams: (json['estimated_grams'] as num?)?.toDouble(),
    nutrients: {
      for (final n in Nutrient.values) n: (json[n.key] as num?)?.toDouble(),
    },
    reference: json['normalized_food_reference'] as String?,
    nutrientSource: json['nutrient_source'] as String? ?? 'unavailable',
    provenance: json['provenance'] as String? ?? 'manual',
  );
  Json toJson() => {
    'name': name,
    'quantity': quantity,
    'unit': unit,
    'calorie_low': range.low,
    'calorie_high': range.high,
    'estimated_grams': grams,
    'normalized_food_reference': reference,
    for (final n in Nutrient.values) n.key: nutrients[n],
    'nutrient_source': nutrientSource,
    'provenance': provenance,
  };
  String get portion =>
      '${quantity == quantity.roundToDouble() ? quantity.toInt() : quantity} $unit';
  FoodItem scale(double next) {
    final ratio = next / quantity;
    double? scaled(double? value) =>
        value == null ? null : (value * ratio * 10).round() / 10;
    return FoodItem(
      name: name,
      quantity: next,
      unit: unit,
      range: CalorieRange(
        (range.low * ratio).round(),
        (range.high * ratio).round(),
      ),
      grams: scaled(grams),
      nutrients: {for (final n in Nutrient.values) n: scaled(nutrients[n])},
      reference: reference,
      nutrientSource: nutrientSource,
      provenance: 'scaled',
    );
  }
}

typedef NutrientAmount = ({double? value, int known, int total});
Map<Nutrient, NutrientAmount> nutrientTotals(Iterable<FoodItem> items) {
  final all = items.toList();
  return {
    for (final nutrient in Nutrient.values)
      nutrient: (() {
        final known = all.map((i) => i.nutrients[nutrient]).nonNulls.toList();
        return (
          value: known.isEmpty ? null : known.fold(0.0, (a, b) => a + b),
          known: known.length,
          total: all.length,
        );
      })(),
  };
}

class MealDraft {
  const MealDraft({
    required this.id,
    required this.source,
    required this.items,
    this.confidence = Confidence.low,
    this.assumptions = const [],
    this.imagePath,
    this.model,
    this.question,
    this.edited = false,
    this.expectedUpdatedAt,
  });
  final String id;
  final MealSource source;
  final List<FoodItem> items;
  final Confidence confidence;
  final List<String> assumptions;
  final String? imagePath, model, question, expectedUpdatedAt;
  final bool edited;
  bool get isSaved => expectedUpdatedAt != null;
  CalorieRange get range =>
      items.fold(CalorieRange.zero, (sum, i) => sum + i.range);
  String get title =>
      items.isEmpty ? 'Meal draft' : items.map((i) => i.name).join(' · ');
  factory MealDraft.fromEstimate(
    Json json, {
    required String id,
    required MealSource source,
    String? imagePath,
  }) => MealDraft(
    id: id,
    source: source,
    imagePath: imagePath,
    items: jsonRows(json['items']).map(FoodItem.fromJson).toList(),
    confidence: Confidence.values.byName(
      json['confidence'] as String? ?? 'low',
    ),
    assumptions: (json['assumptions'] as List? ?? [])
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toList(),
    model: json['model'] as String?,
    question: json['question'] as String?,
    edited: json['user_edited'] as bool? ?? false,
  );
  MealDraft revise(List<FoodItem> next) => MealDraft(
    id: id,
    source: source,
    items: next,
    confidence: Confidence.low,
    assumptions: assumptions,
    imagePath: imagePath,
    model: model,
    question: question,
    edited: true,
    expectedUpdatedAt: expectedUpdatedAt,
  );
  MealDraft choose(MealSource source) => MealDraft(
    id: id,
    source: source,
    items: items,
    confidence: confidence,
    assumptions: assumptions,
    imagePath: imagePath,
    model: model,
    question: question,
    edited: edited,
  );
  Json toJson() => {
    'id': id,
    'source': source.name,
    'items': items.map((i) => i.toJson()).toList(),
    'confidence': confidence.name,
    'assumptions': assumptions,
    'image_storage_path': imagePath,
    'model': model,
    'user_edited': edited,
    if (expectedUpdatedAt != null) 'expected_updated_at': expectedUpdatedAt,
  };
}

class SavedMeal {
  const SavedMeal(this.draft, this.at, this.updatedAt, this.representative);
  final MealDraft draft;
  final DateTime at;
  final String updatedAt;
  final int representative;
  String get id => draft.id;
  CalorieRange get range => draft.range;
  MealDraft get editable => MealDraft(
    id: draft.id,
    source: draft.source,
    items: draft.items,
    confidence: draft.confidence,
    assumptions: draft.assumptions,
    imagePath: draft.imagePath,
    model: draft.model,
    edited: draft.edited,
    expectedUpdatedAt: updatedAt,
  );
  factory SavedMeal.fromJson(Json json) => SavedMeal(
    MealDraft.fromEstimate(
      json,
      id: json['id'] as String,
      source: MealSource.values.byName(json['source'] as String),
      imagePath: json['image_storage_path'] as String?,
    ),
    DateTime.parse(json['consumed_at'] as String),
    json['updated_at'] as String,
    json['representative_calories'] as int,
  );
  Json toJson() => {
    ...draft.toJson(),
    'consumed_at': at.toUtc().toIso8601String(),
    'updated_at': updatedAt,
    'representative_calories': representative,
  };
}

class TargetSnapshot {
  const TargetSnapshot(this.day, this.target);
  final String day;
  final int? target;
  factory TargetSnapshot.fromJson(Json json) => TargetSnapshot(
    json['effective_on'] as String,
    json['target_kcal'] as int?,
  );
  Json toJson() => {'effective_on': day, 'target_kcal': target};
}

class WaterEntry {
  const WaterEntry(this.id, this.at, this.amount, this.revision);
  final String id, revision;
  final DateTime at;
  final int amount;
  factory WaterEntry.fromJson(Json json) => WaterEntry(
    json['id'] as String,
    DateTime.parse(json['logged_at'] as String),
    json['amount_ml'] as int,
    json['updated_at'] as String,
  );
  Json toJson() => {
    'id': id,
    'logged_at': at.toUtc().toIso8601String(),
    'amount_ml': amount,
    'updated_at': revision,
  };
}

class DayLog {
  const DayLog(this.day, this.target, this.meals, this.water);
  final DateTime day;
  final int? target;
  final List<SavedMeal> meals;
  final List<WaterEntry> water;
  bool get logged => meals.isNotEmpty;
  CalorieRange get intake =>
      meals.fold(CalorieRange.zero, (sum, m) => sum + m.range);
  int get representative => meals.fold(0, (sum, m) => sum + m.representative);
  int get waterMl => water.fold(0, (sum, entry) => sum + entry.amount);
  String? get targetRelation {
    final limit = target;
    if (!logged || limit == null) return null;
    if (intake.high < limit) return 'Below';
    if (intake.low > limit) return 'Above';
    return 'Overlaps';
  }
}

class Overview {
  const Overview({
    this.profile,
    this.meals = const [],
    this.targets = const [],
    this.water = const [],
    this.localDay,
    this.pendingAssets = 0,
    this.deletionPending = false,
    this.deletionAccount = false,
    this.sampleHistory = false,
  });
  final Profile? profile;
  final List<SavedMeal> meals;
  final List<TargetSnapshot> targets;
  final List<WaterEntry> water;
  final DateTime? localDay;
  final int pendingAssets;
  final bool deletionPending, deletionAccount, sampleHistory;
  String get zone => profile?.zone ?? 'Asia/Dhaka';
  factory Overview.fromJson(Json json) => Overview(
    profile: json['profile'] == null
        ? null
        : Profile.fromJson(Json.from(json['profile'] as Map)),
    meals: jsonRows(json['meals']).map(SavedMeal.fromJson).toList(),
    targets: jsonRows(json['targets']).map(TargetSnapshot.fromJson).toList(),
    water: jsonRows(json['water']).map(WaterEntry.fromJson).toList(),
    localDay: json['local_day'] == null
        ? null
        : DateTime.parse('${json['local_day']}T00:00Z'),
    pendingAssets: json['pending_asset_count'] as int? ?? 0,
    deletionPending: json['deletion_pending'] as bool? ?? false,
    deletionAccount: json['deletion_account'] as bool? ?? false,
    sampleHistory: json['sample_history'] as bool? ?? false,
  );
  DayLog forDay(DateTime date) {
    final key = dayKey(date);
    int? target;
    for (final entry in targets) {
      if (entry.day.compareTo(key) <= 0) target = entry.target;
    }
    final dailyMeals =
        meals.where((m) => dayKey(localTime(m.at, zone)) == key).toList()
          ..sort((a, b) => a.at.compareTo(b.at));
    final dailyWater =
        water.where((w) => dayKey(localTime(w.at, zone)) == key).toList()
          ..sort((a, b) => a.at.compareTo(b.at));
    return DayLog(date, target, dailyMeals, dailyWater);
  }

  DateTime get todayDate => localDay ?? dayAt(localTime(DateTime.now(), zone));
  DayLog get today => forDay(todayDate);
  List<DayLog> get week =>
      List.generate(7, (index) => forDay(dayAt(todayDate, index - 6)));
}
