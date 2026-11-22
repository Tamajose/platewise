import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/core/models.dart';
import 'package:platewise/core/networking/demo_foods.dart';
import 'package:timezone/data/latest_all.dart' as timezone;

void main() {
  setUpAll(timezone.initializeTimeZones);
  test('representative arithmetic preserves an over-target range', () {
    const range = CalorieRange(1190, 1641);
    expect(range.midpoint, 1416);
    expect(range.remaining(1200).low, -441);
    expect(range.remaining(1200).high, 10);
  });
  test('BMI, conversion and target policy', () {
    const p = Profile(height: 170, weight: 70, target: 1200, units: 'us');
    expect(p.bmi, closeTo(24.221, .001));
    expect(p.displayWeight, closeTo(154.324, .001));
    expect(p.displayHeight, closeTo(66.929, .001));
    for (final target in [null, 1200, 1201, 4999, 5000]) {
      expect(targetError(target), isNull);
    }
    for (final target in [1199, 5001]) {
      expect(targetError(target), isNotNull);
    }
  });
  test('portion correction preserves nutrient availability', () {
    final item = DemoFoods.rice.scale(1.5);
    expect(item.range.low, 263);
    expect(item.nutrients[Nutrient.protein], 6);
    expect(item.nutrients[Nutrient.sodium], isNull);
    expect(nutrientTotals([item, DemoFoods.dal])[Nutrient.carbohydrate], (
      value: 66.0,
      known: 1,
      total: 2,
    ));
  });
  test('instant crosses the selected local day boundary', () {
    final instant = DateTime.parse('2026-11-21T18:30Z');
    expect(dayKey(localTime(instant, 'Asia/Dhaka')), '2026-11-22');
    expect(dayKey(localTime(instant, 'America/New_York')), '2026-11-21');
  });
}
