import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists AI chat messages locally for up to [retention] (default 3 days).
abstract final class ChatHistoryStore {
  static const Duration retention = Duration(days: 3);
  static const int _maxMessages = 80;

  /// Loads non-expired chat entries (within the last 3 days).
  static Future<List<Map<String, dynamic>>> load(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      final cutoff = DateTime.now().subtract(retention);
      final valid = <Map<String, dynamic>>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final ts = DateTime.tryParse(item['ts'] as String? ?? '');
        if (ts != null && ts.isAfter(cutoff)) {
          valid.add(item);
        }
      }
      if (valid.length != decoded.length) {
        await prefs.setString(key, jsonEncode(valid));
      }
      return valid;
    } catch (_) {
      return const [];
    }
  }

  /// Saves [entries] after pruning items older than 3 days.
  static Future<void> save(
    String key,
    List<Map<String, dynamic>> entries,
  ) async {
    try {
      final cutoff = DateTime.now().subtract(retention);
      final pruned = entries.where((e) {
        final ts = DateTime.tryParse(e['ts'] as String? ?? '');
        return ts == null || ts.isAfter(cutoff);
      }).toList();
      final trimmed = pruned.length > _maxMessages
          ? pruned.sublist(pruned.length - _maxMessages)
          : pruned;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(trimmed));
    } catch (_) {}
  }

  /// Clears stored chat history for [key].
  static Future<void> clear(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } catch (_) {}
  }
}
