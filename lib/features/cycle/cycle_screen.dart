import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/cycle_entry.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../../shared/widgets/app_card.dart';
import 'cycle_provider.dart';
import 'lifestyle_provider.dart';
import 'log_lifestyle_sheet.dart';
import 'log_period_sheet.dart';
import 'log_symptoms_sheet.dart';

/// Phase 2: Period & Cycle Tracker screen with PCOS-aware predictions.
class CycleScreen extends ConsumerStatefulWidget {
  const CycleScreen({super.key});

  @override
  ConsumerState<CycleScreen> createState() => _CycleScreenState();
}

class _CycleScreenState extends ConsumerState<CycleScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  Color _phaseColor(String phase) {
    return switch (phase.toLowerCase()) {
      'menstrual' => AppColors.phaseMenstrual,
      'follicular' => AppColors.phaseFollicular,
      'ovulatory' => AppColors.phaseOvulatory,
      _ => AppColors.phaseLuteal,
    };
  }

  void _openLogPeriod({CycleEntry? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => LogPeriodSheet(
        existingEntry: existing,
        initialDate: _selectedDay,
        onSave: ({
          existingId,
          required startDate,
          endDate,
          required flowIntensity,
          notes,
        }) {
          return ref.read(cycleProvider.notifier).logPeriod(
                existingId: existingId,
                startDate: startDate,
                endDate: endDate,
                flowIntensity: flowIntensity,
                notes: notes,
              );
        },
      ),
    );
  }

  void _openLogSymptoms(List<CycleEntry> entries) {
    final initialSymptoms =
        entries.isNotEmpty ? entries.first.symptoms : const <Symptom>[];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => LogSymptomsSheet(
        date: _selectedDay,
        initialSymptoms: initialSymptoms,
        onSave: (pickedDate, symptoms) {
          return ref.read(cycleProvider.notifier).logSymptoms(
                date: pickedDate,
                symptoms: symptoms,
              );
        },
      ),
    );
  }

  void _openLogLifestyle(LifestyleEntry? existing) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => LogLifestyleSheet(
        date: _selectedDay,
        existing: existing,
        onSave: (entry) => ref.read(lifestyleProvider.notifier).saveEntry(entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cycleState = ref.watch(cycleProvider);
    final lifestyleMap = ref.watch(lifestyleProvider);
    final selectedLifestyle =
        lifestyleMap[DateHelpers.formatIsoDate(_selectedDay)];
    final prediction = cycleState.prediction;
    final entries = cycleState.entries;
    final insight = CyclePredictor.insightForPhase(prediction.currentPhase);
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final phaseColor = _phaseColor(prediction.currentPhase);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cycle Tracker'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Current Cycle Phase + PCOS Tips Card
            AppCard(
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        phaseColor.withValues(alpha: 0.28),
                        AppColors.surfaceDark,
                      ]
                    : [
                        phaseColor.withValues(alpha: 0.22),
                        Colors.white,
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: phaseColor.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          prediction.currentCycleDay != null
                              ? 'Cycle Day ${prediction.currentCycleDay} · ${insight.title}'
                              : insight.title,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _TipRow(
                    icon: Icons.mood_rounded,
                    label: 'Mood Outlook',
                    text: insight.moodTip,
                  ),
                  const SizedBox(height: 10),
                  _TipRow(
                    icon: Icons.fitness_center_rounded,
                    label: 'Movement',
                    text: insight.workoutTip,
                  ),
                  const SizedBox(height: 10),
                  _TipRow(
                    icon: Icons.restaurant_rounded,
                    label: 'Nutrition',
                    text: insight.nutritionTip,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Quick Actions
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => _openLogPeriod(),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      icon: const Icon(Icons.water_drop_outlined, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Log Period', maxLines: 1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () => _openLogSymptoms(entries),
                      icon: const Icon(Icons.mood_outlined, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Log Symptoms', maxLines: 1),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        side: const BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Ask PCOS AI + Daily Lifestyle Check-in Row
            Row(
              children: [
                Expanded(
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => context.push('/pcos-chat'),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.primaryDark,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Ask PCOS AI', style: textTheme.labelLarge),
                              Text(
                                'Q&A & tips',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => _openLogLifestyle(selectedLifestyle),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.spa_outlined,
                          color: AppColors.secondaryDark,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Lifestyle Log',
                                style: textTheme.labelLarge,
                              ),
                              Text(
                                selectedLifestyle == null
                                    ? 'Sleep, stress...'
                                    : 'Logged ✓',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Next Period Prediction Card
            if (prediction.predictedStartMin != null &&
                prediction.predictedStartMax != null)
              AppCard(
                title: 'Next Period Window',
                icon: Icons.auto_awesome_rounded,
                iconColor: AppColors.primaryDark,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Avg ${prediction.averageCycleLength}d',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${DateHelpers.formatShortDate(prediction.predictedStartMin!)} – ${DateHelpers.formatShortDate(prediction.predictedStartMax!)}',
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      prediction.isIrregular
                          ? 'Adjusted with a ±${prediction.variabilityDays}-day window to account for PCOS cycle variation.'
                          : 'Estimated from your recent cycles (±${prediction.variabilityDays}-day window).',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),

            // Calendar View
            AppCard(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
              child: Column(
                children: [
                  TableCalendar<void>(
                    firstDay: DateTime.now().subtract(const Duration(days: 365)),
                    lastDay: DateTime.now().add(const Duration(days: 180)),
                    focusedDay: _focusedDay,
                    daysOfWeekHeight: 28,
                    rowHeight: 46,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    headerStyle: HeaderStyle(
                      formatButtonVisible: false,
                      titleCentered: true,
                      titleTextStyle: textTheme.titleMedium!,
                    ),
                    daysOfWeekStyle: DaysOfWeekStyle(
                      weekdayStyle: textTheme.labelSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      weekendStyle: textTheme.labelSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    calendarStyle: const CalendarStyle(
                      outsideDaysVisible: false,
                      cellMargin: EdgeInsets.all(3),
                    ),
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = selectedDay;
                        _focusedDay = focusedDay;
                      });
                    },
                    calendarBuilders: CalendarBuilders(
                      defaultBuilder: (context, day, focusedDay) {
                        final phase = CyclePredictor.phaseForDate(
                          day,
                          entries,
                          prediction,
                        );
                        if (phase == null) return null;
                        final textColor = AppColors.textPrimaryFor(
                          Theme.of(context).brightness,
                        );
                        return switch (phase) {
                          'menstrual' => _DayPill(
                              day: day.day,
                              bgColor: AppColors.phaseMenstrual,
                              textColor: Colors.white,
                              isBold: true,
                            ),
                          'predicted' => _DayPill(
                              day: day.day,
                              bgColor:
                                  AppColors.primaryLight.withValues(alpha: 0.65),
                              borderColor: AppColors.primaryDark,
                              textColor: textColor,
                              isBold: true,
                            ),
                          'follicular' => _DayPill(
                              day: day.day,
                              bgColor: AppColors.phaseFollicular
                                  .withValues(alpha: 0.25),
                              textColor: textColor,
                            ),
                          'ovulatory' => _DayPill(
                              day: day.day,
                              bgColor: AppColors.phaseOvulatory
                                  .withValues(alpha: 0.35),
                              borderColor: AppColors.phaseOvulatory,
                              textColor: textColor,
                              isBold: true,
                            ),
                          _ => _DayPill(
                              day: day.day,
                              bgColor:
                                  AppColors.phaseLuteal.withValues(alpha: 0.26),
                              textColor: textColor,
                            ),
                        };
                      },
                      todayBuilder: (context, day, focusedDay) {
                        final phase = CyclePredictor.phaseForDate(
                          day,
                          entries,
                          prediction,
                        );
                        final textColor = AppColors.textPrimaryFor(
                          Theme.of(context).brightness,
                        );
                        final bg = switch (phase) {
                          'menstrual' => AppColors.phaseMenstrual,
                          'predicted' =>
                            AppColors.primaryLight.withValues(alpha: 0.65),
                          'follicular' =>
                            AppColors.phaseFollicular.withValues(alpha: 0.25),
                          'ovulatory' =>
                            AppColors.phaseOvulatory.withValues(alpha: 0.35),
                          'luteal' =>
                            AppColors.phaseLuteal.withValues(alpha: 0.26),
                          _ => Colors.transparent,
                        };
                        return _DayPill(
                          day: day.day,
                          bgColor: bg,
                          borderColor: AppColors.accent,
                          textColor:
                              phase == 'menstrual' ? Colors.white : textColor,
                          isBold: true,
                        );
                      },
                      selectedBuilder: (context, day, focusedDay) {
                        return _DayPill(
                          day: day.day,
                          bgColor: AppColors.primaryDark,
                          textColor: Colors.white,
                          isBold: true,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      const _LegendItem(
                        color: AppColors.phaseMenstrual,
                        label: 'Period',
                      ),
                      const _LegendItem(
                        color: AppColors.primaryLight,
                        label: 'Predicted',
                        isOutlined: true,
                      ),
                      _LegendItem(
                        color: AppColors.phaseFollicular.withValues(alpha: 0.55),
                        label: 'Follicular',
                      ),
                      _LegendItem(
                        color: AppColors.phaseOvulatory.withValues(alpha: 0.7),
                        label: 'Ovulatory',
                      ),
                      _LegendItem(
                        color: AppColors.phaseLuteal.withValues(alpha: 0.6),
                        label: 'Luteal',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Recent Cycle History
            Text('Recent Cycles', style: textTheme.titleMedium),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              const AppCard(
                child: Text(
                  'No cycles logged yet — tap "Log Period" above to start tracking.',
                ),
              )
            else
              ...entries.map((entry) {
                final duration = entry.endDate != null
                    ? DateHelpers.daysBetween(entry.startDate, entry.endDate!) + 1
                    : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(16),
                    onTap: () => _openLogPeriod(existing: entry),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              entry.endDate != null
                                  ? '${DateHelpers.formatShortDate(entry.startDate)} – ${DateHelpers.formatShortDate(entry.endDate!)}'
                                  : '${DateHelpers.formatShortDate(entry.startDate)} (Ongoing)',
                              style: textTheme.titleMedium,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                duration != null
                                    ? '$duration days · ${entry.flowIntensity}'
                                    : entry.flowIntensity,
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (entry.symptoms.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: entry.symptoms.map((s) {
                              return Chip(
                                label: Text(
                                  s.type.replaceAll('_', ' '),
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

class _TipRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String text;

  const _TipRow({
    required this.icon,
    required this.label,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primaryDark),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: textTheme.bodyMedium,
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DayPill extends StatelessWidget {
  final int day;
  final Color bgColor;
  final Color? borderColor;
  final Color textColor;
  final bool isBold;

  const _DayPill({
    required this.day,
    required this.bgColor,
    this.borderColor,
    required this.textColor,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(3),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1.5)
            : null,
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$day',
          style: TextStyle(
            fontSize: 14,
            color: textColor,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool isOutlined;

  const _LegendItem({
    required this.color,
    required this.label,
    this.isOutlined = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: isOutlined ? color.withValues(alpha: 0.25) : color,
            shape: BoxShape.circle,
            border: isOutlined
                ? Border.all(color: AppColors.primary, width: 1.5)
                : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
