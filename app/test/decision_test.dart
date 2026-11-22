import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/core/models.dart';
import 'package:platewise/features/comparison/decision_models.dart';

void main() {
  test('edge boundaries and tie handling agree with server vectors', () {
    const meal = CalorieRange(400, 600);
    expect(budgetFit(meal, 600), BudgetFit.fits);
    expect(budgetFit(meal, 400), BudgetFit.overlaps);
    expect(budgetFit(meal, 399), BudgetFit.above);
    expect(budgetFit(meal, null), BudgetFit.noBudget);
    expect(
      compareFit(
        const CalorieRange(460, 500),
        Confidence.low,
        const CalorieRange(400, 460),
        Confidence.low,
        600,
      ),
      lessThan(0),
    );
    expect(compareFit(meal, Confidence.low, meal, Confidence.low, 600), 0);
  });
  test('demo location distance matches server distance in km', () {
    expect(distanceKm(0, 0, 0, 1), closeTo(111.195, .01));
    expect(distanceKm(23.4607, 91.1809, 23.4607, 91.1809), 0);
  });
}
