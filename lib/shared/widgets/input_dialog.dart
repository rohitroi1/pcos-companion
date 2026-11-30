import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Dialog for editing a single text or numeric value, with optional suggested value pill.
///
/// Owns its [TextEditingController] lifecycle so disposal happens after the
/// dialog's closing animation finishes.
class InputDialog extends StatefulWidget {
  final String title;
  final String initialValue;
  final String? labelText;
  final String? suffixText;
  final String? helperText;
  final String? suggestedValue;
  final TextInputType keyboardType;

  const InputDialog({
    super.key,
    required this.title,
    required this.initialValue,
    this.labelText,
    this.suffixText,
    this.helperText,
    this.suggestedValue,
    this.keyboardType = TextInputType.text,
  });

  @override
  State<InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<InputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            keyboardType: widget.keyboardType,
            decoration: InputDecoration(
              labelText: widget.labelText,
              suffixText: widget.suffixText,
            ),
            autofocus: true,
            onSubmitted: (value) => Navigator.pop(context, value.trim()),
          ),
          if (widget.helperText != null) ...[
            const SizedBox(height: 10),
            Text(widget.helperText!, style: textTheme.bodySmall),
          ],
          if (widget.suggestedValue != null) ...[
            const SizedBox(height: 8),
            ActionChip(
              avatar: const Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppColors.primaryDark,
              ),
              label: Text(
                'Use suggested: ${widget.suggestedValue}${widget.suffixText != null ? ' ${widget.suffixText}' : ''}',
              ),
              onPressed: () {
                _controller.text = widget.suggestedValue!;
              },
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
