import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/cycle_entry.dart';

/// Modal bottom sheet to log multi-select PCOS symptoms with 1-3 severity.
class LogSymptomsSheet extends StatefulWidget {
  final DateTime date;
  final List<Symptom> initialSymptoms;
  final Future<void> Function(DateTime date, List<Symptom> symptoms) onSave;

  const LogSymptomsSheet({
    super.key,
    required this.date,
    this.initialSymptoms = const [],
    required this.onSave,
  });

  @override
  State<LogSymptomsSheet> createState() => _LogSymptomsSheetState();
}

class _LogSymptomsSheetState extends State<LogSymptomsSheet> {
  late DateTime _selectedDate;
  late Map<String, int> _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.date;
    _selected = {
      for (final s in widget.initialSymptoms) s.type: s.severity,
    };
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

  String _formatSymptomLabel(String raw) {
    return raw
        .split('_')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  String _severityLabel(int severity) {
    return switch (severity) {
      1 => 'Mild',
      2 => 'Moderate',
      _ => 'Severe',
    };
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    final list = _selected.entries
        .map((e) => Symptom(type: e.key, severity: e.value))
        .toList();
    await widget.onSave(_selectedDate, list);
    if (mounted) Navigator.pop(context);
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
            Text(
              'How are you feeling?',
              style: textTheme.headlineSmall,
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
                child: Text(DateHelpers.formatDate(_selectedDate)),
              ),
            ),
            const SizedBox(height: 18),

            // Multi-select symptoms
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppConstants.symptomTypes.map((type) {
                final isSelected = _selected.containsKey(type);
                return FilterChip(
                  label: Text(_formatSymptomLabel(type)),
                  selected: isSelected,
                  selectedColor: AppColors.primaryLight,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selected[type] = 1;
                      } else {
                        _selected.remove(type);
                      }
                    });
                  },
                );
              }).toList(),
            ),

            if (_selected.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Severity', style: textTheme.labelLarge),
              const SizedBox(height: 8),
              ..._selected.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formatSymptomLabel(entry.key),
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 1, label: Text('Mild')),
                          ButtonSegment(value: 2, label: Text('Mod')),
                          ButtonSegment(value: 3, label: Text('High')),
                        ],
                        selected: {entry.value},
                        showSelectedIcon: false,
                        onSelectionChanged: (values) {
                          setState(() => _selected[entry.key] = values.first);
                        },
                      ),
                    ],
                  ),
                );
              }),
            ] else ...[
              const SizedBox(height: 16),
              Text(
                'Tap any symptoms above to log them — or save empty if you feel great!',
                style: textTheme.bodySmall,
              ),
            ],

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : _selected.isEmpty
                          ? 'Save (No Symptoms)'
                          : 'Save ${_selected.length} ${_selected.length == 1 ? 'Symptom' : 'Symptoms'} (${_selected.values.map(_severityLabel).first})',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
