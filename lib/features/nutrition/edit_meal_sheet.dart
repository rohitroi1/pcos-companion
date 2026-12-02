import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/models/meal_entry.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';

/// Opens a modal bottom sheet to manually edit a logged [MealEntry] and its items.
Future<MealEntry?> showEditMealSheet(BuildContext context, MealEntry meal) {
  return showModalBottomSheet<MealEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _EditMealSheet(meal: meal),
  );
}

class _ItemControllers {
  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController calories;
  final TextEditingController protein;
  final TextEditingController carbs;
  final TextEditingController fat;
  final TextEditingController fiber;

  _ItemControllers(FoodItem item)
      : name = TextEditingController(text: item.name),
        quantity = TextEditingController(text: item.quantity),
        calories = TextEditingController(text: item.calories.round().toString()),
        protein = TextEditingController(text: item.protein.round().toString()),
        carbs = TextEditingController(text: item.carbs.round().toString()),
        fat = TextEditingController(text: item.fat.round().toString()),
        fiber = TextEditingController(text: item.fiber.round().toString());

  FoodItem toFoodItem() => FoodItem(
        name: name.text.trim().isEmpty ? 'Food item' : name.text.trim(),
        quantity: quantity.text.trim(),
        calories: double.tryParse(calories.text.trim()) ?? 0.0,
        protein: double.tryParse(protein.text.trim()) ?? 0.0,
        carbs: double.tryParse(carbs.text.trim()) ?? 0.0,
        fat: double.tryParse(fat.text.trim()) ?? 0.0,
        fiber: double.tryParse(fiber.text.trim()) ?? 0.0,
      );

  void dispose() {
    name.dispose();
    quantity.dispose();
    calories.dispose();
    protein.dispose();
    carbs.dispose();
    fat.dispose();
    fiber.dispose();
  }
}

class _EditMealSheet extends StatefulWidget {
  final MealEntry meal;

  const _EditMealSheet({required this.meal});

  @override
  State<_EditMealSheet> createState() => _EditMealSheetState();
}

class _EditMealSheetState extends State<_EditMealSheet> {
  static const List<String> _mealTypes = [
    'breakfast',
    'lunch',
    'snack',
    'dinner',
  ];

  late final TextEditingController _descCtrl;
  late final TextEditingController _calCtrl;
  late final TextEditingController _protCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _suggestionCtrl;
  late String _mealType;
  late final List<_ItemControllers> _itemCtrls;

  @override
  void initState() {
    super.initState();
    final m = widget.meal;
    _descCtrl = TextEditingController(text: m.description);
    _calCtrl = TextEditingController(text: m.totalCalories.round().toString());
    _protCtrl = TextEditingController(text: m.protein.round().toString());
    _carbsCtrl = TextEditingController(text: m.carbs.round().toString());
    _fatCtrl = TextEditingController(text: m.fat.round().toString());
    _fiberCtrl = TextEditingController(text: m.fiber.round().toString());
    _suggestionCtrl = TextEditingController(text: m.suggestion ?? '');
    _mealType = _mealTypes.contains(m.mealType) ? m.mealType : 'lunch';
    _itemCtrls = m.items.map(_ItemControllers.new).toList();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _calCtrl.dispose();
    _protCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    _suggestionCtrl.dispose();
    for (final c in _itemCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncTotalsFromItems() {
    if (_itemCtrls.isEmpty) return;
    final items = _itemCtrls.map((c) => c.toFoodItem()).toList();
    final cal = items.fold<double>(0, (s, i) => s + i.calories);
    final prot = items.fold<double>(0, (s, i) => s + i.protein);
    final carbs = items.fold<double>(0, (s, i) => s + i.carbs);
    final fat = items.fold<double>(0, (s, i) => s + i.fat);
    final fiber = items.fold<double>(0, (s, i) => s + i.fiber);
    setState(() {
      _calCtrl.text = cal.round().toString();
      _protCtrl.text = prot.round().toString();
      _carbsCtrl.text = carbs.round().toString();
      _fatCtrl.text = fat.round().toString();
      _fiberCtrl.text = fiber.round().toString();
    });
  }

  void _addItem() {
    setState(() {
      _itemCtrls.add(
        _ItemControllers(
          const FoodItem(
            name: '',
            quantity: '1 serving',
            calories: 0,
            protein: 0,
            carbs: 0,
            fat: 0,
            fiber: 0,
          ),
        ),
      );
    });
  }

  Future<void> _removeItem(int index) async {
    final itemName = _itemCtrls[index].name.text.trim();
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Remove food item?',
      message: itemName.isNotEmpty
          ? 'Remove "$itemName" from this meal?'
          : 'Remove this food item from the meal?',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      final removed = _itemCtrls.removeAt(index);
      removed.dispose();
    });
    _syncTotalsFromItems();
  }

