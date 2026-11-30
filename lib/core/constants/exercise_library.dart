import '../../domain/models/workout.dart';

/// Quick-start workout template with prefilled exercises and duration.
class WorkoutTemplate {
  final String name;
  final String type;
  final int durationMinutes;
  final String intensity;
  final List<Exercise> exercises;

  const WorkoutTemplate({
    required this.name,
    required this.type,
    required this.durationMinutes,
    required this.intensity,
    this.exercises = const [],
  });
}

/// Pre-seeded exercise library and favorite PCOS-friendly & gym split templates.
abstract final class ExerciseLibrary {
  static const List<WorkoutTemplate> defaultTemplates = [
    WorkoutTemplate(
      name: 'Chest + Biceps',
      type: 'strength',
      durationMinutes: 65,
      intensity: 'moderate',
      exercises: [
        Exercise(name: 'Flat Dumbbell Press', sets: 3, reps: 12),
        Exercise(name: 'Incline Dumbbell Press', sets: 3, reps: 12),
        Exercise(name: 'Chest Flyes', sets: 3, reps: 12),
        Exercise(name: 'Push-Ups / Knee Push-Ups', sets: 3, reps: 12),
        Exercise(name: 'Cable Crossover', sets: 3, reps: 12),
        Exercise(name: 'Pec Deck / Machine Press', sets: 3, reps: 12),
        Exercise(name: 'Dumbbell Bicep Curls', sets: 3, reps: 12),
        Exercise(name: 'Hammer Curls', sets: 3, reps: 12),
        Exercise(name: 'Preacher / Concentration Curls', sets: 3, reps: 12),
        Exercise(name: 'Cable Bicep Curls', sets: 3, reps: 12),
      ],
    ),
    WorkoutTemplate(
      name: 'Back + Triceps',
      type: 'strength',
      durationMinutes: 65,
      intensity: 'moderate',
      exercises: [
        Exercise(name: 'Lat Pulldown', sets: 3, reps: 12),
        Exercise(name: 'Seated Cable Row', sets: 3, reps: 12),
        Exercise(name: 'One-Arm Dumbbell Row', sets: 3, reps: 12),
        Exercise(name: 'Face Pulls', sets: 3, reps: 15),
        Exercise(name: 'Straight-Arm Pulldown', sets: 3, reps: 12),
        Exercise(name: 'Back Extensions', sets: 3, reps: 12),
        Exercise(name: 'Tricep Rope Pushdown', sets: 3, reps: 12),
        Exercise(name: 'Overhead Dumbbell Extension', sets: 3, reps: 12),
        Exercise(name: 'Tricep Dips / Bench Dips', sets: 3, reps: 12),
        Exercise(name: 'Tricep Kickbacks', sets: 3, reps: 12),
      ],
    ),
    WorkoutTemplate(
      name: 'Shoulders + Abs',
      type: 'strength',
      durationMinutes: 55,
      intensity: 'moderate',
      exercises: [
        Exercise(name: 'Dumbbell Shoulder Press', sets: 3, reps: 12),
        Exercise(name: 'Lateral Raises', sets: 3, reps: 15),
        Exercise(name: 'Front Raises', sets: 3, reps: 12),
        Exercise(name: 'Rear Delt Flyes', sets: 3, reps: 15),
        Exercise(name: 'Arnold Press', sets: 3, reps: 12),
        Exercise(name: 'Upright Row / Shrugs', sets: 3, reps: 12),
        Exercise(name: 'Crunches', sets: 3, reps: 15),
        Exercise(name: 'Leg Raises', sets: 3, reps: 15),
        Exercise(name: 'Plank Hold', sets: 3, durationMinutes: 1),
      ],
    ),
    WorkoutTemplate(
      name: 'Legs Day',
      type: 'strength',
      durationMinutes: 60,
      intensity: 'intense',
      exercises: [
        Exercise(name: 'Squats / Goblet Squats', sets: 3, reps: 12),
        Exercise(name: 'Leg Press', sets: 3, reps: 12),
        Exercise(name: 'Walking Lunges', sets: 3, reps: 12),
        Exercise(name: 'Romanian Deadlifts', sets: 3, reps: 12),
        Exercise(name: 'Leg Extensions', sets: 3, reps: 15),
        Exercise(name: 'Hamstring Curls', sets: 3, reps: 15),
        Exercise(name: 'Calf Raises', sets: 3, reps: 15),
      ],
    ),
    WorkoutTemplate(
      name: 'Cardio Day',
      type: 'cycling',
      durationMinutes: 40,
      intensity: 'moderate',
      exercises: [
        Exercise(name: 'Incline Treadmill Walk / Jog', durationMinutes: 20),
        Exercise(name: 'Stationary Cycling / Elliptical', durationMinutes: 20),
      ],
    ),
    WorkoutTemplate(
      name: 'Brisk Walk',
      type: 'walking',
      durationMinutes: 30,
      intensity: 'moderate',
      exercises: [
        Exercise(name: 'Outdoor / Treadmill Walk', durationMinutes: 30),
      ],
    ),
    WorkoutTemplate(
      name: 'Morning Yoga',
      type: 'yoga',
      durationMinutes: 30,
      intensity: 'light',
      exercises: [
        Exercise(name: 'Sun Salutations', durationMinutes: 10),
        Exercise(name: 'Butterfly & Hip Openers', durationMinutes: 10),
        Exercise(name: 'Guided Breathing', durationMinutes: 10),
      ],
    ),
    WorkoutTemplate(
      name: 'Low-Impact HIIT',
      type: 'hiit',
      durationMinutes: 20,
      intensity: 'intense',
      exercises: [
        Exercise(name: 'Step Jacks & Squat Pulses', durationMinutes: 10),
        Exercise(name: 'Mountain Climbers & Core', durationMinutes: 10),
      ],
    ),
  ];

  static const Map<String, List<String>> exercisesByType = {
    'strength': [
      'Flat Dumbbell Press',
      'Lat Pulldown',
      'Dumbbell Shoulder Press',
      'Squats / Goblet Squats',
      'Bicep Curls',
      'Tricep Rope Pushdown',
      'Glute Bridges',
    ],
    'yoga': [
      'Sun Salutations',
      'Butterfly Pose',
      'Cobra Stretch',
      'Child\'s Pose',
      'Pranayama',
    ],
    'pilates': [
      'Hundred',
      'Leg Circles',
      'Roll Up',
      'Side Plank',
      'Bridge',
    ],
    'hiit': [
      'Jumping Jacks',
      'Squat Jumps',
      'Mountain Climbers',
      'High Knees',
      'Burpees',
    ],
    'walking': ['Outdoor Walk', 'Incline Treadmill Walk', 'Post-Meal Walk'],
    'running': ['Easy Jog', 'Interval Run', 'Treadmill Run'],
    'cycling': ['Outdoor Cycling', 'Stationary Bike'],
    'swimming': ['Freestyle Laps', 'Water Aerobics'],
    'dance': ['Zumba', 'Bollywood Dance', 'Cardio Dance'],
  };
}
