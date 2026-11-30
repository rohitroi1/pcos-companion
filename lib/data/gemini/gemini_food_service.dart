import 'dart:convert';
import 'dart:typed_data';

import 'package:google_generative_ai/google_generative_ai.dart';

import '../../core/constants/api_keys.dart';
import '../../domain/models/meal_entry.dart';

/// Structured nutrition analysis returned by Gemini 2.5 Pro.
class FoodAnalysisResult {
  final List<FoodItem> items;
  final double totalCalories;
  final double totalProtein;
  final double totalCarbs;
  final double totalFat;
  final double totalFiber;
  final String glycemicIndex; // low | medium | high
  final String pcosNotes;
  final List<String> flags;
  final String? suggestion;

  const FoodAnalysisResult({
    required this.items,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalCarbs,
    required this.totalFat,
    required this.totalFiber,
    required this.glycemicIndex,
    required this.pcosNotes,
    this.flags = const [],
    this.suggestion,
  });

  factory FoodAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
        .toList();

    return FoodAnalysisResult(
      items: items,
      totalCalories: (json['totalCalories'] as num?)?.toDouble() ?? 0.0,
      totalProtein: (json['totalProtein'] as num?)?.toDouble() ??
          (json['protein_g'] as num?)?.toDouble() ??
          0.0,
      totalCarbs: (json['totalCarbs'] as num?)?.toDouble() ??
          (json['carbs_g'] as num?)?.toDouble() ??
          0.0,
      totalFat: (json['totalFat'] as num?)?.toDouble() ??
          (json['fat_g'] as num?)?.toDouble() ??
          0.0,
      totalFiber: (json['totalFiber'] as num?)?.toDouble() ??
          (json['fiber_g'] as num?)?.toDouble() ??
          0.0,
      glycemicIndex: (json['glycemicIndex'] as String? ?? 'medium').toLowerCase(),
      pcosNotes: json['pcosNotes'] as String? ??
          'Logged! Keep focusing on balanced protein and fiber.',
      flags: ((json['flags'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      suggestion: json['suggestion'] as String?,
    );
  }
}

/// Multimodal AI nutrition service powered by Gemini.
///
/// Specialized in Indian vegetarian cuisine while supporting international dishes.
class GeminiFoodService {
  static const String _visionProModel = 'gemini-2.5-pro';
  static const String _primaryModel = 'gemini-2.5-flash';
  static const String _fallbackModel = 'gemini-2.5-flash-lite';

  static const String _systemPrompt = '''
You are a warm, encouraging nutrition assistant for a vegetarian woman managing PCOS.

DIETARY CONTEXT:
- She is primarily vegetarian and eats mostly Indian cuisine (dal, roti, sabzi, rice, dosa, idli, paratha, paneer dishes, curd, poha, upma, khichdi, etc.).
- She also enjoys international foods like pizza, pasta, avocado toast, salads, smoothies, etc.
- She does NOT eat meat or fish. She may consume dairy and eggs occasionally.

WHEN GIVEN A FOOD IMAGE OR DESCRIPTION:
1. Identify each visible food item accurately and estimate realistic portion sizes using visual scale cues (plate diameter ~25–28 cm, katori ~150 ml, spoon/bowl size, piece count, thickness). Include approximate grams/ml in each item's `quantity` (e.g., "2 medium rotis (~60g)", "1 katori dal (~150g)").
2. For Indian foods, account for typical cooking methods (oil/ghee tempering, butter on roti/naan, paneer gravies) — do not undercount fats.
3. Flag foods that are high-glycemic or inflammatory for PCOS (refined maida, excess sugar, deep-fried items).
4. Suggest a gentle, realistic PCOS-friendly swap or addition if helpful.
5. Be warm, concise, and never judgmental or shaming.

OUTPUT FORMAT:
Return ONLY valid JSON matching this exact schema (no markdown code fences, no extra text):
{
  "items": [
    { "name": "string", "quantity": "string", "calories": number, "protein": number, "carbs": number, "fat": number }
  ],
  "totalCalories": number,
  "totalProtein": number,
  "totalCarbs": number,
  "totalFat": number,
  "totalFiber": number,
  "glycemicIndex": "low" | "medium" | "high",
  "pcosNotes": "string",
  "flags": ["string"],
  "suggestion": "string or null"
}
''';

  final List<GenerativeModel> _textModels;
  final List<GenerativeModel> _visionModels;

  GeminiFoodService({String? apiKey})
      : _textModels = [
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
        ],
        _visionModels = [
          for (final key in ApiKeys.resolveGeminiKeys(apiKey))
            for (final modelName in [
              _visionProModel,
              _primaryModel,
              _fallbackModel,
            ])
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

  static String _normalizeMime(String? raw) {
    final lower = (raw ?? '').toLowerCase().trim();
    if (lower == 'image/jpg') return 'image/jpeg';
    if (lower == 'image/jpeg' ||
        lower == 'image/png' ||
        lower == 'image/webp' ||
        lower == 'image/heic' ||
        lower == 'image/heif') {
      return lower;
    }
    return 'image/jpeg';
  }

  /// Analyzes a meal from optional [imageBytes] and/or [description].
  Future<FoodAnalysisResult> analyzeFood({
    Uint8List? imageBytes,
    String? mimeType,
    String? description,
    required String mealType,
  }) async {
    final promptText = StringBuffer()
      ..writeln('Meal type: $mealType')
      ..writeln(
        description != null && description.trim().isNotEmpty
            ? 'Food description: ${description.trim()}'
            : 'Please carefully identify every food item in this photo, estimate accurate portion sizes in grams/pieces/katoris, and calculate calories and macros.',
      );

    final parts = <Part>[TextPart(promptText.toString())];
    if (imageBytes != null) {
      parts.add(DataPart(_normalizeMime(mimeType), imageBytes));
    }

    final candidates = imageBytes != null ? _visionModels : _textModels;
    Object? lastError;
    for (final model in candidates) {
      try {
        final response = await model.generateContent([Content.multi(parts)]);
        final text = response.text;
        if (text != null && text.trim().isNotEmpty) {
          return parseResponse(text);
        }
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Empty or failed response from Gemini ($lastError)');
  }

  /// Parses raw Gemini JSON text (handles optional markdown code fences).
  static FoodAnalysisResult parseResponse(String rawText) {
    var cleaned = rawText.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    final decoded = jsonDecode(cleaned) as Map<String, dynamic>;
    return FoodAnalysisResult.fromJson(decoded);
  }
}
