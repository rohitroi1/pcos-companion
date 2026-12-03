import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_helpers.dart';
import '../../data/health/health_service.dart';
import '../profile/user_profile_provider.dart';

/// Sync status for Health Connect / HealthKit.
enum HealthSyncStatus {
  notConnected,
  connected,
  syncing,
  webManual,
}

/// State for daily steps, active calories from steps, and 7-day history.
class StepsState {
  final int todaySteps;
  final int stepGoal;
  final double activeCalories;
  final Map<DateTime, int> weeklySteps;
  final Map<DateTime, int> historySteps;
  final HealthSyncStatus status;
  final DateTime? lastSyncedAt;
  final String? errorMessage;

  const StepsState({
    required this.todaySteps,
    required this.stepGoal,
    required this.activeCalories,
    required this.weeklySteps,
    this.historySteps = const {},
    required this.status,
    this.lastSyncedAt,
    this.errorMessage,
  });

  double get progress =>
      stepGoal > 0 ? (todaySteps / stepGoal).clamp(0.0, 1.0) : 0.0;

  int get remainingSteps => (stepGoal - todaySteps).clamp(0, stepGoal);

  StepsState copyWith({
    int? todaySteps,
    int? stepGoal,
    double? activeCalories,
    Map<DateTime, int>? weeklySteps,
    Map<DateTime, int>? historySteps,
    HealthSyncStatus? status,
    DateTime? lastSyncedAt,
    String? errorMessage,
  }) {
    return StepsState(
      todaySteps: todaySteps ?? this.todaySteps,
      stepGoal: stepGoal ?? this.stepGoal,
      activeCalories: activeCalories ?? this.activeCalories,
      weeklySteps: weeklySteps ?? this.weeklySteps,
      historySteps: historySteps ?? this.historySteps,
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: errorMessage,
    );
  }
}

/// Provides [HealthService] instance.
final healthServiceProvider = Provider<HealthService>((ref) => HealthService());

/// Manages step syncing from Health Connect / HealthKit and manual web fallback.
class StepsNotifier extends StateNotifier<StepsState> with WidgetsBindingObserver {
  final HealthService _healthService;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _stepsSub;
  Timer? _autoSyncTimer;
  DateTime? _lastAutoSyncAttempt;

  StepsNotifier(this._healthService) : super(_initialState()) {
    _initFirestoreSync();
    _initAutoSync();
    _checkInitialPermissions();
  }

