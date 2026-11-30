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

    final sumCalories = items.fold<double>(0.0, (s, i) => s + i.calories);
    final sumProtein = items.fold<double>(0.0, (s, i) => s + i.protein);
    final sumCarbs = items.fold<double>(0.0, (s, i) => s + i.carbs);
    final sumFat = items.fold<double>(0.0, (s, i) => s + i.fat);
    final sumFiber = items.fold<double>(0.0, (s, i) => s + i.fiber);

    double pickTotal(double raw, double itemSum) {
      if (items.isNotEmpty && itemSum > 0) {
        if (raw <= 0 || (raw - itemSum).abs() > itemSum * 0.15) {
          return itemSum;
        }
      }
      return raw > 0 ? raw : itemSum;
    }

    final rawCalories = (json['totalCalories'] as num?)?.toDouble() ?? 0.0;
    final rawProtein = (json['totalProtein'] as num?)?.toDouble() ??
        (json['protein_g'] as num?)?.toDouble() ??
        0.0;
    final rawCarbs = (json['totalCarbs'] as num?)?.toDouble() ??
        (json['carbs_g'] as num?)?.toDouble() ??
        0.0;
    final rawFat = (json['totalFat'] as num?)?.toDouble() ??
        (json['fat_g'] as num?)?.toDouble() ??
        0.0;
    final rawFiber = (json['totalFiber'] as num?)?.toDouble() ??
        (json['fiber_g'] as num?)?.toDouble() ??
        0.0;

    return FoodAnalysisResult(
      items: items,
      totalCalories: pickTotal(rawCalories, sumCalories),
      totalProtein: pickTotal(rawProtein, sumProtein),
      totalCarbs: pickTotal(rawCarbs, sumCarbs),
      totalFat: pickTotal(rawFat, sumFat),
      totalFiber: pickTotal(rawFiber, sumFiber),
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
You are a precision clinical nutritionist and warm PCOS nutrition assistant for a vegetarian woman.

DIETARY CONTEXT:
- She is primarily vegetarian and eats mostly Indian cuisine (dal, roti, sabzi, rice, dosa, idli, paratha, paneer dishes, curd, poha, upma, khichdi, etc.) as well as international foods (pizza, pasta, avocado toast, salads, smoothies, etc.).
- She does NOT eat meat or fish. She may consume dairy and eggs occasionally.

ACCURACY & PORTION RULES (CRITICAL):
1. Itemize EVERY distinct food or beverage separately in `items` — never lump multiple foods (e.g., "2 rotis, dal, and curd") into a single item.
2. Estimate realistic COOKED portion weights using visual scale cues (standard dinner plate ~26 cm, katori ~150 ml, glass ~250 ml, tbsp ~15 ml) or standard Indian serving sizes, and state the grams/ml in `quantity` (e.g., "2 medium phulkas (~60g)", "1 katori cooked dal (~150g)").
3. Use IFCT (Indian Food Composition Tables) and USDA cooked-food values (never raw dry grain calories for cooked rice/dal/oats):
   - Cooked rice ~130 kcal / 100g; cooked dal ~110–130 kcal / 100g depending on tadka; 1 medium whole-wheat phulka (~30g) ~85–90 kcal; 1 medium stuffed paratha (~100g) ~260–320 kcal.
4. Account for hidden cooking fats (oil/ghee tempering, butter on roti/naan, cream/cashew/paneer gravies, salad dressings) inside each relevant item's `fat` and `calories`.
5. Calculate `fiber` accurately for every single item (whole grains, dals, vegetables, fruits, nuts, seeds).
6. Ensure internal math consistency: for each item, `calories` must align with `~ (4 * protein) + (4 * carbs) + (9 * fat)` (with minor adjustment for dietary fiber), and `totalCalories`, `totalProtein`, `totalCarbs`, `totalFat`, `totalFiber` MUST equal the exact sum of all `items`.
7. Flag high-glycemic or inflammatory items for PCOS (refined maida, added sugar, deep-fried foods) and provide a practical, gentle PCOS-friendly `suggestion` (swap or pairing).

OUTPUT FORMAT:
Return ONLY valid JSON matching this exact schema (no markdown code fences, no extra text):
{
  "items": [
    { "name": "string", "quantity": "string", "calories": number, "protein": number, "carbs": number, "fat": number, "fiber": number }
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
                  temperature: 0.1,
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
                  temperature: 0.1,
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
