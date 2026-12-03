import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pcos_companion/core/utils/data_exporter.dart';
import 'package:pcos_companion/data/gemini/gemini_workout_service.dart';
import 'package:pcos_companion/domain/models/weight_entry.dart';
import 'package:pcos_companion/features/cycle/lifestyle_provider.dart';
import 'package:pcos_companion/features/profile/weight_provider.dart';

void main() {
  group('WeightNotifier.computeMovingAverage', () {
    test('smooths daily weight fluctuations over a 7-entry window', () {
      final base = DateTime(2026, 11, 20);
      final weights = [64.0, 63.0, 63.5, 62.5];
      final entries = List.generate(
        weights.length,
        (i) => WeightEntry(
          id: '$i',
          userId: 'u1',
          date: base.add(Duration(days: i)),
          weightKg: weights[i],
        ),
      );

      final avgs = WeightNotifier.computeMovingAverage(entries);
      expect(avgs.length, 4);
      expect(avgs[0], 64.0);
      expect(avgs[1], 63.5);
      expect(avgs[3], 63.25);
    });
  });

  group('DataExporter', () {
    test('exports valid JSON and CSV strings', () {
      final weights = [
        WeightEntry(
          id: '1',
          userId: 'u1',
          date: DateTime(2026, 11, 29),
          weightKg: 62.2,
        ),
      ];

      final jsonStr = DataExporter.toJson(
        cycles: const [],
        workouts: const [],
        meals: const [],
        weights: weights,
        todaySteps: 7000,
      );
      final csvStr = DataExporter.toCsv(
        workouts: const [],
        meals: const [],
        weights: weights,
      );

      expect(jsonStr.contains('"todaySteps": 7000'), isTrue);
      expect(jsonStr.contains('62.2'), isTrue);
      expect(csvStr.contains('weight,2026-11-29,weight,62.2,kg'), isTrue);
    });
  });

  group('LifestyleNotifier', () {
    test('persists lifestyle check-ins locally and supports deletion', () async {
      SharedPreferences.setMockInitialValues({});
      final date = DateTime(2026, 12, 3);
      final notifier = LifestyleNotifier();

      await notifier.saveEntry(
        LifestyleEntry(
          date: date,
          sleepQuality: 'fair',
          stressLevel: 'moderate',
          alcohol: 'light',
          cannabisUsed: false,
          hadSex: true,
          hadOrgasm: true,
        ),
      );

      expect(notifier.forDate(date)?.sleepQuality, 'fair');
      expect(notifier.forDate(date)?.stressLevel, 'moderate');
      expect(notifier.forDate(date)?.alcohol, 'light');

      // Reload into a fresh notifier to confirm SharedPreferences persistence.
      final reloaded = LifestyleNotifier();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reloaded.forDate(date)?.sleepQuality, 'fair');
      expect(reloaded.forDate(date)?.hadSex, isTrue);

      await reloaded.deleteEntry(date);
      expect(reloaded.forDate(date), isNull);
    });
  });

  group('GeminiWorkoutService', () {
    test('tryTemplateFallback maps Chest + Biceps to 60 min and 8 variations', () {
      final res = GeminiWorkoutService.tryTemplateFallback('Chest + Biceps');
      expect(res, isNotNull);
      expect(res!.durationMinutes, 60);
      expect(res.exercises.length, 8);
      expect(
        res.exercises.map((e) => e.name).toList(),
        containsAll([
          'Incline Dumbbell Press',
          'Decline Press',
          'Chest Flyes',
          'Flat Dumbbell Press',
          'Bicep Curls',
          'Single-Arm Curls',
          'Reverse Curls',
          'Hammer Curls',
        ]),
      );

      final customDuration = GeminiWorkoutService.tryTemplateFallback(
        'Back + Triceps 45 min',
      );
      expect(customDuration?.durationMinutes, 45);
      expect(customDuration?.exercises.length, 8);
    });

    test('parseResponse parses workout update_workout action', () {
      const jsonStr = '''
{
  "action": "update_workout",
  "targetWorkoutId": "w-1",
  "type": "strength",
  "durationMinutes": 50,
  "intensity": "intense",
  "exercises": [{"name": "Incline Dumbbell Press", "sets": 3, "reps": 12}],
  "notes": "Chest + Biceps",
  "reply": "Updated to 50 min intense."
}
''';
      final parsed = GeminiWorkoutService.parseResponse(jsonStr);
      expect(parsed.action, 'update_workout');
      expect(parsed.targetWorkoutId, 'w-1');
      expect(parsed.durationMinutes, 50);
      expect(parsed.intensity, 'intense');
      expect(parsed.exercises.length, 1);
    });
  });
}
