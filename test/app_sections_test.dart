import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/data/blog_posts.dart';
import 'package:peppe_progetti/screens/auth_screen.dart';
import 'package:peppe_progetti/screens/home_screen.dart';
import 'package:peppe_progetti/services/progress_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Carica Roboto vero (come sul telefono) se è nel SDK Flutter:
/// senza, il font di test è molto più largo e le etichette sembrano
/// andare a capo anche quando sul telefono stanno su una riga.
Future<void> _loadRoboto() async {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    for (final base in [
      '${dir.path}/artifacts/material_fonts',
      '${dir.path}/cache/artifacts/material_fonts',
      '${dir.path}/bin/cache/artifacts/material_fonts',
    ]) {
      final regular = File('$base/Roboto-Regular.ttf');
      if (regular.existsSync()) {
        final loader = FontLoader('Roboto');
        for (final name in [
          'Roboto-Regular.ttf',
          'Roboto-Medium.ttf',
          'Roboto-Bold.ttf',
        ]) {
          final file = File('$base/$name');
          if (file.existsSync()) {
            loader.addFont(
                Future.value(file.readAsBytesSync().buffer.asByteData()));
          }
        }
        await loader.load();
        return;
      }
    }
    dir = dir.parent;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadRoboto);

  test('blog senza progetti rimossi, ultimo post coerente', () {
    expect(blogPosts.length, 12);
    expect(blogPosts.first.slug, 'la-radio-ha-un-nome-fox-radio');
    expect(blogPosts.first.date, '2026-12-18');
    for (final post in blogPosts) {
      final text = '${post.slug} ${post.title} ${post.excerpt} '
          '${post.body.join(' ')}';
      expect(text.toLowerCase(), isNot(contains('tube')));
    }
  });

  testWidgets('account loggato: niente testo ospite, badge admin',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [
            AccountStatusCard(
              displayName: 'test',
              email: 'utente@example.com',
              isAdmin: true,
              onSaveNickname: (_) async => null,
              onChangePassword: (_, __) async => null,
              onResetPassword: () async => null,
              onDeleteAccount: (_) async => null,
              onSignOut: () {},
              onPrivacy: () {},
            ),
          ]),
        ),
      ),
    );
    expect(find.text('Sei connesso come'), findsOneWidget);
    expect(find.text('test'), findsWidgets);
    expect(find.text('utente@example.com'), findsOneWidget);
    expect(find.text('Amministratore'), findsOneWidget);
    expect(find.text('Esci'), findsOneWidget);
    expect(find.text('Cambia nickname'), findsOneWidget);
    expect(find.text('Cambia password'), findsWidgets);
    expect(find.text('Password attuale'), findsOneWidget);
    expect(find.text('Nuova password (almeno 6 caratteri)'), findsOneWidget);
    expect(find.text('Ripeti la nuova password'), findsOneWidget);
    expect(find.text("Oppure inviami un'email per reimpostare la password"),
        findsOneWidget);
    expect(find.text('Informativa privacy'), findsOneWidget);
    expect(find.text('Elimina i miei dati e il mio account'), findsOneWidget);
    expect(find.textContaining('Da ospite'), findsNothing);
  });

  testWidgets('account normale: nessun badge amministratore', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [
            AccountStatusCard(
              displayName: 'Giocatore',
              email: 'giocatore@example.com',
              isAdmin: false,
              onSaveNickname: (_) async => null,
              onChangePassword: (_, __) async => null,
              onResetPassword: () async => null,
              onDeleteAccount: (_) async => null,
              onSignOut: () {},
              onPrivacy: () {},
            ),
          ]),
        ),
      ),
    );
    expect(find.text('Amministratore'), findsNothing);
    expect(find.textContaining('Da ospite'), findsNothing);
  });

  testWidgets('ospite: form di accesso e nota ospite', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    expect(find.textContaining('Da ospite puoi giocare in locale'),
        findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accedi'), findsOneWidget);
    expect(find.text('Non hai un account? Crealo'), findsOneWidget);
    expect(find.text('Esci'), findsNothing);
    expect(find.text('Sei connesso come'), findsNothing);
    expect(find.text('Cambia password'), findsNothing);
    expect(find.text('Elimina i miei dati e il mio account'), findsNothing);
    expect(find.text('Informativa privacy'), findsOneWidget);
  });

  testWidgets('cambio password: validazioni e invio', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    String? sentCurrent;
    String? sentNext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              AccountStatusCard(
                displayName: 'test',
                email: 'utente@example.com',
                isAdmin: false,
                onSaveNickname: (_) async => null,
                onChangePassword: (current, next) async {
                  sentCurrent = current;
                  sentNext = next;
                  return null;
                },
                onResetPassword: () async => null,
                onDeleteAccount: (_) async => null,
                onSignOut: () {},
                onPrivacy: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final fields = find.byType(TextField);
    // nickname, password attuale, nuova, ripeti
    await tester.enterText(fields.at(1), 'vecchia1');
    await tester.enterText(fields.at(2), 'nuova123');
    await tester.enterText(fields.at(3), 'diversa1');
    await tester
        .ensureVisible(find.widgetWithText(FilledButton, 'Cambia password'));
    await tester.tap(find.widgetWithText(FilledButton, 'Cambia password'));
    await tester.pump();
    expect(find.text('Le due nuove password non coincidono.'), findsOneWidget);
    expect(sentNext, isNull);

    await tester.enterText(fields.at(3), 'nuova123');
    await tester.tap(find.widgetWithText(FilledButton, 'Cambia password'));
    await tester.pump();
    expect(sentCurrent, 'vecchia1');
    expect(sentNext, 'nuova123');
    expect(find.textContaining('Password cambiata.'), findsOneWidget);
  });

  for (final width in [360.0, 390.0]) {
    testWidgets('bottom nav e Progetti a ${width.toInt()}px', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await ProgressService.instance.init();
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pump();

      // Etichette su una riga e allineate tra loro.
      final labels = [
        'Home',
        'Giochi',
        'Progetti',
        'Blog',
        'Area comune',
        'Proponi idea'
      ];
      final tops = <double>[];
      for (final label in labels) {
        final finder = find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        );
        expect(finder, findsOneWidget, reason: label);
        final rect = tester.getRect(finder);
        expect(rect.height, lessThan(22), reason: '$label su una riga');
        tops.add(rect.top);
      }
      for (final top in tops) {
        expect((top - tops.first).abs(), lessThan(2));
      }
      expect(find.text("Proponi un'idea"), findsNothing);
      // Niente card Area comune in Home: è una sezione a parte.
      expect(find.textContaining('Online ora'), findsNothing);

      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Area comune'),
      ));
      await tester.pump();
      expect(find.textContaining('chi è online'), findsWidgets);

      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      ));
      await tester.pump();

      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Progetti'),
      ));
      await tester.pump();
      expect(
          find.textContaining('volpe sta aprendo i progetti'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Fox\'n Games — il sito'),
        200,
      );
      expect(find.text('Fox\'n Games — il sito'), findsOneWidget);
      expect(find.text("Sei nell'app"), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Apri il sito'), findsOneWidget);
      expect(find.text('Questo sito'), findsNothing);
      expect(find.text('Lo stai usando'), findsNothing);
      expect(find.textContaining('tube'), findsNothing);
      expect(find.text('Chi sono'), findsNothing);
      expect(find.textContaining('Grotte'), findsNothing);
      expect(find.textContaining('receptionist'), findsNothing);

      await tester.tap(find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      ));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.textContaining('Sono Peppe: faccio giochi, app e disegni'),
        300,
      );
      expect(find.textContaining('Sono Peppe: faccio giochi, app e disegni'),
          findsOneWidget);
    });
  }
}
