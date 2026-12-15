import 'dart:math';

/// Motore scacchi classici 8x8: arrocco, en passant, promozione,
/// scacco, scacco matto e patta. Usato da Scacchi classici e,
/// con la regola dello spostamento, anche da SCACCHIO.
enum PieceType { king, queen, rook, bishop, knight, pawn }

class Piece {
  Piece(this.type, this.white, {this.moved = false});
  final PieceType type;
  final bool white;
  bool moved;

  Piece copy() => Piece(type, white, moved: moved);

  String get symbol {
    switch (type) {
      case PieceType.king:
        return 'K';
      case PieceType.queen:
        return 'Q';
      case PieceType.rook:
        return 'R';
      case PieceType.bishop:
        return 'B';
      case PieceType.knight:
        return 'N';
      case PieceType.pawn:
        return 'P';
    }
  }
}

class ChessMove {
  ChessMove({
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    this.promotion,
    this.isCastleKingside = false,
    this.isCastleQueenside = false,
    this.isEnPassant = false,
  });
  final int fromRow, fromCol, toRow, toCol;
  final PieceType? promotion;
  final bool isCastleKingside;
  final bool isCastleQueenside;
  final bool isEnPassant;

  String get fromSquare => '${String.fromCharCode(97 + fromCol)}${8 - fromRow}';
  String get toSquare => '${String.fromCharCode(97 + toCol)}${8 - toRow}';

  @override
  String toString() => '$fromSquare$toSquare';
}

class ChessEngine {
  ChessEngine() {
    reset();
  }

  late List<List<Piece?>> board;
  bool whiteToMove = true;
  int? enPassantRow;
  int? enPassantCol;
  int halfmoveClock = 0;
  int fullmoveNumber = 1;

  void reset() {
    board = List.generate(8, (_) => List<Piece?>.filled(8, null));
    final back = [
      PieceType.rook,
      PieceType.knight,
      PieceType.bishop,
      PieceType.queen,
      PieceType.king,
      PieceType.bishop,
      PieceType.knight,
      PieceType.rook,
    ];
    for (var c = 0; c < 8; c++) {
      board[0][c] = Piece(back[c], false);
      board[1][c] = Piece(PieceType.pawn, false);
      board[6][c] = Piece(PieceType.pawn, true);
      board[7][c] = Piece(back[c], true);
    }
    whiteToMove = true;
    enPassantRow = null;
    enPassantCol = null;
    halfmoveClock = 0;
    fullmoveNumber = 1;
  }

