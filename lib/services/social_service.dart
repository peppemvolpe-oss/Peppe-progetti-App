import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../firebase_options.dart';
import 'auth_service.dart';
import 'presence_service.dart';
import '../l10n/app_locale.dart';

/// Invito a giocare ricevuto da un altro utente online.
class GameInvite {
  const GameInvite({
    required this.id,
    required this.fromUid,
    required this.fromNickname,
    required this.game,
    required this.roomCode,
    required this.createdAt,
  });

  final String id;
  final String fromUid;
  final String fromNickname;
  final PresenceGame game;
  final String roomCode;
  final int createdAt;

  /// Gli inviti più vecchi di 10 minuti non valgono più.
  static const int maxAgeMs = 10 * 60 * 1000;

  bool isExpired(int nowMs) => nowMs - createdAt > maxAgeMs;
}

/// Un messaggio della chat comune.
class CommonChatMessage {
  const CommonChatMessage({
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

/// Video YouTube condiviso nell'area comune, da guardare insieme.
class CommonVideo {
  const CommonVideo({
    required this.videoId,
    required this.title,
    required this.setByNickname,
    required this.startedAt,
  });

  final String videoId;
  final String title;
  final String setByNickname;
  final int startedAt;

  String get thumbnailUrl =>
      'https://img.youtube.com/vi/$videoId/hqdefault.jpg';

  /// Secondo corrente del video, per partire sincronizzati
  /// (all'incirca) con chi lo ha messo.
  int elapsedSeconds(int nowMs) {
    final seconds = (nowMs - startedAt) ~/ 1000;
    return seconds < 0 ? 0 : seconds;
  }

  String watchUrl(int nowMs) {
    final t = elapsedSeconds(nowMs);
    return 'https://www.youtube.com/watch?v=$videoId${t > 0 ? '&t=${t}s' : ''}';
  }
}

/// Inviti, chat comune e video insieme su Firebase Realtime
/// Database: nodi invites/<destUid>, common-chat, common-video.
/// Solo utenti loggati; agli altri si vede solo il nickname.
/// Se le regole non sono ancora pubblicate, le scritture
/// ritornano false e gli stream emettono errore: la UI mostra
/// "servizio non disponibile, riprova" senza crash.
class SocialService {
  SocialService._();
  static final SocialService instance = SocialService._();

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

  String get _nickname {
    final name = AuthService.instance.displayName.trim();
    if (name.isEmpty || name == 'Ospite' || name == 'Guest')
      return tr('Giocatore');
    return name.length > 30 ? name.substring(0, 30) : name;
  }

  DatabaseReference get _db => FirebaseDatabase.instance.ref();

  // ---------------- Inviti ----------------

  /// Invia un invito: la stanza è già stata creata dai flussi
  /// esistenti dei giochi, qui si scrive solo l'avviso.
  Future<bool> sendInvite({
    required String toUid,
    required PresenceGame game,
    required String roomCode,
  }) async {
    if (!available || toUid.isEmpty || toUid == _uid) return false;
    try {
      await _db.child('invites/$toUid').push().set({
        'fromUid': _uid,
        'fromNickname': _nickname,
        'game': game.id,
        'roomCode': roomCode,
        'createdAt': ServerValue.timestamp,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Inviti ricevuti e ancora validi, in diretta. Quelli scaduti
  /// vengono ignorati e ripuliti in sottofondo.
  Stream<List<GameInvite>> watchInvites() {
    final uid = _uid;
    if (!available || uid.isEmpty) {
      return Stream.error(StateError('social-unavailable'));
    }
    return _db.child('invites/$uid').onValue.map((event) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final invites = parseInvites(event.snapshot.value, nowMs: now);
      _cleanupExpiredInvites(uid, event.snapshot.value, now);
      return invites;
    });
  }

  void _cleanupExpiredInvites(String uid, Object? raw, int nowMs) {
    if (raw is! Map) return;
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final createdAt = value['createdAt'];
      if (createdAt is num && nowMs - createdAt.toInt() > GameInvite.maxAgeMs) {
        _db.child('invites/$uid/${entry.key}').remove().catchError((_) {});
      }
    }
  }

  Future<void> deleteInvite(String inviteId) async {
    final uid = _uid;
    if (uid.isEmpty) return;
    try {
      await _db.child('invites/$uid/$inviteId').remove();
    } catch (_) {}
  }

  /// Converte il nodo invites grezzo negli inviti validi.
  /// Funzione pura, testabile.
  static List<GameInvite> parseInvites(Object? raw, {required int nowMs}) {
    if (raw is! Map) return const [];
    final invites = <GameInvite>[];
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final game = PresenceGame.fromId(value['game']);
      final roomCode = (value['roomCode'] as String? ?? '').trim();
      final createdAt = value['createdAt'];
      if (game == null || roomCode.length != 6 || createdAt is! num) {
        continue;
      }
      final invite = GameInvite(
        id: entry.key.toString(),
        fromUid: value['fromUid'] as String? ?? '',
        fromNickname:
            (value['fromNickname'] as String? ?? tr('Giocatore')).trim(),
        game: game,
        roomCode: roomCode.toUpperCase(),
        createdAt: createdAt.toInt(),
      );
      if (!invite.isExpired(nowMs)) invites.add(invite);
    }
    invites.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return invites;
  }

  // ---------------- Chat comune ----------------

  /// Ultimi 100 messaggi della chat comune, in diretta.
  Stream<List<CommonChatMessage>> watchChat() {
    if (!available) {
      return Stream.error(StateError('social-unavailable'));
    }
    return _db
        .child('common-chat')
        .orderByChild('createdAt')
        .limitToLast(100)
        .onValue
        .map((event) => parseChat(event.snapshot.value));
  }

  Future<bool> sendChatMessage(String text) async {
    final clean = text.trim();
    if (!available || clean.isEmpty || clean.length > 500) return false;
    try {
      await _db.child('common-chat').push().set({
        'uid': _uid,
        'nickname': _nickname,
        'text': clean,
        'createdAt': ServerValue.timestamp,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Cancella un messaggio: il proprio, oppure qualsiasi se admin
  /// (le regole del database fanno rispettare il limite).
  Future<bool> deleteChatMessage(String messageId) async {
    if (!available) return false;
    try {
      await _db.child('common-chat/$messageId').remove();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Converte il nodo common-chat grezzo in messaggi ordinati.
  /// Funzione pura, testabile.
  static List<CommonChatMessage> parseChat(Object? raw) {
    if (raw is! Map) return const [];
    final messages = <CommonChatMessage>[];
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final text = (value['text'] as String? ?? '').trim();
      final createdAt = value['createdAt'];
      if (text.isEmpty || createdAt is! num) continue;
      messages.add(CommonChatMessage(
        id: entry.key.toString(),
        uid: value['uid'] as String? ?? '',
        nickname: (value['nickname'] as String? ?? tr('Giocatore')).trim(),
        text: text,
        createdAt: createdAt.toInt(),
      ));
    }
    messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return messages.length > 100
        ? messages.sublist(messages.length - 100)
        : messages;
  }

  // ---------------- Video insieme ----------------

  /// Video condiviso corrente (null se nessuno lo ha messo).
  Stream<CommonVideo?> watchVideo() {
    if (!available) {
      return Stream.error(StateError('social-unavailable'));
    }
    return _db
        .child('common-video')
        .onValue
        .map((event) => parseVideo(event.snapshot.value));
  }

  Future<bool> setVideo(String linkOrId, {String title = ''}) async {
    final videoId = parseYouTubeId(linkOrId);
    if (!available || videoId == null) return false;
    try {
      await _db.child('common-video').set({
        'videoId': videoId,
        'url': 'https://www.youtube.com/watch?v=$videoId',
        'title': title.trim().length > 120
            ? title.trim().substring(0, 120)
            : title.trim(),
        'setByUid': _uid,
        'setByNickname': _nickname,
        'startedAt': ServerValue.timestamp,
        'updatedAt': ServerValue.timestamp,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clearVideo() async {
    if (!available) return false;
    try {
      await _db.child('common-video').remove();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Converte il nodo common-video grezzo. Funzione pura.
  static CommonVideo? parseVideo(Object? raw) {
    if (raw is! Map) return null;
    final videoId = raw['videoId'] as String? ?? '';
    final startedAt = raw['startedAt'];
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId) ||
        startedAt is! num) {
      return null;
    }
    return CommonVideo(
      videoId: videoId,
      title: (raw['title'] as String? ?? '').trim(),
      setByNickname:
          (raw['setByNickname'] as String? ?? tr('Giocatore')).trim(),
      startedAt: startedAt.toInt(),
    );
  }

  /// Estrae l'id video da un link YouTube (watch, youtu.be,
  /// shorts, embed, live) o da un id nudo. Null se non valido.
  /// Funzione pura, testabile.
  static String? parseYouTubeId(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final idPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');
    if (idPattern.hasMatch(text)) return text;
    final uri = Uri.tryParse(text);
    if (uri == null) return null;
    final host = uri.host.toLowerCase().replaceFirst('www.', '');
    String? candidate;
    if (host == 'youtu.be') {
      candidate = uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
    } else if (host == 'youtube.com' ||
        host == 'm.youtube.com' ||
        host == 'music.youtube.com' ||
        host == 'youtube-nocookie.com') {
      candidate = uri.queryParameters['v'];
      if (candidate == null && uri.pathSegments.length >= 2) {
        const prefixes = {'shorts', 'embed', 'live', 'v'};
        if (prefixes.contains(uri.pathSegments.first)) {
          candidate = uri.pathSegments[1];
        }
      }
    }
    if (candidate != null && idPattern.hasMatch(candidate)) {
      return candidate;
    }
    return null;
  }
}
