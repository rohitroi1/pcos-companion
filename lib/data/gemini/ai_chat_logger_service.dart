import 'dart:convert';

import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_keys.dart';

/// A single structured log action extracted by the Homepage AI Check-in Chat.
class AiLoggedAction {
  final String kind; // workout | meal | lifestyle | weight | steps | period
  final DateTime date;
  final Map<String, dynamic> data;

  const AiLoggedAction({
    required this.kind,
    required this.date,
    required this.data,
  });
}

/// Response from [AiChatLoggerService] containing a friendly reply and extracted log actions.
class AiChatLogResult {
  final String reply;
  final List<AiLoggedAction> actions;

  const AiChatLogResult({
    required this.reply,
    this.actions = const [],
  });
}

/// Parses natural-language check-in replies into structured app logs with accurate dates & numbers.
class AiChatLoggerService {
  static const String _primaryModel = 'gemini-2.5-flash';
  static const String _fallbackModel = 'gemini-2.5-flash-lite';

  static const String _systemPrompt = '''
You are PCOS Companion's smart check-in & auto-logging assistant on the home screen.
Your job is to:
1. Reply warmly and concisely (1-2 sentences).
2. Extract ANY loggable health/fitness data from the user's message into structured JSON `actions`, resolving relative dates ("today", "yesterday", "2 days ago", "last Friday", etc.) against TODAY_DATE (yyyy-MM-dd) and estimating accurate numbers (Indian vegetarian food macros, workout durations/intensities, etc.) when the user gives natural descriptions.

Return ONLY valid JSON matching this schema:
{
  "reply": "string",
  "actions": [
    {
      "kind": "workout" | "meal" | "lifestyle" | "weight" | "steps" | "period",
      "date": "YYYY-MM-DD",
      "data": { ... }
    }
  ]
}

Schema for `data` by `kind`:
- workout: { "type": "Strength Training"|"Cardio"|"Yoga"|"Walking"|"HIIT"|"Pilates"|"Other", "durationMinutes": int, "intensity": "light"|"moderate"|"intense", "notes": string }
- meal: { "mealType": "breakfast"|"lunch"|"snack"|"dinner", "description": string, "totalCalories": number, "protein": number, "carbs": number, "fat": number, "fiber": number }
- lifestyle: { "sleepQuality": "poor"|"fair"|"good", "stressLevel": "low"|"moderate"|"high", "alcohol": "none"|"light"|"heavy", "cannabisUsed": bool, "hadSex": bool, "hadOrgasm": bool }
  (Note: if the user mentions sex/PIV, set both hadSex=true and hadOrgasm=true. If she mentions solo/non-PIV intimacy/orgasm, set hadSex=false and hadOrgasm=true.)
- weight: { "weightKg": number }
- steps: { "steps": int }
- period: { "flowIntensity": "light"|"medium"|"heavy", "notes": string }

If the user says "rest day" or asks a question without anything to log, return `"actions": []` and a supportive reply.
''';

  final List<GenerativeModel> _models;
  int _modelIndex = 0;
  ChatSession? _chat;

  AiChatLoggerService({String? apiKey})
      : _models = [
          for (final key in ApiKeys.resolveGeminiKeys(apiKey))
            for (final modelName in [_primaryModel, _fallbackModel])
              GenerativeModel(
                model: modelName,
                apiKey: key,
                systemInstruction: Content.system(_systemPrompt),
                generationConfig: GenerationConfig(
                  temperature: 0.2,
                  responseMimeType: 'application/json',
                ),
              ),
        ];

  Future<AiChatLogResult> processMessage({
    required String message,
    required String missingTodaySummary,
  }) async {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final prompt = 'TODAY_DATE: $todayStr\n'
        'MISSING_TODAY: $missingTodaySummary\n'
        'USER_MESSAGE: $message';

    final priorHistory = _chat?.history.toList();
    Object? lastError;

    for (var i = _modelIndex; i < _models.length; i++) {
      try {
        if (i != _modelIndex || _chat == null) {
          _modelIndex = i;
          _chat = _models[i].startChat(history: priorHistory);
        }
        final response = await _chat!.sendMessage(Content.text(prompt));
        final raw = response.text?.trim();
        if (raw != null && raw.isNotEmpty) {
          return _parse(raw);
        }
      } catch (e) {
        lastError = e;
        _chat = null;
      }
    }
    throw Exception('All Gemini keys/models failed ($lastError)');
  }

  static AiChatLogResult _parse(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    final decoded = jsonDecode(cleaned) as Map<String, dynamic>;
    final reply = (decoded['reply'] as String?)?.trim() ?? 'Got it!';
    final rawActions = (decoded['actions'] as List<dynamic>?) ?? const [];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final actions = <AiLoggedAction>[];

    for (final item in rawActions) {
      if (item is! Map<String, dynamic>) continue;
      final kind = (item['kind'] as String? ?? '').toLowerCase();
      final dateStr = item['date'] as String?;
      final parsedDate =
          dateStr != null ? DateTime.tryParse(dateStr) ?? today : today;
      final normalizedDate =
          DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
      final data = (item['data'] as Map<String, dynamic>?) ?? const {};
      if (kind.isNotEmpty) {
        actions.add(
          AiLoggedAction(kind: kind, date: normalizedDate, data: data),
        );
      }
    }

    return AiChatLogResult(reply: reply, actions: actions);
  }
}
