import 'package:firebase_core/firebase_core.dart';

/// Credenziali Firebase dell'app.
///
/// DA COMPILARE: sostituisci il segnaposto INSERISCI_APP_ID_ANDROID
/// con il valore vero del progetto scacchio-f27a6 (vedi FIREBASE_SETUP.md).
/// La chiave API qui sotto e' gia' quella pubblica del sito web.
/// Non mettere qui password o chiavi private.
///
/// Se il segnaposto resta, l'app funziona in Locale e l'Online
/// mostra "Salvataggio cloud non attivo" senza andare in crash.
class AppFirebaseOptions {
  static const bool configured =
      apiKey != 'INSERISCI_API_KEY' &&
      androidAppId != 'INSERISCI_APP_ID_ANDROID';

  static const String apiKey = 'AIzaSyA1KFlCMiHNB5a3JaY4GVAccyaA4c5NhhY';
  static const String androidAppId = '1:405875307919:android:c1da8173f1cbb0a1e9c7fa';
  static const String messagingSenderId = '405875307919';
  static const String projectId = 'scacchio-f27a6';
  static const String databaseUrl =
      'https://scacchio-f27a6-default-rtdb.europe-west1.firebasedatabase.app';
  static const String authDomain = 'scacchio-f27a6.firebaseapp.com';
  static const String storageBucket = 'scacchio-f27a6.firebasestorage.app';

  static FirebaseOptions get currentPlatform => const FirebaseOptions(
        apiKey: apiKey,
        appId: androidAppId,
        messagingSenderId: messagingSenderId,
        projectId: projectId,
        databaseURL: databaseUrl,
        authDomain: authDomain,
        storageBucket: storageBucket,
      );
}
