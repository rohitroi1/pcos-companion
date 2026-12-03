import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import 'lifestyle_provider.dart';

/// Modal bottom sheet to log cycle-affecting lifestyle factors (sleep, stress, alcohol, cannabis).
class LogLifestyleSheet extends StatefulWidget {
  final DateTime date;
  final LifestyleEntry? existing;
  final Future<void> Function(LifestyleEntry entry) onSave;

  const LogLifestyleSheet({
    super.key,
    required this.date,
    this.existing,
    required this.onSave,
  });

  @override
  State<LogLifestyleSheet> createState() => _LogLifestyleSheetState();
}

class _LogLifestyleSheetState extends State<LogLifestyleSheet> {
  late DateTime _selectedDate;
  late String _sleep;
  late String _stress;
  late String _alcohol;
  late bool _cannabis;
  late bool _hadSex;
  late bool _hadOrgasm;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.date;
    _sleep = widget.existing?.sleepQuality ?? 'good';
    _stress = widget.existing?.stressLevel ?? 'low';
    _alcohol = widget.existing?.alcohol ?? 'none';
    _cannabis = widget.existing?.cannabisUsed ?? false;
    _hadSex = widget.existing?.hadSex ?? false;
    _hadOrgasm = widget.existing?.hadOrgasm ?? false;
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

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        LifestyleEntry(
          date: _selectedDate,
          sleepQuality: _sleep,
          stressLevel: _stress,
          alcohol: _alcohol,
          cannabisUsed: _cannabis,
          hadSex: _hadSex,
          hadOrgasm: _hadOrgasm,
        ),
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lifestyle check-in saved ✓')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not sync check-in: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
            Text('Lifestyle & Cycle Triggers', style: textTheme.headlineSmall),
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
                child: Text(DateHelpers.formatDate(_selectedDate)),
              ),
            ),
            const SizedBox(height: 18),

            Text('Sleep Quality', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'poor', label: Text('Poor (<6h)')),
                ButtonSegment(value: 'fair', label: Text('Fair')),
                ButtonSegment(value: 'good', label: Text('Good (7h+)')),
              ],
              selected: {_sleep},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _sleep = v.first),
            ),
            const SizedBox(height: 16),

            Text('Stress Level', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'low', label: Text('Low')),
                ButtonSegment(value: 'moderate', label: Text('Moderate')),
                ButtonSegment(value: 'high', label: Text('High')),
              ],
              selected: {_stress},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _stress = v.first),
            ),
            const SizedBox(height: 16),

            Text('Alcohol', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'none', label: Text('None')),
                ButtonSegment(value: 'light', label: Text('1–2 drinks')),
                ButtonSegment(value: 'heavy', label: Text('3+ drinks')),
              ],
              selected: {_alcohol},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _alcohol = v.first),
            ),
            const SizedBox(height: 14),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cannabis / Marijuana'),
              subtitle: const Text('Tracked privately to see effects on sleep & cycle'),
              activeThumbColor: AppColors.primaryDark,
              value: _cannabis,
              onChanged: (v) => setState(() => _cannabis = v),
            ),
            const SizedBox(height: 10),

            Text('Sex & Intimacy (Private)', style: textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              'Oxytocin & endorphins can lower cortisol, ease cramps, and support deeper sleep.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                FilterChip(
                  label: const Text('Sex'),
                  selected: _hadSex,
                  onSelected: (v) => setState(() {
                    _hadSex = v;
                    _hadOrgasm = v;
                  }),
                ),
                FilterChip(
                  label: const Text('Intimacy'),
                  selected: !_hadSex && _hadOrgasm,
                  onSelected: (v) => setState(() {
                    _hadSex = false;
                    _hadOrgasm = v;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Check-in'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
