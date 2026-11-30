import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/cycle_entry.dart';
import '../../features/cycle/cycle_provider.dart';
import '../../features/cycle/lifestyle_provider.dart';
import '../../features/cycle/log_lifestyle_sheet.dart';
import '../../features/cycle/log_period_sheet.dart';
import '../../features/cycle/log_symptoms_sheet.dart';
import '../../features/profile/user_profile_provider.dart';
import '../../features/profile/weight_provider.dart';
import '../../features/steps/steps_provider.dart';
import '../../features/workout/log_workout_sheet.dart';
import '../../features/workout/workout_provider.dart';
import 'input_dialog.dart';

/// Unified 1-tap logging actions usable from both the Dashboard Quick Log grid
/// and the Quick Log bottom sheet.
abstract final class QuickLogActions {
  static void openFood(BuildContext context) {
    context.go('/nutrition');
  }

  static void openWorkout(BuildContext context, WidgetRef ref) {
    final weightKg = ref.read(userProfileProvider).valueOrNull?.weightKg ?? 62.0;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LogWorkoutSheet(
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

  static void openLifestyle(BuildContext context, WidgetRef ref) {
    final today = DateTime.now();
    final existing =
        ref.read(lifestyleProvider)[DateHelpers.formatIsoDate(today)];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LogLifestyleSheet(
        date: today,
        existing: existing,
        onSave: (entry) => ref.read(lifestyleProvider.notifier).saveEntry(entry),
      ),
    );
  }

  static void openPeriod(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LogPeriodSheet(
        initialDate: DateTime.now(),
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

  static void openSymptoms(BuildContext context, WidgetRef ref) {
    final entries = ref.read(cycleProvider).entries;
    final initial =
        entries.isNotEmpty ? entries.first.symptoms : const <Symptom>[];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LogSymptomsSheet(
        date: DateTime.now(),
        initialSymptoms: List.of(initial),
        onSave: (pickedDate, symptoms) {
          return ref.read(cycleProvider.notifier).logSymptoms(
                date: pickedDate,
                symptoms: symptoms,
              );
        },
      ),
    );
  }

  static Future<void> openWeight(BuildContext context, WidgetRef ref) async {
    final latest = ref.read(weightProvider).latestWeight;
    final result = await showDialog<({double weight, DateTime date})>(
      context: context,
      builder: (_) => _QuickWeightDialog(initialWeight: latest),
    );
    if (result != null) {
      await ref
          .read(weightProvider.notifier)
          .logWeight(result.weight, date: result.date);
    }
  }

  static Future<void> openSteps(BuildContext context, WidgetRef ref) async {
    final current = ref.read(stepsProvider).todaySteps;
    final text = await showDialog<String>(
      context: context,
      builder: (_) => InputDialog(
        title: "Update Today's Steps",
        initialValue: current.toString(),
        labelText: 'Steps today',
        suffixText: 'steps',
        keyboardType: TextInputType.number,
      ),
    );
    final parsed = text != null ? int.tryParse(text) : null;
    if (parsed != null && parsed >= 0) {
      ref.read(stepsProvider.notifier).setManualSteps(parsed);
    }
  }
}

/// Friendly 1-tap bottom sheet listing everything she can log in one place.
class QuickLogSheet extends ConsumerWidget {
  const QuickLogSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What would you like to log? 🌸', style: textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Everything in one place — pick any item below.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [
              _QuickTile(
                icon: Icons.auto_awesome_rounded,
                label: 'Food',
                color: AppColors.secondaryDark,
                onTap: () {
                  Navigator.pop(context);
                  QuickLogActions.openFood(context);
                },
              ),
              _QuickTile(
                icon: Icons.fitness_center_rounded,
                label: 'Workout',
                color: AppColors.accent,
                onTap: () {
                  Navigator.pop(context);
                  QuickLogActions.openWorkout(context, ref);
                },
              ),
              _QuickTile(
                icon: Icons.spa_outlined,
                label: 'Sleep &\nLifestyle',
                color: AppColors.secondaryDark,
                onTap: () {
                  Navigator.pop(context);
                  QuickLogActions.openLifestyle(context, ref);
                },
              ),
              _QuickTile(
                icon: Icons.water_drop_outlined,
                label: 'Period',
                color: AppColors.primaryDark,
                onTap: () {
                  Navigator.pop(context);
                  QuickLogActions.openPeriod(context, ref);
                },
              ),
              _QuickTile(
                icon: Icons.mood_outlined,
                label: 'Symptoms',
                color: AppColors.primaryDark,
                onTap: () {
                  Navigator.pop(context);
                  QuickLogActions.openSymptoms(context, ref);
                },
              ),
              _QuickTile(
                icon: Icons.monitor_weight_outlined,
                label: 'Weight',
                color: AppColors.accentDark,
                onTap: () {
                  Navigator.pop(context);
                  QuickLogActions.openWeight(context, ref);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.surfaceDark : AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _QuickWeightDialog extends StatefulWidget {
  final double initialWeight;

  const _QuickWeightDialog({required this.initialWeight});

  @override
  State<_QuickWeightDialog> createState() => _QuickWeightDialogState();
}

class _QuickWeightDialogState extends State<_QuickWeightDialog> {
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
