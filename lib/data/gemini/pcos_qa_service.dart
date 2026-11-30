import 'package:google_generative_ai/google_generative_ai.dart';

import '../../core/constants/api_keys.dart';

/// Conversational PCOS Q&A assistant powered by Gemini.
class PcosQaService {
  static const String _primaryModel = 'gemini-2.5-flash';
  static const String _fallbackModel = 'gemini-2.5-flash-lite';

  static const String _systemPrompt = '''
You are a warm, empathetic, non-judgmental PCOS wellness & health educator.
The user is a woman managing PCOS who follows an Indian vegetarian diet, lifts weights at the gym, and occasionally consumes alcohol or smokes marijuana.

GUIDELINES:
1. When a [USER DATA SNAPSHOT] is provided, carefully analyze her actual logged data—especially cycle length/delay, alcohol & cannabis/marijuana frequency over the last 30 days, workout consistency/gaps, sleep quality, stress levels, calorie/protein/fiber intake, steps, and weight trend—to give personalized, data-backed explanations (for example, explaining how multiple alcohol days, poor sleep, high stress, or a drop in workouts can delay ovulation and push back her period).
2. Cite specific patterns you observe in her logs (e.g., "You logged alcohol on 4 days in the last 30 days..." or "You haven't logged a workout in 10 days...") without sounding judgmental or preachy.
3. Never judge or lecture about alcohol or cannabis — explain objectively how they can affect hormones, sleep, insulin, liver estrogen clearance, or ovulation timing, and share practical harm-reduction tips.
4. Keep answers concise, structured with short bullet points, and easy to read on a phone.
5. Always remind gently when appropriate that you provide general wellness insights, not a medical diagnosis, and suggest checking with a gynecologist/endocrinologist for persistent delays or prescriptions.
''';

  final List<GenerativeModel> _models;
  int _modelIndex = 0;
  ChatSession? _chat;
  String? _lastSentContext;

  PcosQaService({String? apiKey})
      : _models = [
          for (final key in ApiKeys.resolveGeminiKeys(apiKey))
            for (final modelName in [_primaryModel, _fallbackModel])
              GenerativeModel(
                model: modelName,
                apiKey: key,
                systemInstruction: Content.system(_systemPrompt),
                generationConfig: GenerationConfig(temperature: 0.5),
              ),
        ];

  /// Sends a multi-turn question and returns the assistant's reply.
  ///
  /// When [userContext] is provided and has changed since the last turn,
  /// it is attached so Gemini can correlate logged habits with cycle patterns.
  Future<String> ask(String question, {String? userContext}) async {
    final trimmedContext = userContext?.trim();
    final shouldAttachContext = trimmedContext != null &&
        trimmedContext.isNotEmpty &&
        trimmedContext != _lastSentContext;
    final payload = shouldAttachContext
        ? '[USER DATA SNAPSHOT]\n$trimmedContext\n\n[USER QUESTION]\n$question'
        : question;

    final priorHistory = _chat?.history.toList();
    Object? lastError;

    for (var i = _modelIndex; i < _models.length; i++) {
      try {
        if (i != _modelIndex || _chat == null) {
          _modelIndex = i;
          _chat = _models[i].startChat(history: priorHistory);
        }
        final response = await _chat!.sendMessage(Content.text(payload));
        final text = response.text?.trim();
        if (text != null && text.isNotEmpty) {
          if (shouldAttachContext) _lastSentContext = trimmedContext;
          return text;
        }
      } catch (e) {
        lastError = e;
        _chat = null;
      }
    }
    throw Exception('All Gemini keys/models failed ($lastError)');
  }
}