  bool inBoard(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

  Piece? pieceAt(int r, int c) => inBoard(r, c) ? board[r][c] : null;

  (int, int)? findKing(bool white) {
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = board[r][c];
        if (p != null && p.type == PieceType.king && p.white == white) {
          return (r, c);
        }
      }
    }
    return null;
  }

  bool isSquareAttacked(int r, int c, bool byWhite) {
    // Pedoni
    final dir = byWhite ? 1 : -1;
    for (final dc in [-1, 1]) {
      final pr = r + dir, pc = c + dc;
      final p = pieceAt(pr, pc);
      if (p != null && p.white == byWhite && p.type == PieceType.pawn)
        return true;
    }
    // Cavalli
    const knights = [
      (-2, -1),
      (-2, 1),
      (-1, -2),
      (-1, 2),
      (1, -2),
      (1, 2),
      (2, -1),
      (2, 1),
    ];
    for (final (dr, dc) in knights) {
      final p = pieceAt(r + dr, c + dc);
      if (p != null && p.white == byWhite && p.type == PieceType.knight) {
        return true;
      }
    }
    // Re
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final p = pieceAt(r + dr, c + dc);
        if (p != null && p.white == byWhite && p.type == PieceType.king) {
          return true;
        }
      }
    }
    // Scivolanti
    const dirs = [
      (-1, 0),
      (1, 0),
      (0, -1),
      (0, 1),
      (-1, -1),
      (-1, 1),
      (1, -1),
      (1, 1),
    ];
    for (var i = 0; i < dirs.length; i++) {
      final (dr, dc) = dirs[i];
      var nr = r + dr, nc = c + dc;
      while (inBoard(nr, nc)) {
        final p = board[nr][nc];
        if (p != null) {
          if (p.white == byWhite) {
            final straight = i < 4;
            if ((straight &&
                    (p.type == PieceType.rook || p.type == PieceType.queen)) ||
                (!straight &&
                    (p.type == PieceType.bishop ||
                        p.type == PieceType.queen))) {
              return true;
            }
          }
          break;
        }
        nr += dr;
        nc += dc;
      }
    }
    return false;
  }

  bool isInCheck(bool white) {
    final k = findKing(white);
    if (k == null) return false;
    return isSquareAttacked(k.$1, k.$2, !white);
  }

  List<ChessMove> _pseudoMoves(int r, int c) {
    final p = board[r][c];
    if (p == null) return [];
    final moves = <ChessMove>[];
    void add(int nr, int nc, {PieceType? promotion}) {
      if (!inBoard(nr, nc)) return;
      final t = board[nr][nc];
      if (t == null || t.white != p.white) {
        moves.add(ChessMove(
          fromRow: r,
          fromCol: c,
          toRow: nr,
          toCol: nc,
          promotion: promotion,
        ));
      }
    }

    void slide(List<(int, int)> dirs) {
      for (final (dr, dc) in dirs) {
        var nr = r + dr, nc = c + dc;
        while (inBoard(nr, nc)) {
          final t = board[nr][nc];
          if (t == null) {
            moves.add(ChessMove(fromRow: r, fromCol: c, toRow: nr, toCol: nc));
          } else {
            if (t.white != p.white) {
              moves
                  .add(ChessMove(fromRow: r, fromCol: c, toRow: nr, toCol: nc));
            }
            break;
          }
          nr += dr;
          nc += dc;
        }
      }
    }

    switch (p.type) {
      case PieceType.pawn:
        final dir = p.white ? -1 : 1;
        final startRow = p.white ? 6 : 1;
        final lastRow = p.white ? 0 : 7;
        final one = r + dir;
        if (inBoard(one, c) && board[one][c] == null) {
          if (one == lastRow) {
            for (final pr in PieceType.values
                .where((t) => t != PieceType.pawn && t != PieceType.king)) {
              add(one, c, promotion: pr);
            }
          } else {
            add(one, c);
            final two = r + 2 * dir;
            if (r == startRow && board[two][c] == null) add(two, c);
          }
        }
        for (final dc in [-1, 1]) {
          final nr = r + dir, nc = c + dc;
          if (!inBoard(nr, nc)) continue;
          final t = board[nr][nc];
          if (t != null && t.white != p.white) {
            if (nr == lastRow) {
              for (final pr in PieceType.values
                  .where((t) => t != PieceType.pawn && t != PieceType.king)) {
                add(nr, nc, promotion: pr);
              }
            } else {
              add(nr, nc);
            }
          }
          if (enPassantRow == nr && enPassantCol == nc) {
            moves.add(ChessMove(
              fromRow: r,
              fromCol: c,
              toRow: nr,
              toCol: nc,
              isEnPassant: true,
            ));
          }
        }
        break;
      case PieceType.knight:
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
      case PieceType.bishop:
        slide([(-1, -1), (-1, 1), (1, -1), (1, 1)]);
        break;
      case PieceType.rook:
        slide([(-1, 0), (1, 0), (0, -1), (0, 1)]);
        break;
      case PieceType.queen:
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
      case PieceType.king:
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr != 0 || dc != 0) add(r + dr, c + dc);
          }
        }
        // Arrocco
        if (!p.moved && !isInCheck(p.white)) {
          final row = p.white ? 7 : 0;
          final rookK = board[row][7];
          if (rookK != null &&
              rookK.type == PieceType.rook &&
              !rookK.moved &&
              board[row][5] == null &&
              board[row][6] == null &&
              !isSquareAttacked(row, 5, !p.white) &&
              !isSquareAttacked(row, 6, !p.white)) {
            moves.add(ChessMove(
              fromRow: row,
              fromCol: 4,
              toRow: row,
              toCol: 6,
              isCastleKingside: true,
            ));
          }
          final rookQ = board[row][0];
          if (rookQ != null &&
              rookQ.type == PieceType.rook &&
              !rookQ.moved &&
              board[row][1] == null &&
              board[row][2] == null &&
              board[row][3] == null &&
              !isSquareAttacked(row, 3, !p.white) &&
              !isSquareAttacked(row, 2, !p.white)) {
            moves.add(ChessMove(
              fromRow: row,
              fromCol: 4,
              toRow: row,
              toCol: 2,
              isCastleQueenside: true,
            ));
          }
        }
        break;
    }
    return moves;
  }

  /// Mosse legali per il giocatore di turno da (r,c), o per tutto il lato.
  List<ChessMove> legalMoves({int? row, int? col}) {
    final result = <ChessMove>[];
    final squares = <(int, int)>[];
    if (row != null && col != null) {
      squares.add((row, col));
    } else {
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final p = board[r][c];
          if (p != null && p.white == whiteToMove) squares.add((r, c));
        }
      }
    }
    for (final (r, c) in squares) {
      for (final m in _pseudoMoves(r, c)) {
        if (_applyAndCheckLegal(m)) result.add(m);
      }
    }
    return result;
  }

  bool _applyAndCheckLegal(ChessMove m) {
    final saved = _snapshot();
    _doMove(m);
    final ok = !isInCheck(!whiteToMove);
    _restore(saved);
    return ok;
  }

  ({List<List<Piece?>> board, bool whiteToMove, int? epRow, int? epCol})
      _snapshot() {
    return (
      board: [
        for (final row in board) [for (final p in row) p?.copy()],
      ],
      whiteToMove: whiteToMove,
      epRow: enPassantRow,
      epCol: enPassantCol,
    );
  }

  void _restore(
      ({
        List<List<Piece?>> board,
        bool whiteToMove,
        int? epRow,
        int? epCol
      }) snap) {
    board = snap.board;
    whiteToMove = snap.whiteToMove;
    enPassantRow = snap.epRow;
    enPassantCol = snap.epCol;
  }

  /// Esegue una mossa legale. Ritorna il pezzo catturato, se c'è.
  Piece? makeMove(ChessMove m) {
    final moving = board[m.fromRow][m.fromCol];
    Piece? captured;
    if (m.isEnPassant) {
      captured = board[m.fromRow][m.toCol];
      board[m.fromRow][m.toCol] = null;
    } else {
      captured = board[m.toRow][m.toCol];
    }
    board[m.toRow][m.toCol] = moving;
    board[m.fromRow][m.fromCol] = null;
    if (moving != null) {
      moving.moved = true;
      if (m.promotion != null) {
        board[m.toRow][m.toCol] =
            Piece(m.promotion!, moving.white, moved: true);
      }
    }
    if (m.isCastleKingside) {
      final row = m.fromRow;
      board[row][5] = board[row][7];
      board[row][7] = null;
      board[row][5]?.moved = true;
    }
    if (m.isCastleQueenside) {
      final row = m.fromRow;
      board[row][3] = board[row][0];
      board[row][0] = null;
      board[row][3]?.moved = true;
    }
    // En passant disponibile solo dopo doppio passo del pedone.
    enPassantRow = null;
    enPassantCol = null;
    if (moving != null &&
        moving.type == PieceType.pawn &&
        (m.toRow - m.fromRow).abs() == 2) {
      enPassantRow = (m.fromRow + m.toRow) ~/ 2;
      enPassantCol = m.fromCol;
    }
    if (captured == null && moving?.type != PieceType.pawn) {
      halfmoveClock++;
    } else {
      halfmoveClock = 0;
    }
    if (!whiteToMove) fullmoveNumber++;
    whiteToMove = !whiteToMove;
    return captured;
  }

  void _doMove(ChessMove m) {
    final moving = board[m.fromRow][m.fromCol];
    if (m.isEnPassant) board[m.fromRow][m.toCol] = null;
    board[m.toRow][m.toCol] = moving;
    board[m.fromRow][m.fromCol] = null;
    if (moving != null && m.promotion != null) {
      board[m.toRow][m.toCol] = Piece(m.promotion!, moving.white);
    }
    whiteToMove = !whiteToMove;
  }

  bool get isCheckmate {
    return isInCheck(whiteToMove) && legalMoves().isEmpty;
  }

  bool get isStalemate {
    return !isInCheck(whiteToMove) && legalMoves().isEmpty;
  }

  bool get isDrawByFiftyMoves => halfmoveClock >= 100;

  /// Serializzazione semplice riga per riga, per l'online.
  /// Ogni casella: lettera del pezzo (maiuscola bianco, minuscola nero)
  /// oppure '.'; righe separate da '/'. Poi ' w' o ' b' per il turno.
  String serialize() {
    final rows = <String>[];
    for (var r = 0; r < 8; r++) {
      final buf = StringBuffer();
      for (var c = 0; c < 8; c++) {
        final p = board[r][c];
        if (p == null) {
          buf.write('.');
        } else {
          final s = p.symbol;
          buf.write(p.white ? s : s.toLowerCase());
        }
      }
      rows.add(buf.toString());
    }
    return '${rows.join('/')} ${whiteToMove ? 'w' : 'b'}';
  }

  void loadSerialized(String data) {
    final parts = data.split(' ');
    final rows = parts[0].split('/');
    if (rows.length != 8) return;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final ch = rows[r][c];
        if (ch == '.') {
          board[r][c] = null;
        } else {
          final white = ch == ch.toUpperCase();
          final type = switch (ch.toUpperCase()) {
            'K' => PieceType.king,
            'Q' => PieceType.queen,
            'R' => PieceType.rook,
            'B' => PieceType.bishop,
            'N' => PieceType.knight,
            _ => PieceType.pawn,
          };
          board[r][c] = Piece(type, white, moved: true);
        }
      }
    }
    if (parts.length > 1) whiteToMove = parts[1] == 'w';
  }

  int material(bool white) {
    const values = {
      PieceType.pawn: 1,
      PieceType.knight: 3,
      PieceType.bishop: 3,
      PieceType.rook: 5,
      PieceType.queen: 9,
      PieceType.king: 0,
    };
    var total = 0;
    for (final row in board) {
      for (final p in row) {
        if (p != null && p.white == white) total += values[p.type]!;
      }
    }
    return total;
  }
}

