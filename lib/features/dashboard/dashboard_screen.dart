import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/macro_bar.dart';
import '../../shared/widgets/progress_ring.dart';
import '../../shared/widgets/quick_log_sheet.dart';
import '../cycle/cycle_provider.dart';
import '../nutrition/nutrition_provider.dart';
import '../profile/user_profile_provider.dart';
import '../profile/weight_provider.dart';
import '../steps/steps_provider.dart';
import '../workout/workout_provider.dart';
import 'home_ai_chat_card.dart';
import 'home_consolidated_calendar_card.dart';

/// Home dashboard showing daily summary: cycle status, calories, steps, workouts, macros.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning 🌸';
    if (hour < 17) return 'Good Afternoon 🌿';
    return 'Good Evening 🌙';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayLabel = DateHelpers.formatShortDate(DateTime.now());
    final cycleState = ref.watch(cycleProvider);
    final prediction = cycleState.prediction;
    final phaseInsight = CyclePredictor.insightForPhase(prediction.currentPhase);
    final workoutState = ref.watch(workoutProvider);
    final todayWorkout = workoutState.latestTodayWorkout;
    final nutritionState = ref.watch(nutritionProvider);
    final stepsState = ref.watch(stepsProvider);
    final weightState = ref.watch(weightProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final calorieGoal = profile?.calorieGoal ?? AppConstants.defaultCalorieGoal;
    final proteinGoal =
        (profile?.proteinGoal ?? AppConstants.defaultProteinGoal).toDouble();
    final carbsGoal =
        (profile?.carbsGoal ?? AppConstants.defaultCarbsGoal).toDouble();
    final fatGoal =
        (profile?.fatGoal ?? AppConstants.defaultFatGoal).toDouble();
    final fiberGoal =
        (profile?.fiberGoal ?? AppConstants.defaultFiberGoal).toDouble();
    final totalBurned =
        workoutState.todayCaloriesBurned + stepsState.activeCalories;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🌸 '),
            Text('PCOS Companion', style: textTheme.titleMedium),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                todayLabel,
                style: textTheme.labelSmall,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const QuickLogSheet(),
          );
        },
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Quick Log'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Greeting
            Text(
              profile != null && profile.name.isNotEmpty
                  ? '${_greeting().replaceAll(RegExp(r' [🌸🌿🌙]$'), '')}, ${profile.name} 🌸'
                  : _greeting(),
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Every small step counts towards feeling your best.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondaryFor(
                  Theme.of(context).brightness,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Proactive AI Check-in & Auto-Logger Chat
            const HomeAiChatCard(),
            const SizedBox(height: 14),

            // Unified 1-Tap Quick Log Hub
            AppCard(
              title: 'Quick Log Everything Here',
              icon: Icons.bolt_rounded,
              iconColor: AppColors.accent,
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.15,
                children: [
                  _QuickActionTile(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Food',
                    color: AppColors.secondaryDark,
                    onTap: () => QuickLogActions.openFood(context),
                  ),
                  _QuickActionTile(
                    icon: Icons.fitness_center_rounded,
                    label: 'Workout',
                    color: AppColors.accent,
                    onTap: () => QuickLogActions.openWorkout(context, ref),
                  ),
                  _QuickActionTile(
                    icon: Icons.spa_outlined,
                    label: 'Lifestyle',
                    color: AppColors.secondaryDark,
                    onTap: () => QuickLogActions.openLifestyle(context, ref),
                  ),
                  _QuickActionTile(
                    icon: Icons.water_drop_outlined,
                    label: 'Period',
                    color: AppColors.primaryDark,
                    onTap: () => QuickLogActions.openPeriod(context, ref),
                  ),
                  _QuickActionTile(
                    icon: Icons.mood_outlined,
                    label: 'Symptoms',
                    color: AppColors.primaryDark,
                    onTap: () => QuickLogActions.openSymptoms(context, ref),
                  ),
                  _QuickActionTile(
                    icon: Icons.monitor_weight_outlined,
                    label: 'Weight',
                    color: AppColors.accentDark,
                    onTap: () => QuickLogActions.openWeight(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Consolidated Calendar across Food, Workout, Weight & Lifestyle logs
            const HomeConsolidatedCalendarCard(),
            const SizedBox(height: 14),

            // Cycle Status Card
            AppCard(
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        AppColors.primaryDark.withValues(alpha: 0.35),
                        AppColors.surfaceDark,
                      ]
                    : [
                        AppColors.primaryLight.withValues(alpha: 0.45),
                        Colors.white,
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              onTap: () => context.go('/cycle'),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.phaseOvulatory.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.local_florist_rounded,
                      color: AppColors.primaryDark,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prediction.currentCycleDay != null
                              ? 'Cycle Day ${prediction.currentCycleDay} · ${phaseInsight.title}'
                              : phaseInsight.title,
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          phaseInsight.workoutTip,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.textSecondaryFor(
                      Theme.of(context).brightness,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Calorie Balance Row
            Row(
              children: [
                Expanded(
                  child: AppCard(
                    onTap: () => context.go('/workout'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              color: AppColors.accent,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text('Burned', style: textTheme.labelLarge),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${totalBurned.round()}',
                          style: textTheme.headlineMedium,
                        ),
                        Text('kcal burned today', style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppCard(
                    onTap: () => context.go('/nutrition'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.restaurant_rounded,
                              color: AppColors.secondaryDark,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text('Eaten', style: textTheme.labelLarge),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${nutritionState.todayCalories.round()}',
                          style: textTheme.headlineMedium,
                        ),
                        Text(
                          'of $calorieGoal kcal',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Steps Progress Card
            AppCard(
              title: 'Daily Steps',
              icon: Icons.directions_walk_rounded,
              iconColor: AppColors.secondaryDark,
              onTap: () => context.push('/steps'),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  stepsState.status == HealthSyncStatus.connected
                      ? 'Synced'
                      : 'Health Connect',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              child: Row(
                children: [
                  ProgressRing(
                    progress: stepsState.progress,
                    size: 96,
                    strokeWidth: 9,
                    primaryColor: AppColors.secondaryDark,
                    secondaryColor: AppColors.secondary,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(stepsState.progress * 100).round()}%',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${stepsState.todaySteps} steps',
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stepsState.remainingSteps > 0
                              ? '${stepsState.remainingSteps} steps to reach your ${stepsState.stepGoal} goal'
                              : 'Daily goal reached! 🎉',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Today's Workout Card
            AppCard(
              title: "Today's Workout",
              icon: Icons.fitness_center_rounded,
              iconColor: AppColors.accent,
              onTap: () => context.go('/workout'),
              trailing: Text(
                'Log +',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.accentLight.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.self_improvement_rounded,
                      color: AppColors.accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          todayWorkout != null
                              ? '${todayWorkout.type[0].toUpperCase()}${todayWorkout.type.substring(1)} · ${todayWorkout.durationMinutes} min'
                              : 'No workout logged yet',
                          style: textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          todayWorkout != null
                              ? '~${todayWorkout.caloriesBurned.round()} kcal burned · ${workoutState.currentStreak} day streak 🔥'
                              : 'Even a 10-minute walk counts! 🌿',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Macros Card
            AppCard(
              title: "Today's Macros",
              icon: Icons.pie_chart_rounded,
              iconColor: AppColors.primaryDark,
              onTap: () => context.go('/nutrition'),
              child: Column(
                children: [
                  MacroBar(
                    label: 'Protein',
                    current: nutritionState.todayProtein,
                    goal: proteinGoal,
                    color: AppColors.secondaryDark,
                  ),
                  const SizedBox(height: 14),
                  MacroBar(
                    label: 'Carbs',
                    current: nutritionState.todayCarbs,
                    goal: carbsGoal,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 14),
                  MacroBar(
                    label: 'Fat',
                    current: nutritionState.todayFat,
                    goal: fatGoal,
                    color: AppColors.accent,
                  ),
                  const SizedBox(height: 14),
                  MacroBar(
                    label: 'Fiber',
                    current: nutritionState.todayFiber,
                    goal: fiberGoal,
                    color: AppColors.secondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Overall Progress & Weight Journey Card
            AppCard(
              title: 'Progress & Weight Journey',
              icon: Icons.insights_rounded,
              iconColor: AppColors.primaryDark,
              onTap: () => context.push('/weight'),
              trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          weightState.entries.isEmpty
                              ? 'Weight: Tap to log check-in'
                              : weightState.entries.length >= 2
                                  ? '${weightState.latestWeight.toStringAsFixed(1)} kg (${weightState.overallDelta <= 0 ? '' : '+'}${weightState.overallDelta.toStringAsFixed(1)} kg overall)'
                                  : 'Latest: ${weightState.latestWeight.toStringAsFixed(1)} kg',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '🔥 ${workoutState.currentStreak}d streak',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.accentDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    phaseInsight.nutritionTip,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Subtle Medical Disclaimer
            Text(
              AppConstants.medicalDisclaimer,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.backgroundDark : AppColors.background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
