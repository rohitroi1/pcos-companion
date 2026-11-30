/// App-wide constants, defaults, and domain reference tables for PCOS Companion.
abstract final class AppConstants {
  static const String appName = 'PCOS Companion';
  static const String appVersion = '1.0.0';
  static const int appBuildNumber = 10;

  // ── Default Daily Goals ───────────────────────────────────
  static const int defaultStepGoal = 8000;
  static const int defaultCalorieGoal = 1800;
  static const int defaultProteinGoal = 90; // grams
  static const int defaultCarbsGoal = 180; // grams
  static const int defaultFatGoal = 65; // grams
  static const int defaultFiberGoal = 30; // grams
  static const int defaultCycleLength = 30; // days

  // ── MET Values for Calorie Burn Estimation ────────────────
  static const Map<String, double> metValues = {
    'walking': 3.5,
    'running': 8.3,
    'yoga': 3.0,
    'strength': 6.0,
    'hiit': 8.0,
    'cycling': 7.5,
    'swimming': 7.0,
    'dance': 5.0,
    'pilates': 3.5,
    'other': 4.0,
  };

  // ── Domain Enumerations ───────────────────────────────────
  static const List<String> symptomTypes = [
    'cramps',
    'bloating',
    'mood_swings',
    'acne',
    'fatigue',
    'headache',
    'cravings',
    'breast_tenderness',
    'back_pain',
    'nausea',
  ];

  static const List<String> flowIntensities = [
    'spotting',
    'light',
    'medium',
    'heavy',
  ];

  static const List<String> mealTypes = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  static const List<String> workoutTypes = [
    'walking',
    'running',
    'yoga',
    'strength',
    'hiit',
    'cycling',
    'swimming',
    'dance',
    'pilates',
    'other',
  ];

  static const List<String> cyclePhases = [
    'menstrual',
    'follicular',
    'ovulatory',
    'luteal',
  ];

  static const List<String> dietaryPreferences = [
    'Vegetarian',
    'Vegan',
    'Non-Vegetarian',
  ];

  static const List<String> activityLevels = [
    'Sedentary',
    'Lightly Active',
    'Moderately Active',
    'Very Active',
  ];

  static const String medicalDisclaimer =
      'PCOS Companion provides general wellness information and tracking tools, '
      'not medical advice. Always consult your healthcare provider for PCOS '
      'diagnosis, treatment, or medical guidance.';
}
