import 'dart:math';

import 'chess_engine.dart';

/// Motore di SCACCHIO: scacchi classici + spostamento della metà superiore.
///
/// Regola ricavata dal sito web (index.html del gioco web):
/// - la metà superiore è formata dalle righe 0-3, la metà inferiore
///   (righe 4-7) resta ferma;
/// - al proprio turno, INVECE di una mossa normale, si può spostare la
///   metà superiore di una casa a sinistra o a destra (passo 1);
/// - lo sfasamento (offset) va da -4 a +4; ogni spostamento consuma il
///   turno, azzera l'en passant e conta come mezza mossa;
/// - non si può spostare se il proprio Re resterebbe sotto scacco dopo
///   lo spostamento; non si può annullare subito lo spostamento appena
///   fatto dall'avversario (anti-loop);
/// - lo spostamento può dare scacco o scacco matto: la partita finisce
///   solo se chi deve muovere non ha né mosse legali né spostamenti
///   legali.
///
/// Dubbi aperti (il sito non li chiarisce del tutto, qui è annotato
/// cosa si è scelto):
/// - Come sul sito, la scacchiera si allarga (fino a 12 colonne)
///   quando la metà superiore esce dai bordi: fuori dalle due metà
///   non ci sono caselle. Mosse e scacchi sono calcolati con le
///   coordinate assolute del sito (absX/colFromAbs/isAttacked/
///   pseudoMoves replicati), quindi l'allineamento è quello fisico
///   delle caselle come si vedono, per entrambi i colori.
/// - Arrocco con sfasamento diverso da zero: il sito controlla torre e
///   case libere sulla scacchiera logica e le case attraversate dal Re
///   in coordinate assolute; qui si fa lo stesso.
/// - La sincronizzazione online canonica v2 conserva arrocco,
///   en passant e contatore delle 50 mosse, come il sito.
class ScacchioEngine {
  ScacchioEngine() {
    reset();
  }

  /// Motore classico usato come memoria della scacchiera logica.
  /// Le mosse, invece, sono generate qui in coordinate assolute,
  /// perché con lo sfasamento la geometria cambia.
  final ChessEngine engine = ChessEngine();

  /// Sfasamento attuale della metà superiore: da -4 (sinistra) a +4.
  int offset = 0;

  /// Passo di uno spostamento: 1 casa (come da impostazione base web).
  static const int step = 1;

  /// Sfasamento massimo: 4 case (come da impostazione base web).
  static const int maxShift = 4;

  int? _epRow;
  int? _epAbs;
  bool? _lastShiftByWhite;
  int _lastShiftPrevOffset = 0;

  /// Fine partita e risultato testuale, nello stesso formato del sito.
  bool over = false;
  String result = '';

  List<List<Piece?>> get board => engine.board;

  bool get whiteToMove => engine.whiteToMove;

  int get halfmoveClock => engine.halfmoveClock;

  bool? get lastShiftByWhite => _lastShiftByWhite;

  int get lastShiftPrevOffset => _lastShiftPrevOffset;

  int? get enPassantRow => _epRow;

  int? get enPassantAbsCol => _epAbs;

  /// Diritti di arrocco correnti, derivati da Re e Torri non mossi.
  ({bool wK, bool wQ, bool bK, bool bQ}) get castling {
    bool right(bool white, int rookCol) {
      final row = white ? 7 : 0;
      final king = board[row][4];
      final rook = board[row][rookCol];
      return king != null &&
          king.type == PieceType.king &&
          king.white == white &&
          !king.moved &&
          rook != null &&
          rook.type == PieceType.rook &&
          rook.white == white &&
          !rook.moved;
    }

    return (
      wK: right(true, 7),
      wQ: right(true, 0),
      bK: right(false, 7),
      bQ: right(false, 0),
    );
  }

  void reset() {
    engine.reset();
    offset = 0;
    _epRow = null;
    _epAbs = null;
    _lastShiftByWhite = null;
    _lastShiftPrevOffset = 0;
    over = false;
    result = '';
  }

  /// Colonna assoluta di una casa logica: la metà superiore è spostata.
  int absCol(int row, int col) => col + (row < 4 ? offset : 0);

