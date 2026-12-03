import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/input_dialog.dart';
import '../../shared/widgets/progress_ring.dart';
import 'steps_provider.dart';

/// Phase 5: Steps, Multi-Month Calendar, Weekly Chart & Health Connect Sync screen.
class StepsScreen extends ConsumerStatefulWidget {
  const StepsScreen({super.key});

  @override
  ConsumerState<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends ConsumerState<StepsScreen> {
  DateTime _selectedDay = DateTime.now();
  DateTime _focusedDay = DateTime.now();
  CalendarFormat _calendarFormat = CalendarFormat.month;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(stepsProvider.notifier).autoSyncIfConnected(),
    );
  }

  DateTime _norm(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _showManualStepsDialog(
    BuildContext context,
    WidgetRef ref,
    int currentSteps, {
    DateTime? targetDate,
  }) async {
    final date = targetDate ?? DateTime.now();
    final isToday = DateHelpers.isToday(date);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => InputDialog(
        title: isToday
            ? "Update Today's Steps"
            : 'Update Steps (${DateHelpers.formatShortDate(date)})',
        initialValue: currentSteps.toString(),
        labelText: 'Steps',
        suffixText: 'steps',
        keyboardType: TextInputType.number,
      ),
    );
    final parsed = text != null ? int.tryParse(text) : null;
    if (parsed != null && parsed >= 0) {
      ref.read(stepsProvider.notifier).setStepsForDate(date, parsed);
    }
  }

  String _statusLabel(HealthSyncStatus status) {
    return switch (status) {
      HealthSyncStatus.connected => 'Synced',
      HealthSyncStatus.syncing => 'Syncing...',
      HealthSyncStatus.webManual => 'Manual (Web)',
      HealthSyncStatus.notConnected => 'Not Connected',
    };
  }

  @override
  Widget build(BuildContext context) {
    final stepsState = ref.watch(stepsProvider);
    final textTheme = Theme.of(context).textTheme;
    final sortedDays = stepsState.weeklySteps.keys.toList()..sort();
    final mergedHistory = <DateTime, int>{
      ...stepsState.weeklySteps,
      ...stepsState.historySteps,
    };
    final selectedKey = _norm(_selectedDay);
    final selectedSteps = DateHelpers.isToday(selectedKey)
        ? stepsState.todaySteps
        : (mergedHistory[selectedKey] ?? 0);
    final selectedCal = (selectedSteps * 0.04).round();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Steps & Health Sync'),
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(stepsProvider.notifier).syncFromHealthPlatform(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Daily Progress Ring Card
            AppCard(
              title: 'Today\'s Steps',
              icon: Icons.directions_walk_rounded,
              iconColor: AppColors.secondaryDark,
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _statusLabel(stepsState.status),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      ProgressRing(
                        progress: stepsState.progress,
                        size: 104,
                        strokeWidth: 10,
                        primaryColor: AppColors.secondaryDark,
                        secondaryColor: AppColors.secondary,
                        child: Text(
                          '${(stepsState.progress * 100).round()}%',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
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
                                  ? '${stepsState.remainingSteps} left for your ${stepsState.stepGoal} goal'
                                  : 'Daily goal reached! 🎉',
                              style: textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '~${stepsState.activeCalories.round()} active kcal',
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.accentDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (stepsState.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      stepsState.errorMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.accentDark,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: stepsState.status == HealthSyncStatus.syncing
                                ? null
                                : () => ref
                                    .read(stepsProvider.notifier)
                                    .connectAndSync(),
                            icon: const Icon(Icons.sync_rounded, size: 18),
                            label: Text(
                              stepsState.status == HealthSyncStatus.connected
                                  ? 'Sync Now'
                                  : 'Connect Health',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () => _showManualStepsDialog(
                            context,
                            ref,
                            stepsState.todaySteps,
                          ),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            side: const BorderSide(color: AppColors.secondary),
                          ),
                          child: const Text('Manual'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    stepsState.lastSyncedAt != null
                        ? 'Last synced ${DateHelpers.formatTime(stepsState.lastSyncedAt!)} · Auto-syncs every minute on phone and syncs to your account for Web.'
                        : 'Auto-syncs on app resume & every minute on phone, and syncs to your account for Web.',
                    style: textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Multi-Month Steps History Calendar
            AppCard(
              title: 'Step History Calendar',
              icon: Icons.calendar_month_rounded,
              iconColor: AppColors.secondaryDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TableCalendar<int>(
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
                    selectedDayPredicate: (day) =>
                        isSameDay(_selectedDay, day),
                    onDaySelected: (selected, focused) {
                      setState(() {
                        _selectedDay = selected;
                        _focusedDay = focused;
                      });
                    },
                    headerStyle: HeaderStyle(
                      titleCentered: true,
                      titleTextStyle: textTheme.titleSmall!,
                      formatButtonShowsNext: false,
                    ),
                    calendarBuilders: CalendarBuilders(
                      defaultBuilder: (context, day, focusedDay) {
                        final count = mergedHistory[_norm(day)] ?? 0;
                        if (count <= 0) return null;
                        final metGoal = count >= stepsState.stepGoal;
                        return Container(
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: metGoal
                                ? AppColors.secondaryDark
                                : AppColors.secondary.withValues(alpha: 0.28),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${day.day}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: metGoal
                                  ? Colors.white
                                  : AppColors.textPrimaryFor(
                                      Theme.of(context).brightness,
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                    calendarStyle: CalendarStyle(
                      outsideDaysVisible: false,
                      todayDecoration: BoxDecoration(
                        border: Border.all(color: AppColors.accent, width: 1.5),
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: textTheme.bodyMedium!,
                      selectedDecoration: const BoxDecoration(
                        color: AppColors.primaryDark,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateHelpers.isToday(_selectedDay)
                                  ? 'Today'
                                  : DateHelpers.formatDate(_selectedDay),
                              style: textTheme.labelLarge,
                            ),
                            Text(
                              '$selectedSteps steps · ~$selectedCal kcal burned',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showManualStepsDialog(
                          context,
                          ref,
                          selectedSteps,
                          targetDate: _selectedDay,
                        ),
                        child: const Text('Edit'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Weekly Steps Bar Chart
            AppCard(
              title: 'Past 7 Days',
              icon: Icons.bar_chart_rounded,
              iconColor: AppColors.secondaryDark,
              child: SizedBox(
                height: 190,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: _maxY(stepsState.weeklySteps.values, stepsState.stepGoal),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= sortedDays.length) {
                              return const SizedBox.shrink();
                            }
                            final label = DateFormat('E').format(sortedDays[idx]);
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                label.substring(0, 2),
                                style: textTheme.bodySmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(sortedDays.length, (i) {
                      final day = sortedDays[i];
                      final count = stepsState.weeklySteps[day] ?? 0;
                      final metGoal = count >= stepsState.stepGoal;
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: count.toDouble(),
                            width: 18,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                            color: metGoal
                                ? AppColors.secondaryDark
                                : AppColors.secondaryLight,
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Samsung Health & Health Connect Guide
            AppCard(
              title: 'Samsung Health & Google Health Sync',
              icon: Icons.health_and_safety_outlined,
              iconColor: AppColors.primaryDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. On Android 14+, Health Connect is built into Settings → Security & privacy → Privacy → Health Connect.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '2. To sync Samsung Health: open Samsung Health → Menu (☰) → Settings → Health Connect → turn on Steps & Active Calories.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '3. Tap "Connect Health" above and allow PCOS Companion to read steps.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  double _maxY(Iterable<int> values, int goal) {
    var maxVal = goal;
    for (final v in values) {
      if (v > maxVal) maxVal = v;
    }
    return (maxVal * 1.15).ceilToDouble();
  }
}
