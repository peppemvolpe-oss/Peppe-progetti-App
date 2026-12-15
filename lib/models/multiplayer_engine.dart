import 'dart:math';

/// Scacchi Multigiocatore, come il sito web: scacchiera 12x12,
/// 3-6 giocatori in locale, 3-4 giocatori online.
/// Ogni esercito: Re, Regina, Torre, Alfiere, Cavallo e 4 Pedoni.
/// Niente arrocco, niente en passant. Promozione automatica a Regina.
/// Il Re si cattura davvero: chi perde il Re esce, con tutto l'esercito.
class MpPiece {
  MpPiece(this.player, this.type, {this.moved = false});
  final int player;
  final String type; // K Q R B N P
  bool moved;
  MpPiece copy() => MpPiece(player, type, moved: moved);
}

class MpPlayer {
  MpPlayer({
    required this.id,
    required this.name,
    required this.isBot,
    required this.color,
    required this.dir,
    this.alive = true,
    this.score = 0,
  });
  final int id;
  String name;
  final bool isBot;
  final int color;
  final (int, int) dir;
  bool alive;
  int score;
  MpPlayer copy() => MpPlayer(
        id: id,
        name: name,
        isBot: isBot,
        color: color,
        dir: dir,
        alive: alive,
        score: score,
      );
}

class MpMove {
  MpMove({
    required this.player,
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    this.capturedType,
    this.capturedPlayer,
    this.promoted = false,
    this.eliminatedPlayer,
  });
  final int player;
  final int fromRow, fromCol, toRow, toCol;
  final String? capturedType;
  final int? capturedPlayer;
  final bool promoted;
  final int? eliminatedPlayer;

  String get fromSquare =>
      '${String.fromCharCode(97 + fromCol)}${12 - fromRow}';
  String get toSquare => '${String.fromCharCode(97 + toCol)}${12 - toRow}';
}

const Map<String, int> mpPieceValues = {
  'P': 1,
  'N': 3,
  'B': 3,
  'R': 5,
  'Q': 9,
  'K': 15,
};

const List<int> mpDefaultColors = [
  0xFFB3392E, // rosso
  0xFF2F5D8A, // blu
  0xFF2E7D5B, // verde
  0xFF6D4FA1, // viola
  0xFFC26D1E, // arancio
  0xFFB83A6E, // rosa
];

const List<String> mpSpawnOrder = [
  'sud',
  'sudovest',
  'ovest',
  'nordovest',
  'nord',
  'nordest',
  'est',
  'sudest',
];

class MultiplayerEngine {
  static const int size = 12;

  late List<List<MpPiece?>> board;
  late List<MpPlayer> players;
  int current = 0;
  int moveNo = 0;
  bool over = false;
  int? winner;
  final List<MpMove> history = [];

  static List<String> spawnKeysFor(int n) {
    return [
      for (var i = 0; i < n; i++) mpSpawnOrder[(i * 8 / n).floor()],
    ];
  }

  static (int, int) dirFor(String spawn) {
    return switch (spawn) {
      'sud' => (0, -1),
      'nord' => (0, 1),
      'ovest' => (1, 0),
      'est' => (-1, 0),
      'nordovest' => (1, 1),
      'nordest' => (-1, 1),
      'sudovest' => (1, -1),
      'sudest' => (-1, -1),
      _ => (0, -1),
    };
  }

  /// Pezzi e pedoni [x, y] per ogni spawn, come nel sito web.
  static ({List<(int, int, String)> pieces, List<(int, int)> pawns})
      spawnLayout(String spawn) {
    switch (spawn) {
      case 'sud':
        return (
          pieces: [
            (4, 11, 'R'),
            (5, 11, 'N'),
            (6, 11, 'K'),
            (7, 11, 'Q'),
            (8, 11, 'B'),
          ],
          pawns: [(4, 10), (5, 10), (6, 10), (7, 10)],
        );
      case 'nord':
        return (
          pieces: [
            (4, 0, 'B'),
            (5, 0, 'Q'),
            (6, 0, 'K'),
            (7, 0, 'N'),
            (8, 0, 'R'),
          ],
          pawns: [(5, 1), (6, 1), (7, 1), (8, 1)],
        );
      case 'ovest':
        return (
          pieces: [
            (0, 4, 'R'),
            (0, 5, 'N'),
            (0, 6, 'K'),
            (0, 7, 'Q'),
            (0, 8, 'B'),
          ],
          pawns: [(1, 4), (1, 5), (1, 6), (1, 7)],
        );
      case 'est':
        return (
          pieces: [
            (11, 4, 'B'),
            (11, 5, 'Q'),
            (11, 6, 'K'),
            (11, 7, 'N'),
            (11, 8, 'R'),
          ],
          pawns: [(10, 5), (10, 6), (10, 7), (10, 8)],
        );
      case 'nordovest':
        return (
          pieces: [
            (0, 0, 'K'),
            (1, 0, 'Q'),
            (2, 0, 'N'),
            (0, 1, 'R'),
            (1, 1, 'B'),
          ],
          pawns: [(2, 1), (1, 2), (2, 2), (0, 2)],
        );
      case 'nordest':
        return (
          pieces: [
            (11, 0, 'K'),
            (10, 0, 'Q'),
            (9, 0, 'N'),
            (11, 1, 'R'),
            (10, 1, 'B'),
          ],
          pawns: [(9, 1), (10, 2), (9, 2), (11, 2)],
        );
      case 'sudovest':
        return (
          pieces: [
            (0, 11, 'K'),
            (1, 11, 'Q'),
            (2, 11, 'N'),
            (0, 10, 'R'),
            (1, 10, 'B'),
          ],
          pawns: [(2, 10), (1, 9), (2, 9), (0, 9)],
        );
      default: // sudest
        return (
          pieces: [
            (11, 11, 'K'),
            (10, 11, 'Q'),
            (9, 11, 'N'),
            (11, 10, 'R'),
            (10, 10, 'B'),
          ],
          pawns: [(9, 10), (10, 9), (9, 9), (11, 9)],
        );
    }
  }

