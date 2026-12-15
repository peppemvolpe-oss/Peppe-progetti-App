import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import 'cloud_profile_service.dart';
import 'login_memory_service.dart';
import 'progress_service.dart';
import 'public_profile_service.dart';
import '../l10n/app_locale.dart';

/// Stato reale dell'online, per messaggi chiari all'utente.
enum OnlineState { ready, signedOut, unavailable }

/// Accesso con email/password (stesso account del sito web),
/// oppure ospite solo in locale. L'amministratore è Peppe,
/// riconosciuto dall'identificativo tecnico del suo account.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  /// Identificativo tecnico dell'account amministratore.
  /// Non è una credenziale: senza accesso con quell'account
  /// non dà nessun permesso.
  static const String adminUid = 'S4VPd4zjv0hqDstca9mLUFq8it52';

  bool get firebaseConfigured => AppFirebaseOptions.configured;

  /// Codice dell'errore di avvio del servizio online, se c'è stato.
  /// Solo il codice, mai chiavi o dati personali.
  static String? initErrorCode;

  /// Ultimo codice di errore di accesso/online, per la diagnostica.
  static String? lastErrorCode;

  bool get firebaseInitialized {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  OnlineState get onlineState {
    if (!firebaseConfigured || !firebaseInitialized) {
      return OnlineState.unavailable;
    }
    return isSignedIn ? OnlineState.ready : OnlineState.signedOut;
  }

  String get diagnosticCode => initErrorCode ?? lastErrorCode ?? 'nessuno';

  String get email {
    try {
      return FirebaseAuth.instance.currentUser?.email?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  bool get isSignedIn {
    if (!firebaseConfigured || !firebaseInitialized) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Cambi reali dell'account Firebase (accesso, uscita, nickname):
  /// la schermata account si aggiorna da sola, senza sessioni locali.
  Stream<User?>? get userChanges {
    if (!firebaseConfigured || !firebaseInitialized) return null;
    try {
      return FirebaseAuth.instance.userChanges();
    } catch (_) {
      return null;
    }
  }

  String get uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  String get displayName {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final name = user.displayName?.trim() ?? '';
        if (name.isNotEmpty) return name;
        final mail = user.email?.trim() ?? '';
        if (mail.isNotEmpty) return mail.split('@').first;
        return tr('Giocatore');
      }
    } catch (_) {}
    return tr('Ospite');
  }

  bool get isAdmin {
    try {
      return FirebaseAuth.instance.currentUser?.uid == adminUid;
    } catch (_) {
      return false;
    }
  }

  Future<String?> signIn(String email, String password,
      {bool remember = true}) async {
    try {
      await _applyPersistence(remember);
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);
      await LoginMemoryService.instance
          .recordLogin(remember: remember, email: email);
      await CloudProfileService.instance.syncFromCloud();
      lastErrorCode = null;
      return null;
    } on FirebaseAuthException catch (e) {
      lastErrorCode = e.code;
      return _message(e);
    } catch (_) {
      lastErrorCode = 'auth-unknown';
      return 'Accesso non riuscito. Controlla la connessione.';
    }
  }

  Future<String?> signUp(String username, String email, String password,
      {bool remember = true}) async {
    try {
      await _applyPersistence(remember);
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);
      await cred.user?.updateDisplayName(username);
      await LoginMemoryService.instance
          .recordLogin(remember: remember, email: email);
      await CloudProfileService.instance.syncToCloud();
      return null;
    } on FirebaseAuthException catch (e) {
      lastErrorCode = e.code;
      return _message(e);
    } catch (_) {
      return 'Registrazione non riuscita. Controlla la connessione.';
    }
  }

  /// Su web la persistenza Firebase è configurabile: locale se
  /// "Ricordami" è attivo, solo sessione altrimenti. Su Android la
  /// sessione è già persistente e la chiusura senza Ricordami è
  /// gestita all'avvio successivo (sign-out in main).
  Future<void> _applyPersistence(bool remember) async {
    if (!kIsWeb) return;
    try {
      await FirebaseAuth.instance.setPersistence(
        remember ? Persistence.LOCAL : Persistence.SESSION,
      );
    } catch (_) {}
  }

  Future<String?> resetPassword(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      return null;
    } on FirebaseAuthException catch (e) {
      lastErrorCode = e.code;
      return _message(e);
    } catch (_) {
      return 'Invio non riuscito. Controlla la connessione.';
    }
  }

  /// Cambia il nickname dell'account e lo salva anche in cloud.
  /// Ritorna null se è andato tutto bene, altrimenti il messaggio d'errore.
  Future<String?> updateNickname(String nickname) async {
    final name = nickname.trim();
    if (name.isEmpty) return 'Scrivi un nickname.';
    if (name.length > 30) {
      return 'Nickname troppo lungo: massimo 30 caratteri.';
    }
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 'Accedi prima con il tuo account.';
      await user.updateDisplayName(name);
      await user.reload();
      await CloudProfileService.instance.syncToCloud();
      await PublicProfileService.instance.syncNickname();
      return null;
    } on FirebaseAuthException catch (e) {
      lastErrorCode = e.code;
      return _message(e);
    } catch (_) {
      return 'Salvataggio non riuscito. Controlla la connessione.';
    }
  }

  /// Cambia la password: prima verifica quella attuale, poi imposta
  /// la nuova. Ritorna null se è andato tutto bene.
  Future<String?> changePassword(
      String currentPassword, String newPassword) async {
    final user = FirebaseAuth.instance.currentUser;
    final mail = user?.email?.trim() ?? '';
    if (user == null || mail.isEmpty) {
      return 'Accedi prima con il tuo account.';
    }
    if (currentPassword.isEmpty) {
      return 'Scrivi la password attuale.';
    }
    if (newPassword.length < 6) {
      return 'La nuova password deve avere almeno 6 caratteri.';
    }
    if (newPassword == currentPassword) {
      return 'La nuova password deve essere diversa da quella attuale.';
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: mail, password: currentPassword),
      );
      await user.updatePassword(newPassword);
      lastErrorCode = null;
      return null;
    } on FirebaseAuthException catch (e) {
      lastErrorCode = e.code;
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          return 'Password attuale non corretta: password non cambiata.';
        case 'weak-password':
          return 'Password troppo corta: almeno 6 caratteri.';
        case 'requires-recent-login':
          return 'Per sicurezza accedi di nuovo, poi riprova a '
              'cambiare la password.';
        case 'network-request-failed':
          return 'Nessuna connessione. Riprova quando sei online.';
        default:
          return 'Cambio password non riuscito (${e.code}).';
      }
    } catch (_) {
      return 'Cambio password non riuscito. Controlla la connessione.';
    }
  }

  Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email o password non corretti.';
      case 'email-already-in-use':
        return 'Questa email è già registrata. Prova ad accedere.';
      case 'weak-password':
        return 'Password troppo corta: almeno 6 caratteri.';
      case 'invalid-email':
        return 'Email non valida.';
      case 'network-request-failed':
        return 'Nessuna connessione. Riprova quando sei online.';
      default:
        return 'Accesso non riuscito (${e.code}).';
    }
  }
}

/// Nome locale dell'ospite, salvato sul telefono.
class GuestName {
  static String get(String fallback) {
    return ProgressService.instance.boardThemeId.isEmpty ? fallback : fallback;
  }
}
