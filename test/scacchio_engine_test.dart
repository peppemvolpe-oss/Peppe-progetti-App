import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/models/chess_engine.dart';
import 'package:peppe_progetti/models/scacchio_engine.dart';
import 'package:peppe_progetti/theme/board_themes.dart';
import 'package:peppe_progetti/widgets/chess_board.dart';

/// Motore vuoto con i due Re, per provare la geometria dello
/// sfasamento esattamente come sul sito SCACCHIO (coordinate
/// assolute: la metà superiore, righe 0-3, è traslata di offset).
ScacchioEngine emptyEngine({int offset = 0, bool whiteToMove = true}) {
  final e = ScacchioEngine();
  for (var r = 0; r < 8; r++) {
    for (var c = 0; c < 8; c++) {
      e.board[r][c] = null;
    }
  }
  e.board[7][4] = Piece(PieceType.king, true, moved: true);
  e.board[0][4] = Piece(PieceType.king, false, moved: true);
  e.offset = offset;
  e.engine.whiteToMove = whiteToMove;
  return e;
}

Set<(int, int)> targets(ScacchioEngine e, int r, int c) =>
    {for (final m in e.legalMoves(row: r, col: c)) (m.toRow, m.toCol)};

void main() {
  group('SCACCHIO sfasamento -3 (screenshot di Peppe)', () {
    test('cavallo bianco in a3: L contata sulle caselle fisiche', () {
      final e = emptyEngine(offset: -3);
      e.board[5][0] = Piece(PieceType.knight, true);
      // Fisicamente il cavallo è in colonna assoluta 0: sopra il
      // confine le destinazioni sono le caselle logiche c5 ed e5.
      expect(targets(e, 5, 0), {(3, 2), (3, 4), (4, 2), (6, 2), (7, 1)});
    });

    test('torre bianca in a1: sale dritta e attraversa il confine '
        'sulla colonna fisica', () {
      final e = emptyEngine(offset: -3);
      e.board[7][0] = Piece(PieceType.rook, true);
      final t = targets(e, 7, 0);
      // Sotto: a2 a3 a4; sopra il confine la stessa colonna fisica
      // è la colonna logica d (d5 d6 d7 d8), non la a.
      expect(t, containsAll([(6, 0), (5, 0), (4, 0), (3, 3), (0, 3)]));
      expect(t, isNot(contains((3, 0))));
      expect(t, isNot(contains((0, 0))));
    });

    test('pedone bianco cattura attraverso il confine', () {
      final e = emptyEngine(offset: -3);
      e.board[4][3] = Piece(PieceType.pawn, true, moved: true);
      // Davanti fisicamente c'è la casella logica g5; in diagonale
      // fisica a sinistra la f5, dove mettiamo un pedone nero.
      e.board[3][5] = Piece(PieceType.pawn, false, moved: true);
      expect(targets(e, 4, 3), {(3, 6), (3, 5)});
    });

    test('scacco attraverso il confine', () {
      final e = emptyEngine(offset: -3);
      // Re bianco spostato in d4 (colonna fisica 3).
      e.board[7][4] = null;
      e.board[4][3] = Piece(PieceType.king, true, moved: true);
      // Torre nera in g5: colonna logica 6, fisica 3, stessa
      // colonna del Re attraverso il confine: scacco.
      e.board[3][6] = Piece(PieceType.rook, false);
      expect(e.isInCheck(true), isTrue);
      // La stessa torre in d8 (logica 3, fisica 0) non dà scacco.
      e.board[3][6] = null;
      e.board[0][3] = Piece(PieceType.rook, false);
      expect(e.isInCheck(true), isFalse);
    });

    test('cavallo nero: stessa geometria fisica per entrambi', () {
      final e = emptyEngine(offset: -3, whiteToMove: false);
      e.board[2][0] = Piece(PieceType.knight, false);
      // Colonna fisica -3: sotto il confine non ci sono caselle
      // fisiche raggiungibili a sinistra della metà inferiore.
      expect(targets(e, 2, 0), {(0, 1), (1, 2), (3, 2)});
    });

    test('lo shift muove solo la metà alta, i pezzi restano', () {
      final e = emptyEngine();
      e.board[5][0] = Piece(PieceType.knight, true);
      e.board[2][0] = Piece(PieceType.knight, false);
      expect(e.absCol(5, 0), 0);
      expect(e.absCol(2, 0), 0);
      expect(e.applyShift(-1), isTrue);
      // Metà bassa ferma, metà alta spostata di una casella.
      expect(e.absCol(5, 0), 0);
      expect(e.absCol(2, 0), -1);
      expect(e.board[5][0]?.type, PieceType.knight);
      expect(e.board[2][0]?.type, PieceType.knight);
    });
  });

  test('sfasamento 0: mosse classiche invariate', () {
    final e = emptyEngine();
    e.board[7][1] = Piece(PieceType.knight, true);
    expect(targets(e, 7, 1), {(5, 0), (5, 2), (6, 3)});
  });

  testWidgets('fuori dalle due metà non ci sono caselle, come sul sito',
      (tester) async {
    final e = emptyEngine(offset: -3);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: ChessBoardWidget(
              board: e.board,
              theme: boardThemes.first,
              pieceStyle: PieceStyle.classico,
              showSeam: true,
              boardOffset: -3,
              onSquareTap: (r, c) {},
            ),
          ),
        ),
      ),
    );
    final squares = find.byType(AnimatedContainer);
    // 11 colonne fisiche x 8 righe, ma solo 64 caselle vere:
    // le altre 24 sono trasparenti (niente scacchiera finta).
    expect(squares, findsNWidgets(88));
    var transparent = 0;
    for (var i = 0; i < 88; i++) {
      final w = tester.widget<AnimatedContainer>(squares.at(i));
      final d = w.decoration as BoxDecoration?;
      if (d?.color == Colors.transparent) transparent++;
    }
    expect(transparent, 24);
  });
}
