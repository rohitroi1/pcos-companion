import 'package:cloud_firestore/cloud_firestore.dart';

/// Individual exercise within a workout session.
class Exercise {
  final String name;
  final int? sets;
  final int? reps;
  final double? weightKg;
  final int? durationMinutes;

  const Exercise({
    required this.name,
    this.sets,
    this.reps,
    this.weightKg,
    this.durationMinutes,
  });

  Exercise copyWith({
    String? name,
    int? sets,
    int? reps,
    double? weightKg,
    int? durationMinutes,
  }) {
    return Exercise(
      name: name ?? this.name,
      sets: sets ?? this.sets,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      durationMinutes: durationMinutes ?? this.durationMinutes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'sets': sets,
      'reps': reps,
      'weightKg': weightKg,
      'durationMinutes': durationMinutes,
    };
  }

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      name: json['name'] as String? ?? '',
      sets: (json['sets'] as num?)?.toInt(),
      reps: (json['reps'] as num?)?.toInt(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
    );
  }
}

/// Workout session entry stored in Firestore.
class Workout {
  final String id;
  final String userId;
  final DateTime date;
  final String type;
  final int durationMinutes;
  final String intensity; // light | moderate | intense
  final List<Exercise> exercises;
  final double caloriesBurned;
  final String? notes;
  final DateTime createdAt;

  const Workout({
    required this.id,
    required this.userId,
    required this.date,
    required this.type,
    required this.durationMinutes,
    this.intensity = 'moderate',
    this.exercises = const [],
    required this.caloriesBurned,
    this.notes,
    required this.createdAt,
  });

  Workout copyWith({
    String? id,
    String? userId,
    DateTime? date,
    String? type,
    int? durationMinutes,
    String? intensity,
    List<Exercise>? exercises,
    double? caloriesBurned,
    String? notes,
    DateTime? createdAt,
  }) {
    return Workout(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      date: date ?? this.date,
      type: type ?? this.type,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      intensity: intensity ?? this.intensity,
      exercises: exercises ?? this.exercises,
      caloriesBurned: caloriesBurned ?? this.caloriesBurned,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'date': Timestamp.fromDate(date),
      'type': type,
      'durationMinutes': durationMinutes,
      'intensity': intensity,
      'exercises': exercises.map((e) => e.toJson()).toList(),
      'caloriesBurned': caloriesBurned,
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory Workout.fromJson(Map<String, dynamic> json) {
    return Workout(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      date: _parseDate(json['date']) ?? DateTime.now(),
      type: json['type'] as String? ?? 'walking',
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 30,
      intensity: json['intensity'] as String? ?? 'moderate',
      exercises: (json['exercises'] as List<dynamic>?)
              ?.map((e) => Exercise.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      caloriesBurned: (json['caloriesBurned'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'] as String?,
      createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
