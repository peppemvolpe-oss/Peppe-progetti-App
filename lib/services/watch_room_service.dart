import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../firebase_options.dart';
import 'auth_service.dart';
import 'social_service.dart';
import '../l10n/app_locale.dart';

/// Stato del player condiviso di una stanza video.
enum WatchPlayerState {
  playing('playing'),
  paused('paused'),
  ended('ended');

  const WatchPlayerState(this.id);
  final String id;

  static WatchPlayerState fromId(Object? value) {
    for (final s in values) {
      if (s.id == value) return s;
    }
    return WatchPlayerState.paused;
  }
}

/// Player condiviso: video, stato e posizione al momento
/// dell'ultimo aggiornamento (updatedAt, millisecondi server).
class WatchPlayer {
  const WatchPlayer({
    required this.videoId,
    required this.state,
    required this.positionSec,
    required this.updatedAt,
    required this.updatedByUid,
  });

  final String videoId;
  final WatchPlayerState state;
  final double positionSec;
  final int updatedAt;
  final String updatedByUid;

  bool get hasVideo => videoId.isNotEmpty;

  /// Posizione corrente stimata: se sta suonando, avanza col
  /// tempo trascorso dall'ultimo aggiornamento. Funzione pura.
  double positionAt(int nowMs) {
    if (state != WatchPlayerState.playing) return positionSec;
    final elapsed = (nowMs - updatedAt) / 1000.0;
    return positionSec + (elapsed < 0 ? 0 : elapsed);
  }
}

/// Un partecipante presente nella stanza.
class WatchParticipant {
  const WatchParticipant({
    required this.uid,
    required this.nickname,
    required this.joinedAt,
    required this.lastSeenAt,
  });

  final String uid;
  final String nickname;
  final int joinedAt;
  final int lastSeenAt;
}