  /// Colonna logica di una colonna assoluta, -1 se fuori scacchiera.
  int colFromAbs(int row, int abs) {
    final c = row < 4 ? abs - offset : abs;
    return (c >= 0 && c < 8) ? c : -1;
  }

  bool _absValid(int row, int abs) =>
      row >= 0 && row < 8 && colFromAbs(row, abs) >= 0;

  Piece? _pieceAtAbs(int row, int abs) {
    final c = colFromAbs(row, abs);
    if (row < 0 || row > 7 || c < 0) return null;
    return board[row][c];
  }

  bool _isAttacked(int row, int abs, bool byWhite) {
    // Pedoni.
    final dir = byWhite ? -1 : 1;
    for (final da in [-1, 1]) {
      final p = _pieceAtAbs(row - dir, abs + da);
      if (p != null && p.white == byWhite && p.type == PieceType.pawn) {
        return true;
      }
    }
    // Cavalli.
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
      final p = _pieceAtAbs(row + dr, abs + dc);
      if (p != null && p.white == byWhite && p.type == PieceType.knight) {
        return true;
      }
    }
    // Re.
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final p = _pieceAtAbs(row + dr, abs + dc);
        if (p != null && p.white == byWhite && p.type == PieceType.king) {
          return true;
        }
      }
    }
    // Pezzi scivolanti: il raggio si ferma ai bordi della scacchiera
    // assoluta, come nel sito.
    const dirs = [
      (-1, -1),
      (-1, 1),
      (1, -1),
      (1, 1),
      (-1, 0),
      (1, 0),
      (0, -1),
      (0, 1),
    ];
    for (var i = 0; i < dirs.length; i++) {
      final (dr, dc) = dirs[i];
      var nr = row, nax = abs;
      while (true) {
        nr += dr;
        nax += dc;
        if (nr < 0 || nr > 7) break;
        if (!_absValid(nr, nax)) break;
        final p = _pieceAtAbs(nr, nax);
        if (p == null) continue;
        if (p.white == byWhite) {
          final straight = i >= 4;
          if ((straight &&
                  (p.type == PieceType.rook || p.type == PieceType.queen)) ||
              (!straight &&
                  (p.type == PieceType.bishop || p.type == PieceType.queen))) {
            return true;
          }
        }
        break;
      }
    }
    return false;
  }

  bool isInCheck(bool white) {
    final k = engine.findKing(white);
    if (k == null) return false;
    return _isAttacked(k.$1, absCol(k.$1, k.$2), !white);
  }

  (int, int)? kingSquare(bool white) => engine.findKing(white);

  List<_AbsMove> _pseudoMoves({int? row, int? col}) {
    final moves = <_AbsMove>[];
    final white = engine.whiteToMove;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if (row != null && (r != row || c != col)) continue;
        final p = board[r][c];
        if (p == null || p.white != white) continue;
        final ax = absCol(r, c);

        void push(int tr, int tax,
            {PieceType? promotion,
            bool castleK = false,
            bool castleQ = false,
            bool enPassant = false,
            bool dbl = false}) {
          moves.add(_AbsMove(
            fr: r,
            fc: c,
            tr: tr,
            tax: tax,
            promotion: promotion,
            castleK: castleK,
            castleQ: castleQ,
            enPassant: enPassant,
            dbl: dbl,
          ));
        }

        switch (p.type) {
          case PieceType.pawn:
            final dir = white ? -1 : 1;
            final startRow = white ? 6 : 1;
            final promoRow = white ? 0 : 7;
            final ahead = _pieceAtAbs(r + dir, ax);
            if (ahead == null && _absValid(r + dir, ax)) {
              if (r + dir == promoRow) {
                for (final pr in PieceType.values
                    .where((t) => t != PieceType.pawn && t != PieceType.king)) {
                  push(r + dir, ax, promotion: pr);
                }
              } else {
                push(r + dir, ax);
                if (r == startRow) {
                  final two = _pieceAtAbs(r + 2 * dir, ax);
                  if (two == null && _absValid(r + 2 * dir, ax)) {
                    push(r + 2 * dir, ax, dbl: true);
                  }
                }
              }
            }
            for (final da in [-1, 1]) {
              final tr = r + dir, tax = ax + da;
              if (tr < 0 || tr > 7) continue;
              final t = _pieceAtAbs(tr, tax);
              if (t != null && t.white != white) {
                if (tr == promoRow) {
                  for (final pr in PieceType.values.where(
                      (t) => t != PieceType.pawn && t != PieceType.king)) {
                    push(tr, tax, promotion: pr);
                  }
                } else {
                  push(tr, tax);
                }
              } else if (t == null &&
                  _absValid(tr, tax) &&
                  _epRow == tr &&
                  _epAbs == tax) {
                push(tr, tax, enPassant: true);
              }
            }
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
              final tr = r + dr, tax = ax + dc;
              if (tr < 0 || tr > 7) continue;
              if (!_absValid(tr, tax)) continue;
              final t = _pieceAtAbs(tr, tax);
              if (t == null) {
                push(tr, tax);
              } else if (t.white != white) {
                push(tr, tax);
              }
            }
          case PieceType.king:
            for (var dr = -1; dr <= 1; dr++) {
              for (var da = -1; da <= 1; da++) {
                if (dr == 0 && da == 0) continue;
                final tr = r + dr, tax = ax + da;
                if (tr < 0 || tr > 7) continue;
                if (!_absValid(tr, tax)) continue;
                final t = _pieceAtAbs(tr, tax);
                if (t == null) {
                  push(tr, tax);
                } else if (t.white != white) {
                  push(tr, tax);
                }
              }
            }
            // Arrocco: come nel sito, torre e case libere sono lette
            // sulla scacchiera logica, le case attraversate dal Re in
            // coordinate assolute.
            final home = white ? 7 : 0;
            if (r == home && c == 4 && !p.moved && !isInCheck(white)) {
              final rookK = board[home][7];
              if (rookK != null &&
                  rookK.type == PieceType.rook &&
                  !rookK.moved &&
                  board[home][5] == null &&
                  board[home][6] == null &&
                  !_isAttacked(home, absCol(home, 5), !white) &&
                  !_isAttacked(home, absCol(home, 6), !white)) {
                push(home, absCol(home, 6), castleK: true);
              }
              final rookQ = board[home][0];
              if (rookQ != null &&
                  rookQ.type == PieceType.rook &&
                  !rookQ.moved &&
                  board[home][1] == null &&
                  board[home][2] == null &&
                  board[home][3] == null &&
                  !_isAttacked(home, absCol(home, 3), !white) &&
                  !_isAttacked(home, absCol(home, 2), !white)) {
                push(home, absCol(home, 2), castleQ: true);
              }
            }
          case PieceType.bishop:
          case PieceType.rook:
          case PieceType.queen:
            final dirs = <(int, int)>[];
            if (p.type == PieceType.bishop || p.type == PieceType.queen) {
              dirs.addAll([(-1, -1), (-1, 1), (1, -1), (1, 1)]);
            }
            if (p.type == PieceType.rook || p.type == PieceType.queen) {
              dirs.addAll([(-1, 0), (1, 0), (0, -1), (0, 1)]);
            }
            for (final (dr, dc) in dirs) {
              var tr = r, tax = ax;
              while (true) {
                tr += dr;
                tax += dc;
                if (tr < 0 || tr > 7) break;
                if (!_absValid(tr, tax)) break;
                final t = _pieceAtAbs(tr, tax);
                if (t == null) {
                  push(tr, tax);
                  continue;
                }
                if (t.white != white) push(tr, tax);
                break;
              }
            }
        }
      }
    }
    return moves;
  }

  /// Mosse normali legali, con la geometria dello sfasamento.
  /// Se [row]/[col] sono dati, solo le mosse da quella casa logica.
  List<ChessMove> legalMoves({int? row, int? col}) {
    final result = <ChessMove>[];
    for (final m in _pseudoMoves(row: row, col: col)) {
      final snap = _snapshot();
      _applyAbsMove(m);
      // Dopo l'applicazione il turno è passato: chi ha mosso è
      // il lato opposto a quello di turno adesso.
      final ok = !isInCheck(!engine.whiteToMove);
      _restore(snap);
      if (ok) result.add(m.toChessMove(this));
    }
    return result;
  }

  void _applyAbsMove(_AbsMove m) {
    final moving = board[m.fr][m.fc];
    Piece? captured;
    final tc = colFromAbs(m.tr, m.tax);
    if (m.enPassant) {
      final capCol = colFromAbs(m.fr, m.tax);
      captured = board[m.fr][capCol];
      board[m.fr][capCol] = null;
    } else if (tc >= 0) {
      captured = board[m.tr][tc];
    }
    board[m.fr][m.fc] = null;
    if (tc >= 0) board[m.tr][tc] = moving;
    if (moving != null) {
      moving.moved = true;
      if (m.promotion != null && tc >= 0) {
        board[m.tr][tc] = Piece(m.promotion!, moving.white, moved: true);
      }
    }
    if (m.castleK) {
      final row = m.fr;
      board[row][5] = board[row][7];
      board[row][7] = null;
      board[row][5]?.moved = true;
    }
    if (m.castleQ) {
      final row = m.fr;
      board[row][3] = board[row][0];
      board[row][0] = null;
      board[row][3]?.moved = true;
    }
    _epRow = null;
    _epAbs = null;
    if (moving != null && moving.type == PieceType.pawn && m.dbl) {
      _epRow = (m.fr + m.tr) ~/ 2;
      _epAbs = absCol(m.fr, m.fc);
    }
    if (captured == null && moving?.type != PieceType.pawn) {
      engine.halfmoveClock++;
    } else {
      engine.halfmoveClock = 0;
    }
    if (!engine.whiteToMove) engine.fullmoveNumber++;
    // Una mossa normale azzera la memoria anti-loop.
    _lastShiftByWhite = null;
    engine.whiteToMove = !engine.whiteToMove;
  }

  /// Esegue una mossa legale (da [legalMoves]). Ritorna il pezzo
  /// catturato, se c'è.
  Piece? makeMove(ChessMove m) {
    final moving = board[m.fromRow][m.fromCol];
    final tax = absCol(m.toRow, m.toCol);
    final isDouble = moving != null &&
        moving.type == PieceType.pawn &&
        (m.toRow - m.fromRow).abs() == 2;
    Piece? captured;
    if (m.isEnPassant) {
      final capCol = colFromAbs(m.fromRow, tax);
      captured = capCol >= 0 ? board[m.fromRow][capCol] : null;
    } else {
      captured = board[m.toRow][m.toCol];
    }
    _applyAbsMove(_AbsMove(
      fr: m.fromRow,
      fc: m.fromCol,
      tr: m.toRow,
      tax: tax,
      promotion: m.promotion,
      castleK: m.isCastleKingside,
      castleQ: m.isCastleQueenside,
      enPassant: m.isEnPassant,
      dbl: isDouble,
    ));
    return captured;
  }

  /// Motivo per cui uno spostamento di [delta] non è permesso,
  /// oppure null se è permesso.
  String? shiftBlockReason(int delta, {bool? forWhite}) {
    final white = forWhite ?? engine.whiteToMove;
    final newOff = offset + delta;
    if (newOff.abs() > maxShift) {
      return 'Sfasamento massimo raggiunto ($maxShift case).';
    }
    if (_lastShiftByWhite != null &&
        _lastShiftByWhite != white &&
        newOff == _lastShiftPrevOffset) {
      return 'Non puoi annullare subito lo spostamento dell\u2019avversario.';
    }
    final saved = offset;
    offset = newOff;
    final inChk = isInCheck(white);
    offset = saved;
    if (inChk) {
      return 'Lo spostamento lascerebbe il tuo Re sotto scacco.';
    }
    return null;
  }

  bool canShift(int delta) => shiftBlockReason(delta) == null;

  bool anyLegalShift([bool? white]) {
    return shiftBlockReason(-step, forWhite: white) == null ||
        shiftBlockReason(step, forWhite: white) == null;
  }

  /// Sposta la metà superiore di [delta] case (di solito -1 o +1).
  /// Consuma il turno. Ritorna false se lo spostamento non è permesso.
  bool applyShift(int delta) {
    if (shiftBlockReason(delta) != null) return false;
    final prev = offset;
    final moverWhite = engine.whiteToMove;
    offset += delta;
    _epRow = null;
    _epAbs = null;
    engine.halfmoveClock++;
    _lastShiftByWhite = moverWhite;
    _lastShiftPrevOffset = prev;
    engine.whiteToMove = !engine.whiteToMove;
    return true;
  }

  /// Sposta la metà superiore di una casa a sinistra.
  bool shiftLeft() => applyShift(-step);

  /// Sposta la metà superiore di una casa a destra.
  bool shiftRight() => applyShift(step);

  bool get isCheckmate {
    return isInCheck(engine.whiteToMove) &&
        legalMoves().isEmpty &&
        !anyLegalShift();
  }

  bool get isStalemate {
    return !isInCheck(engine.whiteToMove) &&
        legalMoves().isEmpty &&
        !anyLegalShift();
  }

  bool get isDrawByFiftyMoves => engine.isDrawByFiftyMoves;

  int material(bool white) => engine.material(white);

  /// Scelta del Bot: una mossa normale oppure uno spostamento.
  ({ChessMove? move, int? shift}) pickBotAction(int level, Random random) {
    final moves = legalMoves();
    final shifts = <int>[];
    for (final d in [-step, step]) {
      if (canShift(d)) shifts.add(d);
    }
    if (moves.isEmpty && shifts.isEmpty) {
      return (move: null, shift: null);
    }
    if (level <= 0) {
      final total = moves.length + shifts.length;
      final pick = random.nextInt(total);
      if (pick < moves.length) return (move: moves[pick], shift: null);
      return (move: null, shift: shifts[pick - moves.length]);
    }
    const values = {
      PieceType.pawn: 10,
      PieceType.knight: 30,
      PieceType.bishop: 30,
      PieceType.rook: 50,
      PieceType.queen: 90,
      PieceType.king: 900,
    };
    var bestScore = -1000000;
    ChessMove? bestMove;
    int? bestShift;
    for (final m in moves) {
      var score = random.nextInt(5);
      final target = board[m.toRow][m.toCol];
      if (target != null) score += values[target.type]!;
      if (m.promotion != null) score += 80;
      if (score > bestScore) {
        bestScore = score;
        bestMove = m;
        bestShift = null;
      }
    }
    for (final d in shifts) {
      final score = random.nextInt(12);
      if (score > bestScore) {
        bestScore = score;
        bestMove = null;
        bestShift = d;
      }
    }
    return (move: bestMove, shift: bestShift);
  }

  void markOver(String resultText) {
    over = true;
    result = resultText;
  }

  /// Carica lo stato canonico condiviso con il sito, conservando
  /// arrocco, en passant, contatore 50 mosse e fine partita.
  void loadCanonical({
    required List<List<Piece?>> newBoard,
    required bool whiteToMove,
    required int newOffset,
    required ({bool wK, bool wQ, bool bK, bool bQ}) castlingRights,
    required int? epRow,
    required int? epAbs,
    required int halfmove,
    required bool? lastShiftByWhite,
    required int lastShiftPrevOffset,
    required bool isOver,
    required String resultText,
  }) {
    engine.board = [
      for (final row in newBoard) [for (final p in row) p?.copy()],
    ];
    // Tutti mossi, poi si riaprono solo i diritti di arrocco dichiarati
    // e coerenti con Re e Torri sulle case iniziali.
    for (final row in board) {
      for (final p in row) {
        p?.moved = true;
      }
    }
    void openRight(bool white, int rookCol, bool allowed) {
      if (!allowed) return;
      final row = white ? 7 : 0;
      final king = board[row][4];
      final rook = board[row][rookCol];
      if (king != null &&
          king.type == PieceType.king &&
          king.white == white &&
          rook != null &&
          rook.type == PieceType.rook &&
          rook.white == white) {
        king.moved = false;
        rook.moved = false;
      }
    }

    openRight(true, 7, castlingRights.wK);
    openRight(true, 0, castlingRights.wQ);
    openRight(false, 7, castlingRights.bK);
    openRight(false, 0, castlingRights.bQ);
    engine.whiteToMove = whiteToMove;
    offset = newOffset.clamp(-maxShift, maxShift);
    _epRow = epRow;
    _epAbs = epAbs;
    engine.halfmoveClock = halfmove < 0 ? 0 : halfmove;
    _lastShiftByWhite = lastShiftByWhite;
    _lastShiftPrevOffset = lastShiftPrevOffset.clamp(-maxShift, maxShift);
    over = isOver;
    result = resultText;
  }

  /// Serializzazione: quella del motore classico, più sfasamento e
  /// memoria anti-loop. Esempio: "rnbqkbnr/... w 2 w:1".
  String serialize() {
    final last = _lastShiftByWhite == null
        ? '-'
        : '${_lastShiftByWhite! ? 'w' : 'b'}:$_lastShiftPrevOffset';
    return '${engine.serialize()} $offset $last';
  }

  void loadSerialized(String data) {
    final parts = data.split(' ');
    if (parts.isEmpty) return;
    engine.loadSerialized('${parts[0]} ${parts.length > 1 ? parts[1] : 'w'}');
    offset = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
    offset = offset.clamp(-maxShift, maxShift);
    if (parts.length > 3 && parts[3] != '-') {
      final lp = parts[3].split(':');
      _lastShiftByWhite = lp[0] == 'w';
      _lastShiftPrevOffset = lp.length > 1 ? int.tryParse(lp[1]) ?? 0 : 0;
    } else {
      _lastShiftByWhite = null;
      _lastShiftPrevOffset = 0;
    }
    _epRow = null;
    _epAbs = null;
    over = false;
    result = '';
  }

  ({
    List<List<Piece?>> board,
    bool whiteToMove,
    int offset,
    int? epRow,
    int? epAbs,
    int halfmove,
    int fullmove,
    bool? lastByWhite,
    int lastPrev,
  }) _snapshot() {
    return (
      board: [
        for (final row in board) [for (final p in row) p?.copy()],
      ],
      whiteToMove: engine.whiteToMove,
      offset: offset,
      epRow: _epRow,
      epAbs: _epAbs,
      halfmove: engine.halfmoveClock,
      fullmove: engine.fullmoveNumber,
      lastByWhite: _lastShiftByWhite,
      lastPrev: _lastShiftPrevOffset,
    );
  }

  void _restore(
      ({
        List<List<Piece?>> board,
        bool whiteToMove,
        int offset,
        int? epRow,
        int? epAbs,
        int halfmove,
        int fullmove,
        bool? lastByWhite,
        int lastPrev,
      }) snap) {
    engine.board = snap.board;
    engine.whiteToMove = snap.whiteToMove;
    offset = snap.offset;
    _epRow = snap.epRow;
    _epAbs = snap.epAbs;
    engine.halfmoveClock = snap.halfmove;
    engine.fullmoveNumber = snap.fullmove;
    _lastShiftByWhite = snap.lastByWhite;
    _lastShiftPrevOffset = snap.lastPrev;
  }
}

/// Mossa in coordinate assolute (la destinazione è la colonna assoluta,
/// che con lo sfasamento può non coincidere con la colonna logica).
class _AbsMove {
  _AbsMove({
    required this.fr,
    required this.fc,
    required this.tr,
    required this.tax,
    this.promotion,
    this.castleK = false,
    this.castleQ = false,
    this.enPassant = false,
    this.dbl = false,
  });

  final int fr, fc, tr, tax;
  final PieceType? promotion;
  final bool castleK, castleQ, enPassant, dbl;

  ChessMove toChessMove(ScacchioEngine e) {
    return ChessMove(
      fromRow: fr,
      fromCol: fc,
      toRow: tr,
      toCol: e.colFromAbs(tr, tax),
      promotion: promotion,
      isCastleKingside: castleK,
      isCastleQueenside: castleQ,
      isEnPassant: enPassant,
    );
  }
}
