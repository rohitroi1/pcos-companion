import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/constants/exercise_library.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import '../../shared/widgets/progress_ring.dart';
import '../cycle/cycle_provider.dart';
import '../profile/user_profile_provider.dart';
import '../steps/steps_provider.dart';
import 'log_workout_sheet.dart';
import 'workout_ai_chat_card.dart';
import 'workout_provider.dart';

/// Phase 3: Workout Tracker screen with multi-month calendar, streak, templates, and history.
class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key});

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
  DateTime _selectedDay = DateTime.now();
  DateTime _focusedDay = DateTime.now();
  CalendarFormat _calendarFormat = CalendarFormat.twoWeeks;
  bool _filterByDay = false;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  IconData _iconForType(String type) {
    return switch (type.toLowerCase()) {
      'yoga' || 'pilates' => Icons.self_improvement_rounded,
      'walking' => Icons.directions_walk_rounded,
      'running' => Icons.directions_run_rounded,
      'cycling' => Icons.directions_bike_rounded,
      'swimming' => Icons.pool_rounded,
      'dance' => Icons.music_note_rounded,
      'hiit' => Icons.flash_on_rounded,
      _ => Icons.fitness_center_rounded,
    };
  }

  String _formatType(String type) {
    if (type.toLowerCase() == 'hiit') return 'HIIT';
    if (type.isEmpty) return type;
    return type[0].toUpperCase() + type.substring(1);
  }

  void _openLogWorkout(
    BuildContext context,
    WidgetRef ref, {
    WorkoutTemplate? template,
  }) {
    final weightKg = ref.read(userProfileProvider).valueOrNull?.weightKg ?? 62.0;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => LogWorkoutSheet(
        template: template,
        weightKg: weightKg,
        onSave: ({
          required date,
          required type,
          required durationMinutes,
          required intensity,
          required exercises,
          notes,
        }) {
          return ref.read(workoutProvider.notifier).logWorkout(
                date: date,
                type: type,
                durationMinutes: durationMinutes,
                intensity: intensity,
                weightKg: weightKg,
                exercises: exercises,
                notes: notes,
              );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workoutState = ref.watch(workoutProvider);
    final stepsState = ref.watch(stepsProvider);
    final cycleState = ref.watch(cycleProvider);
    final weeklyStepCalories = stepsState.weeklySteps.values
        .fold<double>(0, (sum, s) => sum + (s * 0.04).roundToDouble());
    final weeklyTotalBurned =
        (workoutState.weeklyCaloriesBurned + weeklyStepCalories).round();
    final todayTotalBurned =
        (workoutState.todayCaloriesBurned + stepsState.activeCalories).round();
    final phaseInsight =
        CyclePredictor.insightForPhase(cycleState.prediction.currentPhase);
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openLogWorkout(context, ref),
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Workout'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Streak + Weekly Summary Card
            AppCard(
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        AppColors.accentDark.withValues(alpha: 0.3),
                        AppColors.surfaceDark,
                      ]
                    : [
                        AppColors.accentLight.withValues(alpha: 0.35),
                        Colors.white,
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryStat(
                      value: '${workoutState.currentStreak}d',
                      label: 'Streak 🔥',
                    ),
                  ),
                  Container(width: 1, height: 36, color: AppColors.divider),
                  Expanded(
                    child: _SummaryStat(
                      value: '${workoutState.weeklyMinutes}m',
                      label: 'This Week',
                    ),
                  ),
                  Container(width: 1, height: 36, color: AppColors.divider),
                  Expanded(
                    child: _SummaryStat(
                      value: '$weeklyTotalBurned',
                      label: 'kcal Burned',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Daily Steps Counter & Calorie Burn Card (moved from Home tab)
            AppCard(
              title: 'Daily Steps',
              icon: Icons.directions_walk_rounded,
              iconColor: AppColors.secondaryDark,
              onTap: () => context.push('/steps'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    tooltip: 'Sync steps now',
                    onPressed: stepsState.status == HealthSyncStatus.syncing
                        ? null
                        : () => ref
                            .read(stepsProvider.notifier)
                            .connectAndSync(),
                    icon: const Icon(
                      Icons.sync_rounded,
                      color: AppColors.secondaryDark,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryLight.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      stepsState.status == HealthSyncStatus.connected
                          ? 'Synced'
                          : stepsState.status == HealthSyncStatus.syncing
                              ? 'Syncing...'
                              : 'Health Connect',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.secondaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProgressRing(
                        progress: stepsState.progress,
                        size: 86,
                        strokeWidth: 8,
                        primaryColor: AppColors.secondaryDark,
                        secondaryColor: AppColors.secondary,
                        child: Text(
                          '${(stepsState.progress * 100).round()}%',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${stepsState.todaySteps} steps',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stepsState.remainingSteps > 0
                                  ? '${stepsState.remainingSteps} steps left to ${stepsState.stepGoal} goal'
                                  : 'Daily goal reached! 🎉',
                              style: textTheme.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Burned today: $todayTotalBurned kcal (${workoutState.todayCaloriesBurned.round()} workout + ${stepsState.activeCalories.round()} from ${stepsState.todaySteps} steps)',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.secondaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // AI Workout Logger Chat
            const WorkoutAiChatCard(),
            const SizedBox(height: 14),

            // Phase-aware PCOS Workout Tip
            AppCard(
              title: 'Suggested for ${phaseInsight.title}',
              icon: Icons.auto_awesome_rounded,
              iconColor: AppColors.primaryDark,
              child: Text(
                phaseInsight.workoutTip,
                style: textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 18),

            // Quick Templates
            Text('Quick Templates', style: textTheme.titleMedium),
            const SizedBox(height: 10),
            SizedBox(
              height: 118,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: ExerciseLibrary.defaultTemplates.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final tpl = ExerciseLibrary.defaultTemplates[index];
                  return SizedBox(
                    width: 164,
                    child: AppCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => _openLogWorkout(context, ref, template: tpl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _iconForType(tpl.type),
                            color: AppColors.accent,
                            size: 24,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            tpl.name,
                            style: textTheme.labelLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${tpl.durationMinutes} min · ${_formatType(tpl.intensity)}',
                            style: textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),

            // Workout Calendar
            AppCard(
              title: 'Workout Calendar',
              icon: Icons.calendar_month_rounded,
              iconColor: AppColors.accentDark,
              child: TableCalendar<Object?>(
                firstDay: DateTime.now().subtract(const Duration(days: 365)),
                lastDay: DateTime.now(),
                focusedDay: _focusedDay,
                calendarFormat: _calendarFormat,
                availableCalendarFormats: const {
                  CalendarFormat.month: 'Month',
                  CalendarFormat.twoWeeks: '2 Weeks',
                },
                onFormatChanged: (f) => setState(() => _calendarFormat = f),
                daysOfWeekHeight: 26,
                rowHeight: 40,
                selectedDayPredicate: (day) => _sameDay(day, _selectedDay),
                onDaySelected: (selected, focused) {
                  setState(() {
                    _selectedDay = selected;
                    _focusedDay = focused;
                    _filterByDay = true;
                  });
                },
                eventLoader: (day) => workoutState.workouts
                    .where((w) => _sameDay(w.date, day))
                    .toList(),
                headerStyle: HeaderStyle(
                  titleCentered: true,
                  titleTextStyle: textTheme.titleSmall!,
                  formatButtonShowsNext: false,
                ),
                calendarStyle: CalendarStyle(
                  outsideDaysVisible: false,
                  todayDecoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                  selectedDecoration: const BoxDecoration(
                    color: AppColors.accentDark,
                    shape: BoxShape.circle,
                  ),
                  markerDecoration: const BoxDecoration(
                    color: AppColors.primaryDark,
                    shape: BoxShape.circle,
                  ),
                  markersMaxCount: 1,
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Workout History
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _filterByDay
                      ? 'Workouts · ${DateHelpers.formatShortDate(_selectedDay)}'
                      : 'All Workout History',
                  style: textTheme.titleMedium,
                ),
                if (_filterByDay)
                  TextButton(
                    onPressed: () => setState(() => _filterByDay = false),
                    child: const Text('Show All'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if ((_filterByDay
                    ? workoutState.workouts
                        .where((w) => _sameDay(w.date, _selectedDay))
                        .toList()
                    : workoutState.workouts)
                .isEmpty)
              AppCard(
                child: Text(
                  _filterByDay
                      ? 'No workouts logged on ${DateHelpers.formatShortDate(_selectedDay)}.'
                      : 'No workouts yet today — even a 10-minute walk counts! 🌿',
                ),
              )
            else
              ...(_filterByDay
                      ? workoutState.workouts
                          .where((w) => _sameDay(w.date, _selectedDay))
                          .toList()
                      : workoutState.workouts)
                  .map((w) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.accentLight.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _iconForType(w.type),
                                color: AppColors.accent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_formatType(w.type)} · ${w.durationMinutes} min',
                                    style: textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${DateHelpers.formatShortDate(w.date)} · ${_formatType(w.intensity)}',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${w.caloriesBurned.round()} kcal',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: AppColors.accentDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                InkWell(
                                  onTap: () async {
                                    final confirmed =
                                        await showConfirmDeleteDialog(
                                          context,
                                          title: 'Remove workout log?',
                                          message:
                                              'Remove "${w.type}" (${w.durationMinutes} min)?',
                                        );
                                    if (!confirmed) return;
                                    await ref
                                        .read(workoutProvider.notifier)
                                        .deleteWorkout(w.id);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Remove',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppColors.textHint,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (w.exercises.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: w.exercises.map((ex) {
                              return Chip(
                                label: Text(
                                  ex.name,
                                  style: textTheme.bodySmall,
                                ),
                                visualDensity: VisualDensity.compact,
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String value;
  final String label;

  const _SummaryStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: textTheme.headlineSmall),
        const SizedBox(height: 2),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
