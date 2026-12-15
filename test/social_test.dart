import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/services/presence_service.dart';
import 'package:peppe_progetti/services/social_service.dart';
import 'package:peppe_progetti/widgets/online_now_card.dart';

void main() {
  group('presenza online', () {
    const now = 1000000;

    test('conta solo le presenze fresche e ordina per nickname', () {
      final users = PresenceService.parsePresence({
        'uid2': {
          'nickname': 'Zoe',
          'status': 'inGame',
          'game': 'scacchio',
          'updatedAt': now - 5000,
        },
        'uid1': {
          'nickname': 'anna',
          'status': 'online',
          'updatedAt': now - 1000,
        },
        'uidVecchio': {
          'nickname': 'Fantasma',
          'status': 'online',
          'updatedAt': now - PresenceService.freshWindowMs - 1,
        },
        'uidRotto': {'nickname': '', 'updatedAt': now},
      }, nowMs: now);
      expect(users.map((u) => u.nickname), ['anna', 'Zoe']);
      expect(users.last.game, PresenceGame.scacchio);
      expect(users.last.statusLabel, 'Sta giocando a SCACCHIO');
    });

    test('conteggi per gioco', () {
      final users = PresenceService.parsePresence({
        'a': {
          'nickname': 'A',
          'status': 'inGame',
          'game': 'classic',
          'updatedAt': now,
        },
        'b': {
          'nickname': 'B',
          'status': 'inGame',
          'game': 'classic',
          'updatedAt': now,
        },
        'c': {
          'nickname': 'C',
          'status': 'inGame',
          'game': 'multi',
          'updatedAt': now,
        },
        'd': {'nickname': 'D', 'status': 'online', 'updatedAt': now},
      }, nowMs: now);
      expect(users.length, 4);
      expect(PresenceService.countInGame(users, PresenceGame.classic), 2);
      expect(PresenceService.countInGame(users, PresenceGame.multi), 1);
      expect(PresenceService.countInGame(users, PresenceGame.scacchio), 0);
    });

    test('dati assenti o rotti: lista vuota, niente crash', () {
      expect(PresenceService.parsePresence(null, nowMs: now), isEmpty);
      expect(PresenceService.parsePresence('x', nowMs: now), isEmpty);
      expect(
        PresenceService.parsePresence({'a': 'rotto'}, nowMs: now),
        isEmpty,
      );
    });
  });

  group('inviti', () {
    const now = 10000000;

    test('invito valido resta, scaduto e rotto vengono ignorati', () {
      final invites = SocialService.parseInvites({
        'ok': {
          'fromUid': 'u1',
          'fromNickname': 'Manuel',
          'game': 'classic',
          'roomCode': 'abc123',
          'createdAt': now - 60000,
        },
        'scaduto': {
          'fromUid': 'u2',
          'fromNickname': 'B',
          'game': 'multi',
          'roomCode': 'XYZ789',
          'createdAt': now - GameInvite.maxAgeMs - 1,
        },
        'rotto': {
          'fromUid': 'u3',
          'fromNickname': 'Ale',
          'game': 'dama',
          'roomCode': 'ABC123',
          'createdAt': now,
        },
      }, nowMs: now);
      expect(invites, hasLength(1));
      expect(invites.single.fromNickname, 'Manuel');
      expect(invites.single.game, PresenceGame.classic);
      expect(invites.single.roomCode, 'ABC123');
      expect(invites.single.isExpired(now), isFalse);
    });
  });

  group('chat comune', () {
    test('ordina, scarta i rotti e tiene gli ultimi 100', () {
      final raw = <String, dynamic>{
        for (var i = 0; i < 105; i++)
          'm$i': {
            'uid': 'u$i',
            'nickname': 'N$i',
            'text': 'messaggio $i',
            'createdAt': 1000 + i,
          },
        'rotto': {'uid': 'x', 'nickname': 'X', 'text': '', 'createdAt': 1},
      };
      final messages = SocialService.parseChat(raw);
      expect(messages, hasLength(100));
      expect(messages.first.text, 'messaggio 5');
      expect(messages.last.text, 'messaggio 104');
    });
  });

  group('video insieme', () {
    test('parsing link YouTube in tutte le forme comuni', () {
      const id = 'dQw4w9WgXcQ';
      expect(SocialService.parseYouTubeId(id), id);
      expect(
        SocialService.parseYouTubeId(
            'https://www.youtube.com/watch?v=$id&t=42s'),
        id,
      );
      expect(SocialService.parseYouTubeId('https://youtu.be/$id?si=xyz'), id);
      expect(
        SocialService.parseYouTubeId('https://youtube.com/shorts/$id'),
        id,
      );
      expect(
        SocialService.parseYouTubeId(
            'https://m.youtube.com/watch?v=$id&feature=share'),
        id,
      );
      expect(
        SocialService.parseYouTubeId('https://www.youtube.com/embed/$id'),
        id,
      );
    });

    test('link non YouTube o rotti: null', () {
      expect(SocialService.parseYouTubeId(''), isNull);
      expect(SocialService.parseYouTubeId('ciao'), isNull);
      expect(
        SocialService.parseYouTubeId('https://example.com/watch?v=dQw4w9WgXcQ'),
        isNull,
      );
      expect(
        SocialService.parseYouTubeId('https://www.youtube.com/watch?v=corto'),
        isNull,
      );
    });

    test('url di visione sincronizzato dal secondo corrente', () {
      const video = CommonVideo(
        videoId: 'dQw4w9WgXcQ',
        title: '',
        setByNickname: 'Peppe',
        startedAt: 100000,
      );
      expect(video.elapsedSeconds(100000), 0);
      expect(video.elapsedSeconds(165000), 65);
      expect(video.watchUrl(165000),
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=65s');
      expect(video.thumbnailUrl,
          'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg');
      expect(
        SocialService.parseVideo({
          'videoId': 'dQw4w9WgXcQ',
          'title': 'Titolo',
          'setByNickname': 'Manuel',
          'startedAt': 123,
        })?.setByNickname,
        'Manuel',
      );
      expect(SocialService.parseVideo({'videoId': 'x'}), isNull);
      expect(SocialService.parseVideo(null), isNull);
    });
  });

  testWidgets('da ospite la card online invita ad accedere', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [
            OnlineNowCard(onOpenCommonArea: () {}),
          ]),
        ),
      ),
    );
    expect(find.text('Area comune'), findsOneWidget);
    expect(find.textContaining('Accedi con il tuo account'), findsOneWidget);
    expect(find.text('Accedi'), findsOneWidget);
  });
}
