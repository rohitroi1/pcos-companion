import 'dart:math' as math;

import '../../domain/models/cycle_entry.dart';

/// Prediction summary computed from past logged cycles.
class CyclePrediction {
  final int averageCycleLength;
  final int averagePeriodDuration;
  final int? currentCycleDay;
  final String currentPhase;
  final DateTime? predictedStartMin;
  final DateTime? predictedStartMax;
  final int variabilityDays;

  const CyclePrediction({
    required this.averageCycleLength,
    required this.averagePeriodDuration,
    required this.currentCycleDay,
    required this.currentPhase,
    required this.predictedStartMin,
    required this.predictedStartMax,
    required this.variabilityDays,
  });

  /// Whether cycles show notable irregularity (common with PCOS).
  bool get isIrregular => variabilityDays >= 4;
}

/// Phase-specific wellness guidance tailored for PCOS.
class PhaseInsight {
  final String phase;
  final String title;
  final String moodTip;
  final String workoutTip;
  final String nutritionTip;

  const PhaseInsight({
    required this.phase,
    required this.title,
    required this.moodTip,
    required this.workoutTip,
    required this.nutritionTip,
  });
}

/// PCOS-aware cycle prediction and phase insight engine.
///
/// Instead of assuming a rigid 28-day cycle, this uses a rolling average
/// of up to the last 6 logged cycles and widens the prediction window
/// proportionally to observed cycle variability.
abstract final class CyclePredictor {
  static const int _maxHistoryCycles = 6;
  static const int _defaultCycleLength = 30;
  static const int _defaultPeriodDuration = 5;

