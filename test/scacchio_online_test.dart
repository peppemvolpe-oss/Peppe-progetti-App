import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/models/chess_engine.dart';
import 'package:peppe_progetti/models/scacchio_engine.dart';
import 'package:peppe_progetti/models/scacchio_online.dart';

Map<String, dynamic> siteFixture({
  Map<String, dynamic>? options,
  Map<String, dynamic>? stateOverrides,
}) {
  final back = ['r', 'n', 'b', 'q', 'k', 'b', 'n', 'r'];
  List<Map<String, String>?> row(String color, List<String> types) =>
      [for (final t in types) {'t': t, 'c': color}];
  final state = <String, dynamic>{
    'board': [
      row('b', back),
      row('b', List.filled(8, 'p')),
      List.filled(8, null),
      List.filled(8, null),
      List.filled(8, null),
      List.filled(8, null),
      row('w', List.filled(8, 'p')),
      row('w', back),
    ],
    'offset': 0,
    'turn': 'w',
    'castling': {'wK': true, 'wQ': true, 'bK': true, 'bQ': true},
    'ep': null,
    'halfmove': 0,
    'credits': {'w': 0, 'b': 0},
    'lastShift': null,
    'over': false,
    'result': '',
    'clocks': null,
    'capturedBy': {'w': [], 'b': []},
    ...?stateOverrides,
  };
  return {
    'g': options ?? ScacchioOnlineCodec.baseOptions(),
    's': state,
    'n': <dynamic>[],
    'h': [state],
    'l': <dynamic>[],
  };
}

