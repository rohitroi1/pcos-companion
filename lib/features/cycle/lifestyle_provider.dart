import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Manages daily lifestyle & trigger logs in Firestore (`users/{uid}/lifestyle/{yyyy-MM-dd}`).
class LifestyleNotifier extends StateNotifier<Map<String, LifestyleEntry>> {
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
    _initSync();
  }

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  void _initSync() {
    if (_authOverride == null && Firebase.apps.isEmpty) return;
    final current = _auth.currentUser;
    if (current != null) {
      _subscribe(current.uid);
    }
    _authSub = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _subscribe(user.uid);
      } else {
        _lifestyleSub?.cancel();
        _lifestyleSub = null;
        state = const {};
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
        final map = <String, LifestyleEntry>{};
        for (final doc in snap.docs) {
          map[doc.id] = LifestyleEntry.fromJson(doc.data());
        }
        state = map;
      },
      onError: (_) {
        // Ignore when offline.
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
    state = {...state, key: entry};

    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('lifestyle')
          .doc(key)
          .set(entry.toJson(), SetOptions(merge: true));
    }
  }
}

/// Global Riverpod provider for daily lifestyle & trigger logs.
final lifestyleProvider =
    StateNotifierProvider<LifestyleNotifier, Map<String, LifestyleEntry>>(
        (ref) {
  return LifestyleNotifier();
});
