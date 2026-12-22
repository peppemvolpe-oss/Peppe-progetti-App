import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/classic_game_screen.dart';
import 'screens/common_area_screen.dart';
import 'screens/home_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/multiplayer_game_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/watch_rooms_screen.dart';
import 'screens/theme_picker_screen.dart';
import 'screens/welcome_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/auth_service.dart';
import 'services/login_memory_service.dart';
import 'services/progress_service.dart';
import 'services/update_service.dart';
import 'widgets/fox_worker_animation.dart';
import 'l10n/app_locale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (details) => Material(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: FoxWorkerAnimation(
              error: true,
              message: tr(
                  'Ops, questa pagina si è inceppata. La volpe è già al lavoro: torna indietro e riprova.'),
            ),
          ),
        ),
      );
  await AppLocale.init();
  // Radio in background e a schermo spento. Sul web il player
  // funziona normalmente, senza servizio in background.
  if (!kIsWeb) {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.peppemvolpe.progetti.channel.radio',
        androidNotificationChannelName: 'Fox Radio',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidNotificationIcon: 'mipmap/ic_launcher',
      );
    } catch (error, stackTrace) {
      // Se il servizio non parte, l'app resta usabile e la radio
      // suona finché l'app è aperta. L'errore resta nei log e il
      // player accende il servizio di riserva al primo play.
      debugPrint('Fox Radio: init background fallita: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
  await ProgressService.instance.init();
  // Il servizio online è facoltativo: se non parte, l'app
  // funziona in locale e la diagnostica conserva il codice errore.
  if (AppFirebaseOptions.configured) {
    try {
      await Firebase.initializeApp(
        options: AppFirebaseOptions.currentPlatform,
      );
    } on FirebaseException catch (e) {
      if (e.code != 'duplicate-app') {
        AuthService.initErrorCode = e.code;
      }
    } catch (_) {
      AuthService.initErrorCode = 'init-failed';
    }
  } else {
    AuthService.initErrorCode = 'not-configured';
  }
  // "Ricordami" deselezionato: chiudi la sessione rimasta dalla
  // volta precedente, come se l'app si fosse disconnessa chiudendosi.
  try {
    if (await LoginMemoryService.instance.shouldSignOutOnStart() &&
        FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
  } catch (_) {}
  runApp(const AppLocaleScope(child: PeppeProgettiApp()));
}

class PeppeProgettiApp extends StatefulWidget {
  const PeppeProgettiApp({super.key});

  @override
  State<PeppeProgettiApp> createState() => _PeppeProgettiAppState();
}

class _PeppeProgettiAppState extends State<PeppeProgettiApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkForUpdate();
  }

  void _checkForUpdate() {
    final context = _navigatorKey.currentContext;
    if (context != null) UpdateService.checkForUpdate(context);
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    // L'aspetto (tema chiaro/scuro, colore dell'app) si aggiorna subito
    // quando chi usa l'app lo cambia dalle Impostazioni.
    return ValueListenableBuilder<int>(
      valueListenable: ProgressService.instance.appearanceVersion,
      builder: (context, _, __) {
        final progress = ProgressService.instance;
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Fox\'n Games',
          debugShowCheckedModeBanner: false,
          locale: Locale(AppLocale.current),
          supportedLocales: const [Locale('it'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: progress.appColor,
              brightness:
                  progress.darkMode ? Brightness.dark : Brightness.light,
            ),
            useMaterial3: true,
            fontFamily: 'Roboto',
          ),
          initialRoute: '/',
          routes: {
            // Alla prima apertura si vede la presentazione, poi la Home.
            '/': (_) => progress.welcomeSeen
                ? const HomeScreen()
                : const WelcomeScreen(),
            '/classici': (_) => const ClassicGameScreen(),
            '/multi': (_) => const MultiplayerGameScreen(),
            '/temi': (_) => const ThemePickerScreen(),
            '/impostazioni': (_) => const SettingsScreen(),
            '/accedi': (_) => const AuthScreen(),
            '/privacy': (_) => const PrivacyScreen(),
            '/area-comune': (_) => const CommonAreaScreen(),
            '/stanze-video': (_) => const WatchRoomsScreen(),
          },
        );
      },
    );
  }
}