  void setup({
    required int playerCount,
    required List<String> names,
    required List<bool> isBot,
    List<int>? colors,
  }) {
    board = List.generate(size, (_) => List<MpPiece?>.filled(size, null));
    players = [];
    final keys = spawnKeysFor(playerCount);
    for (var i = 0; i < playerCount; i++) {
      final spawn = keys[i];
      final dir = dirFor(spawn);
      final layout = spawnLayout(spawn);
      players.add(MpPlayer(
        id: i,
        name: names[i],
        isBot: isBot[i],
        color: colors != null && i < colors.length
            ? colors[i]
            : mpDefaultColors[i % mpDefaultColors.length],
        dir: dir,
      ));
      for (final (x, y, t) in layout.pieces) {
        board[y][x] = MpPiece(i, t);
      }
      for (final (x, y) in layout.pawns) {
        board[y][x] = MpPiece(i, 'P');
      }
    }
    current = 0;
    moveNo = 0;
    over = false;
    winner = null;
    history.clear();
  }

  bool inBoard(int r, int c) => r >= 0 && r < size && c >= 0 && c < size;

  MpPiece? pieceAt(int r, int c) => inBoard(r, c) ? board[r][c] : null;

  (int, int)? kingSquare(int player) {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final p = board[r][c];
        if (p != null && p.player == player && p.type == 'K') return (r, c);
      }
    }
    return null;
  }

  bool isKingInCheck(int player) {
    final k = kingSquare(player);
    if (k == null) return false;
    return isSquareAttacked(k.$1, k.$2, player);
  }

  bool isSquareAttacked(int r, int c, int defender) {
    for (var pr = 0; pr < size; pr++) {
      for (var pc = 0; pc < size; pc++) {
        final p = board[pr][pc];
        if (p == null || p.player == defender) continue;
        if (!players[p.player].alive) continue;
        if (_attacks(p, pr, pc, r, c)) return true;
      }
    }
    return false;
  }

  bool _attacks(MpPiece p, int r, int c, int tr, int tc) {
    final dr = tr - r, dc = tc - c;
    switch (p.type) {
      case 'P':
        final dir = players[p.player].dir;
        // Il pedone attacca anche la casella davanti a sé.
        if (tr == r + dir.$2 && tc == c + dir.$1) return true;
        // Catture: le 2 caselle che compongono la diagonale in avanti.
        final candidates = <(int, int)>[];
        for (var adr = -1; adr <= 1; adr++) {
          for (var adc = -1; adc <= 1; adc++) {
            if (adr == 0 && adc == 0) continue;
            if (adr * dir.$2 + adc * dir.$1 > 0) {
              candidates.add((r + adr, c + adc));
            }
          }
        }
        return candidates.any((s) => s.$1 == tr && s.$2 == tc);
      case 'N':
        return (dr.abs() == 2 && dc.abs() == 1) ||
            (dr.abs() == 1 && dc.abs() == 2);
      case 'K':
        return dr.abs() <= 1 && dc.abs() <= 1 && (dr != 0 || dc != 0);
      case 'R':
      case 'B':
      case 'Q':
        final straight = dr == 0 || dc == 0;
        final diagonal = dr.abs() == dc.abs();
        if (p.type == 'R' && !straight) return false;
        if (p.type == 'B' && !diagonal) return false;
        if (p.type == 'Q' && !straight && !diagonal) return false;
        final steps = max(dr.abs(), dc.abs());
        final sr = dr == 0 ? 0 : dr ~/ dr.abs();
        final sc = dc == 0 ? 0 : dc ~/ dc.abs();
        for (var i = 1; i < steps; i++) {
          if (board[r + sr * i][c + sc * i] != null) return false;
        }
        return true;
    }
    return false;
  }

  int max(int a, int b) => a > b ? a : b;

  List<MpMove> legalMovesFor(int player, int r, int c) {
    final p = pieceAt(r, c);
    if (p == null || p.player != player) return [];
    final moves = <MpMove>[];
    void add(int nr, int nc) {
      if (!inBoard(nr, nc)) return;
      final t = board[nr][nc];
      if (t == null || t.player != player) {
        moves.add(MpMove(
          player: player,
          fromRow: r,
          fromCol: c,
          toRow: nr,
          toCol: nc,
          capturedType: t?.type,
          capturedPlayer: t?.player,
        ));
      }
    }

    void slide(List<(int, int)> dirs) {
      for (final (dr, dc) in dirs) {
        var nr = r + dr, nc = c + dc;
        while (inBoard(nr, nc)) {
          final t = board[nr][nc];
          if (t == null) {
            add(nr, nc);
          } else {
            if (t.player != player) add(nr, nc);
            break;
          }
          nr += dr;
          nc += dc;
        }
      }
    }

    switch (p.type) {
      case 'P':
        final dir = players[player].dir;
        final oneR = r + dir.$2, oneC = c + dir.$1;
        if (inBoard(oneR, oneC) && board[oneR][oneC] == null) {
          add(oneR, oneC);
          final twoR = r + 2 * dir.$2, twoC = c + 2 * dir.$1;
          if (!p.moved && inBoard(twoR, twoC) && board[twoR][twoC] == null) {
            add(twoR, twoC);
          }
        }
        for (var adr = -1; adr <= 1; adr++) {
          for (var adc = -1; adc <= 1; adc++) {
            if (adr == 0 && adc == 0) continue;
            if (adr * dir.$2 + adc * dir.$1 <= 0) continue;
            final nr = r + adr, nc = c + adc;
            if (!inBoard(nr, nc)) continue;
            final t = board[nr][nc];
            if (t != null && t.player != player) add(nr, nc);
          }
        }
        break;
      case 'N':
        for (final (dr, dc) in [
          (-2, -1),
          (-2, 1),
          (-1, -2),
          (-1, 2),
          (1, -2),
          (1, 2),
          (2, -1),
          (2, 1),
        ]) {
          add(r + dr, c + dc);
        }
        break;
      case 'B':
        slide([(-1, -1), (-1, 1), (1, -1), (1, 1)]);
        break;
      case 'R':
        slide([(-1, 0), (1, 0), (0, -1), (0, 1)]);
        break;
      case 'Q':
        slide([
          (-1, 0),
          (1, 0),
          (0, -1),
          (0, 1),
          (-1, -1),
          (-1, 1),
          (1, -1),
          (1, 1),
        ]);
        break;
      case 'K':
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr != 0 || dc != 0) add(r + dr, c + dc);
          }
        }
        break;
    }
    return moves;
  }

  List<MpMove> allLegalMoves(int player) {
    final moves = <MpMove>[];
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final p = board[r][c];
        if (p != null && p.player == player) {
          moves.addAll(legalMovesFor(player, r, c));
        }
      }
    }
    return moves;
  }

  /// Esegue una mossa. Ritorna la mossa con i dettagli (cattura,
  /// promozione, eliminazione).
  MpMove makeMove(MpMove m) {
    final moving = board[m.fromRow][m.fromCol];
    final target = board[m.toRow][m.toCol];
    int? eliminated;
    var promoted = false;
    if (target != null) {
      players[m.player].score += mpPieceValues[target.type] ?? 0;
      if (target.type == 'K') {
        eliminated = target.player;
        players[target.player].alive = false;
        for (var r = 0; r < size; r++) {
          for (var c = 0; c < size; c++) {
            if (board[r][c]?.player == target.player) {
              board[r][c] = null;
            }
          }
        }
      }
    }
    board[m.toRow][m.toCol] = moving;
    board[m.fromRow][m.fromCol] = null;
    if (moving != null) {
      moving.moved = true;
      // Promozione automatica a Regina quando il passo successivo
      // in direzione di marcia esce dalla scacchiera.
      final dir = players[m.player].dir;
      if (moving.type == 'P' && !inBoard(m.toRow + dir.$2, m.toCol + dir.$1)) {
        board[m.toRow][m.toCol] = MpPiece(m.player, 'Q', moved: true);
        promoted = true;
      }
    }
    final done = MpMove(
      player: m.player,
      fromRow: m.fromRow,
      fromCol: m.fromCol,
      toRow: m.toRow,
      toCol: m.toCol,
      capturedType: target?.type,
      capturedPlayer: target?.player,
      promoted: promoted,
      eliminatedPlayer: eliminated,
    );
    history.add(done);
    final alive = players.where((p) => p.alive).toList();
    if (alive.length == 1) {
      over = true;
      winner = alive.first.id;
    } else {
      advanceTurn();
    }
    return done;
  }

  void advanceTurn() {
    for (var i = 0; i < 50; i++) {
      current = (current + 1) % players.length;
      if (current == 0) moveNo++;
      final p = players[current];
      if (!p.alive) continue;
      if (allLegalMoves(current).isEmpty) continue;
      return;
    }
  }

  /// Il giocatore di turno si arrende.
  void resignCurrent() {
    final p = players[current];
    p.alive = false;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (board[r][c]?.player == p.id) board[r][c] = null;
      }
    }
    final alive = players.where((e) => e.alive).toList();
    if (alive.length == 1) {
      over = true;
      winner = alive.first.id;
    } else {
      advanceTurn();
    }
  }

  List<MpPlayer> get ranking {
    final list = [...players];
    list.sort((a, b) {
      if (a.alive != b.alive) return a.alive ? -1 : 1;
      return b.score.compareTo(a.score);
    });
    return list;
  }

  int material(int player) {
    var total = 0;
    for (final row in board) {
      for (final p in row) {
        if (p != null && p.player == player) {
          total += mpPieceValues[p.type] ?? 0;
        }
      }
    }
    return total;
  }

  /// Serializzazione per l'online: stato intero in una stringa JSON.
  Map<String, dynamic> toJson() {
    return {
      'players': [
        for (final p in players)
          {
            'id': p.id,
            'name': p.name,
            'isBot': p.isBot,
            'color': p.color,
            'alive': p.alive,
            'score': p.score,
            'dir': [p.dir.$1, p.dir.$2],
          },
      ],
      'board': [
        for (var r = 0; r < size; r++)
          [
            for (var c = 0; c < size; c++)
              board[r][c] == null
                  ? null
                  : {
                      'p': board[r][c]!.player,
                      't': board[r][c]!.type,
                      'moved': board[r][c]!.moved,
                    },
          ],
      ],
      'current': current,
      'moveNo': moveNo,
      'over': over,
      'winner': winner,
      'history': [
        for (final m in history)
          {
            'pid': m.player,
            'from': m.fromSquare,
            'to': m.toSquare,
            'capturedType': m.capturedType,
            'promoted': m.promoted,
            'eliminatedPid': m.eliminatedPlayer,
          },
      ],
    };
  }

  void loadJson(Map<String, dynamic> data) {
    final ps = data['players'] as List;
    players = [
      for (final raw in ps)
        MpPlayer(
          id: raw['id'] as int,
          name: raw['name'] as String,
          isBot: raw['isBot'] as bool,
          color: raw['color'] as int,
          dir: ((raw['dir'] as List)[0] as int, (raw['dir'] as List)[1] as int),
          alive: raw['alive'] as bool? ?? true,
          score: raw['score'] as int? ?? 0,
        ),
    ];
    final b = data['board'] as List;
    board = List.generate(size, (_) => List<MpPiece?>.filled(size, null));
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final cell = (b[r] as List)[c];
        if (cell != null) {
          board[r][c] = MpPiece(
            cell['p'] as int,
            cell['t'] as String,
            moved: cell['moved'] as bool? ?? false,
          );
        }
      }
    }
    current = data['current'] as int? ?? 0;
    moveNo = data['moveNo'] as int? ?? 0;
    over = data['over'] as bool? ?? false;
    winner = data['winner'] as int?;
    history.clear();
  }
}

/// Bot Multigiocatore, 4 livelli come il sito web.
class MpBot {
  static MpMove? pickMove(
    MultiplayerEngine engine,
    int player,
    int level,
    Random random,
  ) {
    final moves = engine.allLegalMoves(player);
    if (moves.isEmpty) return null;
    if (level <= 0) return moves[random.nextInt(moves.length)];
    MpMove? best;
    var bestScore = -1000000;
    for (final m in moves) {
      var score = random.nextInt(5);
      if (m.capturedType != null) {
        score += (mpPieceValues[m.capturedType] ?? 0) * 10;
        if (m.capturedType == 'K') score += 1000;
      }
      if (m.promoted) score += 85;
      if (level >= 2) {
        // Penalità se la destinazione è attaccata.
        if (engine.isSquareAttacked(m.toRow, m.toCol, player)) {
          score -= (mpPieceValues['P'] ?? 1) * 9;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = m;
      }
    }
    return best ?? moves[random.nextInt(moves.length)];
  }
}
