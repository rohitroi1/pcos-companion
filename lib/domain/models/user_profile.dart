import 'package:cloud_firestore/cloud_firestore.dart';

/// User profile and personal wellness targets.
class UserProfile {
  final String id;
  final String name;
  final String email;
  final double weightKg;
  final double heightCm;
  final int age;
  final int stepGoal;
  final int calorieGoal;
  final int proteinGoal;
  final int carbsGoal;
  final int fatGoal;
  final int fiberGoal;
  final String dietaryPreference;
  final String activityLevel;
  final int averageCycleLength;
  final DateTime? lastPeriodStart;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.weightKg,
    required this.heightCm,
    required this.age,
    this.stepGoal = 8000,
    this.calorieGoal = 1800,
    this.proteinGoal = 90,
    this.carbsGoal = 180,
    this.fatGoal = 65,
    this.fiberGoal = 30,
    this.dietaryPreference = 'Vegetarian',
    this.activityLevel = 'Lightly Active',
    this.averageCycleLength = 30,
    this.lastPeriodStart,
    required this.createdAt,
    required this.updatedAt,
  });

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    double? weightKg,
    double? heightCm,
    int? age,
    int? stepGoal,
    int? calorieGoal,
    int? proteinGoal,
    int? carbsGoal,
    int? fatGoal,
    int? fiberGoal,
    String? dietaryPreference,
    String? activityLevel,
    int? averageCycleLength,
    DateTime? lastPeriodStart,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      age: age ?? this.age,
      stepGoal: stepGoal ?? this.stepGoal,
      calorieGoal: calorieGoal ?? this.calorieGoal,
      proteinGoal: proteinGoal ?? this.proteinGoal,
      carbsGoal: carbsGoal ?? this.carbsGoal,
      fatGoal: fatGoal ?? this.fatGoal,
      fiberGoal: fiberGoal ?? this.fiberGoal,
      dietaryPreference: dietaryPreference ?? this.dietaryPreference,
      activityLevel: activityLevel ?? this.activityLevel,
      averageCycleLength: averageCycleLength ?? this.averageCycleLength,
      lastPeriodStart: lastPeriodStart ?? this.lastPeriodStart,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'weightKg': weightKg,
      'heightCm': heightCm,
      'age': age,
      'stepGoal': stepGoal,
      'calorieGoal': calorieGoal,
      'proteinGoal': proteinGoal,
      'carbsGoal': carbsGoal,
      'fatGoal': fatGoal,
      'fiberGoal': fiberGoal,
      'dietaryPreference': dietaryPreference,
      'activityLevel': activityLevel,
      'averageCycleLength': averageCycleLength,
      'lastPeriodStart':
          lastPeriodStart != null ? Timestamp.fromDate(lastPeriodStart!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 60.0,
      heightCm: (json['heightCm'] as num?)?.toDouble() ?? 160.0,
      age: (json['age'] as num?)?.toInt() ?? 28,
      stepGoal: (json['stepGoal'] as num?)?.toInt() ?? 8000,
      calorieGoal: (json['calorieGoal'] as num?)?.toInt() ?? 1800,
      proteinGoal: (json['proteinGoal'] as num?)?.toInt() ?? 90,
      carbsGoal: (json['carbsGoal'] as num?)?.toInt() ?? 180,
      fatGoal: (json['fatGoal'] as num?)?.toInt() ?? 65,
      fiberGoal: (json['fiberGoal'] as num?)?.toInt() ?? 30,
      dietaryPreference: json['dietaryPreference'] as String? ?? 'Vegetarian',
      activityLevel: json['activityLevel'] as String? ?? 'Lightly Active',
      averageCycleLength: (json['averageCycleLength'] as num?)?.toInt() ?? 30,
      lastPeriodStart: _parseDate(json['lastPeriodStart']),
      createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
      updatedAt: _parseDate(json['updatedAt']) ?? DateTime.now(),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
