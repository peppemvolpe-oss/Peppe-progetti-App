import 'package:firebase_auth/firebase_auth.dart';
import '../firebase_options.dart';
import 'cloud_profile_service.dart';
import 'progress_service.dart';

/// Accesso con email/password (stesso account del sito web),
/// oppure ospite solo in locale. L'amministratore è Peppe:
/// peppevolpe@outlook.com. Se Firebase non è configurato,
/// l'app resta in locale e l'accesso online non è disponibile.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String adminEmail = 'peppevolpe@outlook.com';

  bool get firebaseConfigured => AppFirebaseOptions.configured;

  bool get isSignedIn {
    if (!firebaseConfigured) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  String get displayName {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        return user.displayName ?? user.email?.split('@').first ?? 'Giocatore';
      }
    } catch (_) {}
    return 'Ospite';
  }

  bool get isAdmin {
    try {
      final email = FirebaseAuth.instance.currentUser?.email ?? '';
      return email.trim().toLowerCase() == adminEmail;
    } catch (_) {
      return false;
    }
  }

  Future<String?> signIn(String email, String password) async {
    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);
      await CloudProfileService.instance.syncFromCloud();
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } catch (_) {
      return 'Accesso non riuscito. Controlla la connessione.';
    }
  }

  Future<String?> signUp(
      String username, String email, String password) async {
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);
      await cred.user?.updateDisplayName(username);
      await CloudProfileService.instance.syncToCloud();
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } catch (_) {
      return 'Registrazione non riuscita. Controlla la connessione.';
    }
  }

  Future<String?> resetPassword(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      return null;
    } on FirebaseAuthException catch (e) {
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
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } catch (_) {
      return 'Salvataggio non riuscito. Controlla la connessione.';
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
    return ProgressService.instance.boardThemeId.isEmpty
        ? fallback
        : fallback;
  }
}
