import 'package:cloud_firestore/cloud_firestore.dart';

/// Aggregated daily wellness stats stored in Firestore under `dailySummaries/{date}`.
class DailySummary {
  final DateTime date;
  final String userId;
  final double totalCaloriesIn;
  final double totalCaloriesOut;
  final double totalProtein;
  final double totalCarbs;
  final double totalFat;
  final double totalFiber;
  final int steps;
  final int stepGoal;
  final bool workoutDone;
  final int workoutMinutes;
  final int? cycleDay;
  final String? cyclePhase;

  const DailySummary({
    required this.date,
    required this.userId,
    this.totalCaloriesIn = 0.0,
    this.totalCaloriesOut = 0.0,
    this.totalProtein = 0.0,
    this.totalCarbs = 0.0,
    this.totalFat = 0.0,
    this.totalFiber = 0.0,
    this.steps = 0,
    this.stepGoal = 8000,
    this.workoutDone = false,
    this.workoutMinutes = 0,
    this.cycleDay,
    this.cyclePhase,
  });

  DailySummary copyWith({
    DateTime? date,
    String? userId,
    double? totalCaloriesIn,
    double? totalCaloriesOut,
    double? totalProtein,
    double? totalCarbs,
    double? totalFat,
    double? totalFiber,
    int? steps,
    int? stepGoal,
    bool? workoutDone,
    int? workoutMinutes,
    int? cycleDay,
    String? cyclePhase,
  }) {
    return DailySummary(
      date: date ?? this.date,
      userId: userId ?? this.userId,
      totalCaloriesIn: totalCaloriesIn ?? this.totalCaloriesIn,
      totalCaloriesOut: totalCaloriesOut ?? this.totalCaloriesOut,
      totalProtein: totalProtein ?? this.totalProtein,
      totalCarbs: totalCarbs ?? this.totalCarbs,
      totalFat: totalFat ?? this.totalFat,
      totalFiber: totalFiber ?? this.totalFiber,
      steps: steps ?? this.steps,
      stepGoal: stepGoal ?? this.stepGoal,
      workoutDone: workoutDone ?? this.workoutDone,
      workoutMinutes: workoutMinutes ?? this.workoutMinutes,
      cycleDay: cycleDay ?? this.cycleDay,
      cyclePhase: cyclePhase ?? this.cyclePhase,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': Timestamp.fromDate(date),
      'userId': userId,
      'totalCaloriesIn': totalCaloriesIn,
      'totalCaloriesOut': totalCaloriesOut,
      'totalProtein': totalProtein,
      'totalCarbs': totalCarbs,
      'totalFat': totalFat,
      'totalFiber': totalFiber,
      'steps': steps,
      'stepGoal': stepGoal,
      'workoutDone': workoutDone,
      'workoutMinutes': workoutMinutes,
      'cycleDay': cycleDay,
      'cyclePhase': cyclePhase,
    };
  }

  factory DailySummary.fromJson(Map<String, dynamic> json) {
    return DailySummary(
      date: _parseDate(json['date']) ?? DateTime.now(),
      userId: json['userId'] as String? ?? '',
      totalCaloriesIn: (json['totalCaloriesIn'] as num?)?.toDouble() ?? 0.0,
      totalCaloriesOut: (json['totalCaloriesOut'] as num?)?.toDouble() ?? 0.0,
      totalProtein: (json['totalProtein'] as num?)?.toDouble() ?? 0.0,
      totalCarbs: (json['totalCarbs'] as num?)?.toDouble() ?? 0.0,
      totalFat: (json['totalFat'] as num?)?.toDouble() ?? 0.0,
      totalFiber: (json['totalFiber'] as num?)?.toDouble() ?? 0.0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      stepGoal: (json['stepGoal'] as num?)?.toInt() ?? 8000,
      workoutDone: json['workoutDone'] as bool? ?? false,
      workoutMinutes: (json['workoutMinutes'] as num?)?.toInt() ?? 0,
      cycleDay: (json['cycleDay'] as num?)?.toInt(),
      cyclePhase: json['cyclePhase'] as String?,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
