import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/meal_entry.dart';
import '../../domain/models/weight_entry.dart';
import '../../domain/models/workout.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import '../cycle/lifestyle_provider.dart';
import '../cycle/log_lifestyle_sheet.dart';
import '../nutrition/edit_meal_sheet.dart';
import '../nutrition/nutrition_provider.dart';
import '../profile/weight_provider.dart';
import '../workout/workout_provider.dart';

enum _CalendarFilter { all, food, workout, weight, lifestyle }

/// Consolidated Home calendar showing Food, Workout, Weight, and Lifestyle logs together.
class HomeConsolidatedCalendarCard extends ConsumerStatefulWidget {
  const HomeConsolidatedCalendarCard({super.key});

  @override
  ConsumerState<HomeConsolidatedCalendarCard> createState() =>
      _HomeConsolidatedCalendarCardState();
}

class _HomeConsolidatedCalendarCardState
    extends ConsumerState<HomeConsolidatedCalendarCard> {
  DateTime _selectedDay = DateTime.now();
  DateTime _focusedDay = DateTime.now();
  CalendarFormat _calendarFormat = CalendarFormat.twoWeeks;
  _CalendarFilter _filter = _CalendarFilter.all;
  final Set<String> _expandedMealIds = <String>{};

  static const Color _foodColor = AppColors.secondaryDark;
  static const Color _workoutColor = AppColors.accent;
  static const Color _weightColor = AppColors.primaryDark;
  static const Color _lifestyleColor = AppColors.success;

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  List<String> _markersForDay(
    DateTime day,
    List<MealEntry> meals,
    List<Workout> workouts,
    List<WeightEntry> weights,
    Map<String, LifestyleEntry> lifestyleMap,
  ) {
    final markers = <String>[];
    if (meals.any((m) => isSameDay(m.date, day))) {
      markers.add('food');
    }
    if (workouts.any((w) => isSameDay(w.date, day))) {
      markers.add('workout');
    }
    if (weights.any((w) => isSameDay(w.date, day))) {
      markers.add('weight');
    }
    if (lifestyleMap.containsKey(DateHelpers.formatIsoDate(day))) {
      markers.add('lifestyle');
    }
    return markers;
  }

  Color _colorForMarker(String type) {
    return switch (type) {
      'food' => _foodColor,
      'workout' => _workoutColor,
      'weight' => _weightColor,
      _ => _lifestyleColor,
    };
  }

  Future<void> _editMeal(MealEntry meal) async {
    final updated = await showEditMealSheet(context, meal);
    if (updated != null && mounted) {
      await ref.read(nutritionProvider.notifier).updateMeal(updated);
    }
  }

  Future<void> _openLifestyleForSelectedDay(LifestyleEntry? existing) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LogLifestyleSheet(
        date: _selectedDay,
        existing: existing,
        onSave: (entry) =>
            ref.read(lifestyleProvider.notifier).saveEntry(entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final nutritionState = ref.watch(nutritionProvider);
    final workoutState = ref.watch(workoutProvider);
    final weightState = ref.watch(weightProvider);
    final lifestyleMap = ref.watch(lifestyleProvider);

    final dayMeals = nutritionState.meals
        .where((m) => isSameDay(m.date, _selectedDay))
        .toList();
    final dayWorkouts = workoutState.workouts
        .where((w) => isSameDay(w.date, _selectedDay))
        .toList();
    final dayWeights = weightState.entries
        .where((w) => isSameDay(w.date, _selectedDay))
        .toList();
    final dayLifestyle = lifestyleMap[DateHelpers.formatIsoDate(_selectedDay)];

    final showFood =
        _filter == _CalendarFilter.all || _filter == _CalendarFilter.food;
    final showWorkout =
        _filter == _CalendarFilter.all || _filter == _CalendarFilter.workout;
    final showWeight =
        _filter == _CalendarFilter.all || _filter == _CalendarFilter.weight;
    final showLifestyle =
        _filter == _CalendarFilter.all || _filter == _CalendarFilter.lifestyle;

    final visibleEmpty = (!showFood || dayMeals.isEmpty) &&
        (!showWorkout || dayWorkouts.isEmpty) &&
        (!showWeight || dayWeights.isEmpty) &&
        (!showLifestyle || dayLifestyle == null);

    return AppCard(
      title: 'Consolidated Log Calendar',
      icon: Icons.calendar_month_rounded,
      iconColor: AppColors.primaryDark,
      trailing: InkWell(
        onTap: () => setState(() {
          _calendarFormat = _calendarFormat == CalendarFormat.twoWeeks
              ? CalendarFormat.month
              : CalendarFormat.twoWeeks;
        }),
        child: Text(
          _calendarFormat == CalendarFormat.twoWeeks ? 'Month' : '2 weeks',
          style: textTheme.labelMedium?.copyWith(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TableCalendar<String>(
            firstDay: DateTime.now().subtract(const Duration(days: 365)),
            lastDay: DateTime.now().add(const Duration(days: 30)),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            availableCalendarFormats: const {
              CalendarFormat.month: 'Month',
              CalendarFormat.twoWeeks: '2 weeks',
            },
            selectedDayPredicate: (d) => isSameDay(d, _selectedDay),
            eventLoader: (day) => _markersForDay(
              day,
              nutritionState.meals,
              workoutState.workouts,
              weightState.entries,
              lifestyleMap,
            ),
            onDaySelected: (selected, focused) {
              setState(() {
                _selectedDay = selected;
                _focusedDay = focused;
              });
            },
            onFormatChanged: (fmt) => setState(() => _calendarFormat = fmt),
            daysOfWeekHeight: 24,
            rowHeight: 42,
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: textTheme.titleSmall!,
              headerPadding: const EdgeInsets.symmetric(vertical: 2),
            ),
            calendarStyle: CalendarStyle(
              todayDecoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              selectedDecoration: const BoxDecoration(
                color: AppColors.primaryDark,
                shape: BoxShape.circle,
              ),
              todayTextStyle: textTheme.bodyMedium!,
              selectedTextStyle: textTheme.bodyMedium!.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            calendarBuilders: CalendarBuilders<String>(
              markerBuilder: (context, day, events) {
                if (events.isEmpty) return null;
                return Positioned(
                  bottom: 3,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: events
                        .take(4)
                        .map(
                          (type) => Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: _colorForMarker(type),
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: const [
              _LegendDot(label: 'Food', color: _foodColor),
              _LegendDot(label: 'Workout', color: _workoutColor),
              _LegendDot(label: 'Weight', color: _weightColor),
              _LegendDot(label: 'Lifestyle', color: _lifestyleColor),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('All (${dayMeals.length + dayWorkouts.length + dayWeights.length + (dayLifestyle != null ? 1 : 0)})', _CalendarFilter.all),
                _filterChip('Food (${dayMeals.length})', _CalendarFilter.food),
                _filterChip('Workout (${dayWorkouts.length})', _CalendarFilter.workout),
                _filterChip('Weight (${dayWeights.length})', _CalendarFilter.weight),
                _filterChip('Lifestyle (${dayLifestyle != null ? 1 : 0})', _CalendarFilter.lifestyle),
              ],
            ),
          ),
          const Divider(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateHelpers.isToday(_selectedDay)
                    ? 'Today · ${DateHelpers.formatShortDate(_selectedDay)}'
                    : DateHelpers.formatDate(_selectedDay),
                style: textTheme.titleSmall,
              ),
              if (dayLifestyle == null)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _openLifestyleForSelectedDay(null),
                  icon: const Icon(Icons.spa_outlined, size: 16),
                  label: const Text('Log Lifestyle'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (visibleEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'No matching logs on ${DateHelpers.formatShortDate(_selectedDay)}.',
                style: textTheme.bodySmall,
              ),
            )
          else ...[
            if (showFood) ...dayMeals.map((m) => _buildFoodTile(context, m)),
            if (showWorkout)
              ...dayWorkouts.map((w) => _buildWorkoutTile(context, w)),
            if (showWeight)
              ...dayWeights.map((w) => _buildWeightTile(context, w)),
            if (showLifestyle && dayLifestyle != null)
              _buildLifestyleTile(context, dayLifestyle),
          ],
        ],
      ),
    );
  }

  Widget _filterChip(String label, _CalendarFilter value) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == value,
        selectedColor: AppColors.primaryLight.withValues(alpha: 0.55),
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }

  Widget _buildFoodTile(BuildContext context, MealEntry meal) {
    final textTheme = Theme.of(context).textTheme;
    final hasDetails = meal.items.isNotEmpty ||
        (meal.pcosNotes?.trim().isNotEmpty ?? false) ||
        (meal.suggestion?.trim().isNotEmpty ?? false);
    final isExpanded = hasDetails && _expandedMealIds.contains(meal.id);

    return _LogItemContainer(
      accentColor: _foodColor,
      onTap: hasDetails
          ? () => setState(() {
                if (isExpanded) {
                  _expandedMealIds.remove(meal.id);
                } else {
                  _expandedMealIds.add(meal.id);
                }
              })
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _CategoryTag(label: _cap(meal.mealType), color: _foodColor),
              const SizedBox(width: 6),
              Text(DateHelpers.formatTime(meal.date), style: textTheme.bodySmall),
              if (meal.isManuallyEdited) ...[
                const SizedBox(width: 4),
                Text('· Edited', style: textTheme.labelSmall),
              ],
              const Spacer(),
              Text(
                '${meal.totalCalories.round()} kcal',
                style: textTheme.titleSmall?.copyWith(color: AppColors.accentDark),
              ),
              if (hasDetails)
                Icon(
                  isExpanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: AppColors.textHint,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(meal.description, style: textTheme.bodyMedium),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'P: ${meal.protein.round()}g · C: ${meal.carbs.round()}g · F: ${meal.fat.round()}g · Fib: ${meal.fiber.round()}g',
                  style: textTheme.bodySmall,
                ),
              ),
              InkWell(
                onTap: () => _editMeal(meal),
                child: Text(
                  'Edit',
                  style: textTheme.bodySmall?.copyWith(
                    color: _foodColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: () async {
                  final ok = await showConfirmDeleteDialog(
                    context,
                    title: 'Remove meal log?',
                    message:
                        'Remove "${meal.description}" (${meal.totalCalories.round()} kcal)?',
                  );
                  if (ok) {
                    await ref.read(nutritionProvider.notifier).deleteMeal(meal.id);
                  }
                },
                child: Text(
                  'Remove',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.textHint),
                ),
              ),
            ],
          ),
          if (isExpanded) ...[
            const Divider(height: 16),
            ...meal.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.quantity.trim().isNotEmpty
                            ? '${item.name} (${item.quantity})'
                            : item.name,
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${item.calories.round()} kcal · P${item.protein.round()} C${item.carbs.round()} F${item.fat.round()} Fib${item.fiber.round()}',
                      style: textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
            if (meal.suggestion != null && meal.suggestion!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '💡 ${meal.suggestion}',
                  style: textTheme.bodySmall?.copyWith(
                    color: _foodColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildWorkoutTile(BuildContext context, Workout w) {
    final textTheme = Theme.of(context).textTheme;
    return _LogItemContainer(
      accentColor: _workoutColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _CategoryTag(label: 'Workout', color: _workoutColor),
              const SizedBox(width: 6),
              Text(DateHelpers.formatTime(w.date), style: textTheme.bodySmall),
              const Spacer(),
              Text(
                '${w.caloriesBurned.round()} kcal',
                style: textTheme.titleSmall?.copyWith(color: AppColors.accentDark),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_cap(w.type)} · ${w.durationMinutes} min · ${_cap(w.intensity)}',
            style: textTheme.bodyMedium,
          ),
          if (w.exercises.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              w.exercises.map((e) => e.name).join(', '),
              style: textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: () async {
                final ok = await showConfirmDeleteDialog(
                  context,
                  title: 'Remove workout log?',
                  message: 'Remove "${w.type}" (${w.durationMinutes} min)?',
                );
                if (ok) {
                  await ref.read(workoutProvider.notifier).deleteWorkout(w.id);
                }
              },
              child: Text(
                'Remove',
                style: textTheme.bodySmall?.copyWith(color: AppColors.textHint),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightTile(BuildContext context, WeightEntry entry) {
    final textTheme = Theme.of(context).textTheme;
    return _LogItemContainer(
      accentColor: _weightColor,
      child: Row(
        children: [
          const _CategoryTag(label: 'Weight', color: _weightColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${entry.weightKg.toStringAsFixed(1)} kg · ${DateHelpers.formatTime(entry.date)}',
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          InkWell(
            onTap: () async {
              final ok = await showConfirmDeleteDialog(
                context,
                title: 'Remove weight entry?',
                message:
                    'Remove ${entry.weightKg.toStringAsFixed(1)} kg logged on ${DateHelpers.formatDate(entry.date)}?',
              );
              if (ok) {
                await ref.read(weightProvider.notifier).deleteWeight(entry.id);
              }
            },
            child: Text(
              'Remove',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textHint),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLifestyleTile(BuildContext context, LifestyleEntry entry) {
    final textTheme = Theme.of(context).textTheme;
    final tags = <String>[
      'Sleep: ${_cap(entry.sleepQuality)}',
      'Stress: ${_cap(entry.stressLevel)}',
      'Alcohol: ${_cap(entry.alcohol)}',
      if (entry.cannabisUsed) 'Cannabis: Yes',
      if (entry.hadSex) 'Sex' else if (entry.hadOrgasm) 'Intimacy',
    ];

    return _LogItemContainer(
      accentColor: _lifestyleColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _CategoryTag(label: 'Lifestyle', color: _lifestyleColor),
              const Spacer(),
              InkWell(
                onTap: () => _openLifestyleForSelectedDay(entry),
                child: Text(
                  'Edit',
                  style: textTheme.bodySmall?.copyWith(
                    color: _lifestyleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: () async {
                  final ok = await showConfirmDeleteDialog(
                    context,
                    title: 'Remove lifestyle log?',
                    message:
                        'Remove lifestyle check-in for ${DateHelpers.formatDate(entry.date)}?',
                  );
                  if (ok) {
                    await ref
                        .read(lifestyleProvider.notifier)
                        .deleteEntry(entry.date);
                  }
                },
                child: Text(
                  'Remove',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.textHint),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(tags.join(' · '), style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _CategoryTag extends StatelessWidget {
  final String label;
  final Color color;

  const _CategoryTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _LogItemContainer extends StatelessWidget {
  final Color accentColor;
  final Widget child;
  final VoidCallback? onTap;

  const _LogItemContainer({
    required this.accentColor,
    required this.child,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: accentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accentColor, width: 3)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
