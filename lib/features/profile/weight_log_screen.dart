import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import 'weight_provider.dart';

/// Weight Log screen emphasizing weekly moving average, with date picker and entry removal.
class WeightLogScreen extends ConsumerWidget {
  const WeightLogScreen({super.key});

  Future<void> _showLogWeightDialog(
    BuildContext context,
    WidgetRef ref,
    double currentWeight,
  ) async {
    final result = await showDialog<({double weight, DateTime date})>(
      context: context,
      builder: (ctx) => _LogWeightDialog(initialWeight: currentWeight),
    );
    if (result != null) {
      await ref
          .read(weightProvider.notifier)
          .logWeight(result.weight, date: result.date);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weightState = ref.watch(weightProvider);
    final textTheme = Theme.of(context).textTheme;
    final entries = weightState.entries;
    final avgs = weightState.movingAverages;

    final spots = List.generate(
      avgs.length,
      (i) => FlSpot(i.toDouble(), avgs[i]),
    );
    final rawSpots = List.generate(
      entries.length,
      (i) => FlSpot(i.toDouble(), entries[i].weightKg),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Weight Trend')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            _showLogWeightDialog(context, ref, weightState.latestWeight),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Weight'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Overall Weight Journey Summary
            AppCard(
              title: 'Weight Journey',
              icon: Icons.trending_down_rounded,
              iconColor: AppColors.secondaryDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${weightState.latestWeight.toStringAsFixed(1)} kg',
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(width: 12),
                      if (weightState.entries.length >= 2)
                        Text(
                          weightState.overallDelta <= 0
                              ? '${weightState.overallDelta.toStringAsFixed(1)} kg overall'
                              : '+${weightState.overallDelta.toStringAsFixed(1)} kg overall',
                          style: textTheme.labelLarge?.copyWith(
                            color: weightState.overallDelta <= 0
                                ? AppColors.secondaryDark
                                : AppColors.accentDark,
                          ),
                        ),
                    ],
                  ),
                  if (weightState.entries.length >= 2) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Since last check-in: ${weightState.lastCheckInDelta <= 0 ? '' : '+'}${weightState.lastCheckInDelta.toStringAsFixed(1)} kg',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    'Checking in once or twice a month is plenty — focus on your overall journey, not day-to-day fluctuations.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Smooth Curved Trend Chart
            if (spots.length >= 2)
              AppCard(
                title: 'Trend Chart',
                icon: Icons.show_chart_rounded,
                iconColor: AppColors.primaryDark,
                child: SizedBox(
                  height: 200,
                  child: LineChart(
                    LineChartData(
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: const FlTitlesData(
                        topTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      lineBarsData: [
                        // Subtle raw dots
                        LineChartBarData(
                          spots: rawSpots,
                          isCurved: false,
                          color: AppColors.primaryLight.withValues(alpha: 0.6),
                          barWidth: 1.5,
                          dotData: const FlDotData(show: true),
                        ),
                        // Smooth weekly moving average
                        LineChartBarData(
                          spots: spots,
                          isCurved: true,
                          color: AppColors.secondaryDark,
                          barWidth: 3.5,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(
                            show: true,
                            color: AppColors.secondaryLight.withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),

            Text('Recent Entries', style: textTheme.titleMedium),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              const AppCard(
                child: Text(
                  'No weight entries logged yet — tap "Log Weight" to add your first one.',
                ),
              )
            else
              ...entries.reversed.map((e) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            DateHelpers.formatDate(e.date),
                            style: textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          '${e.weightKg.toStringAsFixed(1)} kg',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: AppColors.textHint,
                          ),
                          tooltip: 'Remove entry',
                          onPressed: () async {
                            final confirmed = await showConfirmDeleteDialog(
                              context,
                              title: 'Remove weight entry?',
                              message:
                                  'Remove ${e.weightKg.toStringAsFixed(1)} kg logged on ${DateHelpers.formatDate(e.date)}?',
                            );
                            if (!confirmed) return;
                            await ref
                                .read(weightProvider.notifier)
                                .deleteWeight(e.id);
                          },
                        ),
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

class _LogWeightDialog extends StatefulWidget {
  final double initialWeight;

  const _LogWeightDialog({required this.initialWeight});

  @override
  State<_LogWeightDialog> createState() => _LogWeightDialogState();
}

class _LogWeightDialogState extends State<_LogWeightDialog> {
  late final TextEditingController _controller;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.initialWeight.toStringAsFixed(1));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _save() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed != null && parsed >= 25 && parsed <= 250) {
      Navigator.pop(context, (weight: parsed, date: _selectedDate));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Log Weight'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Weight',
              suffixText: 'kg',
            ),
            autofocus: true,
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(14),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Date',
                suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
              ),
              child: Text(DateHelpers.formatDate(_selectedDate)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
