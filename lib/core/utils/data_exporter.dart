import 'dart:convert';

import '../../domain/models/cycle_entry.dart';
import '../../domain/models/meal_entry.dart';
import '../../domain/models/weight_entry.dart';
import '../../domain/models/workout.dart';
import '../utils/date_helpers.dart';

/// Exports user wellness records into portable JSON or CSV strings.
abstract final class DataExporter {
  /// Converts all logged records into a formatted JSON string.
  static String toJson({
    required List<CycleEntry> cycles,
    required List<Workout> workouts,
    required List<MealEntry> meals,
    required List<WeightEntry> weights,
    required int todaySteps,
  }) {
    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'todaySteps': todaySteps,
      'cycles': cycles
          .map((c) => {
                'startDate': DateHelpers.formatIsoDate(c.startDate),
                'endDate': c.endDate != null
                    ? DateHelpers.formatIsoDate(c.endDate!)
                    : null,
                'flowIntensity': c.flowIntensity,
                'symptoms': c.symptoms
                    .map((s) => {'type': s.type, 'severity': s.severity})
                    .toList(),
              })
          .toList(),
      'workouts': workouts
          .map((w) => {
                'date': DateHelpers.formatIsoDate(w.date),
                'type': w.type,
                'durationMinutes': w.durationMinutes,
                'intensity': w.intensity,
                'caloriesBurned': w.caloriesBurned,
              })
          .toList(),
      'meals': meals
          .map((m) => {
                'date': DateHelpers.formatIsoDate(m.date),
                'mealType': m.mealType,
                'description': m.description,
                'calories': m.totalCalories,
                'protein': m.protein,
                'carbs': m.carbs,
                'fat': m.fat,
                'fiber': m.fiber,
              })
          .toList(),
      'weights': weights
          .map((wt) => {
                'date': DateHelpers.formatIsoDate(wt.date),
                'weightKg': wt.weightKg,
              })
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Converts workouts, meals, and weights into a simple CSV summary.
  static String toCsv({
    required List<Workout> workouts,
    required List<MealEntry> meals,
    required List<WeightEntry> weights,
  }) {
    final buf = StringBuffer();
    buf.writeln('category,date,title,value,unit');

    for (final w in workouts) {
      buf.writeln(
        'workout,${DateHelpers.formatIsoDate(w.date)},${w.type},${w.caloriesBurned.round()},kcal',
      );
    }
    for (final m in meals) {
      final safeDesc = m.description.replaceAll(',', ';');
      buf.writeln(
        'meal,${DateHelpers.formatIsoDate(m.date)},$safeDesc,${m.totalCalories.round()},kcal',
      );
    }
    for (final wt in weights) {
      buf.writeln(
        'weight,${DateHelpers.formatIsoDate(wt.date)},weight,${wt.weightKg.toStringAsFixed(1)},kg',
      );
    }
    return buf.toString();
  }
}
