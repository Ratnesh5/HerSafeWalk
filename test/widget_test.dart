import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hersafewalk/main.dart';
import 'package:hersafewalk/providers/safety_provider.dart';
import 'package:hersafewalk/views/fake_call_screen.dart';

void main() {
  testWidgets('HerSafeWalk renders home SOS button and navigation tabs',
      (WidgetTester tester) async {
    final provider = SafetyProvider();
    addTearDown(provider.dispose);

    await tester.pumpWidget(HerSafeWalkApp(provider: provider));
    await tester.pump();

    expect(find.text('HerSafeWalk'), findsOneWidget);
    expect(find.text('TAP FOR SOS'), findsOneWidget);
    expect(find.text('Fake Incoming Call (Mom)'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Live Map'), findsOneWidget);
    expect(find.text('Contacts'), findsWidgets);
    expect(find.text('IoT Band'), findsWidgets);
  });

  testWidgets('FakeCallScreen rings and transitions to active call on Answer',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FakeCallScreen(
          callerName: 'Mom',
          callerNumber: '+91 98765 43210',
        ),
      ),
    );

    expect(find.text('Incoming voice call'), findsOneWidget);
    expect(find.text('Mom'), findsOneWidget);
    expect(find.text('Answer'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.call));
    await tester.pump();

    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('Mute'), findsOneWidget);
    expect(find.text('Speaker'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:01'), findsOneWidget);
  });
}
