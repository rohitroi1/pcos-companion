import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../../features/cycle/cycle_provider.dart';
import '../../features/nutrition/nutrition_provider.dart';
import '../../features/profile/user_profile_provider.dart';
import '../../features/steps/steps_provider.dart';
import '../../features/workout/workout_provider.dart';

/// Pushes live calories, steps, cycle phase, and streak data to Android Home Screen Widgets.
abstract final class HomeWidgetUpdater {
  static const MethodChannel _channel =
      MethodChannel('com.pcoscompanion.pcos_companion/widgets');

  static void syncFromRef(WidgetRef ref) {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        Firebase.apps.isEmpty) {
      return;
    }

    final profile = ref.watch(userProfileProvider).valueOrNull;
    final nutrition = ref.watch(nutritionProvider);
    final steps = ref.watch(stepsProvider);
    final cycle = ref.watch(cycleProvider);
    final workout = ref.watch(workoutProvider);

    final calGoal = profile?.calorieGoal ?? AppConstants.defaultCalorieGoal;
    final eaten = nutrition.todayCalories.round();
    final remaining = calGoal - eaten;
    final remainingText = remaining >= 0
        ? '$remaining kcal left'
        : '${remaining.abs()} kcal over';

    final pred = cycle.prediction;
    final insight = CyclePredictor.insightForPhase(pred.currentPhase);
    final phaseTitle = pred.currentCycleDay != null
        ? 'Day ${pred.currentCycleDay} · ${insight.title}'
        : insight.title;
    final nextText =
        pred.predictedStartMin != null && pred.predictedStartMax != null
            ? 'Next: ${DateHelpers.formatShortDate(pred.predictedStartMin!)} – ${DateHelpers.formatShortDate(pred.predictedStartMax!)}'
            : 'Next period: Log cycle';

    unawaited(
      _channel.invokeMethod<void>('updateWidgets', {
        'caloriesRemaining': remainingText,
        'caloriesSub': '$eaten / $calGoal kcal eaten',
        'macrosSub':
            'P: ${nutrition.todayProtein.round()}g · C: ${nutrition.todayCarbs.round()}g · Fiber: ${nutrition.todayFiber.round()}g',
        'stepsCount': '${steps.todaySteps}',
        'stepsGoal':
            'of ${steps.stepGoal} goal · ${steps.activeCalories.round()} kcal',
        'cyclePhase': phaseTitle,
        'cycleNext': nextText,
        'workoutStreak': '🔥 ${workout.currentStreak}d workout streak',
      }).catchError((_) {}),
    );
  }
}
