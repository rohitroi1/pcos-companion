import 'dart:convert';

import 'package:google_generative_ai/google_generative_ai.dart';

import '../../core/constants/api_keys.dart';
import '../../core/constants/exercise_library.dart';
import '../../domain/models/workout.dart';

/// Structured workout log, update, or Q&A response from Gemini.
class WorkoutAnalysisResult {
  /// Intent action: 'log' (new workout), 'update_workout' (edit logged), or 'chat' (question only).
  final String action;
  final String? targetWorkoutId;
  final String type; // strength | yoga | cardio | cycling | walking | hiit | ...
  final int durationMinutes;
  final String intensity; // light | moderate | intense
  final List<Exercise> exercises;
  final String? notes;
  final String reply;

  const WorkoutAnalysisResult({
    this.action = 'log',
    this.targetWorkoutId,
    required this.type,
    required this.durationMinutes,
    required this.intensity,
    this.exercises = const [],
    this.notes,
    required this.reply,
  });

  factory WorkoutAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawAction = (json['action'] as String? ?? 'log').toLowerCase().trim();
    final action = switch (rawAction) {
      'update_workout' || 'update' || 'edit' => 'update_workout',
      'chat' || 'question' || 'answer' => 'chat',
      _ => 'log',
    };

    final rawIntensity =
        (json['intensity'] as String? ?? 'moderate').toLowerCase().trim();
    final intensity = switch (rawIntensity) {
      'light' || 'low' => 'light',
      'intense' || 'high' => 'intense',
      _ => 'moderate',
    };

    final rawExercises = (json['exercises'] as List<dynamic>?) ?? const [];
    final exercises = rawExercises
        .whereType<Map<String, dynamic>>()
        .map(Exercise.fromJson)
        .where((e) => e.name.trim().isNotEmpty)
        .toList();

    return WorkoutAnalysisResult(
      action: action,
      targetWorkoutId: (json['targetWorkoutId'] as String?)?.trim(),
      type: (json['type'] as String? ?? 'strength').toLowerCase().trim(),
      durationMinutes:
          ((json['durationMinutes'] as num?)?.toInt() ?? 45).clamp(5, 360),
      intensity: intensity,
      exercises: exercises,
      notes: (json['notes'] as String?)?.trim(),
      reply: (json['reply'] as String?)?.trim().isNotEmpty == true
          ? (json['reply'] as String).trim()
          : 'Workout logged! Great job staying consistent.',
    );
  }
}

/// Conversational AI workout logger powered by Gemini with template assumptions.
class GeminiWorkoutService {
  static const String _primaryModel = 'gemini-3.8-flash';
  static const String _secondaryModel = 'gemini-3.6-flash';
  static const String _fallbackModel = 'gemini-3.5-flash-lite';
  static const String _legacyFallbackModel = 'gemini-2.5-flash';

  static String _buildTemplateReference() {
    final buf = StringBuffer();
    for (final tpl in ExerciseLibrary.defaultTemplates) {
      final exList = tpl.exercises
          .map((e) {
            if (e.sets != null && e.reps != null) {
              return '${e.name} (${e.sets}x${e.reps})';
            }
            if (e.durationMinutes != null) {
              return '${e.name} (${e.durationMinutes}m)';
            }
            return e.name;
          })
          .join(', ');
      buf.writeln(
        '- "${tpl.name}": type="${tpl.type}", defaultDuration=${tpl.durationMinutes} min, intensity="${tpl.intensity}", exercises=[$exList]',
      );
    }
    return buf.toString();
  }

  static final String _systemPrompt = '''
You are a supportive PCOS fitness assistant helping log and manage workouts.

MULTILINGUAL SUPPORT:
- Understand English, Hindi (Devanagari), and Hinglish (e.g., "aaj chest aur biceps kiya", "45 min brisk walk kari", "legs day ko 50 min kar do", "PCOS ke liye kaunsa workout best hai?").
- Reply warmly in the user's language (English, Hindi, or Hinglish), keeping exercise names clean and readable.

USER'S DEFAULT WORKOUT TEMPLATES (USE THESE DEFAULTS WHEN NOT SPECIFIED):
${_buildTemplateReference()}
Additional split guidance:
- If the user names a split or template (e.g., "Chest + Biceps", "Chest and Biceps", "aaj chest biceps kiya") WITHOUT specifying exercises or duration, AUTOMATICALLY assume the matching template's default duration and ALL its exercise variations!
  - Specifically, "Chest + Biceps" defaults to 60 minutes, moderate strength, with 4 Chest variations (Incline Dumbbell Press, Decline Press, Chest Flyes, Flat Dumbbell Press) + 4 Biceps variations (Bicep Curls, Single-Arm Curls, Reverse Curls, Hammer Curls).
  - "Back + Triceps" defaults to 60 minutes, moderate strength, with 4 Back + 4 Triceps variations.
  - "Shoulders + Abs" defaults to 50 minutes, moderate strength, with 4 Shoulder + 4 Abs variations.
  - "Legs Day" defaults to 60 minutes, intense strength, with the leg variations.
  - If the user logs a single muscle group or custom combo (e.g. "Full Body 45 min", "Core + Glutes", "30 min incline walk"), infer sensible PCOS-friendly variations (~4 exercises per muscle group for ~45-60 min, ~3 exercises for ~30 min) or match their explicit details!
  - If the user overrides duration, intensity, or exercises (e.g. "Chest + Biceps for 45 min" or "Chest + Biceps intense"), keep the template exercises and apply their override!

INTENT RULES:
Choose the right `action`:
1. `"log"`: User is logging a new workout (e.g., "Chest + Biceps", "did 30 min yoga", "aaj legs day kiya"). Put the split name in `notes` (e.g., "Chest + Biceps") if helpful.
2. `"update_workout"`: User is correcting a recently logged workout (e.g., "make that 45 min", "change intensity to intense", "add planks to that workout"). Set `targetWorkoutId` to the matching recent workout's `id` and return the full updated fields.
3. `"chat"`: User is only asking a fitness/PCOS question without logging or editing a workout. Set `exercises: []`, `durationMinutes: 0` (will be clamped/ignored), and answer helpfully in `reply`.

Allowed `type` values: "strength", "yoga", "pilates", "hiit", "walking", "running", "cycling", "swimming", "dance", "other".

OUTPUT FORMAT:
Return ONLY valid JSON matching this exact schema (no markdown code fences):
{
  "action": "log" | "update_workout" | "chat",
  "targetWorkoutId": "string or null",
  "type": "string",
  "durationMinutes": number,
  "intensity": "light" | "moderate" | "intense",
  "exercises": [
    { "name": "string", "sets": number_or_null, "reps": number_or_null, "weightKg": number_or_null, "durationMinutes": number_or_null }
  ],
  "notes": "string or null",
  "reply": "string"
}
''';

