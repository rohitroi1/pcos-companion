import '../constants/app_constants.dart';

/// Nutrition and energy expenditure calculations.
abstract final class CalorieCalculator {
  /// Estimates calories burned using the MET formula:
  /// `Calories = MET × weight(kg) × duration(hours)`.
  static double calculateCaloriesBurned(
    String workoutType,
    double weightKg,
    int durationMinutes,
  ) {
    final met = AppConstants.metValues[workoutType.toLowerCase()] ?? 4.0;
    final hours = durationMinutes / 60.0;
    return met * weightKg * hours;
  }

  /// Calculates Body Mass Index (BMI).
  static double calculateBMI(double weightKg, double heightCm) {
    if (heightCm <= 0) return 0;
    final heightM = heightCm / 100.0;
    return weightKg / (heightM * heightM);
  }

  /// Returns a friendly, non-clinical BMI category label.
  static String bmiCategory(double bmi) {
    if (bmi <= 0) return '--';
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25.0) return 'Balanced';
    if (bmi < 30.0) return 'Above Range';
    return 'Elevated';
  }

  /// Calculates Basal Metabolic Rate (BMR) using the Mifflin-St Jeor equation for females.
  static double calculateBMR(double weightKg, double heightCm, int age) {
    return (10 * weightKg) + (6.25 * heightCm) - (5 * age) - 161;
  }

  /// Calculates Total Daily Energy Expenditure (TDEE) from BMR and activity level.
  static double calculateTDEE(double bmr, String activityLevel) {
    final multiplier = switch (activityLevel.toLowerCase()) {
      'sedentary' => 1.2,
      'lightly active' => 1.375,
      'moderately active' => 1.55,
      'very active' => 1.725,
      _ => 1.375,
    };
    return bmr * multiplier;
  }

  /// Suggests PCOS-balanced calorie and macro targets based on user stats.
  static ({
    int calories,
    int protein,
    int carbs,
    int fat,
    int fiber,
  }) suggestNutritionTargets({
    required double weightKg,
    required double heightCm,
    required int age,
    required String activityLevel,
    int? overrideCalories,
  }) {
    final bmr = calculateBMR(weightKg, heightCm, age);
    final tdee = calculateTDEE(bmr, activityLevel);
    // ~450 kcal daily deficit below TDEE for sustainable PCOS weight loss
    final calories = overrideCalories ?? (tdee - 450).round().clamp(1250, 2400);
    final protein = (weightKg * 1.4).round().clamp(60, 140);
    final fat = ((calories * 0.28) / 9).round().clamp(40, 100);
    final carbs =
        ((calories - (protein * 4) - (fat * 9)) / 4).round().clamp(100, 320);
    final fiber = ((calories / 1000) * 14).round().clamp(25, 40);

    return (
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      fiber: fiber,
    );
  }
}