  /// Computes predictions and current cycle status from [entries].
  static CyclePrediction analyze(
    List<CycleEntry> entries, {
    DateTime? today,
    int fallbackCycleLength = _defaultCycleLength,
  }) {
    final now = _normalize(today ?? DateTime.now());
    if (entries.isEmpty) {
      return CyclePrediction(
        averageCycleLength: fallbackCycleLength,
        averagePeriodDuration: _defaultPeriodDuration,
        currentCycleDay: null,
        currentPhase: 'follicular',
        predictedStartMin: null,
        predictedStartMax: null,
        variabilityDays: 2,
      );
    }

    // Sort newest first
    final sorted = [...entries]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));

    // Calculate cycle lengths between consecutive period starts (up to 6)
    final cycleLengths = <int>[];
    for (var i = 0; i < sorted.length - 1 && cycleLengths.length < _maxHistoryCycles; i++) {
      final newer = _normalize(sorted[i].startDate);
      final older = _normalize(sorted[i + 1].startDate);
      final diff = newer.difference(older).inDays;
      if (diff >= 15 && diff <= 120) {
        cycleLengths.add(diff);
      }
    }

    final int avgLength = cycleLengths.isEmpty
        ? fallbackCycleLength
        : (cycleLengths.reduce((a, b) => a + b) / cycleLengths.length).round();

    // Calculate variability (std dev) for PCOS prediction window
    int variability = 2;
    if (cycleLengths.length >= 2) {
      final mean = cycleLengths.reduce((a, b) => a + b) / cycleLengths.length;
      final variance = cycleLengths
              .map((l) => math.pow(l - mean, 2))
              .reduce((a, b) => a + b) /
          cycleLengths.length;
      variability = math.sqrt(variance).ceil().clamp(2, 10);
    } else {
      // Single cycle logged: use a gentle +/- 3 day PCOS window
      variability = 3;
    }

    // Average period duration
    final durations = sorted
        .where((e) => e.endDate != null)
        .take(_maxHistoryCycles)
        .map((e) => _normalize(e.endDate!).difference(_normalize(e.startDate)).inDays + 1)
        .where((d) => d >= 1 && d <= 12)
        .toList();
    final avgDuration = durations.isEmpty
        ? _defaultPeriodDuration
        : (durations.reduce((a, b) => a + b) / durations.length).round();

    final latestStart = _normalize(sorted.first.startDate);
    final cycleDay = now.difference(latestStart).inDays + 1;
    final phase = detectPhase(
      cycleDay: cycleDay,
      periodDuration: avgDuration,
      cycleLength: avgLength,
    );

    final expectedNext = latestStart.add(Duration(days: avgLength));
    final predictedMin = expectedNext.subtract(Duration(days: variability));
    final predictedMax = expectedNext.add(Duration(days: variability));

    return CyclePrediction(
      averageCycleLength: avgLength,
      averagePeriodDuration: avgDuration,
      currentCycleDay: cycleDay > 0 ? cycleDay : 1,
      currentPhase: phase,
      predictedStartMin: predictedMin,
      predictedStartMax: predictedMax,
      variabilityDays: variability,
    );
  }

  /// Determines the cycle phase based on [cycleDay], [periodDuration], and [cycleLength].
  static String detectPhase({
    required int cycleDay,
    int periodDuration = _defaultPeriodDuration,
    int cycleLength = _defaultCycleLength,
  }) {
    if (cycleDay <= periodDuration) {
      return 'menstrual';
    }
    // Ovulation typically occurs ~14 days before next period
    final ovulationDay = (cycleLength - 14).clamp(periodDuration + 2, cycleLength - 4);
    if (cycleDay < ovulationDay - 1) {
      return 'follicular';
    }
    if (cycleDay <= ovulationDay + 2) {
      return 'ovulatory';
    }
    return 'luteal';
  }

  /// Maps any calendar [date] to `'menstrual'`, `'predicted'`, `'follicular'`,
  /// `'ovulatory'`, `'luteal'`, or `null` (outside tracked/projected range).
  static String? phaseForDate(
    DateTime date,
    List<CycleEntry> entries,
    CyclePrediction prediction,
  ) {
    if (entries.isEmpty) return null;
    final target = _normalize(date);
    final avgDur = prediction.averagePeriodDuration;
    final avgLen = prediction.averageCycleLength;

    // 1. Check logged period days first
    for (final entry in entries) {
      final start = _normalize(entry.startDate);
      final end = entry.endDate != null
          ? _normalize(entry.endDate!)
          : start.add(Duration(days: avgDur - 1));
      if (!target.isBefore(start) && !target.isAfter(end)) {
        return 'menstrual';
      }
    }

    // 2. Check predicted next period window
    final min = prediction.predictedStartMin;
    final max = prediction.predictedStartMax;
    if (min != null && max != null) {
      final normMin = _normalize(min);
      final normMax = _normalize(max);
      if (!target.isBefore(normMin) && !target.isAfter(normMax)) {
        return 'predicted';
      }
    }

    // 3. Determine which cycle this date belongs to
    final sorted = [...entries]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final latestStart = _normalize(sorted.first.startDate);

    if (target.isBefore(_normalize(sorted.last.startDate))) {
      return null;
    }

    // Future projected cycle after predicted period window
    final expectedNext = latestStart.add(Duration(days: avgLen));
    if (max != null && target.isAfter(_normalize(max))) {
      final projectedEnd = expectedNext.add(Duration(days: avgLen - 1));
      if (target.isAfter(projectedEnd)) return null;
      final projDay = target.difference(expectedNext).inDays + 1;
      if (projDay <= avgDur) return 'predicted';
      return detectPhase(
        cycleDay: projDay,
        periodDuration: avgDur,
        cycleLength: avgLen,
      );
    }

    // Find the logged cycle start immediately on or before target
    for (var i = 0; i < sorted.length; i++) {
      final start = _normalize(sorted[i].startDate);
      if (!target.isBefore(start)) {
        final nextStart = i > 0 ? _normalize(sorted[i - 1].startDate) : null;
        final cycleLen =
            nextStart != null ? nextStart.difference(start).inDays : avgLen;
        final periodDur = sorted[i].endDate != null
            ? _normalize(sorted[i].endDate!).difference(start).inDays + 1
            : avgDur;
        final cycleDay = target.difference(start).inDays + 1;
        return detectPhase(
          cycleDay: cycleDay,
          periodDuration: periodDur,
          cycleLength: cycleLen.clamp(15, 120),
        );
      }
    }

    return null;
  }

  /// Returns PCOS-tailored mood outlook, workout, and nutrition tips for [phase].
  static PhaseInsight insightForPhase(String phase) {
    return switch (phase.toLowerCase()) {
      'menstrual' => const PhaseInsight(
          phase: 'menstrual',
          title: 'Menstrual Phase',
          moodTip:
              'Mood may feel inward, tired, or sensitive as estrogen & progesterone dip — rest without guilt.',
          workoutTip:
              'Be gentle with yourself — restorative yoga, stretching, or a light walk helps ease cramps.',
          nutritionTip:
              'Focus on iron-rich & warming foods like palak dal, rajma, ginger tea, and soaked almonds.',
        ),
      'follicular' => const PhaseInsight(
          phase: 'follicular',
          title: 'Follicular Phase',
          moodTip:
              'Rising estrogen often brings a brighter mood, clearer focus, and higher confidence.',
          workoutTip:
              'Energy is rising! Great time for strength training, brisk cardio, or trying a new workout.',
          nutritionTip:
              'Higher insulin sensitivity — enjoy balanced complex carbs like millet rotis, oats, and sprouts.',
        ),
      'ovulatory' => const PhaseInsight(
          phase: 'ovulatory',
          title: 'Ovulatory Phase',
          moodTip:
              'Estrogen & LH peak can boost sociability, motivation, and emotional energy.',
          workoutTip:
              'Peak energy window — ideal for strength circuits, cycling, or higher-intensity movement.',
          nutritionTip:
              'Support hormone balance with cruciferous veggies (broccoli, cauliflower), flaxseeds, and berries.',
        ),
      _ => const PhaseInsight(
          phase: 'luteal',
          title: 'Luteal Phase',
          moodTip:
              'Hormone shifts in PCOS can bring PMS, irritability, or anxiety — prioritize sleep & calm.',
          workoutTip:
              'Energy may dip — prioritize pilates, walking, or moderate strength without overtraining.',
          nutritionTip:
              'Combat cravings & bloating with magnesium-rich foods: pumpkin seeds, dark chocolate, and curd.',
        ),
    };
  }

  static DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);
}
