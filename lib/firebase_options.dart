import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Configurazione del servizio online dell'app.
/// La chiave qui sotto è la chiave pubblica del progetto:
/// non mettere qui password o chiavi private.
class AppFirebaseOptions {
  static const bool configured = apiKey != 'INSERISCI_API_KEY' &&
      androidAppId != 'INSERISCI_APP_ID_ANDROID';

  static const String apiKey = 'AIzaSyA1KFlCMiHNB5a3JaY4GVAccyaA4c5NhhY';
  static const String androidAppId =
      '1:405875307919:android:c1da8173f1cbb0a1e9c7fa';

  /// AppId dell'app web Fox'n Games registrata in Firebase.
  static const String webAppId =
      '1:405875307919:web:21199b22f9d62257e9c7fa';
  static const String messagingSenderId = '405875307919';
  static const String projectId = 'scacchio-f27a6';
  static const String databaseUrl =
      'https://scacchio-f27a6-default-rtdb.europe-west1.firebasedatabase.app';
  static const String authDomain = 'scacchio-f27a6.firebaseapp.com';
  static const String storageBucket = 'scacchio-f27a6.firebasestorage.app';

  static FirebaseOptions get currentPlatform => FirebaseOptions(
        apiKey: apiKey,
        appId: kIsWeb && webAppId.isNotEmpty ? webAppId : androidAppId,
        messagingSenderId: messagingSenderId,
        projectId: projectId,
        databaseURL: databaseUrl,
        authDomain: authDomain,
        storageBucket: storageBucket,
      );
}
