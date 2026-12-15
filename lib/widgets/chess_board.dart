import 'package:flutter/material.dart';

import '../models/chess_engine.dart';
import '../theme/board_themes.dart';
import 'chess_piece.dart';
import '../l10n/app_locale.dart';

/// Scacchiera 8x8 riutilizzabile per Scacchi classici e SCACCHIO.
/// I pezzi sono vettoriali (ChessPieceWidget), le case hanno gli
/// angoli arrotondati e la selezione è animata.
class ChessBoardWidget extends StatelessWidget {
  const ChessBoardWidget({
    super.key,
    required this.board,
    required this.theme,
    required this.pieceStyle,
    required this.onSquareTap,
    this.selected,
    this.legalTargets = const {},
    this.lastMove,
    this.inCheckSquare,
    this.orientationWhite = true,
    this.showSeam = false,
    this.boardOffset = 0,
  });

  final List<List<Piece?>> board;
  final BoardTheme theme;
  final PieceStyle pieceStyle;
  final void Function(int row, int col) onSquareTap;

  /// Casa selezionata (riga, colonna logiche).
  final (int, int)? selected;

  /// Case di destinazione legali per il pezzo selezionato.
  final Set<(int, int)> legalTargets;

  /// Ultima mossa giocata, per evidenziarne le case.
  final ChessMove? lastMove;

  /// Casa del Re sotto scacco, se c'è.
  final (int, int)? inCheckSquare;

  /// true: il Bianco sta in basso; false: scacchiera girata.
  final bool orientationWhite;

  /// true: mostra la linea di separazione tra le due metà (SCACCHIO).
  final bool showSeam;

  /// Sfasamento della metà superiore (SCACCHIO): le 4 righe in alto
  /// scivolano di lato di [boardOffset] case, come sul sito.
  /// 0 per gli scacchi classici e il multigiocatore.
  final int boardOffset;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Colonne assolute: da min(0, offset) a max(7, offset+7).
        final cols = 8 + boardOffset.abs();
        final minAbs = boardOffset < 0 ? boardOffset : 0;
        final size = constraints.maxWidth;
        final squareSize = size / cols;
        return AspectRatio(
          aspectRatio: cols / 8,
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  children: [
                    for (var dr = 0; dr < 8; dr++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var dc = 0; dc < cols; dc++)
                              _square(dr, dc, squareSize, cols, minAbs),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Come sul sito SCACCHIO: le due metà sono riquadri
              // separati e fuori da esse non ci sono caselle.
              if (boardOffset != 0) ...[
                Positioned(
                  left: squareSize *
                      (orientationWhite
                          ? boardOffset - minAbs
                          : minAbs + cols - boardOffset - 8),
                  top: orientationWhite ? 0 : squareSize * 4,
                  width: squareSize * 8,
                  height: squareSize * 4,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.accent.withValues(alpha: 0.55),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: squareSize *
                      (orientationWhite ? -minAbs : minAbs + cols - 8),
                  top: orientationWhite ? squareSize * 4 : 0,
                  width: squareSize * 8,
                  height: squareSize * 4,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.accent.withValues(alpha: 0.55),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
              ],
              if (showSeam)
                Positioned(
                  left: 0,
                  right: 0,
                  top: squareSize * 4 - 1.5,
                  child: Container(
                    height: 3,
                    color: theme.accent.withValues(alpha: 0.85),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _square(
      int displayRow, int displayCol, double squareSize, int cols, int minAbs) {
    final r = orientationWhite ? displayRow : 7 - displayRow;
    // Colonna assoluta della cella mostrata.
    final abs = orientationWhite
        ? minAbs + displayCol
        : (minAbs + cols - 1) - displayCol;
    // Colonna logica: la metà superiore è traslata di boardOffset.
    final c = r < 4 ? abs - boardOffset : abs;
    // Fuori dalla scacchiera logica: casa vuota ai bordi, non toccabile.
    final valid = c >= 0 && c < 8;
    final light = (r + c) % 2 == 0;
    final piece = valid ? board[r][c] : null;
    final isSelected = valid && selected == (r, c);
    final isLastMove = valid &&
        lastMove != null &&
        ((lastMove!.fromRow == r && lastMove!.fromCol == c) ||
            (lastMove!.toRow == r && lastMove!.toCol == c));
    final isCheck = valid && inCheckSquare == (r, c);
    final isTarget = valid && legalTargets.contains((r, c));

    // Fuori dalle due metà non c'è casella (come sul sito):
    // trasparente, così si vede solo la forma sfasata.
    Color base =
        !valid ? Colors.transparent : (light ? theme.light : theme.dark);
    if (isCheck) {
      base = const Color(0xFFD32F2F);
    } else if (isSelected) {
      base = theme.accent;
    } else if (isLastMove) {
      base = Color.lerp(base, theme.accent, 0.45)!;
    }

    BorderRadius? radius;
    const corner = Radius.circular(12);
    if (displayRow == 0 && displayCol == 0) {
      radius = const BorderRadius.only(topLeft: corner);
    } else if (displayRow == 0 && displayCol == cols - 1) {
      radius = const BorderRadius.only(topRight: corner);
    } else if (displayRow == 7 && displayCol == 0) {
      radius = const BorderRadius.only(bottomLeft: corner);
    } else if (displayRow == 7 && displayCol == cols - 1) {
      radius = const BorderRadius.only(bottomRight: corner);
    }

    final squareName = valid ? '${String.fromCharCode(97 + c)}${8 - r}' : '';
    return Expanded(
      child: Semantics(
        button: valid,
        label: valid
            ? (piece == null
                ? squareName
                : '$squareName, ${tr(ChessPieceWidget.italianNames[piece.symbol] ?? piece.symbol)} '
                    '${tr(piece.white ? 'bianco' : 'nero')}')
            : null,
        child: GestureDetector(
          onTap: valid ? () => onSquareTap(r, c) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(color: base, borderRadius: radius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (piece != null)
                  Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: child,
                        );
                      },
                      child: ChessPieceWidget(
                        key: ValueKey(
                            '${piece.symbol}_${piece.white}_${piece.type}'),
                        type: piece.symbol,
                        isWhite: piece.white,
                        size: squareSize,
                        style: pieceStyle,
                      ),
                    ),
                  ),
                if (isTarget)
                  Center(
                    child: Container(
                      width:
                          piece == null ? squareSize * 0.30 : squareSize * 0.88,
                      height:
                          piece == null ? squareSize * 0.30 : squareSize * 0.88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: piece == null
                            ? theme.accent.withValues(alpha: 0.75)
                            : Colors.transparent,
                        border: piece == null
                            ? null
                            : Border.all(
                                color: theme.accent,
                                width: 3,
                              ),
                      ),
                    ),
                  ),
                if (valid && r == (orientationWhite ? 7 : 0))
                  Positioned(
                    right: 3,
                    bottom: 1,
                    child: Text(
                      String.fromCharCode(97 + c),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: (light ? theme.dark : theme.light)
                            .withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                // Numero di riga sulla prima casa di ogni metà.
                if (valid &&
                    ((r < 4 && abs == boardOffset) || (r >= 4 && abs == 0)))
                  Positioned(
                    left: 3,
                    top: 1,
                    child: Text(
                      '${8 - r}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: (light ? theme.dark : theme.light)
                            .withValues(alpha: 0.85),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
