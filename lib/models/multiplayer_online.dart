import 'multiplayer_engine.dart';
import '../l10n/app_locale.dart';

/// Codec stanze Scacchi Multigiocatore condiviso app/sito.
///
/// Il sito (Scacchi-multi-giocatore-) salva in `data`:
/// `{app:"scacchi-multigiocatore", v:1, G:{...}, lastMove, ...}`.
/// L'app scrive lo stesso formato, così una stanza creata da una parte
/// si apre dall'altra; in lettura accetta anche il vecchio formato app
/// (stato piatto senza `G`) per le stanze già esistenti.
class MpOnlineCodec {
  static const _labels = ['Rossi', 'Blu', 'Verdi', 'Viola', 'Arancio', 'Rosa'];

  static String _hex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static int _argb(Object? color, int fallback) {
    if (color is int) return color;
    if (color is String) {
      final hex = color.replaceFirst('#', '');
      final v = int.tryParse(hex, radix: 16);
      if (v != null) return 0xFF000000 | v;
    }
    return fallback;
  }

  /// Stato nel formato del sito, pronto per `data` della stanza.
  static Map<String, dynamic> encode(MultiplayerEngine e) {
    var seq = 0;
    final captures = <List<Map<String, dynamic>>>[
      for (var i = 0; i < e.players.length; i++) [],
    ];
    final stats = <Map<String, dynamic>>[
      for (var i = 0; i < e.players.length; i++)
        {
          'moves': 0,
          'captures': 0,
          'capturedValue': 0,
          'lostValue': 0,
          'checksGiven': 0,
          'promotions': 0,
          'eliminations': 0,
        },
    ];
    final history = <Map<String, dynamic>>[];
    for (var i = 0; i < e.history.length; i++) {
      final m = e.history[i];
      if (m.capturedType != null) {
        captures[m.player].add({'t': m.capturedType, 'p': m.capturedPlayer});
        stats[m.player]['captures'] = (stats[m.player]['captures'] as int) + 1;
        final v = mpPieceValues[m.capturedType] ?? 0;
        stats[m.player]['capturedValue'] =
            (stats[m.player]['capturedValue'] as int) + v;
        if (m.capturedPlayer != null && m.capturedPlayer! < stats.length) {
          stats[m.capturedPlayer!]['lostValue'] =
              (stats[m.capturedPlayer!]['lostValue'] as int) + v;
        }
      }
      stats[m.player]['moves'] = (stats[m.player]['moves'] as int) + 1;
      if (m.promoted) {
        stats[m.player]['promotions'] =
            (stats[m.player]['promotions'] as int) + 1;
      }
      if (m.eliminatedPlayer != null) {
        stats[m.player]['eliminations'] =
            (stats[m.player]['eliminations'] as int) + 1;
      }
      history.add({
        'n': i + 1,
        'pid': m.player,
        'from': m.fromSquare,
        'to': m.toSquare,
        'capturedType': m.capturedType,
        'capturedPid': m.capturedPlayer ?? -1,
        'capturedValue':
            m.capturedType == null ? 0 : (mpPieceValues[m.capturedType] ?? 0),
        'promoted': m.promoted,
        'eliminatedPid': m.eliminatedPlayer ?? -1,
        'gaveCheck': false,
        'checkedNames': <String>[],
        'text': '${m.fromSquare} → ${m.toSquare}',
      });
    }
    final last = e.history.isEmpty ? null : e.history.last;
    return {
      'app': 'scacchi-multigiocatore',
      'v': 1,
      'G': {
        'board': [
          for (var r = 0; r < MultiplayerEngine.size; r++)
            [
              for (var c = 0; c < MultiplayerEngine.size; c++)
                e.board[r][c] == null
                    ? null
                    : {
                        'p': e.board[r][c]!.player,
                        't': e.board[r][c]!.type,
                        'moved': e.board[r][c]!.moved,
                        'id': ++seq,
                      },
            ],
        ],
        'players': [
          for (final p in e.players)
            {
              'id': p.id,
              'name': p.name,
              'isBot': p.isBot,
              'color': _hex(p.color),
              'colorLabel': _labels[p.id % _labels.length],
              'dir': [p.dir.$1, p.dir.$2],
              'alive': p.alive,
              'score': p.score,
            },
        ],
        'current': e.current,
        'moveNo': e.moveNo == 0 ? 1 : e.moveNo,
        'over': e.over,
        'winner': e.winner ?? -1,
        'captures': captures,
        'log': <String>[],
        'history': history,
        'stats': stats,
        'materialHistory': [
          {
            'n': history.length,
            'materials': [
              for (var i = 0; i < e.players.length; i++) e.material(i),
            ],
          },
        ],
      },
      'lastMove': last == null
          ? null
          : {
              'fx': last.fromCol,
              'fy': last.fromRow,
              'tx': last.toCol,
              'ty': last.toRow,
            },
      'lastMoveInfo': last == null
          ? null
          : {
              'pid': last.player,
              'text':
                  '${e.players[last.player].name}: ${last.fromSquare} → ${last.toSquare}.',
            },
      'settings': {
        'theme': 'noce',
        'pieceStyle': 'classico',
        'botSpeed': 'normale',
        'botLevel': 'normale',
      },
      'configs': [
        for (final p in e.players)
          {'name': p.name, 'isBot': p.isBot, 'color': _hex(p.color)},
      ],
    };
  }

