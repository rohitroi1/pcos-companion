/// Copy this file to `api_keys.dart` (gitignored) and add your Gemini API keys.
abstract final class ApiKeys {
  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: 'YOUR_PRIMARY_GEMINI_API_KEY',
  );

  static const List<String> geminiApiKeys = [
    geminiApiKey,
    'YOUR_FALLBACK_GEMINI_API_KEY_1',
    'YOUR_FALLBACK_GEMINI_API_KEY_2',
  ];

  static List<String> resolveGeminiKeys([String? override]) {
    final seen = <String>{};
    final result = <String>[];
    for (final key in [
      if (override != null && override.trim().isNotEmpty) override.trim(),
      ...geminiApiKeys,
    ]) {
      if (key.isNotEmpty && seen.add(key)) {
        result.add(key);
      }
    }
    return result;
  }
}
