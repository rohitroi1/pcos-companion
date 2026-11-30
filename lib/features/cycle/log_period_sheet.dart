import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/cycle_entry.dart';

/// Modal bottom sheet to log a new period or edit an existing [CycleEntry].
class LogPeriodSheet extends StatefulWidget {
  final CycleEntry? existingEntry;
  final DateTime initialDate;
  final Future<void> Function({
    String? existingId,
    required DateTime startDate,
    DateTime? endDate,
    required String flowIntensity,
    String? notes,
  }) onSave;

  const LogPeriodSheet({
    super.key,
    this.existingEntry,
    required this.initialDate,
    required this.onSave,
  });

  @override
  State<LogPeriodSheet> createState() => _LogPeriodSheetState();
}

class _LogPeriodSheetState extends State<LogPeriodSheet> {
  late DateTime _startDate;
  DateTime? _endDate;
  late bool _isOngoing;
  late String _flowIntensity;
  late TextEditingController _notesController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.existingEntry;
    _startDate = entry?.startDate ?? widget.initialDate;
    _endDate = entry?.endDate;
    _isOngoing = entry != null ? entry.endDate == null : false;
    _flowIntensity = entry?.flowIntensity ?? 'medium';
    _notesController = TextEditingController(text: entry?.notes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 4));
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate.add(const Duration(days: 4)),
      firstDate: _startDate,
      lastDate: DateTime.now().add(const Duration(days: 14)),
    );
    if (picked != null) {
      setState(() => _endDate = picked);
    }
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    await widget.onSave(
      existingId: widget.existingEntry?.id,
      startDate: _startDate,
      endDate: _isOngoing ? null : (_endDate ?? _startDate.add(const Duration(days: 4))),
      flowIntensity: _flowIntensity,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    );
    if (mounted) Navigator.pop(context);
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
              widget.existingEntry != null ? 'Edit Period Log' : 'Log Period 🌸',
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 18),

            // Start Date
            Text('Start Date', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickStartDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                ),
                child: Text(DateHelpers.formatDate(_startDate)),
              ),
            ),
            const SizedBox(height: 14),

            // Ongoing Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Period is still ongoing'),
              value: _isOngoing,
              onChanged: (v) => setState(() => _isOngoing = v),
            ),

            if (!_isOngoing) ...[
              Text('End Date', style: textTheme.labelLarge),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickEndDate,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                  ),
                  child: Text(
                    DateHelpers.formatDate(
                      _endDate ?? _startDate.add(const Duration(days: 4)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Flow Intensity
            Text('Flow Intensity', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppConstants.flowIntensities.map((flow) {
                final selected = _flowIntensity == flow;
                return ChoiceChip(
                  label: Text(_capitalize(flow)),
                  selected: selected,
                  selectedColor: AppColors.primaryLight,
                  onSelected: (_) => setState(() => _flowIntensity = flow),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Notes
            Text('Notes (optional)', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Any mood, energy, or comfort notes...',
              ),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Period Log'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
