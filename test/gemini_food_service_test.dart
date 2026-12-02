import 'package:flutter_test/flutter_test.dart';

import 'package:pcos_companion/data/firestore/meal_repository.dart';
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
    { "name": "Roti", "quantity": "2 pieces", "calories": 240, "protein": 8, "carbs": 50, "fat": 4, "fiber": 5 }
  ],
  "totalCalories": 240,
  "totalProtein": 8,
  "totalCarbs": 50,
  "totalFat": 4,
  "totalFiber": 5,
  "glycemicIndex": "medium",
  "pcosNotes": "Pair with dal or paneer for extra protein.",
  "flags": [],
  "suggestion": "Try jowar or bajra roti for a lower GI."
}
```
''';

      final parsed = GeminiFoodService.parseResponse(wrappedJson);
      expect(parsed.action, 'log');
      expect(parsed.items.length, 1);
      expect(parsed.items.first.name, 'Roti');
      expect(parsed.items.first.fiber, 5);
      expect(parsed.totalCalories, 240);
      expect(parsed.totalFiber, 5);
      expect(parsed.glycemicIndex, 'medium');
      expect(parsed.suggestion, isNotNull);
    });

    test('parseResponse handles update_meal and chat actions cleanly', () {
      const updateJson = '''
{
  "action": "update_meal",
  "targetMealId": "meal-1",
  "updatedDescription": "1 roti with dal",
  "items": [
    { "name": "Roti", "quantity": "1 piece (~30g)", "calories": 90, "protein": 3, "carbs": 18, "fat": 1, "fiber": 2.5 },
    { "name": "Dal", "quantity": "1 katori (~150g)", "calories": 150, "protein": 9, "carbs": 22, "fat": 3, "fiber": 5.5 }
  ],
  "totalCalories": 240,
  "totalProtein": 12,
  "totalCarbs": 40,
  "totalFat": 4,
  "totalFiber": 8,
  "glycemicIndex": "low",
  "pcosNotes": "Updated portion to 1 roti.",
  "flags": [],
  "suggestion": null
}
''';
      final updated = GeminiFoodService.parseResponse(updateJson);
      expect(updated.action, 'update_meal');
      expect(updated.targetMealId, 'meal-1');
      expect(updated.updatedDescription, '1 roti with dal');
      expect(updated.totalFiber, 8);

      const chatJson = '''
{
  "action": "chat",
  "targetMealId": null,
  "updatedDescription": null,
  "items": [],
  "totalCalories": 0,
  "totalProtein": 0,
  "totalCarbs": 0,
  "totalFat": 0,
  "totalFiber": 0,
  "glycemicIndex": "low",
  "pcosNotes": "Moong chilla is high protein and low GI — great for insulin balance!",
  "flags": [],
  "suggestion": "Add grated paneer or flaxseeds for extra protein & omega-3."
}
''';
      final chat = GeminiFoodService.parseResponse(chatJson);
      expect(chat.action, 'chat');
      expect(chat.items, isEmpty);
      expect(chat.pcosNotes, contains('Moong chilla'));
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
      expect(
        NutritionNotifier.resolveMealType('aaj nashta mein poha khaya', afternoon),
        'breakfast',
      );
      expect(
        NutritionNotifier.resolveMealType('रात में दाल और रोटी खाई', afternoon),
        'dinner',
      );
    });

    test('updateMeal replaces matching meal and recalculates today totals',
        () async {
      final repo = _FakeMealRepository();
      final notifier = NutritionNotifier(repo, GeminiFoodService(apiKey: 'k'));
      final now = DateTime.now();

      await notifier.logParsedMeal(
        date: now,
        mealType: 'lunch',
        description: '2 rotis and dal',
        totalCalories: 400,
        protein: 15,
        carbs: 65,
        fat: 8,
        fiber: 6,
      );

      final original = notifier.state.meals.first;
      await notifier.updateMeal(
        original.copyWith(
          description: '1 roti and dal',
          totalCalories: 260,
          protein: 12,
          carbs: 40,
          fat: 5,
          fiber: 7,
          isManuallyEdited: true,
        ),
      );

      expect(notifier.state.meals.length, 1);
      expect(notifier.state.meals.first.description, '1 roti and dal');
      expect(notifier.state.meals.first.isManuallyEdited, true);
      expect(notifier.state.todayCalories, 260);
      expect(notifier.state.todayFiber, 7);
      expect(repo.savedMeals.last.totalCalories, 260);
    });
  });
}

class _FakeMealRepository implements MealRepository {
  final List<MealEntry> savedMeals = [];

  @override
  Future<void> deleteMeal(String mealId) async {}

  @override
  Future<List<MealEntry>> fetchMeals() async => savedMeals;

  @override
  Future<void> saveMeal(MealEntry meal) async {
    savedMeals.add(meal);
  }

  @override
  Stream<List<MealEntry>> watchMeals() => Stream.value(savedMeals);
}
