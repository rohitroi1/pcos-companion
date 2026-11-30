import 'package:cloud_firestore/cloud_firestore.dart';

/// Individual food item identified in a meal.
class FoodItem {
  final String name;
  final String quantity;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;

  const FoodItem({
    required this.name,
    required this.quantity,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber = 0.0,
  });

  FoodItem copyWith({
    String? name,
    String? quantity,
    double? calories,
    double? protein,
    double? carbs,
    double? fat,
    double? fiber,
  }) {
    return FoodItem(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      fiber: fiber ?? this.fiber,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'fiber': fiber,
    };
  }

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    return FoodItem(
      name: json['name'] as String? ?? '',
      quantity: json['quantity'] as String? ?? '',
      calories: (json['calories'] as num?)?.toDouble() ?? 0.0,
      protein: (json['protein'] as num?)?.toDouble() ?? 0.0,
      carbs: (json['carbs'] as num?)?.toDouble() ?? 0.0,
      fat: (json['fat'] as num?)?.toDouble() ?? 0.0,
      fiber: (json['fiber'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Logged meal entry with AI nutrition breakdown and PCOS guidance.
class MealEntry {
  final String id;
  final String userId;
  final DateTime date;
  final String mealType; // breakfast | lunch | dinner | snack
  final String? imageUrl;
  final String description;
  final double totalCalories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final List<FoodItem> items;
  final String? pcosNotes;
  final String? suggestion;
  final String? glycemicIndex;
  final bool isManuallyEdited;
  final DateTime createdAt;

  const MealEntry({
    required this.id,
    required this.userId,
    required this.date,
    required this.mealType,
    this.imageUrl,
    required this.description,
    required this.totalCalories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber = 0.0,
    this.items = const [],
    this.pcosNotes,
    this.suggestion,
    this.glycemicIndex,
    this.isManuallyEdited = false,
    required this.createdAt,
  });

  MealEntry copyWith({
    String? id,
    String? userId,
    DateTime? date,
    String? mealType,
    String? imageUrl,
    String? description,
    double? totalCalories,
    double? protein,
    double? carbs,
    double? fat,
    double? fiber,
    List<FoodItem>? items,
    String? pcosNotes,
    String? suggestion,
    String? glycemicIndex,
    bool? isManuallyEdited,
    DateTime? createdAt,
  }) {
    return MealEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      date: date ?? this.date,
      mealType: mealType ?? this.mealType,
      imageUrl: imageUrl ?? this.imageUrl,
      description: description ?? this.description,
      totalCalories: totalCalories ?? this.totalCalories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      fiber: fiber ?? this.fiber,
      items: items ?? this.items,
      pcosNotes: pcosNotes ?? this.pcosNotes,
      suggestion: suggestion ?? this.suggestion,
      glycemicIndex: glycemicIndex ?? this.glycemicIndex,
      isManuallyEdited: isManuallyEdited ?? this.isManuallyEdited,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'date': Timestamp.fromDate(date),
      'mealType': mealType,
      'imageUrl': imageUrl,
      'description': description,
      'totalCalories': totalCalories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'fiber': fiber,
      'items': items.map((i) => i.toJson()).toList(),
      'pcosNotes': pcosNotes,
      'suggestion': suggestion,
      'glycemicIndex': glycemicIndex,
      'isManuallyEdited': isManuallyEdited,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory MealEntry.fromJson(Map<String, dynamic> json) {
    return MealEntry(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      date: _parseDate(json['date']) ?? DateTime.now(),
      mealType: json['mealType'] as String? ?? 'lunch',
      imageUrl: json['imageUrl'] as String?,
      description: json['description'] as String? ?? '',
      totalCalories: (json['totalCalories'] as num?)?.toDouble() ?? 0.0,
      protein: (json['protein'] as num?)?.toDouble() ?? 0.0,
      carbs: (json['carbs'] as num?)?.toDouble() ?? 0.0,
      fat: (json['fat'] as num?)?.toDouble() ?? 0.0,
      fiber: (json['fiber'] as num?)?.toDouble() ?? 0.0,
      items: (json['items'] as List<dynamic>?)
              ?.map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      pcosNotes: json['pcosNotes'] as String?,
      suggestion: json['suggestion'] as String?,
      glycemicIndex: json['glycemicIndex'] as String?,
      isManuallyEdited: json['isManuallyEdited'] as bool? ?? false,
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