  final List<GenerativeModel> _models;

  GeminiWorkoutService({String? apiKey})
      : _models = [
          for (final key in ApiKeys.resolveGeminiKeys(apiKey))
            for (final modelName in [
              _primaryModel,
              _secondaryModel,
              _fallbackModel,
              _legacyFallbackModel,
            ])
              GenerativeModel(
                model: modelName,
                apiKey: key,
                systemInstruction: Content.system(_systemPrompt),
                generationConfig: GenerationConfig(
                  temperature: 0.1,
                  responseMimeType: 'application/json',
                ),
              ),
        ];

  /// Analyzes a workout message, returning a structured log, edit, or Q&A reply.
  Future<WorkoutAnalysisResult> analyzeWorkout({
    required String message,
    List<String> recentChatContext = const [],
    List<Workout> recentWorkouts = const [],
  }) async {
    final prompt = StringBuffer();

    if (recentWorkouts.isNotEmpty) {
      prompt.writeln('Recent logged workouts (for context or `update_workout`):');
      for (final w in recentWorkouts.take(5)) {
        final exSummary = w.exercises.map((e) => e.name).join(', ');
        prompt.writeln(
          '- id="${w.id}" | ${w.type} | ${w.durationMinutes}m | ${w.intensity} | notes="${w.notes ?? ''}" | exercises=[$exSummary]',
        );
      }
      prompt.writeln();
    }

    if (recentChatContext.isNotEmpty) {
      prompt.writeln('Recent conversation:');
      for (final line in recentChatContext) {
        prompt.writeln(line);
      }
      prompt.writeln();
    }

    prompt.writeln('User message: "${message.trim()}"');

    Object? lastError;
    for (final model in _models) {
      try {
        final response =
            await model.generateContent([Content.text(prompt.toString())]);
        final text = response.text;
        if (text != null && text.trim().isNotEmpty) {
          return parseResponse(text);
        }
      } catch (e) {
        lastError = e;
      }
    }

    // Offline / fallback template matching if user named a known split directly.
    final fallback = tryTemplateFallback(message);
    if (fallback != null) return fallback;

    throw Exception('Could not analyze workout ($lastError)');
  }

  /// Parses raw Gemini JSON response cleanly.
  static WorkoutAnalysisResult parseResponse(String rawText) {
    var cleaned = rawText.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    final decoded = jsonDecode(cleaned) as Map<String, dynamic>;
    return WorkoutAnalysisResult.fromJson(decoded);
  }

  /// Matches common split names directly using [ExerciseLibrary.defaultTemplates]
  /// as an offline fallback when Gemini is unreachable.
  static WorkoutAnalysisResult? tryTemplateFallback(String message) {
    final lower = message.toLowerCase();
    for (final tpl in ExerciseLibrary.defaultTemplates) {
      final tokens = tpl.name
          .toLowerCase()
          .split(RegExp(r'[\s+&-]+'))
          .where((t) => t.isNotEmpty && t != 'day')
          .toList();
      if (tokens.isNotEmpty && tokens.every(lower.contains)) {
        final minsMatch = RegExp(r'(\d{1,3})\s*(?:min|mins|minute|minutes|m)\b')
            .firstMatch(lower);
        final duration = minsMatch != null
            ? int.tryParse(minsMatch.group(1)!) ?? tpl.durationMinutes
            : tpl.durationMinutes;
        return WorkoutAnalysisResult(
          action: 'log',
          type: tpl.type,
          durationMinutes: duration,
          intensity: tpl.intensity,
          exercises: tpl.exercises,
          notes: tpl.name,
          reply:
              'Logged ${tpl.name} ($duration min, ${tpl.exercises.length} exercises)!',
        );
      }
    }
    return null;
  }
}
