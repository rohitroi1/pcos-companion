import 'package:cloud_firestore/cloud_firestore.dart';

/// Individual symptom logged during a menstrual cycle.
class Symptom {
  final String type;
  final int severity; // 1 = mild, 2 = moderate, 3 = severe

  const Symptom({
    required this.type,
    required this.severity,
  });

  Symptom copyWith({String? type, int? severity}) {
    return Symptom(
      type: type ?? this.type,
      severity: severity ?? this.severity,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'severity': severity,
      };

  factory Symptom.fromJson(Map<String, dynamic> json) {
    return Symptom(
      type: json['type'] as String? ?? '',
      severity: (json['severity'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Menstrual cycle log entry stored in Firestore.
class CycleEntry {
  final String id;
  final String userId;
  final DateTime startDate;
  final DateTime? endDate;
  final String flowIntensity;
  final List<Symptom> symptoms;
  final String? notes;
  final DateTime createdAt;

  const CycleEntry({
    required this.id,
    required this.userId,
    required this.startDate,
    this.endDate,
    this.flowIntensity = 'medium',
    this.symptoms = const [],
    this.notes,
    required this.createdAt,
  });

  CycleEntry copyWith({
    String? id,
    String? userId,
    DateTime? startDate,
    DateTime? endDate,
    String? flowIntensity,
    List<Symptom>? symptoms,
    String? notes,
    DateTime? createdAt,
  }) {
    return CycleEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      flowIntensity: flowIntensity ?? this.flowIntensity,
      symptoms: symptoms ?? this.symptoms,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'flowIntensity': flowIntensity,
      'symptoms': symptoms.map((s) => s.toJson()).toList(),
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory CycleEntry.fromJson(Map<String, dynamic> json) {
    return CycleEntry(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      startDate: _parseDate(json['startDate']) ?? DateTime.now(),
      endDate: _parseDate(json['endDate']),
      flowIntensity: json['flowIntensity'] as String? ?? 'medium',
      symptoms: (json['symptoms'] as List<dynamic>?)
              ?.map((e) => Symptom.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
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
