import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/date_helpers.dart';
import '../../data/firestore/meal_repository.dart';
import '../../data/gemini/gemini_food_service.dart';
import '../../data/local/chat_history_store.dart';
import '../../domain/models/meal_entry.dart';

const _uuid = Uuid();

/// Provides [MealRepository] instance.
final mealRepositoryProvider = Provider<MealRepository>((ref) {
  return MealRepository();
});

/// Provides [GeminiFoodService] instance.
final geminiFoodServiceProvider = Provider<GeminiFoodService>((ref) {
  return GeminiFoodService();
});

/// Chat message item displayed in the AI Nutrition Chatbot.
class NutritionChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final Uint8List? imageBytes;
  final FoodAnalysisResult? analysis;
  final MealEntry? loggedMeal;
  final bool isUpdate;
  final DateTime timestamp;
  final bool isError;

  const NutritionChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.imageBytes,
    this.analysis,
    this.loggedMeal,
    this.isUpdate = false,
    required this.timestamp,
    this.isError = false,
  });
}

/// State for AI nutrition chat, today's meals, and daily macro totals.
class NutritionState {
  final List<NutritionChatMessage> messages;
  final List<MealEntry> meals;
  final String selectedMealType;
  final bool isAnalyzing;
  final double todayCalories;
  final double todayProtein;
  final double todayCarbs;
  final double todayFat;
  final double todayFiber;

  const NutritionState({
    required this.messages,
    required this.meals,
    required this.selectedMealType,
    this.isAnalyzing = false,
    required this.todayCalories,
    required this.todayProtein,
    required this.todayCarbs,
    required this.todayFat,
    required this.todayFiber,
  });

  NutritionState copyWith({
    List<NutritionChatMessage>? messages,
    List<MealEntry>? meals,
    String? selectedMealType,
    bool? isAnalyzing,
    double? todayCalories,
    double? todayProtein,
    double? todayCarbs,
    double? todayFat,
    double? todayFiber,
  }) {
    return NutritionState(
      messages: messages ?? this.messages,
      meals: meals ?? this.meals,
      selectedMealType: selectedMealType ?? this.selectedMealType,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      todayCalories: todayCalories ?? this.todayCalories,
      todayProtein: todayProtein ?? this.todayProtein,
      todayCarbs: todayCarbs ?? this.todayCarbs,
      todayFat: todayFat ?? this.todayFat,
      todayFiber: todayFiber ?? this.todayFiber,
    );
  }
}

/// Manages AI food analysis, chat history, and daily meal/macro tracking.
class NutritionNotifier extends StateNotifier<NutritionState> {
  final MealRepository _repository;
  final GeminiFoodService _gemini;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<MealEntry>>? _mealsSub;

  static const String _chatHistoryKey = 'chat_history_food_assistant';

  String get _currentUserId {
    if (Firebase.apps.isEmpty) return 'local';
    return FirebaseAuth.instance.currentUser?.uid ?? 'local';
  }

  NutritionNotifier(this._repository, this._gemini)
      : super(_buildInitialState()) {
    _initSync();
    _loadChatHistory();
  }

  Future<void> _loadChatHistory() async {
    final saved = await ChatHistoryStore.load(_chatHistoryKey);
    if (saved.isEmpty) return;
    final restored = saved.map((e) {
      Uint8List? imgBytes;
      final b64 = e['imgB64'] as String?;
      if (b64 != null && b64.isNotEmpty) {
        try {
          imgBytes = base64Decode(b64);
        } catch (_) {}
      }
      return NutritionChatMessage(
        id: e['id'] as String? ?? _uuid.v4(),
        isUser: e['isUser'] as bool? ?? false,
        text: e['text'] as String? ?? '',
        imageBytes: imgBytes,
        timestamp:
            DateTime.tryParse(e['ts'] as String? ?? '') ?? DateTime.now(),
        isError: e['isError'] as bool? ?? false,
      );
    }).toList();
    state = state.copyWith(messages: [state.messages.first, ...restored]);
  }

