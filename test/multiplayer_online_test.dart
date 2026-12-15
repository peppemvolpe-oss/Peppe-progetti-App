import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/models/multiplayer_engine.dart';
import 'package:peppe_progetti/models/multiplayer_online.dart';

void main() {
  MultiplayerEngine fresh() {
    final e = MultiplayerEngine();
    e.setup(
      playerCount: 4,
      names: ['Peppe', 'Bot 1', 'Manuel', 'Bot 2'],
      isBot: [false, true, false, true],
    );
    return e;
  }

  test('encode produce il formato del sito (validGameData)', () {
    final data = MpOnlineCodec.encode(fresh());
    expect(data['app'], 'scacchi-multigiocatore');
    final g = data['G'] as Map;
    expect((g['board'] as List).length, 12);
    expect((g['players'] as List).length, 4);
    final p0 = (g['players'] as List)[0] as Map;
    expect(p0['color'], '#b3392e');
    expect(p0['dir'], [0, -1]);
    expect(g['winner'], -1);
    expect(g['captures'], isList);
    expect(g['stats'], isList);
    // JSON serializzabile come lo salva il sito in `data`.
    expect(() => jsonEncode(data), returnsNormally);
  });

  test('decode legge una stanza creata dal sito', () {
    // Fixture nel formato serializeGameState() del sito, dopo una mossa.
    final site = jsonDecode(jsonEncode(MpOnlineCodec.encode(fresh())))
        as Map<String, dynamic>;
    final g = site['G'] as Map<String, dynamic>;
    // Il sito muove il pedone sud da e2 (x4,y10) a e4 (x4,y8).
    final board = g['board'] as List;
    (board[8] as List)[4] = (board[10] as List)[4];
    (board[10] as List)[4] = null;
    g['current'] = 1;
    g['history'] = [
      {
        'n': 1, 'pid': 0, 'pieceType': 'P', 'from': 'e2', 'to': 'e4',
        'capturedType': null, 'capturedPid': -1, 'capturedValue': 0,
        'promoted': false, 'eliminatedPid': -1, 'gaveCheck': false,
        'checkedNames': [], 'text': 'Pedone e2 → e4',
      },
    ];
    final e = MultiplayerEngine();
    expect(MpOnlineCodec.decodeInto(e, site), isTrue);
    expect(e.players.length, 4);
    expect(e.players[0].name, 'Peppe');
    expect(e.players[0].color, 0xFFB3392E);
    expect(e.current, 1);
    expect(e.board[8][4]?.type, 'P');
    expect(e.board[10][4], isNull);
    expect(e.history.single.toSquare, 'e4');
    expect(e.winner, isNull);
  });

  test('round-trip app → sito → app conserva partita e catture', () {
    final e = fresh();
    final moves = e.allLegalMoves(0);
    e.makeMove(moves.first);
    final encoded = MpOnlineCodec.encode(e);
    final back = MultiplayerEngine();
    expect(MpOnlineCodec.decodeInto(back, encoded), isTrue);
    expect(back.current, e.current);
    expect(back.history.length, 1);
    expect(
      back.board.expand((r) => r).where((p) => p != null).length,
      e.board.expand((r) => r).where((p) => p != null).length,
    );
  });

  test('decode accetta il vecchio formato app e rifiuta dati rotti', () {
    final e = fresh();
    final legacy = e.toJson();
    final back = MultiplayerEngine();
    expect(MpOnlineCodec.decodeInto(back, legacy), isTrue);
    expect(back.players.length, 4);
    expect(MpOnlineCodec.decodeInto(back, {'x': 1}), isFalse);
    expect(
      MpOnlineCodec.decodeInto(back, {
        'G': {'board': [], 'players': []},
      }),
      isFalse,
    );
  });
}
