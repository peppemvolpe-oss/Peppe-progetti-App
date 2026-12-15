import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import 'progress_service.dart';

/// Cancellazione account e dati collegati, su richiesta dell'utente.
/// Riautenticazione obbligatoria con password. Cancella, dove
/// identificabili in modo certo: idee inviate da loggato (campo uid),
/// stanze indicizzate nel profilo, profilo cloud e account Firebase.
/// Le idee inviate senza account non sono collegabili in automatico:
/// per quelle l'utente scrive a Peppe, come detto in informativa.
class AccountDeletionService {
  AccountDeletionService._();
  static final AccountDeletionService instance = AccountDeletionService._();

  static const _roomNodes = ['rooms', 'mp-rooms', 'classic-rooms'];

  /// Ritorna null se tutto è stato cancellato, altrimenti un
  /// messaggio chiaro. Se la cancellazione dati fallisce, l'account
  /// resta attivo così l'utente può riprovare.
  Future<String?> deleteAccountAndData(String password) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      return 'Accedi prima con il tuo account.';
    }
    final uid = user.uid;
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return 'Password non corretta: account non cancellato.';
      }
      return 'Verifica non riuscita (${e.code}): account non cancellato.';
    } catch (_) {
      return 'Verifica non riuscita: controlla la connessione e riprova.';
    }

    final db = FirebaseDatabase.instance;
    try {
      // Idee inviate da loggato.
      final ideas = await db
          .ref('idee-hub')
          .orderByChild('uid')
          .equalTo(uid)
          .get();
      if (ideas.exists && ideas.value is Map) {
        for (final key in (ideas.value as Map).keys) {
          await db.ref('idee-hub/$key').remove();
        }
      }
      // Stanze indicizzate: se ospite della stanza la rimuove,
      // altrimenti libera solo il proprio posto e nome.
      final index = await db.ref('users/$uid/roomIndex').get();
      if (index.exists && index.value is Map) {
        for (final entry in (index.value as Map).values) {
          if (entry is! Map) continue;
          final node = entry['node'] as String? ?? '';
          final code = entry['code'] as String? ?? '';
          final seat = (entry['seat'] as num?)?.toInt();
          if (!_roomNodes.contains(node) || code.isEmpty) continue;
          final roomRef = db.ref('$node/$code');
          final room = await roomRef.get();
          if (!room.exists || room.value is! Map) continue;
          final roomMap = Map<String, dynamic>.from(room.value as Map);
          final hostMap = roomMap['host'] is Map
              ? Map<String, dynamic>.from(roomMap['host'] as Map)
              : const <String, dynamic>{};
          final hostUid = (roomMap['hostUid'] as String?) ??
              (hostMap['uid'] as String?) ??
              '';
          if (hostUid == uid) {
            await roomRef.remove();
          } else if (node == 'rooms' &&
              (roomMap.containsKey('host') || roomMap['v'] == 2)) {
            // Stanza SCACCHIO v2/sito: cancella i propri messaggi
            // chat e libera il posto guest, senza toccare l'host.
            final chat = roomMap['chat'];
            if (chat is Map) {
              for (final entry in chat.entries) {
                final msg = entry.value;
                if (msg is Map && msg['uid'] == uid) {
                  await roomRef.child('chat/${entry.key}').remove();
                }
              }
            }
            final guestMap = roomMap['guest'] is Map
                ? Map<String, dynamic>.from(roomMap['guest'] as Map)
                : const <String, dynamic>{};
            if (guestMap['uid'] == uid || roomMap['guestUid'] == uid) {
              await roomRef.update({
                'guest': null,
                'guestUid': null,
                'status': roomMap['status'] == 'over'
                    ? 'over'
                    : 'waiting',
                'ts': DateTime.now().millisecondsSinceEpoch,
              });
            }
          } else if (seat != null) {
            await roomRef.update({
              'seats/$seat/name': '',
              'seats/$seat/uid': '',
              'ts': DateTime.now().millisecondsSinceEpoch,
            });
          }
        }
      }
      // Presenza online e inviti ricevuti. Se le regole nuove
      // non sono ancora pubblicate, questi nodi non esistono
      // ancora per l'utente: un errore qui non blocca il resto.
      try {
        await db.ref('presence/$uid').remove();
      } catch (_) {}
      try {
        await db.ref('invites/$uid').remove();
      } catch (_) {}
      try {
        await db.ref('public-profiles/$uid').remove();
      } catch (_) {}
      // Profilo cloud completo, indice stanze incluso.
      await db.ref('users/$uid').remove();
    } catch (_) {
      return 'Non sono riuscito a cancellare tutti i dati: '
          'l\'account è ancora attivo, riprova tra poco o scrivimi.';
    }

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      return 'Dati cancellati, ma account non chiuso (${e.code}): '
          'accedi di nuovo e riprova, oppure scrivimi.';
    } catch (_) {
      return 'Dati cancellati, ma chiusura account non riuscita: '
          'accedi di nuovo e riprova, oppure scrivimi.';
    }
    await ProgressService.instance.clearLocalData();
    return null;
  }
}
