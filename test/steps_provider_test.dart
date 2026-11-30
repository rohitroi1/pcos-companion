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
}
