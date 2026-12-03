import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// Snapshot of synced health metrics for today and the past 7 days.
class HealthSyncSnapshot {
  final int todaySteps;
  final double todayActiveCalories;
  final Map<DateTime, int> weeklySteps;

  const HealthSyncSnapshot({
    required this.todaySteps,
    required this.todayActiveCalories,
    required this.weeklySteps,
  });
}

/// Cross-platform wrapper around Google Health Connect (Android) and Apple HealthKit (iOS).
///
/// Samsung Health data syncs automatically into Health Connect on Android 14+.
/// On Web, health APIs are unavailable, so [isPlatformSupported] returns false.
class HealthService {
  final Health _health = Health();
  bool _configured = false;

  static const List<HealthDataType> _requiredTypes = [
    HealthDataType.STEPS,
  ];

  static const List<HealthDataType> _readTypes = [
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.HEART_RATE,
  ];

  bool get isPlatformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _ensureConfigured() async {
    if (!_configured) {
      await _health.configure();
      _configured = true;
    }
  }

  /// Checks whether Health Connect is installed/available on Android (always true on iOS).
  Future<bool> isHealthConnectAvailable() async {
    if (!isPlatformSupported) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS) return true;
    await _ensureConfigured();
    return _health.isHealthConnectAvailable();
  }

  /// Opens the Play Store page to install Health Connect on Android < 14.
  Future<void> installHealthConnect() async {
    if (!isPlatformSupported || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    await _ensureConfigured();
    await _health.installHealthConnect();
  }

  /// Requests Health Connect / HealthKit read permissions for steps, active calories & heart rate.
  ///
  /// Returns `true` as long as [HealthDataType.STEPS] is granted (so optional types
  /// like active calories or heart rate never block step syncing).
  Future<bool> requestPermissions() async {
    if (!isPlatformSupported) return false;
    await _ensureConfigured();

    final permissions = _readTypes.map((_) => HealthDataAccess.READ).toList();
    final granted = await _health.requestAuthorization(
      _readTypes,
      permissions: permissions,
    );
    if (granted) return true;
    return hasPermissions();
  }

  /// Checks whether at least [HealthDataType.STEPS] read permission is granted.
  Future<bool> hasPermissions() async {
    if (!isPlatformSupported) return false;
    await _ensureConfigured();
    final result = await _health.hasPermissions(_requiredTypes);
    return result ?? false;
  }

  /// Computes an accurate step total by combining Health Connect's aggregate total
  /// with interval-deduplicated per-source sums (catching cases where Samsung Health
  /// intervals are under-reported by default Health Connect aggregation without
  /// double-counting overlapping phone + watch intervals).
  static int resolveBestStepCount(
    int aggregatedSteps,
    List<({String sourceKey, DateTime start, DateTime end, double steps})>
        rawPoints,
  ) {
    if (rawPoints.isEmpty) return aggregatedSteps;

    final bySource =
        <String, List<({DateTime start, DateTime end, double steps})>>{};
    for (final pt in rawPoints) {
      if (pt.steps <= 0) continue;
      final key = pt.sourceKey.trim().isEmpty ? 'unknown' : pt.sourceKey.trim();
      bySource.putIfAbsent(key, () => []).add((
        start: pt.start,
        end: pt.end,
        steps: pt.steps,
      ));
    }

    var bestSourceTotal = 0;
    for (final list in bySource.values) {
      list.sort((a, b) => a.start.compareTo(b.start));
      double sum = 0;
      DateTime? mergedEnd;
      double overlapBest = 0;

      for (final seg in list) {
        if (mergedEnd == null || !seg.start.isBefore(mergedEnd)) {
          // Non-overlapping interval: commit any prior overlap winner and start new window.
          sum += overlapBest;
          overlapBest = seg.steps;
          mergedEnd = seg.end;
        } else {
          // Overlapping interval from same app (e.g., phone + watch): keep higher count.
          if (seg.steps > overlapBest) overlapBest = seg.steps;
          if (seg.end.isAfter(mergedEnd)) mergedEnd = seg.end;
        }
      }
      sum += overlapBest;
      final rounded = sum.round();
      if (rounded > bestSourceTotal) {
        bestSourceTotal = rounded;
      }
    }

    return bestSourceTotal > aggregatedSteps ? bestSourceTotal : aggregatedSteps;
  }

  /// Reads today's steps, active calories, and daily steps for the past 7 days.
  Future<HealthSyncSnapshot> fetchWeeklySnapshot() async {
    if (!isPlatformSupported) {
      return const HealthSyncSnapshot(
        todaySteps: 0,
        todayActiveCalories: 0,
        weeklySteps: {},
      );
    }

    await _ensureConfigured();
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 6));

    // Fetch raw step points once across all 7 days to reconcile Samsung Health
    // records with Health Connect aggregate counts.
    final rawByDay = <DateTime,
        List<({String sourceKey, DateTime start, DateTime end, double steps})>>{};
    try {
      final points = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.STEPS],
        startTime: weekStart,
        endTime: now,
      );
      for (final p in points) {
        final val = p.value;
        if (val is NumericHealthValue) {
          final dayKey =
              DateTime(p.dateFrom.year, p.dateFrom.month, p.dateFrom.day);
          final sourceKey =
              p.sourceId.isNotEmpty ? p.sourceId : p.sourceName;
          rawByDay.putIfAbsent(dayKey, () => []).add((
            sourceKey: sourceKey,
            start: p.dateFrom,
            end: p.dateTo,
            steps: val.numericValue.toDouble(),
          ));
        }
      }
    } catch (_) {
      // Fallback safely to aggregate counts if point query is restricted.
    }

    // Past 7 days step counts
    final weeklySteps = <DateTime, int>{};
    for (var i = 6; i >= 0; i--) {
      final dayStart = todayStart.subtract(Duration(days: i));
      final dayEnd = i == 0 ? now : dayStart.add(const Duration(days: 1));
      final agg =
          await _health.getTotalStepsInInterval(dayStart, dayEnd) ?? 0;
      weeklySteps[dayStart] =
          resolveBestStepCount(agg, rawByDay[dayStart] ?? const []);
    }

    final todaySteps = weeklySteps[todayStart] ??
        resolveBestStepCount(
          await _health.getTotalStepsInInterval(todayStart, now) ?? 0,
          rawByDay[todayStart] ?? const [],
        );

    // Active calories today (fallback to step-based estimate if not granted/unavailable)
    double activeCalories = 0;
    try {
      final hasEnergyPerm = await _health.hasPermissions([
            HealthDataType.ACTIVE_ENERGY_BURNED,
          ]) ??
          false;
      if (hasEnergyPerm) {
        final energyPoints = await _health.getHealthDataFromTypes(
          types: [HealthDataType.ACTIVE_ENERGY_BURNED],
          startTime: todayStart,
          endTime: now,
        );
        for (final point in energyPoints) {
          final val = point.value;
          if (val is NumericHealthValue) {
            activeCalories += val.numericValue.toDouble();
          }
        }
      }
    } catch (_) {
      // Active energy may not be available on all devices.
    }
    final stepEstimate = (todaySteps * 0.04).roundToDouble();
    if (todaySteps > 0 && activeCalories < stepEstimate) {
      activeCalories = stepEstimate;
    }

    return HealthSyncSnapshot(
      todaySteps: todaySteps,
      todayActiveCalories: activeCalories,
      weeklySteps: weeklySteps,
    );
  }

  /// Fetches daily step totals for the past [days] days (e.g. 30–60 days).
  Future<Map<DateTime, int>> fetchHistorySteps({int days = 30}) async {
    if (!isPlatformSupported) return const {};
    await _ensureConfigured();
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final result = <DateTime, int>{};
    for (var i = days - 1; i >= 0; i--) {
      final dayStart = todayStart.subtract(Duration(days: i));
      final dayEnd = i == 0 ? now : dayStart.add(const Duration(days: 1));
      try {
        final steps =
            await _health.getTotalStepsInInterval(dayStart, dayEnd) ?? 0;
        if (steps > 0) result[dayStart] = steps;
      } catch (_) {}
    }
    return result;
  }
}
