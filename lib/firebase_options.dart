import 'package:firebase_core/firebase_core.dart';

/// Credenziali Firebase dell'app.
///
/// DA COMPILARE: sostituisci i segnaposto INSERISCI_API_KEY e
/// INSERISCI_APP_ID_ANDROID con i valori veri del progetto
/// scacchio-f27a6 (vedi FIREBASE_SETUP.md). Non mettere qui password
/// o chiavi private: questi sono i valori pubblici di configurazione
/// web/Android, gli stessi che sono già nel sito web.
///
/// Se i segnaposto restano, l'app funziona in Locale e l'Online
/// mostra "Salvataggio cloud non attivo" senza andare in crash.
class AppFirebaseOptions {
  static const bool configured =
      apiKey != 'INSERISCI_API_KEY' &&
      androidAppId != 'INSERISCI_APP_ID_ANDROID';

  static const String apiKey = 'INSERISCI_API_KEY';
  static const String androidAppId = 'INSERISCI_APP_ID_ANDROID';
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
