import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/classic_game_screen.dart';
import 'screens/home_screen.dart';
import 'screens/multiplayer_game_screen.dart';
import 'screens/scacchio_game_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/theme_picker_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/progress_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ProgressService.instance.init();
  // Firebase è facoltativo: senza credenziali l'app funziona in Locale.
  if (AppFirebaseOptions.configured) {
    try {
      await Firebase.initializeApp(
        options: AppFirebaseOptions.currentPlatform,
      );
    } catch (_) {
      // Online non attivo: l'app continua in locale.
    }
  }
  runApp(const PeppeProgettiApp());
}

class PeppeProgettiApp extends StatefulWidget {
  const PeppeProgettiApp({super.key});

  @override
  State<PeppeProgettiApp> createState() => _PeppeProgettiAppState();
}

class _PeppeProgettiAppState extends State<PeppeProgettiApp> {
  @override
  Widget build(BuildContext context) {
    // L'aspetto (tema chiaro/scuro, colore dell'app) si aggiorna subito
    // quando chi usa l'app lo cambia dalle Impostazioni.
    return ValueListenableBuilder<int>(
      valueListenable: ProgressService.instance.appearanceVersion,
      builder: (context, _, __) {
        final progress = ProgressService.instance;
        return MaterialApp(
          title: 'Peppe Progetti',
          debugShowCheckedModeBanner: false,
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
            '/scacchio': (_) => const ScacchioGameScreen(),
            '/multi': (_) => const MultiplayerGameScreen(),
            '/temi': (_) => const ThemePickerScreen(),
            '/impostazioni': (_) => const SettingsScreen(),
            '/accedi': (_) => const AuthScreen(),
          },
        );
      },
    );
  }
}
