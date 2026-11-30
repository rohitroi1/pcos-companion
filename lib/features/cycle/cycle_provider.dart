import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/firestore/cycle_repository.dart';
import '../../domain/models/cycle_entry.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../profile/user_profile_provider.dart';

const _uuid = Uuid();

/// Provides [CycleRepository] instance.
final cycleRepositoryProvider = Provider<CycleRepository>((ref) {
  return CycleRepository();
});

/// State holding logged cycles and derived PCOS-aware predictions.
class CycleState {
  final List<CycleEntry> entries;
  final CyclePrediction prediction;
  final bool isLoading;

  const CycleState({
    required this.entries,
    required this.prediction,
    this.isLoading = false,
  });

  CycleState copyWith({
    List<CycleEntry>? entries,
    CyclePrediction? prediction,
    bool? isLoading,
  }) {
    return CycleState(
      entries: entries ?? this.entries,
      prediction: prediction ?? this.prediction,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// Manages cycle entries, symptom logging, and PCOS-aware predictions.
///
/// Seeds sample history on first launch when not signed into Firebase so
/// the calendar and predictions are immediately meaningful.
class CycleNotifier extends StateNotifier<CycleState> {
  final CycleRepository _repository;
  int _fallbackCycleLength = 30;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<CycleEntry>>? _cyclesSub;

  CycleNotifier(this._repository)
      : super(
          CycleState(
            entries: const [],
            prediction: CyclePredictor.analyze(const []),
          ),
        ) {
    _initSync();
  }

  CyclePrediction _analyze(List<CycleEntry> entries) =>
      CyclePredictor.analyze(
        entries,
        fallbackCycleLength: _fallbackCycleLength,
      );

  /// Updates the user's baseline cycle length from their profile.
  void setFallbackCycleLength(int days) {
    if (days >= 15 && days != _fallbackCycleLength) {
      _fallbackCycleLength = days;
      state = state.copyWith(prediction: _analyze(state.entries));
    }
  }

  void _initSync() {
    if (Firebase.apps.isEmpty) return;
    if (FirebaseAuth.instance.currentUser != null) {
      _subscribeCycles();
    }
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _subscribeCycles();
      } else {
        _cyclesSub?.cancel();
        _cyclesSub = null;
        state = CycleState(
          entries: const [],
          prediction: _analyze(const []),
        );
      }
    });
  }

  void _subscribeCycles() {
    _cyclesSub?.cancel();
    _cyclesSub = _repository.watchCycles().listen(
      (remote) {
        state = CycleState(
          entries: remote,
          prediction: _analyze(remote),
        );
      },
      onError: (_) {
        // Keep current state when offline.
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _cyclesSub?.cancel();
    super.dispose();
  }

  /// Logs a new period or updates an existing [CycleEntry].
  Future<void> logPeriod({
    String? existingId,
    required DateTime startDate,
    DateTime? endDate,
    required String flowIntensity,
    String? notes,
  }) async {
    final normalizedStart = DateTime(startDate.year, startDate.month, startDate.day);
    final normalizedEnd = endDate != null
        ? DateTime(endDate.year, endDate.month, endDate.day)
        : null;

    final existingIndex = existingId != null
        ? state.entries.indexWhere((e) => e.id == existingId)
        : -1;

    final entry = existingIndex >= 0
        ? state.entries[existingIndex].copyWith(
            startDate: normalizedStart,
            endDate: normalizedEnd,
            flowIntensity: flowIntensity,
            notes: notes,
          )
        : CycleEntry(
            id: _uuid.v4(),
            userId: FirebaseAuth.instance.currentUser?.uid ?? 'local',
            startDate: normalizedStart,
            endDate: normalizedEnd,
            flowIntensity: flowIntensity,
            notes: notes,
            createdAt: DateTime.now(),
          );

    final updated = [...state.entries];
    if (existingIndex >= 0) {
      updated[existingIndex] = entry;
    } else {
      updated.insert(0, entry);
    }
    updated.sort((a, b) => b.startDate.compareTo(a.startDate));

    state = state.copyWith(
      entries: updated,
      prediction: CyclePredictor.analyze(updated),
    );

    await _repository.saveCycle(entry);
  }

  /// Updates symptoms on the cycle entry covering [date], or creates a symptom log entry.
  Future<void> logSymptoms({
    required DateTime date,
    required List<Symptom> symptoms,
  }) async {
    final target = DateTime(date.year, date.month, date.day);
    final updated = [...state.entries];

    // Attach to the most recent cycle starting on or before target
    final idx = updated.indexWhere((e) {
      final s = DateTime(e.startDate.year, e.startDate.month, e.startDate.day);
      return !s.isAfter(target);
    });

    if (idx >= 0) {
      final edited = updated[idx].copyWith(symptoms: symptoms);
      updated[idx] = edited;
      state = state.copyWith(
        entries: updated,
        prediction: CyclePredictor.analyze(updated),
      );
      await _repository.saveCycle(edited);
    } else {
      final created = CycleEntry(
        id: _uuid.v4(),
        userId: FirebaseAuth.instance.currentUser?.uid ?? 'local',
        startDate: target,
        flowIntensity: 'spotting',
        symptoms: symptoms,
        createdAt: DateTime.now(),
      );
      updated.insert(0, created);
      state = state.copyWith(
        entries: updated,
        prediction: CyclePredictor.analyze(updated),
      );
      await _repository.saveCycle(created);
    }
  }

  /// Deletes a cycle entry by [id].
  Future<void> deleteCycle(String id) async {
    final updated = state.entries.where((e) => e.id != id).toList();
    state = state.copyWith(
      entries: updated,
      prediction: CyclePredictor.analyze(updated),
    );
    await _repository.deleteCycle(id);
  }
}

/// Global Riverpod provider for cycle tracking state.
final cycleProvider = StateNotifierProvider<CycleNotifier, CycleState>((ref) {
  final notifier = CycleNotifier(ref.watch(cycleRepositoryProvider));
  final initialLen =
      ref.read(userProfileProvider).valueOrNull?.averageCycleLength;
  if (initialLen != null) {
    notifier.setFallbackCycleLength(initialLen);
  }
  ref.listen<int?>(
    userProfileProvider.select((a) => a.valueOrNull?.averageCycleLength),
    (_, nextLen) {
      if (nextLen != null) {
        notifier.setFallbackCycleLength(nextLen);
      }
    },
  );
  return notifier;
});
