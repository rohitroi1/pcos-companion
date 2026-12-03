import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/date_helpers.dart';

/// Daily lifestyle & cycle-affecting trigger log (sleep, stress, alcohol, cannabis, intimacy).
class LifestyleEntry {
  final DateTime date;
  final String sleepQuality; // poor | fair | good
  final String stressLevel; // low | moderate | high
  final String alcohol; // none | light | heavy
  final bool cannabisUsed;
  final bool hadSex;
  final bool hadOrgasm;

  const LifestyleEntry({
    required this.date,
    this.sleepQuality = 'good',
    this.stressLevel = 'low',
    this.alcohol = 'none',
    this.cannabisUsed = false,
    this.hadSex = false,
    this.hadOrgasm = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'date': Timestamp.fromDate(date),
      'sleepQuality': sleepQuality,
      'stressLevel': stressLevel,
      'alcohol': alcohol,
      'cannabisUsed': cannabisUsed,
      'hadSex': hadSex,
      'hadOrgasm': hadOrgasm,
    };
  }

  Map<String, dynamic> toLocalJson() {
    return {
      'date': date.toIso8601String(),
      'sleepQuality': sleepQuality,
      'stressLevel': stressLevel,
      'alcohol': alcohol,
      'cannabisUsed': cannabisUsed,
      'hadSex': hadSex,
      'hadOrgasm': hadOrgasm,
    };
  }

  factory LifestyleEntry.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date'];
    DateTime parsed = DateTime.now();
    if (rawDate is Timestamp) {
      parsed = rawDate.toDate();
    } else if (rawDate is String) {
      parsed = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    return LifestyleEntry(
      date: parsed,
      sleepQuality: json['sleepQuality'] as String? ?? 'good',
      stressLevel: json['stressLevel'] as String? ?? 'low',
      alcohol: json['alcohol'] as String? ?? 'none',
      cannabisUsed: json['cannabisUsed'] as bool? ?? false,
      hadSex: json['hadSex'] as bool? ?? false,
      hadOrgasm: json['hadOrgasm'] as bool? ?? false,
    );
  }
}

/// Manages daily lifestyle & trigger logs locally and in Firestore (`users/{uid}/lifestyle/{yyyy-MM-dd}`).
class LifestyleNotifier extends StateNotifier<Map<String, LifestyleEntry>> {
  static const String _localKeyPrefix = 'lifestyle_entries_v1';

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _lifestyleSub;

  LifestyleNotifier({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth,
        super(const {}) {
    _loadLocalEntries();
    _initSync();
  }

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  String get _localStorageKey {
    if (_authOverride == null && Firebase.apps.isEmpty) {
      return '${_localKeyPrefix}_local';
    }
    final uid = _auth.currentUser?.uid ?? 'local';
    return '${_localKeyPrefix}_$uid';
  }

  Future<void> _loadLocalEntries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localStorageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final loaded = <String, LifestyleEntry>{};
      decoded.forEach((key, val) {
        if (val is Map<String, dynamic>) {
          loaded[key] = LifestyleEntry.fromJson(val);
        }
      });
      if (loaded.isNotEmpty) {
        state = {...loaded, ...state};
      }
    } catch (_) {
      // Ignore storage read errors cleanly.
    }
  }

  Future<void> _saveLocalEntries(Map<String, LifestyleEntry> entries) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = entries.map((k, v) => MapEntry(k, v.toLocalJson()));
      await prefs.setString(_localStorageKey, jsonEncode(payload));
    } catch (_) {
      // Ignore storage write errors cleanly.
    }
  }

  void _initSync() {
    if (_authOverride == null && Firebase.apps.isEmpty) return;
    final current = _auth.currentUser;
    if (current != null) {
      _subscribe(current.uid);
    }
    _authSub = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _loadLocalEntries();
        _subscribe(user.uid);
      } else {
        _lifestyleSub?.cancel();
        _lifestyleSub = null;
        state = const {};
        _loadLocalEntries();
      }
    });
  }

  void _subscribe(String uid) {
    _lifestyleSub?.cancel();
    _lifestyleSub = _firestore
        .collection('users')
        .doc(uid)
        .collection('lifestyle')
        .snapshots()
        .listen(
      (snap) {
        final remote = <String, LifestyleEntry>{};
        for (final doc in snap.docs) {
          remote[doc.id] = LifestyleEntry.fromJson(doc.data());
        }
        final merged = {...state, ...remote};
        state = merged;
        unawaited(_saveLocalEntries(merged));
      },
      onError: (_) {
        // Keep local entries when offline or if rules deny remote read.
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _lifestyleSub?.cancel();
    super.dispose();
  }

  LifestyleEntry? forDate(DateTime date) {
    return state[DateHelpers.formatIsoDate(date)];
  }

  Future<void> saveEntry(LifestyleEntry entry) async {
    final key = DateHelpers.formatIsoDate(entry.date);
    final updated = {...state, key: entry};
    state = updated;
    await _saveLocalEntries(updated);

    if (_authOverride == null && Firebase.apps.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('lifestyle')
            .doc(key)
            .set(entry.toJson(), SetOptions(merge: true))
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Already persisted locally; Firestore offline cache will sync when online.
      }
    }
  }

  Future<void> deleteEntry(DateTime date) async {
    final key = DateHelpers.formatIsoDate(date);
    final updated = {...state}..remove(key);
    state = updated;
    await _saveLocalEntries(updated);

    if (_authOverride == null && Firebase.apps.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('lifestyle')
            .doc(key)
            .delete()
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Local deletion already applied.
      }
    }
  }
}

/// Global Riverpod provider for daily lifestyle & trigger logs.
final lifestyleProvider =
    StateNotifierProvider<LifestyleNotifier, Map<String, LifestyleEntry>>(
        (ref) {
  return LifestyleNotifier();
});
