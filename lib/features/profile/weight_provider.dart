import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/weight_entry.dart';

const _uuid = Uuid();

/// State holding weight entries, overall progress, and moving average values.
class WeightState {
  final List<WeightEntry> entries;
  final List<double> movingAverages;
  final double latestWeight;
  final double weeklyAverage;
  final double weeklyDelta;
  final double overallDelta;
  final double lastCheckInDelta;
  final DateTime? lastLoggedDate;

  const WeightState({
    required this.entries,
    required this.movingAverages,
    required this.latestWeight,
    required this.weeklyAverage,
    required this.weeklyDelta,
    this.overallDelta = 0.0,
    this.lastCheckInDelta = 0.0,
    this.lastLoggedDate,
  });
}

/// Manages weight logging and computes a 7-day moving average to smooth daily fluctuations.
class WeightNotifier extends StateNotifier<WeightState> {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _weightsSub;

  WeightNotifier({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth,
        super(_buildState(const [])) {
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
        _weightsSub?.cancel();
        _weightsSub = null;
        state = _buildState(const []);
      }
    });
  }

  void _subscribe(String uid) {
    _weightsSub?.cancel();
    _weightsSub = _firestore
        .collection('users')
        .doc(uid)
        .collection('weights')
        .orderBy('date', descending: false)
        .snapshots()
        .listen(
      (snap) {
        final list =
            snap.docs.map((d) => WeightEntry.fromJson(d.data())).toList();
        state = _buildState(list);
      },
      onError: (_) {
        // Keep current state when offline.
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _weightsSub?.cancel();
    super.dispose();
  }

  /// Computes a rolling 7-entry moving average for [entries] sorted oldest-first.
  static List<double> computeMovingAverage(
    List<WeightEntry> sortedOldestFirst, {
    int window = 7,
  }) {
    final result = <double>[];
    for (var i = 0; i < sortedOldestFirst.length; i++) {
      final start = (i - window + 1) < 0 ? 0 : (i - window + 1);
      final slice = sortedOldestFirst.sublist(start, i + 1);
      final avg =
          slice.map((e) => e.weightKg).reduce((a, b) => a + b) / slice.length;
      result.add(double.parse(avg.toStringAsFixed(2)));
    }
    return result;
  }

  static WeightState _buildState(List<WeightEntry> raw) {
    final sorted = [...raw]..sort((a, b) => a.date.compareTo(b.date));
    final avgs = computeMovingAverage(sorted);
    final latest = sorted.isNotEmpty ? sorted.last.weightKg : 62.0;
    final first = sorted.isNotEmpty ? sorted.first.weightKg : latest;
    final prevEntry =
        sorted.length >= 2 ? sorted[sorted.length - 2].weightKg : latest;
    final weeklyAvg = avgs.isNotEmpty ? avgs.last : latest;
    final prevAvg = avgs.length >= 2 ? avgs.first : weeklyAvg;

    return WeightState(
      entries: sorted,
      movingAverages: avgs,
      latestWeight: latest,
      weeklyAverage: weeklyAvg,
      weeklyDelta: double.parse((weeklyAvg - prevAvg).toStringAsFixed(2)),
      overallDelta: double.parse((latest - first).toStringAsFixed(1)),
      lastCheckInDelta: double.parse((latest - prevEntry).toStringAsFixed(1)),
      lastLoggedDate: sorted.isNotEmpty ? sorted.last.date : null,
    );
  }

  /// Logs a new weight entry for [date].
  Future<void> logWeight(double weightKg, {DateTime? date}) async {
    final entry = WeightEntry(
      id: _uuid.v4(),
      userId: _auth.currentUser?.uid ?? 'local',
      date: date ?? DateTime.now(),
      weightKg: double.parse(weightKg.toStringAsFixed(1)),
    );

    final updated = [...state.entries, entry];
    state = _buildState(updated);

    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('weights')
          .doc(entry.id)
          .set(entry.toJson());
    }
  }

  /// Removes a weight entry by [id] and recomputes the moving average.
  Future<void> deleteWeight(String id) async {
    final updated = state.entries.where((e) => e.id != id).toList();
    state = _buildState(updated);

    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('weights')
          .doc(id)
          .delete();
    }
  }
}

/// Global Riverpod provider for weight tracking & moving average.
final weightProvider =
    StateNotifierProvider<WeightNotifier, WeightState>((ref) {
  return WeightNotifier();
});
