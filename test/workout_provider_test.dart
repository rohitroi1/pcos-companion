import 'package:flutter_test/flutter_test.dart';

import 'package:pcos_companion/domain/models/workout.dart';
import 'package:pcos_companion/features/workout/workout_provider.dart';

void main() {
  group('WorkoutNotifier helpers', () {
    test('estimateCalories adjusts for intensity and MET', () {
      final moderate = WorkoutNotifier.estimateCalories(
        type: 'walking',
        weightKg: 60,
        durationMinutes: 60,
        intensity: 'moderate',
      );
      final intense = WorkoutNotifier.estimateCalories(
        type: 'walking',
        weightKg: 60,
        durationMinutes: 60,
        intensity: 'intense',
      );

      // 3.5 MET * 60kg * 1h = 210
      expect(moderate, 210);
      expect(intense, 252);
    });

    test('calculateStreak counts consecutive workout days', () {
      final today = DateTime(2026, 11, 29);
      final workouts = [
        Workout(
          id: '1',
          userId: 'u1',
          date: today,
          type: 'yoga',
          durationMinutes: 30,
          caloriesBurned: 90,
          createdAt: today,
        ),
        Workout(
          id: '2',
          userId: 'u1',
          date: today.subtract(const Duration(days: 1)),
          type: 'walking',
          durationMinutes: 30,
          caloriesBurned: 110,
          createdAt: today.subtract(const Duration(days: 1)),
        ),
        Workout(
          id: '3',
          userId: 'u1',
          date: today.subtract(const Duration(days: 3)), // gap on day 2
          type: 'strength',
          durationMinutes: 40,
          caloriesBurned: 240,
          createdAt: today.subtract(const Duration(days: 3)),
        ),
      ];

      expect(WorkoutNotifier.calculateStreak(workouts, today: today), 2);
    });
  });
}