  void _saveChatHistory(List<NutritionChatMessage> msgs) {
    final filtered = msgs.where((m) => m.id != 'welcome-msg').toList();
    var remainingImages = 12;
    final encodedReversed = <Map<String, dynamic>>[];

    for (final m in filtered.reversed) {
      String? imgB64;
      if (m.imageBytes != null && remainingImages > 0) {
        imgB64 = base64Encode(m.imageBytes!);
        remainingImages--;
      }
      encodedReversed.add({
        'id': m.id,
        'isUser': m.isUser,
        'text': m.text,
        if (imgB64 != null) 'imgB64': imgB64,
        'ts': m.timestamp.toIso8601String(),
        'isError': m.isError,
      });
    }

    unawaited(
      ChatHistoryStore.save(_chatHistoryKey, encodedReversed.reversed.toList()),
    );
  }

  void _initSync() {
    if (Firebase.apps.isEmpty) return;
    if (FirebaseAuth.instance.currentUser != null) {
      _subscribeMeals();
    }
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _subscribeMeals();
      } else {
        _mealsSub?.cancel();
        _mealsSub = null;
        state = state.copyWith(
          meals: const [],
          todayCalories: 0,
          todayProtein: 0,
          todayCarbs: 0,
          todayFat: 0,
          todayFiber: 0,
        );
      }
    });
  }

  void _subscribeMeals() {
    _mealsSub?.cancel();
    _mealsSub = _repository.watchMeals().listen(
      (remote) {
        final totals = calculateTodayTotals(remote);
        state = state.copyWith(
          meals: remote,
          todayCalories: totals.calories,
          todayProtein: totals.protein,
          todayCarbs: totals.carbs,
          todayFat: totals.fat,
          todayFiber: totals.fiber,
        );
      },
      onError: (_) {
        // Keep current state when offline.
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _mealsSub?.cancel();
    super.dispose();
  }

  static NutritionState _buildInitialState() {
    return NutritionState(
      messages: [
        NutritionChatMessage(
          id: 'welcome-msg',
          isUser: false,
          text:
              'Hi! 🌸 Snap a meal photo (add text notes for extra portion/recipe context) or tell me what you ate — you can also ask nutrition questions or ask me to adjust a logged portion anytime.',
          timestamp: DateTime.now(),
        ),
      ],
      meals: const [],
      selectedMealType: inferMealType(DateTime.now()),
      todayCalories: 0,
      todayProtein: 0,
      todayCarbs: 0,
      todayFat: 0,
      todayFiber: 0,
    );
  }

  /// Automatically infers meal type from the local time of day.
  static String inferMealType(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 11) return 'breakfast';
    if (hour >= 11 && hour < 16) return 'lunch';
    if (hour >= 16 && hour < 19) return 'snack';
    if (hour >= 19) return 'dinner';
    return 'snack';
  }

  /// Resolves meal type from explicit keywords (English, Hinglish, or Hindi) first,
  /// falling back to [inferMealType] based on [time] when not specified.
  static String resolveMealType(String? description, DateTime time) {
    final lower = (description ?? '').toLowerCase();
    if (RegExp(r'\b(breakfast|morning meal|nashta|naashta|subah)\b')
            .hasMatch(lower) ||
        lower.contains('नाश्ता') ||
        lower.contains('सुबह')) {
      return 'breakfast';
    }
    if (RegExp(r'\b(lunch|afternoon meal|dopahar|dopehar)\b').hasMatch(lower) ||
        lower.contains('दोपहर')) {
      return 'lunch';
    }
    if (RegExp(r'\b(dinner|supper|night meal|raat)\b').hasMatch(lower) ||
        lower.contains('रात') ||
        lower.contains('डिनर')) {
      return 'dinner';
    }
    if (RegExp(r'\b(snack|pre-?gym|post-?gym|evening shake|shaam|chai)\b')
            .hasMatch(lower) ||
        lower.contains('शाम') ||
        lower.contains('चाय')) {
      return 'snack';
    }
    return inferMealType(time);
  }

  static ({
    double calories,
    double protein,
    double carbs,
    double fat,
    double fiber,
  }) calculateTodayTotals(List<MealEntry> meals) {
    final today = meals.where((m) => DateHelpers.isToday(m.date));
    return (
      calories: today.fold(0.0, (s, m) => s + m.totalCalories),
      protein: today.fold(0.0, (s, m) => s + m.protein),
      carbs: today.fold(0.0, (s, m) => s + m.carbs),
      fat: today.fold(0.0, (s, m) => s + m.fat),
      fiber: today.fold(0.0, (s, m) => s + m.fiber),
    );
  }

  void setMealType(String mealType) {
    state = state.copyWith(selectedMealType: mealType);
  }

  /// Sends food text and/or image to Gemini and auto-logs the meal for [logDate] (defaults to now).
  Future<void> sendFoodMessage({
    String? text,
    Uint8List? imageBytes,
    String? mimeType,
    DateTime? logDate,
  }) async {
    final trimmed = text?.trim() ?? '';
    if (trimmed.isEmpty && imageBytes == null) return;

    final recentChatContext = state.messages
        .where((m) => m.id != 'welcome-msg' && !m.isError)
        .toList()
        .reversed
        .take(8)
        .toList()
        .reversed
        .map((m) => '${m.isUser ? "User" : "Assistant"}: ${m.text}')
        .toList();

    final userMsg = NutritionChatMessage(
      id: _uuid.v4(),
      isUser: true,
      text: trimmed.isNotEmpty ? trimmed : 'Shared a meal photo',
      imageBytes: imageBytes,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isAnalyzing: true,
    );

    try {
      final now = DateTime.now();
      final effectiveDate = logDate ?? now;
      final mealType = resolveMealType(trimmed, now);
      final analysis = await _gemini.analyzeFood(
        imageBytes: imageBytes,
        mimeType: mimeType,
        description: trimmed.isNotEmpty ? trimmed : null,
        mealType: mealType,
        recentChatContext: recentChatContext,
        recentMeals: state.meals.take(6).toList(),
      );

      if (analysis.action == 'chat') {
        final aiMsg = NutritionChatMessage(
          id: _uuid.v4(),
          isUser: false,
          text: analysis.pcosNotes,
          analysis: analysis.items.isNotEmpty ? analysis : null,
          timestamp: now,
        );
        final updatedMsgs = [...state.messages, aiMsg];
        state = state.copyWith(
          messages: updatedMsgs,
          isAnalyzing: false,
        );
        _saveChatHistory(updatedMsgs);
        return;
      }

      if (analysis.action == 'update_meal' && state.meals.isNotEmpty) {
        final targetId = analysis.targetMealId;
        final existing = (targetId != null && targetId.isNotEmpty)
            ? state.meals.cast<MealEntry?>().firstWhere(
                  (m) => m?.id == targetId,
                  orElse: () => state.meals.first,
                )!
            : state.meals.first;

        final rebuiltDesc = (analysis.updatedDescription != null &&
                analysis.updatedDescription!.isNotEmpty)
            ? analysis.updatedDescription!
            : analysis.items.isNotEmpty
                ? analysis.items.map((i) => i.name).join(', ')
                : existing.description;

        final updatedMeal = existing.copyWith(
          description: rebuiltDesc,
          totalCalories: analysis.totalCalories,
          protein: analysis.totalProtein,
          carbs: analysis.totalCarbs,
          fat: analysis.totalFat,
          fiber: analysis.totalFiber,
          items: analysis.items,
          pcosNotes: analysis.pcosNotes,
          suggestion: analysis.suggestion,
          glycemicIndex: analysis.glycemicIndex,
        );

        final updatedMeals = state.meals
            .map((m) => m.id == updatedMeal.id ? updatedMeal : m)
            .toList();
        final totals = calculateTodayTotals(updatedMeals);

        final aiMsg = NutritionChatMessage(
          id: _uuid.v4(),
          isUser: false,
          text: analysis.pcosNotes,
          analysis: analysis,
          loggedMeal: updatedMeal,
          isUpdate: true,
          timestamp: now,
        );

        final updatedMsgs = [...state.messages, aiMsg];
        state = state.copyWith(
          messages: updatedMsgs,
          meals: updatedMeals,
          isAnalyzing: false,
          todayCalories: totals.calories,
          todayProtein: totals.protein,
          todayCarbs: totals.carbs,
          todayFat: totals.fat,
          todayFiber: totals.fiber,
        );
        _saveChatHistory(updatedMsgs);

        await _repository.saveMeal(updatedMeal);
        return;
      }

      final summaryDescription = (analysis.updatedDescription != null &&
              analysis.updatedDescription!.isNotEmpty)
          ? analysis.updatedDescription!
          : trimmed.isNotEmpty
              ? trimmed
              : analysis.items.map((i) => i.name).join(', ');

      final meal = MealEntry(
        id: _uuid.v4(),
        userId: _currentUserId,
        date: effectiveDate,
        mealType: mealType,
        description:
            summaryDescription.isNotEmpty ? summaryDescription : 'Logged meal',
        totalCalories: analysis.totalCalories,
        protein: analysis.totalProtein,
        carbs: analysis.totalCarbs,
        fat: analysis.totalFat,
        fiber: analysis.totalFiber,
        items: analysis.items,
        pcosNotes: analysis.pcosNotes,
        suggestion: analysis.suggestion,
        glycemicIndex: analysis.glycemicIndex,
        createdAt: now,
      );

      final updatedMeals = [meal, ...state.meals];
      final totals = calculateTodayTotals(updatedMeals);

      final aiMsg = NutritionChatMessage(
        id: _uuid.v4(),
        isUser: false,
        text: analysis.pcosNotes,
        analysis: analysis,
        loggedMeal: meal,
        timestamp: now,
      );

      final updatedMsgs = [...state.messages, aiMsg];
      state = state.copyWith(
        messages: updatedMsgs,
        meals: updatedMeals,
        selectedMealType: mealType,
        isAnalyzing: false,
        todayCalories: totals.calories,
        todayProtein: totals.protein,
        todayCarbs: totals.carbs,
        todayFat: totals.fat,
        todayFiber: totals.fiber,
      );
      _saveChatHistory(updatedMsgs);

      await _repository.saveMeal(meal);
    } catch (e) {
      final errMsg = NutritionChatMessage(
        id: _uuid.v4(),
        isUser: false,
        text:
            'Sorry, I couldn\'t analyze that right now ($e). Please check your internet connection and try again.',
        timestamp: DateTime.now(),
        isError: true,
      );
      state = state.copyWith(
        messages: [...state.messages, errMsg],
        isAnalyzing: false,
      );
    }
  }

  /// Logs a pre-parsed meal (e.g. from the Homepage AI Check-in Chat).
  Future<void> logParsedMeal({
    required DateTime date,
    required String mealType,
    required String description,
    required double totalCalories,
    required double protein,
    required double carbs,
    required double fat,
    required double fiber,
  }) async {
    final now = DateTime.now();
    final meal = MealEntry(
      id: _uuid.v4(),
      userId: _currentUserId,
      date: date,
      mealType: mealType,
      description: description,
      totalCalories: totalCalories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      fiber: fiber,
      createdAt: now,
    );
    final updatedMeals = [meal, ...state.meals];
    final totals = calculateTodayTotals(updatedMeals);
    state = state.copyWith(
      meals: updatedMeals,
      todayCalories: totals.calories,
      todayProtein: totals.protein,
      todayCarbs: totals.carbs,
      todayFat: totals.fat,
      todayFiber: totals.fiber,
    );
    await _repository.saveMeal(meal);
  }

  /// Updates an existing [MealEntry] and recalculates today's totals.
  Future<void> updateMeal(MealEntry updatedMeal) async {
    final updatedMeals = state.meals
        .map((m) => m.id == updatedMeal.id ? updatedMeal : m)
        .toList();
    final totals = calculateTodayTotals(updatedMeals);
    state = state.copyWith(
      meals: updatedMeals,
      todayCalories: totals.calories,
      todayProtein: totals.protein,
      todayCarbs: totals.carbs,
      todayFat: totals.fat,
      todayFiber: totals.fiber,
    );
    await _repository.saveMeal(updatedMeal);
  }

  /// Removes a logged meal by [mealId].
  Future<void> deleteMeal(String mealId) async {
    final updatedMeals = state.meals.where((m) => m.id != mealId).toList();
    final totals = calculateTodayTotals(updatedMeals);
    state = state.copyWith(
      meals: updatedMeals,
      todayCalories: totals.calories,
      todayProtein: totals.protein,
      todayCarbs: totals.carbs,
      todayFat: totals.fat,
      todayFiber: totals.fiber,
    );
    await _repository.deleteMeal(mealId);
  }
}

/// Global Riverpod provider for AI nutrition tracking state.
final nutritionProvider =
    StateNotifierProvider<NutritionNotifier, NutritionState>((ref) {
  return NutritionNotifier(
    ref.watch(mealRepositoryProvider),
    ref.watch(geminiFoodServiceProvider),
  );
});
