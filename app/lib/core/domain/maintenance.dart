import 'dart:math' as math;

typedef MaintenanceRange = ({int low, int high});

typedef MaintenanceInput = ({
  double height,
  double weight,
  int age,
  String movement,
});

const maintenanceActivity = {
  'low': (label: 'Mostly seated, little exercise', factor: 1.2),
  'some': (label: 'Light activity or occasional exercise', factor: 1.4),
  'regular': (label: 'Active job or regular exercise', factor: 1.6),
};

MaintenanceRange maintenanceRange(MaintenanceInput input) {
  // Use both published Mifflin–St Jeor offsets to bracket the estimate
  // without asking which group applies. This is a planning range.
  final base = 10 * input.weight + 6.25 * input.height - 5 * input.age;
  final factor = maintenanceActivity[input.movement]!.factor;
  final lower = (base - 161) * factor;
  final upper = (base + 5) * factor;
  return (
    low: math.max(0, (lower * .9 / 50).floor() * 50),
    high: math.max(0, (upper * 1.1 / 50).ceil() * 50),
  );
}
