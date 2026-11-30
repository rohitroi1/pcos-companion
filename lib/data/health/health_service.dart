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

    final todaySteps =
        await _health.getTotalStepsInInterval(todayStart, now) ?? 0;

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
    if (activeCalories == 0 && todaySteps > 0) {
      activeCalories = (todaySteps * 0.04).roundToDouble();
    }

    // Past 7 days step counts
    final weeklySteps = <DateTime, int>{};
    for (var i = 6; i >= 0; i--) {
      final dayStart = todayStart.subtract(Duration(days: i));
      final dayEnd = i == 0 ? now : dayStart.add(const Duration(days: 1));
      final steps = await _health.getTotalStepsInInterval(dayStart, dayEnd) ?? 0;
      weeklySteps[dayStart] = steps;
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
