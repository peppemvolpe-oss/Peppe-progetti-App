import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/screens/home_screen.dart';
import 'package:peppe_progetti/services/progress_service.dart';
import 'package:peppe_progetti/widgets/fox_worker_animation.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('volpe operaia cambia mestiere e messaggio', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FoxWorkerAnimation(kind: FoxWorkerKind.idraulico),
        ),
      ),
    );
    expect(find.textContaining('volpe idraulico'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('tocco icona attiva torna in alto', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await ProgressService.instance.init();
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    final scrollable =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scrollable.position.pixels, greaterThan(0));

    await tester.tap(find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Home'),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(scrollable.position.pixels, 0);
  });
}
