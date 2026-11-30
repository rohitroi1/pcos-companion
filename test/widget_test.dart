import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pcos_companion/app.dart';

void main() {
  testWidgets('PCOS Companion app renders onboarding screen', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: PcosCompanionApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to PCOS Companion'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}