  /// Legge sia il formato sito (`G`) sia il vecchio formato app.
  /// Ritorna false se i dati non sono una partita valida.
  static bool decodeInto(MultiplayerEngine e, Map<String, dynamic> data) {
    try {
      final g = data['G'];
      if (g is! Map) {
        // Vecchio formato app: stato piatto.
        if (data['players'] is! List || data['board'] is! List) return false;
        e.loadJson(data);
        return true;
      }
      final gm = Map<String, dynamic>.from(g);
      final playersRaw = gm['players'] as List;
      if (playersRaw.length < 3 || playersRaw.length > 6) return false;
      final boardRaw = gm['board'] as List;
      if (boardRaw.length != MultiplayerEngine.size) return false;
      e.players = [
        for (var i = 0; i < playersRaw.length; i++)
          () {
            final raw = Map<String, dynamic>.from(playersRaw[i] as Map);
            final dir = raw['dir'] as List? ?? [0, -1];
            return MpPlayer(
              id: (raw['id'] as num?)?.toInt() ?? i,
              name: raw['name'] as String? ?? tr('Giocatore ${i + 1}'),
              isBot: raw['isBot'] == true,
              color: _argb(
                  raw['color'], mpDefaultColors[i % mpDefaultColors.length]),
              dir: ((dir[0] as num).toInt(), (dir[1] as num).toInt()),
              alive: raw['alive'] != false,
              score: (raw['score'] as num?)?.toInt() ?? 0,
            );
          }(),
      ];
      e.board = List.generate(
        MultiplayerEngine.size,
        (r) => List.generate(MultiplayerEngine.size, (c) {
          final cell = (boardRaw[r] as List)[c];
          if (cell == null) return null;
          final m = Map<String, dynamic>.from(cell as Map);
          return MpPiece(
            (m['p'] as num).toInt(),
            m['t'] as String,
            moved: m['moved'] == true,
          );
        }),
      );
      e.current = (gm['current'] as num?)?.toInt() ?? 0;
      e.moveNo = (gm['moveNo'] as num?)?.toInt() ?? 0;
      e.over = gm['over'] == true;
      final winner = (gm['winner'] as num?)?.toInt() ?? -1;
      e.winner = winner >= 0 ? winner : null;
      e.history.clear();
      final hist = gm['history'];
      if (hist is List) {
        for (final raw in hist) {
          if (raw is! Map) continue;
          final m = Map<String, dynamic>.from(raw);
          final from = _square(m['from'] as String?);
          final to = _square(m['to'] as String?);
          if (from == null || to == null) continue;
          final capPid = (m['capturedPid'] as num?)?.toInt() ?? -1;
          final elim = (m['eliminatedPid'] as num?)?.toInt() ?? -1;
          e.history.add(MpMove(
            player: (m['pid'] as num?)?.toInt() ?? 0,
            fromRow: from.$1,
            fromCol: from.$2,
            toRow: to.$1,
            toCol: to.$2,
            capturedType: m['capturedType'] as String?,
            capturedPlayer: capPid >= 0 ? capPid : null,
            promoted: m['promoted'] == true,
            eliminatedPlayer: elim >= 0 ? elim : null,
          ));
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static (int, int)? _square(String? s) {
    if (s == null || s.length < 2) return null;
    final col = s.codeUnitAt(0) - 97;
    final rank = int.tryParse(s.substring(1));
    if (rank == null || col < 0 || col >= 12) return null;
    final row = 12 - rank;
    if (row < 0 || row >= 12) return null;
    return (row, col);
  }
}
