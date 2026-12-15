import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/data/blog_posts.dart';
import 'package:peppe_progetti/l10n/app_locale.dart';
import 'package:peppe_progetti/screens/auth_screen.dart';
import 'package:peppe_progetti/screens/classic_game_screen.dart';
import 'package:peppe_progetti/screens/common_area_screen.dart';
import 'package:peppe_progetti/screens/home_screen.dart';
import 'package:peppe_progetti/screens/multiplayer_game_screen.dart';
import 'package:peppe_progetti/screens/privacy_screen.dart';
import 'package:peppe_progetti/screens/scacchio_game_screen.dart';
import 'package:peppe_progetti/screens/settings_screen.dart';
import 'package:peppe_progetti/screens/theme_picker_screen.dart';
import 'package:peppe_progetti/screens/watch_rooms_screen.dart';
import 'package:peppe_progetti/screens/welcome_screen.dart';
import 'package:peppe_progetti/services/progress_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppLocale.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AppLocale.resetForTest();
  });

  group('lingua di default', () {
    test('dispositivo inglese o italiano, altrimenti italiano', () {
      expect(AppLocale.resolveDefaultLanguage('en'), 'en');
      expect(AppLocale.resolveDefaultLanguage('it'), 'it');
      expect(AppLocale.resolveDefaultLanguage('fr'), 'it');
      expect(AppLocale.resolveDefaultLanguage(null), 'it');
    });

    testWidgets('senza scelta salvata usa la lingua del dispositivo',
        (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await AppLocale.init();
      expect(AppLocale.current, 'en');

      AppLocale.resetForTest();
      tester.platformDispatcher.localeTestValue = const Locale('fr', 'FR');
      await AppLocale.init();
      expect(AppLocale.current, 'it');
    });

    testWidgets('la scelta salvata vince sul dispositivo e si salva',
        (tester) async {
      SharedPreferences.setMockInitialValues({'app_language': 'en'});
      tester.platformDispatcher.localeTestValue = const Locale('it', 'IT');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await AppLocale.init();
      expect(AppLocale.current, 'en');

      await AppLocale.setLanguage('it');
      expect(AppLocale.current, 'it');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('app_language'), 'it');

      await AppLocale.setLanguage('en');
      expect(prefs.getString('app_language'), 'en');
    });
  });

  group('traduzioni', () {
    test('in italiano i testi restano quelli scritti nel codice', () {
      expect(tr('Impostazioni'), 'Impostazioni');
      expect(tr('Tocca al Bianco'), 'Tocca al Bianco');
    });

    test('in inglese traduce interfaccia, modelli e blog', () {
      AppLocale.resetForTest('en');
      expect(tr('Impostazioni'), 'Settings');
      expect(tr('Area comune'), 'Shared area');
      expect(tr('Stanze video'), 'Video rooms');
      expect(tr('Tocca al Bianco'), 'White to move');
      expect(tr('Ciao, Mario!'), 'Hello, Mario!');
      expect(tr('Ciao, Mario\$x!'), 'Hello, Mario\$x!');
      expect(tr('Giocatore 5'), 'Player 5');
      expect(tr('Informativa privacy'), 'Privacy policy');
      // Tutti i post del blog hanno titolo, estratto e corpo tradotti.
      for (final post in blogPosts) {
        expect(tr(post.title), isNot(post.title), reason: post.slug);
        expect(tr(post.excerpt), isNot(post.excerpt), reason: post.slug);
        for (final paragraph in post.body) {
          expect(tr(paragraph), isNot(paragraph), reason: post.slug);
        }
      }
    });

    test('testo senza traduzione resta com’è, mai rotto', () {
      AppLocale.resetForTest('en');
      expect(tr('Ciao a tutti, ci vediamo domani'),
          'Ciao a tutti, ci vediamo domani');
    });
  });

  group('selettore lingua', () {
    Future<void> pumpTall(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppLocaleScope(child: MaterialApp(home: home)),
      );
      await tester.pump();
    }

    testWidgets('Impostazioni: cambio immediato e ritorno in italiano',
        (tester) async {
      await ProgressService.instance.init();
      await pumpTall(tester, const SettingsScreen());
      expect(find.text('Impostazioni'), findsOneWidget);
      expect(find.text('Lingua'), findsOneWidget);
      expect(find.text('Tema scuro'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pump();
      expect(AppLocale.current, 'en');
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Dark theme'), findsOneWidget);
      expect(find.text('Impostazioni'), findsNothing);

      await tester.tap(find.text('Italiano'));
      await tester.pump();
      expect(find.text('Impostazioni'), findsOneWidget);
      expect(find.text('Tema scuro'), findsOneWidget);
    });

    testWidgets('Welcome: selettore visibile e testi in inglese',
        (tester) async {
      await pumpTall(tester, const WelcomeScreen());
      expect(find.text('Continua da ospite'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pump();
      expect(find.text('Continue as guest'), findsOneWidget);
      expect(find.text('Sign up'), findsOneWidget);
      expect(find.text('Continua da ospite'), findsNothing);
    });

    testWidgets('Accesso: selettore visibile e form in inglese',
        (tester) async {
      await pumpTall(tester, const AuthScreen());
      expect(find.text('Ricordami'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pump();
      expect(find.text('Remember me'), findsOneWidget);
      expect(find.text('I forgot my password'), findsOneWidget);
      expect(find.text('Ricordami'), findsNothing);
    });

    testWidgets('Home: navigazione in inglese', (tester) async {
      await ProgressService.instance.init();
      AppLocale.resetForTest('en');
      await pumpTall(tester, const HomeScreen());
      for (final label in ['Games', 'Projects', 'Shared area']) {
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.text('Giochi'), findsNothing);
    });
  });

  group('schermate in inglese', () {
    final screens = <String, Widget>{
      'classici': const ClassicGameScreen(),
      'scacchio': const ScacchioGameScreen(),
      'multigiocatore': const MultiplayerGameScreen(),
      'area comune': const CommonAreaScreen(),
      'stanze video': const WatchRoomsScreen(),
      'privacy': const PrivacyScreen(),
      'temi': const ThemePickerScreen(),
    };
    for (final entry in screens.entries) {
      testWidgets('${entry.key} a 360px senza errori', (tester) async {
        await ProgressService.instance.init();
        AppLocale.resetForTest('en');
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          AppLocaleScope(child: MaterialApp(home: entry.value)),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: entry.key);
      });
    }
  });
}
