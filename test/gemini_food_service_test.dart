import 'package:flutter_test/flutter_test.dart';

import 'package:pcos_companion/data/gemini/gemini_food_service.dart';
import 'package:pcos_companion/domain/models/meal_entry.dart';
import 'package:pcos_companion/features/nutrition/nutrition_provider.dart';

void main() {
  group('GeminiFoodService', () {
    test('parseResponse parses clean JSON and markdown-wrapped JSON', () {
      const wrappedJson = '''
```json
{
  "items": [
    { "name": "Roti", "quantity": "2 pieces", "calories": 240, "protein": 8, "carbs": 50, "fat": 4 }
  ],
  "totalCalories": 240,
  "totalProtein": 8,
  "totalCarbs": 50,
  "totalFat": 4,
  "totalFiber": 4,
  "glycemicIndex": "medium",
  "pcosNotes": "Pair with dal or paneer for extra protein.",
  "flags": [],
  "suggestion": "Try jowar or bajra roti for a lower GI."
}
```
''';

      final parsed = GeminiFoodService.parseResponse(wrappedJson);
      expect(parsed.items.length, 1);
      expect(parsed.items.first.name, 'Roti');
      expect(parsed.totalCalories, 240);
      expect(parsed.glycemicIndex, 'medium');
      expect(parsed.suggestion, isNotNull);
    });
  });

  group('NutritionNotifier', () {
    test('calculateTodayTotals sums only today meals', () {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));
      final meals = [
        MealEntry(
          id: '1',
          userId: 'u1',
          date: now,
          mealType: 'lunch',
          description: 'Dal rice',
          totalCalories: 400,
          protein: 15,
          carbs: 65,
          fat: 8,
          fiber: 6,
          createdAt: now,
        ),
        MealEntry(
          id: '2',
          userId: 'u1',
          date: yesterday,
          mealType: 'dinner',
          description: 'Pasta',
          totalCalories: 500,
          protein: 14,
          carbs: 70,
          fat: 18,
          createdAt: yesterday,
        ),
      ];

      final totals = NutritionNotifier.calculateTodayTotals(meals);
      expect(totals.calories, 400);
      expect(totals.protein, 15);
      expect(totals.fiber, 6);
    });

    test('inferMealType maps time of day to breakfast, lunch, snack, dinner', () {
      expect(NutritionNotifier.inferMealType(DateTime(2026, 11, 30, 8, 30)), 'breakfast');
      expect(NutritionNotifier.inferMealType(DateTime(2026, 11, 30, 13, 0)), 'lunch');
      expect(NutritionNotifier.inferMealType(DateTime(2026, 11, 30, 17, 0)), 'snack');
      expect(NutritionNotifier.inferMealType(DateTime(2026, 11, 30, 20, 30)), 'dinner');
    });

    test('resolveMealType honors explicit meal keywords over time of day', () {
      final afternoon = DateTime(2026, 11, 30, 15, 0);
      expect(
        NutritionNotifier.resolveMealType('2 moong chillas for breakfast', afternoon),
        'breakfast',
      );
      expect(
        NutritionNotifier.resolveMealType('had dal khichdi for dinner', afternoon),
        'dinner',
      );
      expect(
        NutritionNotifier.resolveMealType('2 rotis and palak paneer', afternoon),
        'lunch',
      );
    });
  });
}
