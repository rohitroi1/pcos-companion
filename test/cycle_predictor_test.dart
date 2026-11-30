import 'package:flutter_test/flutter_test.dart';

import 'package:pcos_companion/domain/models/cycle_entry.dart';
import 'package:pcos_companion/domain/usecases/cycle_predictor.dart';

void main() {
  group('CyclePredictor', () {
    test('returns fallback defaults when no entries exist', () {
      final prediction = CyclePredictor.analyze(
        const [],
        today: DateTime(2026, 11, 29),
      );

      expect(prediction.averageCycleLength, 30);
      expect(prediction.currentCycleDay, isNull);
      expect(prediction.predictedStartMin, isNull);
      expect(prediction.predictedStartMax, isNull);
    });

    test('computes rolling average and wider window for irregular PCOS cycles', () {
      final entries = [
        CycleEntry(
          id: '1',
          userId: 'u1',
          startDate: DateTime(2026, 11, 15),
          endDate: DateTime(2026, 11, 19),
          createdAt: DateTime(2026, 11, 15),
        ),
        CycleEntry(
          id: '2',
          userId: 'u1',
          startDate: DateTime(2026, 10, 10), // 36 days prior
          endDate: DateTime(2026, 10, 14),
          createdAt: DateTime(2026, 10, 10),
        ),
        CycleEntry(
          id: '3',
          userId: 'u1',
          startDate: DateTime(2026, 9, 12), // 28 days prior
          endDate: DateTime(2026, 9, 16),
          createdAt: DateTime(2026, 9, 12),
        ),
      ];

      final prediction = CyclePredictor.analyze(
        entries,
        today: DateTime(2026, 11, 29),
      );

      // (36 + 28) / 2 = 32 days
      expect(prediction.averageCycleLength, 32);
      expect(prediction.currentCycleDay, 15);
      expect(prediction.isIrregular, isTrue);
      expect(prediction.predictedStartMin, isNotNull);
      expect(prediction.predictedStartMax, isNotNull);
    });

    test('detectPhase maps cycle days to menstrual, follicular, ovulatory, luteal', () {
      expect(CyclePredictor.detectPhase(cycleDay: 3, periodDuration: 5, cycleLength: 30), 'menstrual');
      expect(CyclePredictor.detectPhase(cycleDay: 10, periodDuration: 5, cycleLength: 30), 'follicular');
      expect(CyclePredictor.detectPhase(cycleDay: 16, periodDuration: 5, cycleLength: 30), 'ovulatory');
      expect(CyclePredictor.detectPhase(cycleDay: 24, periodDuration: 5, cycleLength: 30), 'luteal');
    });
  });
}
