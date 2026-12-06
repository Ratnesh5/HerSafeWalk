import 'package:flutter_test/flutter_test.dart';

import 'package:hersafewalk/main.dart';
import 'package:hersafewalk/providers/safety_provider.dart';

void main() {
  testWidgets('HerSafeWalk renders home SOS button and navigation tabs',
      (WidgetTester tester) async {
    final provider = SafetyProvider();
    addTearDown(provider.dispose);

    await tester.pumpWidget(HerSafeWalkApp(provider: provider));
    await tester.pump();

    expect(find.text('HerSafeWalk'), findsOneWidget);
    expect(find.text('TAP FOR SOS'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Live Map'), findsOneWidget);
    expect(find.text('Contacts'), findsWidgets);
    expect(find.text('IoT Band'), findsWidgets);
  });
}
