import 'package:flutter_test/flutter_test.dart';

import 'package:pcos_companion/data/health/health_service.dart';
import 'package:pcos_companion/features/steps/steps_provider.dart';

class _FakeHealthService extends HealthService {
  @override
  bool get isPlatformSupported => false;
}

void main() {
  group('StepsNotifier', () {
    test('setManualSteps updates todaySteps, progress, and active calories', () {
      final notifier = StepsNotifier(_FakeHealthService());
      notifier.setManualSteps(4000);

      expect(notifier.state.todaySteps, 4000);
      expect(notifier.state.progress, 0.5);
      expect(notifier.state.remainingSteps, 4000);
      expect(notifier.state.activeCalories, 160);
    });
  });

  group('HealthService.resolveBestStepCount', () {
    test('prefers higher Samsung Health source total over undercounted aggregate', () {
      final t1 = DateTime(2026, 12, 3, 8, 0);
      final t2 = DateTime(2026, 12, 3, 9, 0);
      final t3 = DateTime(2026, 12, 3, 12, 0);
      final best = HealthService.resolveBestStepCount(4200, [
        (
          sourceKey: 'com.sec.android.app.shealth',
          start: t1,
          end: t2,
          steps: 3100,
        ),
        (
          sourceKey: 'com.sec.android.app.shealth',
          start: t2,
          end: t3,
          steps: 2500,
        ),
      ]);
      expect(best, 5600);
    });

    test('deduplicates overlapping phone and watch intervals within same source', () {
      final t1 = DateTime(2026, 12, 3, 8, 0);
      final t2 = DateTime(2026, 12, 3, 9, 0);
      final t3 = DateTime(2026, 12, 3, 10, 0);
      final best = HealthService.resolveBestStepCount(3000, [
        (
          sourceKey: 'com.sec.android.app.shealth',
          start: t1,
          end: t2,
          steps: 2800,
        ),
        // Overlapping duplicate from second device sensor
        (
          sourceKey: 'com.sec.android.app.shealth',
          start: t1.add(const Duration(minutes: 10)),
          end: t2,
          steps: 3000,
        ),
        // Non-overlapping later walk
        (
          sourceKey: 'com.sec.android.app.shealth',
          start: t2,
          end: t3,
          steps: 1200,
        ),
      ]);
      expect(best, 4200);
    });
  });
}