/// Un messaggio della chat di stanza.
class WatchChatMessage {
  const WatchChatMessage({
    required this.id,
    required this.uid,
    required this.nickname,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String uid;
  final String nickname;
  final String text;
  final int createdAt;
}

/// Un video in coda nella playlist condivisa della stanza.
class WatchQueueItem {
  const WatchQueueItem({
    required this.id,
    required this.videoId,
    required this.url,
    required this.title,
    required this.addedByUid,
    required this.addedByNickname,
    required this.createdAt,
  });

  final String id;
  final String videoId;
  final String url;
  final String title;
  final String addedByUid;
  final String addedByNickname;
  final int createdAt;

  String get thumbnailUrl =>
      'https://img.youtube.com/vi/$videoId/hqdefault.jpg';

  String get displayTitle =>
      title.trim().isEmpty ? tr('Video di $addedByNickname') : title.trim();
}

/// Una stanza video completa, come arriva dal database.
class WatchRoom {
  const WatchRoom({
    required this.code,
    required this.name,
    required this.ownerUid,
    required this.ownerNickname,
    required this.createdAt,
    required this.closed,
    required this.controllerMode,
    required this.player,
    required this.participants,
    required this.chat,
    this.queue = const [],
  });

  final String code;
  final String name;
  final String ownerUid;
  final String ownerNickname;
  final int createdAt;
  final bool closed;

  /// 'owner' = controlla solo il proprietario, 'all' = tutti.
  final String controllerMode;
  final WatchPlayer player;
  final List<WatchParticipant> participants;
  final List<WatchChatMessage> chat;

  /// Playlist condivisa, in ordine di aggiunta.
  final List<WatchQueueItem> queue;

  bool isOwner(String uid) => uid.isNotEmpty && uid == ownerUid;

  /// Chi può comandare il player. Funzione pura, testabile.
  bool canControl(String uid) =>
      uid.isNotEmpty && (controllerMode == 'all' || isOwner(uid));

  /// Prossimo video della coda, o null se la coda è vuota.
  WatchQueueItem? get nextInQueue => queue.isEmpty ? null : queue.first;

  /// Chi può togliere un video dalla coda: chi lo ha aggiunto
  /// o il proprietario. Funzione pura, testabile.
  bool canRemoveFromQueue(String uid, WatchQueueItem item) =>
      uid.isNotEmpty && (uid == item.addedByUid || isOwner(uid));

  String get shareLink =>
      'https://peppemvolpe-oss.github.io/I-miei-progetti/?stanza=$code';
}

/// Stanze video con player condiviso su Firebase Realtime
/// Database, nodo watch-rooms/<codice>. Solo utenti loggati;
/// agli altri partecipanti si vede solo il nickname. Se le
/// regole non sono ancora pubblicate, le scritture ritornano
/// false e gli stream emettono errore: la UI mostra un
/// messaggio semplice, senza crash.
class WatchRoomService {
  WatchRoomService._();
  static final WatchRoomService instance = WatchRoomService._();

  /// Un partecipante senza battito da più di così non è presente.
  static const int freshWindowMs = 90 * 1000;

  /// Caratteri del codice stanza: niente 0/O/1/I, si dettano bene.
  static const String codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  bool get available {
    if (!AppFirebaseOptions.configured) return false;
    try {
      return Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  String get currentUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  String get _nickname {
    final name = AuthService.instance.displayName.trim();
    if (name.isEmpty || name == 'Ospite' || name == 'Guest')
      return tr('Giocatore');
    return name.length > 30 ? name.substring(0, 30) : name;
  }

  DatabaseReference get _db => FirebaseDatabase.instance.ref();
  DatabaseReference _room(String code) => _db.child('watch-rooms/$code');

  /// Genera un codice stanza di 6 caratteri. Funzione pura se
  /// si passa un generatore con seme (test).
  static String generateCode([Random? random]) {
    final rng = random ?? Random.secure();
    return List.generate(
      6,
      (_) => codeAlphabet[rng.nextInt(codeAlphabet.length)],
    ).join();
  }

  /// Normalizza un codice inserito a mano; null se non valido.
  static String? normalizeCode(String input) {
    final code = input.trim().toUpperCase().replaceAll(' ', '');
    if (code.length != 6) return null;
    for (final ch in code.split('')) {
      if (!codeAlphabet.contains(ch)) return null;
    }
    return code;
  }

  /// Crea una stanza e ritorna il codice, o null se non riuscito
  /// (codice già usato dopo alcuni tentativi, regole, rete).
  Future<String?> createRoom(String name) async {
    if (!available) return null;
    final cleanName = name.trim().isEmpty
        ? tr('Stanza di $_nickname')
        : (name.trim().length > 60
            ? name.trim().substring(0, 60)
            : name.trim());
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = generateCode();
      try {
        final existing = await _room(code).get();
        if (existing.exists) continue;
        await _room(code).set({
          'name': cleanName,
          'ownerUid': currentUid,
          'ownerNickname': _nickname,
          'createdAt': ServerValue.timestamp,
          'closed': false,
          'controllerMode': 'owner',
          'player': {
            'videoId': '',
            'state': 'paused',
            'positionSec': 0,
            'updatedAt': ServerValue.timestamp,
            'updatedByUid': currentUid,
          },
        });
        return code;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// La stanza in diretta; null se non esiste. Errore se il
  /// servizio non risponde o le regole bloccano.
  Stream<WatchRoom?> watchRoom(String code) {
    if (!available) {
      return Stream.error(StateError('watch-room-unavailable'));
    }
    return _room(code).onValue.map(
          (event) => parseRoom(
            code,
            event.snapshot.value,
            nowMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  /// Entra nella stanza: scrive la propria presenza con
  /// rimozione automatica alla disconnessione.
  Future<bool> joinRoom(String code) async {
    if (!available) return false;
    try {
      final ref = _room(code).child('participants/$currentUid');
      await ref.onDisconnect().remove();
      await ref.set({
        'nickname': _nickname,
        'joinedAt': ServerValue.timestamp,
        'lastSeenAt': ServerValue.timestamp,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Battito di presenza nella stanza.
  Future<void> heartbeat(String code) async {
    if (!available) return;
    try {
      await _room(code)
          .child('participants/$currentUid/lastSeenAt')
          .set(ServerValue.timestamp);
    } catch (_) {}
  }

  Future<void> leaveRoom(String code) async {
    if (!available) return;
    try {
      final ref = _room(code).child('participants/$currentUid');
      await ref.onDisconnect().cancel();
      await ref.remove();
    } catch (_) {}
  }

  /// Imposta un nuovo video (parte in pausa a 0, chi controlla
  /// lo avvia per tutti). Accetta link YouTube o id nudo.
  Future<bool> setVideo(String code, String linkOrId) async {
    final videoId = SocialService.parseYouTubeId(linkOrId);
    if (!available || videoId == null) return false;
    return _writePlayer(code, {
      'videoId': videoId,
      'state': 'paused',
      'positionSec': 0,
      'updatedAt': ServerValue.timestamp,
      'updatedByUid': currentUid,
    });
  }

  /// Aggiorna stato/posizione del player per tutti.
  Future<bool> updatePlayer(
    String code, {
    required String videoId,
    required WatchPlayerState state,
    required double positionSec,
  }) async {
    if (!available) return false;
    return _writePlayer(code, {
      'videoId': videoId,
      'state': state.id,
      'positionSec': positionSec < 0 ? 0 : positionSec,
      'updatedAt': ServerValue.timestamp,
      'updatedByUid': currentUid,
    });
  }

  Future<bool> _writePlayer(String code, Map<String, Object?> data) async {
    try {
      await _room(code).child('player').set(data);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Solo proprietario: chi controlla il player ('owner'/'all').
  Future<bool> setControllerMode(String code, String mode) async {
    if (!available || (mode != 'owner' && mode != 'all')) return false;
    try {
      await _room(code).child('controllerMode').set(mode);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Solo proprietario: chiude la stanza per tutti.
  Future<bool> closeRoom(String code) async {
    if (!available) return false;
    try {
      await _room(code).child('closed').set(true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Aggiunge un video alla playlist condivisa. Aperta a tutti
  /// i partecipanti loggati, anche se non controllano il player.
  Future<bool> addToQueue(String code, String linkOrId,
      {String title = ''}) async {
    final videoId = SocialService.parseYouTubeId(linkOrId);
    if (!available || videoId == null) return false;
    final cleanTitle = title.trim().length > 120
        ? title.trim().substring(0, 120)
        : title.trim();
    try {
      await _room(code).child('queue').push().set({
        'videoId': videoId,
        'url': 'https://www.youtube.com/watch?v=$videoId',
        'title': cleanTitle,
        'addedByUid': currentUid,
        'addedByNickname': _nickname,
        'createdAt': ServerValue.timestamp,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toglie un video dalla coda (chi lo ha aggiunto o il
  /// proprietario; le regole lo impongono anche lato server).
  Future<bool> removeFromQueue(String code, String itemId) async {
    if (!available) return false;
    try {
      await _room(code).child('queue/$itemId').remove();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Fa partire subito un video della coda per tutti e lo
  /// toglie dalla coda. Solo chi controlla il player.
  Future<bool> playFromQueue(String code, WatchQueueItem item) async {
    if (!available) return false;
    final ok = await _writePlayer(code, {
      'videoId': item.videoId,
      'state': 'playing',
      'positionSec': 0,
      'updatedAt': ServerValue.timestamp,
      'updatedByUid': currentUid,
    });
    if (!ok) return false;
    await removeFromQueue(code, item.id);
    return true;
  }

  /// Mette un video in riproduzione immediata per tutti.
  Future<bool> playVideoNow(String code, String linkOrId) async {
    final videoId = SocialService.parseYouTubeId(linkOrId);
    if (!available || videoId == null) return false;
    return _writePlayer(code, {
      'videoId': videoId,
      'state': 'playing',
      'positionSec': 0,
      'updatedAt': ServerValue.timestamp,
      'updatedByUid': currentUid,
    });
  }

  Future<bool> sendChat(String code, String text) async {
    final clean = text.trim();
    if (!available || clean.isEmpty || clean.length > 500) return false;
    try {
      await _room(code).child('chat').push().set({
        'uid': currentUid,
        'nickname': _nickname,
        'text': clean,
        'createdAt': ServerValue.timestamp,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteChat(String code, String messageId) async {
    if (!available) return false;
    try {
      await _room(code).child('chat/$messageId').remove();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Converte il nodo stanza grezzo. Funzione pura, testabile.
  /// I partecipanti senza battito recente non compaiono.
  static WatchRoom? parseRoom(String code, Object? raw, {required int nowMs}) {
    if (raw is! Map) return null;
    final ownerUid = raw['ownerUid'] as String? ?? '';
    if (ownerUid.isEmpty) return null;

    final playerRaw = raw['player'];
    var player = const WatchPlayer(
      videoId: '',
      state: WatchPlayerState.paused,
      positionSec: 0,
      updatedAt: 0,
      updatedByUid: '',
    );
    if (playerRaw is Map) {
      final videoId = playerRaw['videoId'] as String? ?? '';
      final position = playerRaw['positionSec'];
      final updatedAt = playerRaw['updatedAt'];
      player = WatchPlayer(
        videoId:
            RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId) ? videoId : '',
        state: WatchPlayerState.fromId(playerRaw['state']),
        positionSec: position is num ? position.toDouble() : 0,
        updatedAt: updatedAt is num ? updatedAt.toInt() : 0,
        updatedByUid: playerRaw['updatedByUid'] as String? ?? '',
      );
    }

    final participants = <WatchParticipant>[];
    final participantsRaw = raw['participants'];
    if (participantsRaw is Map) {
      for (final entry in participantsRaw.entries) {
        final value = entry.value;
        if (value is! Map) continue;
        final lastSeen = value['lastSeenAt'];
        final joined = value['joinedAt'];
        if (lastSeen is! num) continue;
        if (nowMs - lastSeen.toInt() > freshWindowMs) continue;
        participants.add(WatchParticipant(
          uid: entry.key.toString(),
          nickname: (value['nickname'] as String? ?? tr('Giocatore')).trim(),
          joinedAt: joined is num ? joined.toInt() : 0,
          lastSeenAt: lastSeen.toInt(),
        ));
      }
      participants.sort((a, b) => a.joinedAt.compareTo(b.joinedAt));
    }

    final chat = <WatchChatMessage>[];
    final chatRaw = raw['chat'];
    if (chatRaw is Map) {
      for (final entry in chatRaw.entries) {
        final value = entry.value;
        if (value is! Map) continue;
        final text = (value['text'] as String? ?? '').trim();
        final createdAt = value['createdAt'];
        if (text.isEmpty || createdAt is! num) continue;
        chat.add(WatchChatMessage(
          id: entry.key.toString(),
          uid: value['uid'] as String? ?? '',
          nickname: (value['nickname'] as String? ?? tr('Giocatore')).trim(),
          text: text,
          createdAt: createdAt.toInt(),
        ));
      }
      chat.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }

    final queue = <WatchQueueItem>[];
    final queueRaw = raw['queue'];
    if (queueRaw is Map) {
      for (final entry in queueRaw.entries) {
        final value = entry.value;
        if (value is! Map) continue;
        final videoId = value['videoId'] as String? ?? '';
        final created = value['createdAt'];
        if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) continue;
        if (created is! num) continue;
        queue.add(WatchQueueItem(
          id: entry.key.toString(),
          videoId: videoId,
          url: value['url'] as String? ?? '',
          title: (value['title'] as String? ?? '').trim(),
          addedByUid: value['addedByUid'] as String? ?? '',
          addedByNickname:
              (value['addedByNickname'] as String? ?? tr('Giocatore')).trim(),
          createdAt: created.toInt(),
        ));
      }
      queue.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }

    final createdAt = raw['createdAt'];
    return WatchRoom(
      code: code,
      name: (raw['name'] as String? ?? tr('Stanza video')).trim(),
      ownerUid: ownerUid,
      ownerNickname:
          (raw['ownerNickname'] as String? ?? tr('Giocatore')).trim(),
      createdAt: createdAt is num ? createdAt.toInt() : 0,
      closed: raw['closed'] == true,
      controllerMode: raw['controllerMode'] == 'all' ? 'all' : 'owner',
      player: player,
      participants: participants,
      chat: chat.length > 100 ? chat.sublist(chat.length - 100) : chat,
      queue: queue,
    );
  }
}
