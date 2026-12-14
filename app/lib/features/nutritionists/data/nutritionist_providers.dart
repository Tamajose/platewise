import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/nutritionist.dart';
import 'sample_nutritionists.dart';

/// The nutritionists to list. For now these are samples; a real directory
/// replaces this provider when it exists.
final nutritionistsProvider = Provider<List<Nutritionist>>(
  (ref) => sampleNutritionists,
);
