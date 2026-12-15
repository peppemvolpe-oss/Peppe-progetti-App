import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/screens/watch_rooms_screen.dart';
import 'package:peppe_progetti/services/watch_room_service.dart';

void main() {
  group('codice stanza', () {
    test('genera 6 caratteri dall alfabeto sicuro', () {
      final code = WatchRoomService.generateCode(Random(42));
      expect(code.length, 6);
      for (final ch in code.split('')) {
        expect(WatchRoomService.codeAlphabet.contains(ch), isTrue);
      }
    });

    test('normalizza e rifiuta codici invalidi', () {
      expect(WatchRoomService.normalizeCode(' k7qx2m '), 'K7QX2M');
      expect(WatchRoomService.normalizeCode('ABC'), isNull);
      expect(WatchRoomService.normalizeCode('K7QX2O'), isNull);
      expect(WatchRoomService.normalizeCode('K7QX21'), isNull);
    });
  });

  group('posizione sincronizzata', () {
    test('in riproduzione avanza col tempo trascorso', () {
      const player = WatchPlayer(
        videoId: 'dQw4w9WgXcQ',
        state: WatchPlayerState.playing,
        positionSec: 30,
        updatedAt: 100000,
        updatedByUid: 'a',
      );
      expect(player.positionAt(145000), 75);
    });

    test('in pausa resta ferma, chi entra parte dal punto giusto', () {
      const player = WatchPlayer(
        videoId: 'dQw4w9WgXcQ',
        state: WatchPlayerState.paused,
        positionSec: 30,
        updatedAt: 100000,
        updatedByUid: 'a',
      );
      expect(player.positionAt(999000), 30);
    });
  });

  group('permessi controllo', () {
    WatchRoom room(String mode) => WatchRoom(
          code: 'K7QX2M',
          name: 'Prova',
          ownerUid: 'owner',
          ownerNickname: 'Peppe',
          createdAt: 1,
          closed: false,
          controllerMode: mode,
          player: const WatchPlayer(
            videoId: '',
            state: WatchPlayerState.paused,
            positionSec: 0,
            updatedAt: 0,
            updatedByUid: '',
          ),
          participants: const [],
          chat: const [],
        );

    test('solo proprietario', () {
      expect(room('owner').canControl('owner'), isTrue);
      expect(room('owner').canControl('altro'), isFalse);
      expect(room('owner').canControl(''), isFalse);
    });

    test('tutti possono controllare', () {
      expect(room('all').canControl('altro'), isTrue);
      expect(room('all').canControl(''), isFalse);
    });
  });

  group('parsing stanza', () {
    test('partecipanti scaduti fuori, chat ordinata', () {
      final room = WatchRoomService.parseRoom(
          'K7QX2M',
          {
            'name': 'Serata film',
            'ownerUid': 'owner',
            'ownerNickname': 'Peppe',
            'createdAt': 1000,
            'closed': false,
            'controllerMode': 'all',
            'player': {
              'videoId': 'dQw4w9WgXcQ',
              'state': 'playing',
              'positionSec': 12,
              'updatedAt': 90000,
              'updatedByUid': 'owner',
            },
            'participants': {
              'owner': {
                'nickname': 'Peppe',
                'joinedAt': 1000,
                'lastSeenAt': 95000,
              },
              'vecchio': {
                'nickname': 'Uscito',
                'joinedAt': 1000,
                'lastSeenAt': 1000,
              },
            },
            'chat': {
              'b': {
                'uid': 'owner',
                'nickname': 'Peppe',
                'text': 'secondo',
                'createdAt': 2000,
              },
              'a': {
                'uid': 'owner',
                'nickname': 'Peppe',
                'text': 'primo',
                'createdAt': 1500,
              },
            },
          },
          nowMs: 100000);
      expect(room, isNotNull);
      expect(room!.participants.map((p) => p.uid), ['owner']);
      expect(room.chat.map((m) => m.text), ['primo', 'secondo']);
      expect(room.player.positionAt(100000), 22);
      expect(room.shareLink, contains('stanza=K7QX2M'));
    });

    test('stanza inesistente o senza proprietario è null', () {
      expect(WatchRoomService.parseRoom('K7QX2M', null, nowMs: 0), isNull);
      expect(
        WatchRoomService.parseRoom('K7QX2M', {'name': 'x'}, nowMs: 0),
        isNull,
      );
    });
  });

  group('player sempre dentro l app', () {
    bool allowed(String url, {bool main = true}) =>
        isAllowedPlayerNavigation(Uri.parse(url), isMainFrame: main);

    test('consente pagina locale ed embed YouTube', () {
      expect(allowed('about:blank'), isTrue);
      expect(allowed('https://www.youtube.com/embed/dQw4w9WgXcQ'), isTrue);
      expect(allowed('https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ'),
          isTrue);
    });

    test('blocca watch, youtu.be e link esterni nel frame principale', () {
      expect(allowed('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), isFalse);
      expect(allowed('https://youtu.be/dQw4w9WgXcQ'), isFalse);
      expect(allowed('https://www.google.com/'), isFalse);
      expect(allowed('https://accounts.google.com/signin'), isFalse);
    });

    test('i frame secondari del player passano', () {
      expect(allowed('https://www.youtube.com/embed/dQw4w9WgXcQ', main: false),
          isTrue);
    });
  });

  group('snapshot player', () {
    test('decodifica la stringa JSON semplice', () {
      final data =
          decodePlayerSnapshot('{"position":12.5,"duration":90,"state":1}');
      expect(data?['position'], 12.5);
      expect(data?['duration'], 90);
      expect(data?['state'], 1);
    });

    test('decodifica il risultato Android doppiamente codificato', () {
      // Come arriva davvero da runJavaScriptReturningResult su
      // Android: la stringa JSON è a sua volta tra virgolette.
      final data = decodePlayerSnapshot(
          '"{\\"position\\":42,\\"duration\\":120,\\"state\\":1}"');
      expect(data?['position'], 42);
      expect(data?['duration'], 120);
    });

    test('accetta una Map e rifiuta valori inutilizzabili', () {
      expect(decodePlayerSnapshot({'position': 3})?['position'], 3);
      expect(decodePlayerSnapshot(null), isNull);
      expect(decodePlayerSnapshot('non json'), isNull);
      expect(decodePlayerSnapshot('42'), isNull);
    });
  });

  group('play/pausa da tocco sul player', () {
    test('trasmette play e pausa se diversi dallo stato remoto', () {
      expect(
        stateToPropagate(1,
            remoteState: WatchPlayerState.paused,
            lastSentState: null,
            msSinceLastSent: 99999),
        WatchPlayerState.playing,
      );
      expect(
        stateToPropagate(2,
            remoteState: WatchPlayerState.playing,
            lastSentState: null,
            msSinceLastSent: 99999),
        WatchPlayerState.paused,
      );
      expect(
        stateToPropagate(0,
            remoteState: WatchPlayerState.playing,
            lastSentState: null,
            msSinceLastSent: 99999),
        WatchPlayerState.ended,
      );
    });

    test('niente loop: stato uguale al remoto o appena trasmesso', () {
      expect(
        stateToPropagate(1,
            remoteState: WatchPlayerState.playing,
            lastSentState: null,
            msSinceLastSent: 99999),
        isNull,
      );
      expect(
        stateToPropagate(1,
            remoteState: WatchPlayerState.paused,
            lastSentState: WatchPlayerState.playing,
            msSinceLastSent: 300),
        isNull,
      );
    });

    test('stati non rilevanti ignorati', () {
      for (final yt in [3, 5, -1, null]) {
        expect(
          stateToPropagate(yt,
              remoteState: WatchPlayerState.paused,
              lastSentState: null,
              msSinceLastSent: 99999),
          isNull,
        );
      }
    });
  });

  group('playlist condivisa', () {
    Map<String, Object?> rawRoom() => {
          'name': 'Prova',
          'ownerUid': 'owner',
          'ownerNickname': 'Peppe',
          'createdAt': 1,
          'closed': false,
          'controllerMode': 'owner',
          'queue': {
            'b': {
              'videoId': 'dQw4w9WgXcQ',
              'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
              'title': '',
              'addedByUid': 'manuel',
              'addedByNickname': 'Manuel',
              'createdAt': 2000,
            },
            'a': {
              'videoId': 'aqz-KE-bpKQ',
              'url': 'https://www.youtube.com/watch?v=aqz-KE-bpKQ',
              'title': 'Primo',
              'addedByUid': 'owner',
              'addedByNickname': 'Peppe',
              'createdAt': 1000,
            },
            'rotto': {'videoId': 'no', 'createdAt': 500},
          },
        };

    test('coda ordinata per aggiunta, voci rotte scartate', () {
      final room =
          WatchRoomService.parseRoom('K7QX2M', rawRoom(), nowMs: 3000)!;
      expect(room.queue.map((q) => q.id), ['a', 'b']);
      expect(room.nextInQueue?.id, 'a');
      expect(room.queue.last.displayTitle, 'Video di Manuel');
    });

    test('rimozione solo autore o proprietario', () {
      final room =
          WatchRoomService.parseRoom('K7QX2M', rawRoom(), nowMs: 3000)!;
      final item = room.queue.last;
      expect(room.canRemoveFromQueue('manuel', item), isTrue);
      expect(room.canRemoveFromQueue('owner', item), isTrue);
      expect(room.canRemoveFromQueue('altro', item), isFalse);
      expect(room.canRemoveFromQueue('', item), isFalse);
    });
  });
}