/// Bot semplice a 3 livelli, senza librerie esterne.
class ChessBot {
  static ChessMove? pickMove(ChessEngine engine, int level, Random random) {
    final moves = engine.legalMoves();
    if (moves.isEmpty) return null;
    if (level <= 0) {
      return moves[random.nextInt(moves.length)];
    }
    // Livello 1-2: preferisce le catture e la promozione.
    var best = -1000000;
    final scored = <(ChessMove, int)>[];
    for (final m in moves) {
      var score = random.nextInt(5);
      final target = engine.board[m.toRow][m.toCol];
      if (target != null) {
        score += switch (target.type) {
          PieceType.pawn => 10,
          PieceType.knight => 30,
          PieceType.bishop => 30,
          PieceType.rook => 50,
          PieceType.queen => 90,
          PieceType.king => 900,
        };
      }
      if (m.promotion != null) score += 80;
      if (level >= 2) {
        // Evita di mettere un pezzo dove viene catturato subito.
        final saved = engine._snapshot();
        engine._doMove(m);
        if (engine.isSquareAttacked(m.toRow, m.toCol, engine.whiteToMove)) {
          score -= 25;
        }
        engine._restore(saved);
      }
      scored.add((m, score));
      if (score > best) best = score;
    }
    final top = scored.where((s) => s.$2 >= best - 2).toList();
    return top[random.nextInt(top.length)].$1;
  }
}