  void _save() {
    final items = _itemCtrls.map((c) => c.toFoodItem()).toList();
    final hasItems = items.isNotEmpty;
    final cal = hasItems
        ? items.fold<double>(0, (s, i) => s + i.calories)
        : (double.tryParse(_calCtrl.text.trim()) ?? widget.meal.totalCalories);
    final prot = hasItems
        ? items.fold<double>(0, (s, i) => s + i.protein)
        : (double.tryParse(_protCtrl.text.trim()) ?? widget.meal.protein);
    final carbs = hasItems
        ? items.fold<double>(0, (s, i) => s + i.carbs)
        : (double.tryParse(_carbsCtrl.text.trim()) ?? widget.meal.carbs);
    final fat = hasItems
        ? items.fold<double>(0, (s, i) => s + i.fat)
        : (double.tryParse(_fatCtrl.text.trim()) ?? widget.meal.fat);
    final fiber = hasItems
        ? items.fold<double>(0, (s, i) => s + i.fiber)
        : (double.tryParse(_fiberCtrl.text.trim()) ?? widget.meal.fiber);

    final desc = _descCtrl.text.trim().isNotEmpty
        ? _descCtrl.text.trim()
        : (hasItems
            ? items.map((i) => i.name).join(', ')
            : widget.meal.description);
    final sugg = _suggestionCtrl.text.trim();

    Navigator.pop(
      context,
      widget.meal.copyWith(
        description: desc,
        mealType: _mealType,
        totalCalories: cal,
        protein: prot,
        carbs: carbs,
        fat: fat,
        fiber: fiber,
        items: items,
        suggestion: sugg.isEmpty ? null : sugg,
        isManuallyEdited: true,
      ),
    );
  }

  Widget _numField(
    TextEditingController ctrl,
    String label, {
    bool readOnly = false,
  }) {
    return TextField(
      controller: ctrl,
      readOnly: readOnly,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: readOnly ? null : (_) => _syncTotalsFromItems(),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Edit Meal Log', style: textTheme.titleLarge),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Meal description',
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: _mealTypes.map((type) {
                final label = type[0].toUpperCase() + type.substring(1);
                return ChoiceChip(
                  label: Text(label),
                  selected: _mealType == type,
                  selectedColor: AppColors.secondaryLight,
                  onSelected: (_) => setState(() => _mealType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Food Items Split', style: textTheme.titleMedium),
                TextButton.icon(
                  onPressed: _addItem,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add item'),
                ),
              ],
            ),
            if (_itemCtrls.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'No itemized split yet. Tap "Add item" to break down individual foods, or edit totals below.',
                  style: textTheme.bodySmall,
                ),
              )
            else
              ...List.generate(_itemCtrls.length, (idx) {
                final c = _itemCtrls[idx];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.divider.withValues(alpha: 0.8),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: c.name,
                              decoration: const InputDecoration(
                                labelText: 'Item name',
                                isDense: true,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: AppColors.error,
                            ),
                            tooltip: 'Remove item',
                            onPressed: () => _removeItem(idx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: c.quantity,
                        decoration: const InputDecoration(
                          labelText: 'Portion / quantity (e.g. 2 rotis ~60g)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _numField(c.calories, 'kcal')),
                          const SizedBox(width: 6),
                          Expanded(child: _numField(c.protein, 'P (g)')),
                          const SizedBox(width: 6),
                          Expanded(child: _numField(c.carbs, 'C (g)')),
                          const SizedBox(width: 6),
                          Expanded(child: _numField(c.fat, 'F (g)')),
                          const SizedBox(width: 6),
                          Expanded(child: _numField(c.fiber, 'Fib (g)')),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 4),
            Text(
              _itemCtrls.isEmpty
                  ? 'Meal Totals'
                  : 'Meal Totals (auto-summed from items)',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _numField(
                    _calCtrl,
                    'kcal',
                    readOnly: _itemCtrls.isNotEmpty,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _numField(
                    _protCtrl,
                    'P (g)',
                    readOnly: _itemCtrls.isNotEmpty,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _numField(
                    _carbsCtrl,
                    'C (g)',
                    readOnly: _itemCtrls.isNotEmpty,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _numField(
                    _fatCtrl,
                    'F (g)',
                    readOnly: _itemCtrls.isNotEmpty,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _numField(
                    _fiberCtrl,
                    'Fib (g)',
                    readOnly: _itemCtrls.isNotEmpty,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _suggestionCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'AI Suggestion / Note (optional)',
                isDense: true,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
