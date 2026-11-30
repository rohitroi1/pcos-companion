import 'package:cloud_firestore/cloud_firestore.dart';

/// Weight log entry stored in Firestore under `users/{userId}/weights`.
class WeightEntry {
  final String id;
  final String userId;
  final DateTime date;
  final double weightKg;

  const WeightEntry({
    required this.id,
    required this.userId,
    required this.date,
    required this.weightKg,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'date': Timestamp.fromDate(date),
      'weightKg': weightKg,
    };
  }

  factory WeightEntry.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date'];
    DateTime parsedDate = DateTime.now();
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    return WeightEntry(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      date: parsedDate,
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 62.0,
    );
  }
}
