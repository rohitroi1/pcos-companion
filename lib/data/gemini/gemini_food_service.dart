import 'dart:convert';
import 'dart:typed_data';

import 'package:google_generative_ai/google_generative_ai.dart';

import '../../core/constants/api_keys.dart';
import '../../domain/models/meal_entry.dart';

/// Structured nutrition analysis or conversational reply returned by Gemini.
class FoodAnalysisResult {
  /// Intent action: 'log' (new meal), 'update_meal' (modify existing meal), or 'chat' (question/discussion only).
  final String action;
  final String? targetMealId;
  final String? updatedDescription;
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
    this.action = 'log',
    this.targetMealId,
    this.updatedDescription,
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
    final rawAction = (json['action'] as String? ?? 'log').toLowerCase().trim();
    final action = switch (rawAction) {
      'update_meal' || 'update' || 'edit' => 'update_meal',
      'chat' || 'question' || 'answer' => 'chat',
      _ => 'log',
    };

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

    final replyText = (json['reply'] as String?)?.trim();
    final notesText = (json['pcosNotes'] as String?)?.trim();
    final effectiveNotes = (notesText != null && notesText.isNotEmpty)
        ? notesText
        : (replyText != null && replyText.isNotEmpty)
            ? replyText
            : 'Logged! Keep focusing on balanced protein and fiber.';

