import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../firebase_options.dart';
import 'auth_service.dart';

/// Stanze online su Firebase Realtime Database, progetto scacchio-f27a6.
/// Nodi (come il sito web):
/// - rooms/<CODICE>         SCACCHIO
/// - mp-rooms/<CODICE>      Scacchi Multigiocatore
/// - classic-rooms/<CODICE> Scacchi classici (nuovo nodo, stesso formato)
/// Ogni stanza: hostUid, seats, status, rev, ply, ts, data (JSON string).
/// Se Firebase non è configurato, ogni chiamata ritorna un errore chiaro
/// e l'app non va in crash.
class OnlineService {
  OnlineService._();
  static final OnlineService instance = OnlineService._();

  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  String makeRoomCode([Random? random]) {
    final r = random ?? Random();
    return List.generate(6, (_) => _alphabet[r.nextInt(_alphabet.length)])
        .join();
  }

  /// Vero solo se il servizio è configurato e avviato davvero.
  bool get available {
    if (!AppFirebaseOptions.configured) return false;
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  String get displayName {
    try {
      final user = FirebaseAuth.instance.currentUser;
      return user?.displayName ??
          user?.email?.split('@').first ??
          'Giocatore';
    } catch (_) {
      return 'Giocatore';
    }
  }

  DatabaseReference _roomRef(String node, String code) {
    return FirebaseDatabase.instance.ref('$node/$code');
  }

  /// Crea una stanza. [initialData] è lo stato serializzato del gioco.
  /// Ritorna il codice, oppure null se non è possibile.
  Future<String?> createRoom({
    required String node,
    required String initialData,
    required Map<String, dynamic> seats,
  }) async {
    if (!available || _uid.isEmpty) return null;
    AuthService.lastErrorCode = null;
    try {
      final code = makeRoomCode();
      await _roomRef(node, code).set({
        'hostUid': _uid,
        'hostName': displayName,
        'seats': seats,
        'status': 'playing',
        'rev': 0,
        'ply': 0,
        'ts': DateTime.now().millisecondsSinceEpoch,
        'data': initialData,
      });
      await _indexRoom(node, code, 0);
      AuthService.lastErrorCode = null;
      return code;
    } on FirebaseException catch (e) {
      AuthService.lastErrorCode = e.code;
      return null;
    } catch (_) {
      AuthService.lastErrorCode = 'database-unknown';
      return null;
    }
  }

  /// Entra in una stanza: prende il primo posto libero, o riprende
  /// il proprio posto se c'era già. Ritorna il numero del posto,
  /// oppure -1 se la stanza non esiste o è al completo.
  Future<int> joinRoom({
    required String node,
    required String code,
  }) async {
    if (!available || _uid.isEmpty) return -1;
    AuthService.lastErrorCode = null;
    try {
      final ref = _roomRef(node, code);
      final snap = await ref.get();
      if (!snap.exists) return -1;
      final data = Map<String, dynamic>.from(snap.value as Map);
      final seats = Map<String, dynamic>.from(data['seats'] as Map? ?? {});
      for (final entry in seats.entries) {
        final seat = Map<String, dynamic>.from(entry.value as Map? ?? {});
        if (seat['uid'] == _uid) {
          final seatIndex = int.tryParse(entry.key) ?? -1;
          if (seatIndex >= 0) await _indexRoom(node, code, seatIndex);
          return seatIndex;
        }
      }
      for (final entry in seats.entries) {
        final seat = Map<String, dynamic>.from(entry.value as Map? ?? {});
        final isBot = seat['bot'] == true;
        final uid = seat['uid'] as String? ?? '';
        if (!isBot && uid.isEmpty) {
          final seatIndex = int.tryParse(entry.key) ?? -1;
          await ref.update({
            'seats/${entry.key}/name': displayName,
            'seats/${entry.key}/uid': _uid,
            'ts': DateTime.now().millisecondsSinceEpoch,
          });
          await _indexRoom(node, code, seatIndex);
          return seatIndex;
        }
      }
      return -1;
    } on FirebaseException catch (e) {
      AuthService.lastErrorCode = e.code;
      return -1;
    } catch (_) {
      AuthService.lastErrorCode = 'database-unknown';
      return -1;
    }
  }

  /// Invia lo stato aggiornato (solo l'host o il giocatore di turno).
  Future<bool> pushState({
    required String node,
    required String code,
    required String data,
    required int ply,
    required String status,
    required int rev,
  }) async {
    if (!available) return false;
    try {
      await _roomRef(node, code).update({
        'data': data,
        'ply': ply,
        'rev': rev,
        'status': status,
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    } on FirebaseException catch (e) {
      AuthService.lastErrorCode = e.code;
      return false;
    } catch (_) {
      AuthService.lastErrorCode = 'database-unknown';
      return false;
    }
  }

  /// Ascolta la stanza: ogni cambiamento arriva come mappa.
  Stream<Map<String, dynamic>> listenRoom(String node, String code) {
    return _roomRef(node, code).onValue.map((event) {
      final v = event.snapshot.value;
      if (v == null) return <String, dynamic>{};
      return Map<String, dynamic>.from(v as Map);
    }).handleError((Object error) {
      AuthService.lastErrorCode =
          error is FirebaseException ? error.code : 'database-unknown';
    });
  }

  Future<void> leaveRoom(String node, String code, int seat) async {
    if (!available || _uid.isEmpty) return;
    try {
      await _roomRef(node, code).update({
        'seats/$seat/name': '',
        'seats/$seat/uid': '',
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
      await FirebaseDatabase.instance
          .ref('users/$_uid/roomIndex/${node}_$code')
          .remove();
    } catch (_) {}
  }

  /// Indice personale delle stanze, per ritrovarle e cancellarle
  /// se l'utente elimina account e dati.
  Future<void> _indexRoom(String node, String code, int seat) async {
    try {
      await FirebaseDatabase.instance
          .ref('users/$_uid/roomIndex/${node}_$code')
          .set({
        'node': node,
        'code': code,
        'seat': seat,
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {}
  }

  static String encodeState(Map<String, dynamic> state) {
    return jsonEncode(state);
  }

  static Map<String, dynamic>? decodeState(String data) {
    try {
      return Map<String, dynamic>.from(jsonDecode(data) as Map);
    } catch (_) {
      return null;
    }
  }
}
