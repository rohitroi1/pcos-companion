import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/exercise_library.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/workout.dart';
import 'workout_provider.dart';

/// Modal bottom sheet to log a workout with live MET calorie burn preview.
class LogWorkoutSheet extends StatefulWidget {
  final WorkoutTemplate? template;
  final double weightKg;
  final Future<void> Function({
    required DateTime date,
    required String type,
    required int durationMinutes,
    required String intensity,
    required List<Exercise> exercises,
    String? notes,
  }) onSave;

  const LogWorkoutSheet({
    super.key,
    this.template,
    this.weightKg = 62.0,
    required this.onSave,
  });

  @override
  State<LogWorkoutSheet> createState() => _LogWorkoutSheetState();
}

class _LogWorkoutSheetState extends State<LogWorkoutSheet> {
  late DateTime _date;
  late String _type;
  late int _durationMinutes;
  late String _intensity;
  late List<Exercise> _exercises;
  final _notesController = TextEditingController();
  final _exerciseController = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now();
    _type = widget.template?.type ?? 'walking';
    _durationMinutes = widget.template?.durationMinutes ?? 30;
    _intensity = widget.template?.intensity ?? 'moderate';
    _exercises = List.of(widget.template?.exercises ?? const []);
  }

  @override
  void dispose() {
    _notesController.dispose();
    _exerciseController.dispose();
    super.dispose();
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  void _addExercise(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _exercises.add(Exercise(name: trimmed));
      _exerciseController.clear();
    });
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    await widget.onSave(
      date: _date,
      type: _type,
      durationMinutes: _durationMinutes,
      intensity: _intensity,
      exercises: _exercises,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final estimatedCalories = WorkoutNotifier.estimateCalories(
      type: _type,
      weightKg: widget.weightKg,
      durationMinutes: _durationMinutes,
      intensity: _intensity,
    );
    final suggestions = ExerciseLibrary.exercisesByType[_type] ?? const [];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.template != null
                      ? widget.template!.name
                      : 'Log Workout 💪',
                  style: textTheme.headlineSmall,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentLight.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '~${estimatedCalories.round()} kcal',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.accentDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date',
                  isDense: true,
                  suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                ),
                child: Text(DateHelpers.formatDate(_date)),
              ),
            ),
            const SizedBox(height: 18),

            // Workout Type
            Text('Workout Type', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppConstants.workoutTypes.map((type) {
                final selected = _type == type;
                return ChoiceChip(
                  label: Text(
                    type == 'hiit' ? 'HIIT' : _capitalize(type),
                  ),
                  selected: selected,
                  selectedColor: AppColors.primaryLight,
                  onSelected: (_) => setState(() => _type = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),

            // Duration
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Duration', style: textTheme.labelLarge),
                Text(
                  '$_durationMinutes min',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.accentDark,
                  ),
                ),
              ],
            ),
            Slider(
              value: _durationMinutes.toDouble(),
              min: 5,
              max: 120,
              divisions: 23,
              activeColor: AppColors.accent,
              onChanged: (v) => setState(() => _durationMinutes = v.round()),
            ),
            const SizedBox(height: 12),

            // Intensity
            Text('Intensity', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'light', label: Text('Light')),
                ButtonSegment(value: 'moderate', label: Text('Moderate')),
                ButtonSegment(value: 'intense', label: Text('Intense')),
              ],
              selected: {_intensity},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _intensity = v.first),
            ),
            const SizedBox(height: 18),

            // Exercises
            Text('What did you do? (optional)', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _exerciseController,
                    decoration: const InputDecoration(
                      hintText: 'Add exercise (e.g. Squats, Suryanamaskar)',
                    ),
                    onSubmitted: _addExercise,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _addExercise(_exerciseController.text),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: suggestions
                    .where((s) => !_exercises.any((e) => e.name == s))
                    .take(4)
                    .map(
                      (s) => ActionChip(
                        label: Text('+ $s', style: textTheme.bodySmall),
                        onPressed: () => _addExercise(s),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (_exercises.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _exercises.asMap().entries.map((entry) {
                  final ex = entry.value;
                  final detail = ex.sets != null && ex.reps != null
                      ? ' (${ex.sets}×${ex.reps})'
                      : ex.durationMinutes != null
                          ? ' (${ex.durationMinutes}m)'
                          : '';
                  return Chip(
                    label: Text('${ex.name}$detail'),
                    onDeleted: () =>
                        setState(() => _exercises.removeAt(entry.key)),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),

            // Notes
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'How did you feel? (optional)',
              ),
            ),
            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Workout'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