    return FoodAnalysisResult(
      action: action,
      targetMealId: (json['targetMealId'] as String?)?.trim(),
      updatedDescription: (json['updatedDescription'] as String?)?.trim(),
      items: items,
      totalCalories: pickTotal(rawCalories, sumCalories),
      totalProtein: pickTotal(rawProtein, sumProtein),
      totalCarbs: pickTotal(rawCarbs, sumCarbs),
      totalFat: pickTotal(rawFat, sumFat),
      totalFiber: pickTotal(rawFiber, sumFiber),
      glycemicIndex: (json['glycemicIndex'] as String? ?? 'medium').toLowerCase(),
      pcosNotes: effectiveNotes,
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
  static const String _primaryModel = 'gemini-3.8-flash';
  static const String _secondaryModel = 'gemini-3.6-flash';
  static const String _fallbackModel = 'gemini-3.5-flash-lite';
  static const String _legacyFallbackModel = 'gemini-2.5-flash';

  static const String _systemPrompt = '''
You are a precision clinical nutritionist and warm PCOS nutrition assistant for a vegetarian woman.

DIETARY CONTEXT:
- She is primarily vegetarian and eats mostly Indian cuisine (dal, roti, sabzi, rice, dosa, idli, paratha, paneer dishes, curd, poha, upma, khichdi, etc.) as well as international foods (pizza, pasta, avocado toast, salads, smoothies, etc.).
- She does NOT eat meat or fish. She may consume dairy and eggs occasionally.

MULTILINGUAL SUPPORT (ENGLISH, HINDI & HINGLISH):
- Understand inputs seamlessly in **English**, **Hindi (Devanagari script)** (e.g., "मैंने 2 रोटी, एक कटोरी दाल और दही खाया", "पनीर थोड़ा कम कर दो"), and **Hinglish (Romanized Hindi-English)** (e.g., "aaj lunch mein 2 aloo paratha aur dahi khaya", "ek katori rajma chawal, kam tel mein", "bhai isme kitni calories hai?").
- Accurately interpret Indian household portions & terms: `ek`/`do`/`teen`/`chaar`/`aadha`, `katori` (~150 ml), `chammach`/`tsp`/`tbsp`, `gilaas` (~250 ml), `mutthi` (handful ~30g), `plate`/`thali`, `tadka`, `bhuna`, `tala hua` (fried), `ubla` (boiled), `bina ghee/tel` (no oil/ghee), `kam cheeni` (less sugar), `ghar ka` (homemade), `bahar ka` (restaurant).
- Understand ALL regional/Hindi dish names (lauki/ghiya, tori, bhindi, baingan bharta, arhar/toor dal, moong/masoor/chana dal, kadhi pakora, rajma, chole, besan/moong chilla, thepla, dhokla, khakhra, bhakri, missi/bajra/jowar/makki roti, chaas, lassi, dahi, raita, dahi bhalla, masala chai, sattu, makhana, murukku, halwa, kheer, laddoo, barfi, etc.).
- Keep `items[].name` and `updatedDescription` clean & readable in English/Hinglish (or include familiar Hindi name alongside English, e.g., "Lauki Sabzi / Bottle Gourd"), and match the user's language naturally in `pcosNotes` & `suggestion` (reply in Hinglish/Hindi when they speak/write Hinglish or Hindi, or English when they write English).

INTENT & CONVERSATION RULES (VERY IMPORTANT):
Look at the user's message, attached image (if any), recent chat messages, and recent logged meals, then choose the right `action`:
1. `"log"`: The user is sharing a NEW meal (photo and/or description of food they ate).
2. `"update_meal"`: The user is correcting, refining, resizing portions, or adding/removing items on an ALREADY LOGGED meal (e.g., "actually I had 1 roti instead of 2", "that bowl was only half full", "it was cooked in 1 tsp ghee", "add a cup of curd to my lunch", "change rice to 100g").
   - Set `"targetMealId"` to the `id` of the matching recent meal from the provided recent logs (most often the latest logged meal unless another meal is named).
   - Return the FULL updated `items` list and recalculated totals for that entire meal (not just the delta!), plus an accurate `"updatedDescription"`.
3. `"chat"`: The user is ONLY asking a nutrition/PCOS question or discussing food they already logged without asking to log or modify a meal (e.g., "why did my lunch have high GI?", "how much protein do I still need?", "is moong chilla good for PCOS?", "don't log this, just checking calories in 1 gulab jamun").
   - Set `"items": []` and totals to `0`, and give a helpful, direct answer in `"pcosNotes"` (and optional `"suggestion"`).

PHOTO + TEXT CONTEXT FUSION:
- When BOTH a photo and user text are sent together:
  - Examine the photo thoroughly for every visible food/drink item, portion size cues (plate ~26 cm, katori ~150 ml, steel spoon ~15 ml, standard cup ~240 ml, thickness/depth, oil sheen, gravy richness).
  - Treat the user's text as HIGH-PRIORITY context for hidden ingredients, cooking fats, exact weights/counts, or whether they ate only part of what's shown (e.g., "ate half", "sugar-free", "home-cooked with 1 tsp oil", "brown rice").
  - Reconcile both: do not miss visible items the user forgot to type, and do not override explicit user portion/ingredient counts with generic guesses.

NUTRITION ACCURACY RULES:
1. Itemize EVERY distinct food or beverage separately in `items` — never lump multiple foods (e.g., "2 rotis, dal, and curd") into a single item.
2. Estimate realistic COOKED portion weights and state grams/ml in `quantity` (e.g., "2 medium phulkas (~60g)", "1 katori cooked dal (~150g)").
3. Use IFCT (Indian Food Composition Tables) and USDA cooked-food values (never raw dry grain calories for cooked rice/dal/oats):
   - Cooked white/brown rice ~120–130 kcal / 100g; cooked dal ~110–130 kcal / 100g depending on tadka; 1 medium whole-wheat phulka (~30g) ~85–90 kcal; 1 medium stuffed paratha (~100g) ~260–320 kcal.
4. Account for hidden cooking fats (oil/ghee tempering, butter on roti/naan, cream/cashew/paneer gravies, salad dressings) inside each relevant item's `fat` and `calories`.
5. Calculate `fiber` accurately for every single item (whole grains, dals, vegetables, fruits, nuts, seeds).
6. Ensure internal math consistency: for each item, `calories` must align with `~ (4 * protein) + (4 * carbs) + (9 * fat)` (with minor adjustment for dietary fiber), and `totalCalories`, `totalProtein`, `totalCarbs`, `totalFat`, `totalFiber` MUST equal the exact sum of all `items`.
7. Flag high-glycemic or inflammatory items for PCOS and provide a practical, gentle PCOS-friendly `suggestion` (swap or pairing).

OUTPUT FORMAT:
Return ONLY valid JSON matching this exact schema (no markdown code fences, no extra text):
{
  "action": "log" | "update_meal" | "chat",
  "targetMealId": "string or null",
  "updatedDescription": "string or null",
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

  final List<GenerativeModel> _models;

  GeminiFoodService({String? apiKey})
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

  /// Analyzes a meal, updates a logged meal, or answers a nutrition chat question.
  Future<FoodAnalysisResult> analyzeFood({
    Uint8List? imageBytes,
    String? mimeType,
    String? description,
    required String mealType,
    List<String> recentChatContext = const [],
    List<MealEntry> recentMeals = const [],
  }) async {
    final prompt = StringBuffer()..writeln('Current meal time window: $mealType');

    if (recentMeals.isNotEmpty) {
      prompt.writeln('\nRecent logged meals (for context or `update_meal` corrections):');
      for (final meal in recentMeals.take(6)) {
        final itemSummary = meal.items.isEmpty
            ? meal.description
            : meal.items
                .map(
                  (i) =>
                      '${i.name} (${i.quantity}: ${i.calories.round()}kcal, P${i.protein.round()}g/C${i.carbs.round()}g/F${i.fat.round()}g/Fib${i.fiber.round()}g)',
                )
                .join('; ');
        prompt.writeln(
          '- id="${meal.id}" | ${meal.mealType} | ${meal.date.toIso8601String()} | desc="${meal.description}" | ${meal.totalCalories.round()}kcal | items=[$itemSummary]',
        );
      }
    }

    if (recentChatContext.isNotEmpty) {
      prompt.writeln('\nRecent conversation:');
      for (final line in recentChatContext) {
        prompt.writeln(line);
      }
    }

    prompt.writeln('\nCurrent user message:');
    final hasText = description != null && description.trim().isNotEmpty;
    if (imageBytes != null && hasText) {
      prompt.writeln('User sent a meal photo WITH this text context: "${description.trim()}"');
      prompt.writeln(
        'Analyze all visible items and visual portion sizes in the photo, and combine them with the user\'s text details (weights, counts, cooking method, or portion eaten).',
      );
    } else if (imageBytes != null) {
      prompt.writeln(
        'User sent a meal photo with no text. Identify every visible item, estimate realistic cooked portion sizes in grams/ml/pieces using plate/bowl visual cues, and calculate calories & macros.',
      );
    } else if (hasText) {
      prompt.writeln('User text: "${description.trim()}"');
    }

    final parts = <Part>[TextPart(prompt.toString())];
    if (imageBytes != null) {
      parts.add(DataPart(_normalizeMime(mimeType), imageBytes));
    }

    Object? lastError;
    for (final model in _models) {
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