void main() {
  group('codec canonico v2', () {
    test('posizione iniziale app è JSON sito con regole base', () {
      final engine = ScacchioEngine();
      final opaque = ScacchioOpaqueData(
        history: [ScacchioOnlineCodec.encodeStateMap(engine)],
      );
      final data = ScacchioOnlineCodec.encode(engine, opaque: opaque);
      final raw = jsonDecode(data) as Map<String, dynamic>;
      expect(raw['g']['mode'], 'pvp');
      expect(raw['g']['step'], 1);
      expect(raw['s']['turn'], 'w');
      expect(raw['s']['castling']['wK'], isTrue);
      expect((raw['h'] as List).length, 1);
      final decoded = ScacchioOnlineCodec.decode(data);
      final restored = ScacchioEngine();
      decoded.applyTo(restored);
      expect(restored.board[7][4]?.type, PieceType.king);
      expect(restored.castling.wK, isTrue);
    });

    test('fixture sito conserva arrocco en passant halfmove e opachi', () {
      final fixture = siteFixture(stateOverrides: {
        'turn': 'b',
        'offset': 1,
        'ep': {'r': 5, 'ax': 4, 'pr': 4, 'pax': 4},
        'halfmove': 7,
        'lastShift': {'by': 'w', 'prevOffset': 0},
      });
      fixture['n'] = ['e2-e4'];
      fixture['l'] = [
        {'kind': 'move', 'color': 'w', 'label': 'e2-e4'}
      ];
      final decoded = ScacchioOnlineCodec.decode(jsonEncode(fixture));
      final engine = ScacchioEngine();
      decoded.applyTo(engine);
      expect(engine.whiteToMove, isFalse);
      expect(engine.offset, 1);
      expect(engine.enPassantRow, 5);
      expect(engine.enPassantAbsCol, 4);
      expect(engine.halfmoveClock, 7);
      expect(engine.castling.bQ, isTrue);
      expect(engine.lastShiftByWhite, isTrue);
      expect(decoded.opaque.notes, ['e2-e4']);
      expect(decoded.opaque.log.length, 1);
    });

    test('arrocco resta disponibile dopo round trip canonico', () {
      final engine = ScacchioEngine();
      // Libera f1/g1 come dopo sviluppo alfere e cavallo.
      engine.board[7][5] = null;
      engine.board[7][6] = null;
      final data = ScacchioOnlineCodec.encode(engine);
      final restored = ScacchioEngine();
      ScacchioOnlineCodec.decode(data).applyTo(restored);
      final kingMoves = restored.legalMoves(row: 7, col: 4);
      expect(kingMoves.any((m) => m.isCastleKingside), isTrue);
    });

    test('append azione mantiene h uguale l più uno', () {
      final engine = ScacchioEngine();
      var opaque = ScacchioOpaqueData(
        history: [ScacchioOnlineCodec.encodeStateMap(engine)],
      );
      final move = engine
          .legalMoves(row: 6, col: 4)
          .firstWhere((m) => m.toRow == 4);
      engine.makeMove(move);
      opaque = ScacchioOnlineCodec.appendAction(
        engine,
        opaque,
        logEntry: {
          'kind': 'move',
          'color': 'w',
          'label': 'e2-e4',
          'm': {'fr': 6, 'fc': 4, 'tr': 4, 'tax': 4, 'dbl': true},
        },
        note: 'e2-e4',
      );
      expect(opaque.log.length, 1);
      expect(opaque.history.length, 2);
      expect(opaque.notes, ['e2-e4']);
      final raw = jsonDecode(
        ScacchioOnlineCodec.encode(engine, opaque: opaque),
      ) as Map<String, dynamic>;
      expect(raw['s']['ep']['r'], 5);
      expect(raw['s']['turn'], 'b');
    });

    test('varianti non base rifiutate con messaggio chiaro', () {
      final options = ScacchioOnlineCodec.baseOptions()..['step'] = 2;
      expect(
        () => ScacchioOnlineCodec.decode(
          jsonEncode(siteFixture(options: options)),
        ),
        throwsA(
          isA<ScacchioRoomException>().having(
            (e) => e.message,
            'message',
            contains('regole speciali'),
          ),
        ),
      );
    });

    test('data invalido rifiutato senza crash', () {
      expect(
        () => ScacchioOnlineCodec.decode('{"g":{},"s":{}}'),
        throwsA(isA<ScacchioRoomException>()),
      );
      expect(
        () => ScacchioOnlineCodec.decode('testo vecchio'),
        throwsA(isA<ScacchioRoomException>()),
      );
    });
  });

  group('parse stanze', () {
    test('v2 host Nero: guest è Bianco posto 0', () {
      final info = ScacchioOnlineCodec.parseRoom({
        'v': 2,
        'host': {'name': 'Host', 'uid': 'host-uid'},
        'hostUid': 'host-uid',
        'hostName': 'Host',
        'hostColor': 'b',
        'status': 'waiting',
        'rev': 0,
        'ply': 0,
        'data': jsonEncode(siteFixture()),
      });
      expect(info.format, ScacchioRoomFormat.v2);
      expect(info.hostWhite, isFalse);
      expect(info.seatFor('host-uid'), 1);
      expect(info.guestJoined, isFalse);
    });

    test('vecchia sito riconosciuta e finished normalizzato', () {
      final info = ScacchioOnlineCodec.parseRoom({
        'host': {'name': 'Host', 'uid': 'h'},
        'guest': {'name': 'Guest', 'uid': 'g'},
        'hostColor': 'w',
        'status': 'over',
        'rev': 9,
        'ply': 8,
        'data': jsonEncode(siteFixture()),
      });
      expect(info.format, ScacchioRoomFormat.legacySite);
      expect(info.seatFor('g'), 1);
      expect(info.status, 'over');
    });

    test('vecchia app seats riconosciuta', () {
      final info = ScacchioOnlineCodec.parseRoom({
        'hostUid': 'h',
        'seats': {
          '0': {'uid': 'h', 'name': 'Host'},
          '1': {'uid': '', 'name': ''},
        },
        'status': 'finished',
        'rev': 3,
        'ply': 3,
        'data': 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w 0 -',
      });
      expect(info.format, ScacchioRoomFormat.legacyApp);
      expect(info.status, 'over');
      expect(info.seatFor('h'), 0);
      ScacchioOnlineCodec.validateRoomData(info);
    });
  });
}
