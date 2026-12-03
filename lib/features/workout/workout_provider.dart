import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/calorie_calculator.dart';
import '../../core/utils/date_helpers.dart';
import '../../data/firestore/workout_repository.dart';
import '../../domain/models/workout.dart';

const _uuid = Uuid();

/// Provides [WorkoutRepository] instance.
final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return WorkoutRepository();
});

/// State holding workout history and derived daily/weekly metrics.
class WorkoutState {
  final List<Workout> workouts;
  final int currentStreak;
  final double todayCaloriesBurned;
  final int todayMinutes;
  final int weeklyMinutes;
  final double weeklyCaloriesBurned;
  final Workout? latestTodayWorkout;

  const WorkoutState({
    required this.workouts,
    required this.currentStreak,
    required this.todayCaloriesBurned,
    required this.todayMinutes,
    required this.weeklyMinutes,
    required this.weeklyCaloriesBurned,
    this.latestTodayWorkout,
  });
}

/// Manages workout logging, MET calorie burn estimation, and streak tracking.
class WorkoutNotifier extends StateNotifier<WorkoutState> {
  final WorkoutRepository _repository;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<Workout>>? _workoutsSub;

  WorkoutNotifier(this._repository) : super(_computeState(const [])) {
    _initSync();
  }

  void _initSync() {
    if (Firebase.apps.isEmpty) return;
    if (FirebaseAuth.instance.currentUser != null) {
      _subscribeWorkouts();
    }
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _subscribeWorkouts();
      } else {
        _workoutsSub?.cancel();
        _workoutsSub = null;
        state = _computeState(const []);
      }
    });
  }

  void _subscribeWorkouts() {
    _workoutsSub?.cancel();
    _workoutsSub = _repository.watchWorkouts().listen(
      (remote) {
        state = _computeState(remote);
      },
      onError: (_) {
        // Keep current state when offline.
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _workoutsSub?.cancel();
    super.dispose();
  }

  /// Estimates calories burned factoring in workout type, user weight, duration, and intensity.
  static double estimateCalories({
    required String type,
    required double weightKg,
    required int durationMinutes,
    required String intensity,
  }) {
    final base = CalorieCalculator.calculateCaloriesBurned(
      type,
      weightKg,
      durationMinutes,
    );
    final multiplier = switch (intensity.toLowerCase()) {
      'light' => 0.85,
      'intense' => 1.2,
      _ => 1.0,
    };
    return (base * multiplier).roundToDouble();
  }

  /// Calculates consecutive days with at least one logged workout ending today or yesterday.
  static int calculateStreak(List<Workout> workouts, {DateTime? today}) {
    if (workouts.isEmpty) return 0;
    final now = today ?? DateTime.now();
    final todayNorm = DateTime(now.year, now.month, now.day);

    final activeDays = workouts
        .map((w) => DateTime(w.date.year, w.date.month, w.date.day))
        .toSet();

    DateTime cursor = activeDays.contains(todayNorm)
        ? todayNorm
        : todayNorm.subtract(const Duration(days: 1));

    if (!activeDays.contains(cursor)) return 0;

    int streak = 0;
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static WorkoutState _computeState(List<Workout> workouts) {
    final sorted = [...workouts]..sort((a, b) => b.date.compareTo(a.date));
    final todayWorkouts = sorted.where((w) => DateHelpers.isToday(w.date)).toList();
    final weekWorkouts = sorted.where((w) => DateHelpers.isThisWeek(w.date)).toList();

    return WorkoutState(
      workouts: sorted,
      currentStreak: calculateStreak(sorted),
      todayCaloriesBurned: todayWorkouts.fold(0.0, (sum, w) => sum + w.caloriesBurned),
      todayMinutes: todayWorkouts.fold(0, (sum, w) => sum + w.durationMinutes),
      weeklyMinutes: weekWorkouts.fold(0, (sum, w) => sum + w.durationMinutes),
      weeklyCaloriesBurned: weekWorkouts.fold(0.0, (sum, w) => sum + w.caloriesBurned),
      latestTodayWorkout: todayWorkouts.isNotEmpty ? todayWorkouts.first : null,
    );
  }

  /// Logs a new workout session and syncs to Firestore.
  Future<Workout> logWorkout({
    required DateTime date,
    required String type,
    required int durationMinutes,
    required String intensity,
    double weightKg = 62.0,
    List<Exercise> exercises = const [],
    String? notes,
  }) async {
    final calories = estimateCalories(
      type: type,
      weightKg: weightKg,
      durationMinutes: durationMinutes,
      intensity: intensity,
    );

    final uid = Firebase.apps.isEmpty
        ? 'local'
        : (FirebaseAuth.instance.currentUser?.uid ?? 'local');

    final workout = Workout(
      id: _uuid.v4(),
      userId: uid,
      date: date,
      type: type,
      durationMinutes: durationMinutes,
      intensity: intensity,
      exercises: exercises,
      caloriesBurned: calories,
      notes: notes,
      createdAt: DateTime.now(),
    );

    final updated = [workout, ...state.workouts];
    state = _computeState(updated);
    await _repository.saveWorkout(workout);
    return workout;
  }

  /// Updates an existing workout session and recalculates stats.
  Future<void> updateWorkout(Workout updatedWorkout) async {
    final updated = state.workouts
        .map((w) => w.id == updatedWorkout.id ? updatedWorkout : w)
        .toList();
    state = _computeState(updated);
    await _repository.saveWorkout(updatedWorkout);
  }

  /// Deletes a workout by [id].
  Future<void> deleteWorkout(String id) async {
    final updated = state.workouts.where((w) => w.id != id).toList();
    state = _computeState(updated);
    await _repository.deleteWorkout(id);
  }
}

/// Global Riverpod provider for workout tracking state.
final workoutProvider = StateNotifierProvider<WorkoutNotifier, WorkoutState>((ref) {
  return WorkoutNotifier(ref.watch(workoutRepositoryProvider));
});