  void _initAutoSync() {
    if (!_healthService.isPlatformSupported) return;
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // Safe no-op in pure unit tests without widget binding.
    }
    _autoSyncTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => autoSyncIfConnected(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      autoSyncIfConnected();
    }
  }

  /// Silently refreshes steps from Health Connect / HealthKit when connected.
  Future<void> autoSyncIfConnected() async {
    if (!_healthService.isPlatformSupported) return;
    if (state.status == HealthSyncStatus.syncing) return;
    final now = DateTime.now();
    if (_lastAutoSyncAttempt != null &&
        now.difference(_lastAutoSyncAttempt!) < const Duration(seconds: 10)) {
      return;
    }
    _lastAutoSyncAttempt = now;
    try {
      final hasPerm = await _healthService.hasPermissions();
      if (hasPerm) {
        await syncFromHealthPlatform(silent: true);
      }
    } catch (_) {}
  }

  void _initFirestoreSync() {
    if (Firebase.apps.isEmpty) return;
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) {
      _subscribeSteps(current.uid);
    }
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _subscribeSteps(user.uid);
        // Push any steps synced locally before auth finished restoring.
        final nonZero = <DateTime, int>{
          for (final e in state.weeklySteps.entries)
            if (e.value > 0) e.key: e.value,
        };
        if (nonZero.isNotEmpty) {
          unawaited(_saveStepsToFirestore(nonZero));
        }
      } else {
        _stepsSub?.cancel();
        _stepsSub = null;
      }
    });
  }

  void _subscribeSteps(String uid) {
    _stepsSub?.cancel();
    _stepsSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('steps')
        .snapshots()
        .listen(
      (snap) {
        if (snap.docs.isEmpty) return;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final updatedWeekly = Map<DateTime, int>.from(state.weeklySteps);
        final updatedHistory = Map<DateTime, int>.from(state.historySteps);
        var todaySteps = state.todaySteps;
        var lastSyncedAt = state.lastSyncedAt;

        for (final doc in snap.docs) {
          final parsed = DateTime.tryParse(doc.id);
          final data = doc.data();
          final steps = (data['steps'] as num?)?.toInt();
          if (parsed == null || steps == null) continue;
          final day = DateTime(parsed.year, parsed.month, parsed.day);
          updatedHistory[day] = steps;
          if (updatedWeekly.containsKey(day)) {
            updatedWeekly[day] = steps;
          }
          if (day == today) {
            if (state.status != HealthSyncStatus.connected ||
                steps > todaySteps) {
              todaySteps = steps;
            }
            final rawTs = data['updatedAt'];
            if (rawTs is Timestamp) {
              final remoteTime = rawTs.toDate();
              if (lastSyncedAt == null || remoteTime.isAfter(lastSyncedAt)) {
                lastSyncedAt = remoteTime;
              }
            }
          }
        }
        state = state.copyWith(
          todaySteps: todaySteps,
          activeCalories: (todaySteps * 0.04).roundToDouble(),
          weeklySteps: updatedWeekly,
          historySteps: updatedHistory,
          lastSyncedAt: lastSyncedAt,
        );
      },
      onError: (_) {
        // Keep local state when offline.
      },
    );
  }

  Future<void> _saveStepsToFirestore(Map<DateTime, int> daySteps) async {
    if (Firebase.apps.isEmpty || daySteps.isEmpty) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      final col = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('steps');
      for (final entry in daySteps.entries) {
        final docId = DateHelpers.formatIsoDate(entry.key);
        batch.set(
          col.doc(docId),
          {
            'date': docId,
            'steps': entry.value,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      await batch.commit().timeout(const Duration(seconds: 6));
    } catch (_) {
      // Offline writes stay queued in Firestore cache and sync automatically once online.
    }
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    _authSub?.cancel();
    _stepsSub?.cancel();
    super.dispose();
  }

  static StepsState _initialState() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final emptyWeekly = <DateTime, int>{
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)): 0,
    };

    return StepsState(
      todaySteps: 0,
      stepGoal: AppConstants.defaultStepGoal,
      activeCalories: 0,
      weeklySteps: emptyWeekly,
      status: kIsWeb ? HealthSyncStatus.webManual : HealthSyncStatus.notConnected,
    );
  }

  Future<void> _checkInitialPermissions() async {
    if (!_healthService.isPlatformSupported) return;
    try {
      final hasPerm = await _healthService.hasPermissions();
      if (hasPerm) {
        await syncFromHealthPlatform();
      }
    } catch (_) {
      // Ignore on devices without Health Connect installed yet.
    }
  }

  /// Requests permissions if needed and pulls today's + 7-day steps.
  Future<void> connectAndSync() async {
    if (!_healthService.isPlatformSupported) {
      state = state.copyWith(
        status: HealthSyncStatus.webManual,
        errorMessage: 'Health Connect sync is available on Android and iOS.',
      );
      return;
    }

    state = state.copyWith(status: HealthSyncStatus.syncing, errorMessage: null);
    try {
      final available = await _healthService.isHealthConnectAvailable();
      if (!available) {
        await _healthService.installHealthConnect();
        state = state.copyWith(
          status: HealthSyncStatus.notConnected,
          errorMessage:
              'Health Connect app is required on Android 12/13. Install it from Play Store, then tap Connect Health again.',
        );
        return;
      }

      final granted = await _healthService.requestPermissions();
      if (!granted) {
        state = state.copyWith(
          status: HealthSyncStatus.notConnected,
          errorMessage: 'Permission was not granted in Health Connect.',
        );
        return;
      }
      await syncFromHealthPlatform();
    } catch (e) {
      state = state.copyWith(
        status: HealthSyncStatus.notConnected,
        errorMessage:
            'Could not connect to Health Connect. Make sure Health Connect is installed.',
      );
    }
  }

  /// Pulls fresh step data from Health Connect / HealthKit.
  Future<void> syncFromHealthPlatform({bool silent = false}) async {
    if (!_healthService.isPlatformSupported) return;
    if (!silent) {
      state = state.copyWith(status: HealthSyncStatus.syncing, errorMessage: null);
    }
    try {
      final snapshot = await _healthService.fetchWeeklySnapshot();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final keepHigherLocalToday = snapshot.todaySteps == 0 &&
          state.todaySteps > 0 &&
          state.lastSyncedAt != null &&
          DateHelpers.isToday(state.lastSyncedAt!);

      final effectiveTodaySteps =
          keepHigherLocalToday ? state.todaySteps : snapshot.todaySteps;
      final effectiveCalories = keepHigherLocalToday
          ? state.activeCalories
          : snapshot.todayActiveCalories;

      final mergedWeekly = snapshot.weeklySteps.isNotEmpty
          ? Map<DateTime, int>.from(snapshot.weeklySteps)
          : Map<DateTime, int>.from(state.weeklySteps);
      if (effectiveTodaySteps > 0) {
        mergedWeekly[today] = effectiveTodaySteps;
      }

      final mergedHistory = Map<DateTime, int>.from(state.historySteps)
        ..addAll(mergedWeekly);
      state = state.copyWith(
        todaySteps: effectiveTodaySteps,
        activeCalories: effectiveCalories,
        weeklySteps: mergedWeekly,
        historySteps: mergedHistory,
        status: HealthSyncStatus.connected,
        lastSyncedAt: DateTime.now(),
        errorMessage: null,
      );
      await _saveStepsToFirestore(mergedWeekly);
      unawaited(_syncMonthlyHealthHistory());
    } catch (e) {
      if (!silent) {
        state = state.copyWith(
          status: HealthSyncStatus.notConnected,
          errorMessage: 'Sync failed — please try again.',
        );
      }
    }
  }

  Future<void> _syncMonthlyHealthHistory() async {
    try {
      final monthly = await _healthService.fetchHistorySteps(days: 30);
      if (monthly.isEmpty) return;
      final mergedHistory = Map<DateTime, int>.from(state.historySteps)
        ..addAll(monthly);
      state = state.copyWith(historySteps: mergedHistory);
      await _saveStepsToFirestore(monthly);
    } catch (_) {}
  }

  /// Updates the daily step goal in [StepsState].
  void setStepGoal(int goal) {
    if (goal > 0 && goal != state.stepGoal) {
      state = state.copyWith(stepGoal: goal);
    }
  }

  /// Allows manual step entry (used on Web or when Health Connect isn't connected).
  void setManualSteps(int steps) {
    final safeSteps = steps.clamp(0, 100000);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final updatedWeekly = Map<DateTime, int>.from(state.weeklySteps)
      ..[today] = safeSteps;
    final updatedHistory = Map<DateTime, int>.from(state.historySteps)
      ..[today] = safeSteps;

    // Rough estimate: ~0.04 kcal per step
    final estimatedCal = (safeSteps * 0.04).roundToDouble();

    state = state.copyWith(
      todaySteps: safeSteps,
      activeCalories: estimatedCal,
      weeklySteps: updatedWeekly,
      historySteps: updatedHistory,
      lastSyncedAt: DateTime.now(),
    );
    unawaited(_saveStepsToFirestore({today: safeSteps}));
  }

  /// Logs or updates steps for any past/selected [date].
  void setStepsForDate(DateTime date, int steps) {
    final safeSteps = steps.clamp(0, 100000);
    final day = DateTime(date.year, date.month, date.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) {
      setManualSteps(safeSteps);
      return;
    }
    final updatedWeekly = Map<DateTime, int>.from(state.weeklySteps);
    if (updatedWeekly.containsKey(day)) {
      updatedWeekly[day] = safeSteps;
    }
    final updatedHistory = Map<DateTime, int>.from(state.historySteps)
      ..[day] = safeSteps;
    state = state.copyWith(
      weeklySteps: updatedWeekly,
      historySteps: updatedHistory,
    );
    unawaited(_saveStepsToFirestore({day: safeSteps}));
  }
}

/// Global Riverpod provider for steps & health sync state.
final stepsProvider = StateNotifierProvider<StepsNotifier, StepsState>((ref) {
  final notifier = StepsNotifier(ref.watch(healthServiceProvider));
  final initialGoal = ref.read(userProfileProvider).valueOrNull?.stepGoal;
  if (initialGoal != null) {
    notifier.setStepGoal(initialGoal);
  }
  ref.listen<int?>(
    userProfileProvider.select((async) => async.valueOrNull?.stepGoal),
    (_, nextGoal) {
      if (nextGoal != null) {
        notifier.setStepGoal(nextGoal);
      }
    },
  );
  return notifier;
});
