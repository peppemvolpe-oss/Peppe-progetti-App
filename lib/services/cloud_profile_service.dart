import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'progress_service.dart';

/// Salvataggio cloud del profilo utente su Firebase Realtime Database,
/// progetto scacchio-f27a6, nodo users/<uid>/profile.
/// Funziona solo se Firebase è configurato e l'utente ha fatto l'accesso.
/// Se non c'è rete o Firebase non è configurato, non fa niente e non
/// va in crash: resta il salvataggio locale in ProgressService.
class CloudProfileService {
  CloudProfileService._();
  static final CloudProfileService instance = CloudProfileService._();

  /// Identificativo tecnico dell'account amministratore, lo stesso
  /// usato da AuthService. Non è una credenziale: senza accesso
  /// con quell'account non dà nessun permesso.
  static const String _adminUid = 'S4VPd4zjv0hqDstca9mLUFq8it52';

  bool get available {
    try {
      FirebaseAuth.instance.currentUser;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Salva il profilo locale in cloud. Ritorna false se non è possibile.
  Future<bool> syncToCloud() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      final email = user.email ?? '';
      final isAdmin = user.uid == _adminUid;
      final progress = ProgressService.instance;
      final data = progress.toCloudMap(
        username: user.displayName ?? email.split('@').first,
        email: email,
        isAdmin: isAdmin,
      );
      final ref = FirebaseDatabase.instance
          .ref('users/${user.uid}/profile');
      await ref.update(data);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Scarica il profilo cloud e lo applica in locale, solo se più recente.
  /// Ritorna true se ha applicato valori cloud.
  Future<bool> syncFromCloud() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      final snap = await FirebaseDatabase.instance
          .ref('users/${user.uid}/profile')
          .get();
      if (!snap.exists) return false;
      final values = Map<String, dynamic>.from(snap.value as Map);
      final progress = ProgressService.instance;
      final cloudUpdated = values['updatedAt'];
      final localGames = progress.gamesPlayed;
      final cloudGames = values['gamesPlayed'];
      // Applica il cloud solo se ha più partite o è più recente.
      final apply = (cloudGames is int && cloudGames > localGames) ||
          (cloudUpdated is int &&
              cloudUpdated >
                  DateTime.now().millisecondsSinceEpoch -
                      365 * 24 * 60 * 60 * 1000);
      if (!apply) return false;
      await progress.applyCloudValues(values);
      return true;
    } catch (_) {
      return false;
    }
  }
}
