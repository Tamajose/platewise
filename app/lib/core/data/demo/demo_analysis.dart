import '../../domain/domain.dart';
import 'demo_foods.dart';

/// Estimates a meal from a description using the demo catalog, as demo mode's
/// stand-in for the AI service.
///
/// Accepts familiar Bangla and English food names and throws a [Failure]
/// when the description matches no catalog food.
MealDraft analyzeDemoText(
  String description, {
  required String id,
  MealSource source = MealSource.text,
}) {
  final lower = description.toLowerCase();
  final matches = DemoFoods.catalog
      .where((entry) => entry.keys.any(lower.contains))
      .map((entry) => entry.food)
      .toList();
  if (matches.isEmpty) {
    throw const Failure(
      'This demo recognizes a small set of foods. Try “rice and dal” or enter your meal manually.',
      code: 'DEMO_NO_MATCH',
    );
  }
  return MealDraft(
    id: id,
    source: source,
    items: matches,
    model: 'demo-fixtures',
    assumptions: const [
      'Illustrative reference portions from the demo catalog. Review quantities before saving.',
    ],
  );
}
