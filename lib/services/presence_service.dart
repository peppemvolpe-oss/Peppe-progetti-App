import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../firebase_options.dart';
import 'auth_service.dart';
import 'public_profile_service.dart';
import '../l10n/app_locale.dart';

/// Giochi in cui un utente può risultare presente.
enum PresenceGame {
  classic('classic', 'Scacchi classici'),
  scacchio('scacchio', 'SCACCHIO'),
  multi('multi', 'Scacchi Multigiocatore'),
  watch('video', 'Stanze video');

  const PresenceGame(this.id, this.label);
  final String id;
  final String label;

  static PresenceGame? fromId(Object? value) {
    for (final game in values) {
      if (game.id == value) return game;
    }
    return null;
  }
}

/// Un utente online adesso: solo nickname, mai email.
class PresenceUser {
  const PresenceUser({
    required this.uid,
    required this.nickname,
    required this.game,
    required this.updatedAt,
    this.avatarId = 'fox',
    this.colorId = 'arancio',
  });

  final String uid;
  final String nickname;
  final PresenceGame? game;
  final int updatedAt;
  final String avatarId;
  final String colorId;

  bool get inGame => game != null;

  String get statusLabel => game == null
      ? tr('Online')
      : (game == PresenceGame.watch
          ? tr('In una stanza video')
          : tr('Sta giocando a ${game!.label}'));
}

/// Presenza online su Firebase Realtime Database, nodo presence/<uid>.
/// Chi è loggato scrive solo la propria presenza; onDisconnect la
/// rimuove se l'app si chiude o cade la connessione. Se le regole
/// del database non sono ancora aggiornate, gli errori vengono
/// assorbiti e la UI mostra un messaggio semplice.
class PresenceService {
  PresenceService._();
  static final PresenceService instance = PresenceService._();

  /// Una presenza più vecchia di così non conta più come online:
  /// copre chiusure brusche in cui onDisconnect non è arrivato.
  static const int freshWindowMs = 90 * 1000;
  static const Duration _heartbeat = Duration(seconds: 30);

  Timer? _timer;
  PresenceGame? _game;
  String _activeUid = '';
  PublicProfile? _myProfile;

  /// Profilo pubblico corrente, per avatar/colore in presenza.
  void setMyProfile(PublicProfile? profile) {
    _myProfile = profile;
    if (_activeUid.isNotEmpty) _publish();
  }

  bool get available {
    if (!AppFirebaseOptions.configured) return false;
    try {
      return Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null;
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

  /// Avvia la presenza per l'utente loggato. Sicuro da chiamare
  /// più volte: se l'utente è lo stesso aggiorna solo i dati.
  Future<void> start() async {
    if (!available) return;
    final uid = _uid;
    if (uid.isEmpty) return;
    if (_activeUid != uid) {
      _activeUid = uid;
      _game = null;
      try {
        await FirebaseDatabase.instance
            .ref('presence/$uid')
            .onDisconnect()
            .remove();
      } catch (_) {}
    }
    await _publish();
    _timer?.cancel();
    _timer = Timer.periodic(_heartbeat, (_) => _publish());
  }

  /// Segna in quale gioco si trova l'utente (null = in giro nell'app).
  Future<void> setGame(PresenceGame? game) async {
    _game = game;
    if (_activeUid.isEmpty) {
      await start();
      return;
    }
    await _publish();
  }

  /// Spegne la presenza (uscita dall'account o app in pausa lunga).
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    final uid = _activeUid.isNotEmpty ? _activeUid : _uid;
    _activeUid = '';
    _game = null;
    if (uid.isEmpty) return;
    try {
      final ref = FirebaseDatabase.instance.ref('presence/$uid');
      await ref.onDisconnect().cancel();
      await ref.remove();
    } catch (_) {}
  }

  Future<void> _publish() async {
    final uid = _uid;
    if (uid.isEmpty || !available) return;
    _activeUid = uid;
    final base = <String, Object?>{
      'nickname': _safeNickname(),
      'status': _game == null ? 'online' : 'inGame',
      'game': _game?.id,
      'updatedAt': ServerValue.timestamp,
    };
    try {
      await FirebaseDatabase.instance.ref('presence/$uid').set({
        ...base,
        'avatarId': _myProfile?.avatarId ?? 'fox',
        'colorId': _myProfile?.colorId ?? 'arancio',
      });
    } catch (_) {
      // Regole vecchie senza avatarId/colorId: riprova con i
      // soli campi base, così la presenza non si rompe.
      try {
        await FirebaseDatabase.instance.ref('presence/$uid').set(base);
      } catch (_) {
        // Rete assente: la UI mostrerà "servizio non
        // disponibile", niente crash.
      }
    }
  }

  String _safeNickname() {
    final name = AuthService.instance.displayName.trim();
    if (name.isEmpty || name == 'Ospite' || name == 'Guest')
      return tr('Giocatore');
    return name.length > 30 ? name.substring(0, 30) : name;
  }

  /// Utenti online adesso, aggiornati in diretta. Emette errore se
  /// il servizio non è raggiungibile o le regole lo bloccano:
  /// la UI lo traduce in un messaggio semplice.
  Stream<List<PresenceUser>> watchOnline() {
    if (!available) {
      return Stream.error(StateError('presence-unavailable'));
    }
    return FirebaseDatabase.instance.ref('presence').onValue.map(
          (event) => parsePresence(
            event.snapshot.value,
            nowMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  /// Converte il nodo presence grezzo nella lista degli online
  /// "freschi", ordinati per nickname. Funzione pura, testabile.
  static List<PresenceUser> parsePresence(Object? raw, {required int nowMs}) {
    if (raw is! Map) return const [];
    final users = <PresenceUser>[];
    for (final entry in raw.entries) {
      final uid = entry.key?.toString() ?? '';
      final value = entry.value;
      if (uid.isEmpty || value is! Map) continue;
      final nickname = (value['nickname'] as String? ?? '').trim();
      final updatedAt = value['updatedAt'];
      if (nickname.isEmpty || updatedAt is! num) continue;
      final updated = updatedAt.toInt();
      if (nowMs - updated > freshWindowMs) continue;
      users.add(PresenceUser(
        uid: uid,
        nickname: nickname,
        game: PresenceGame.fromId(value['game']),
        updatedAt: updated,
        avatarId: avatarPresetById(value['avatarId'] as String? ?? 'fox').id,
        colorId: profileColorById(value['colorId'] as String? ?? 'arancio').id,
      ));
    }
    users.sort(
        (a, b) => a.nickname.toLowerCase().compareTo(b.nickname.toLowerCase()));
    return users;
  }

  /// Quanti stanno giocando a un gioco in questo momento.
  static int countInGame(List<PresenceUser> users, PresenceGame game) =>
      users.where((u) => u.game == game).length;
}
