import 'package:flutter/material.dart';

import '../models/chess_engine.dart';
import '../theme/board_themes.dart';

/// Scacchiera 8x8 riutilizzabile per Scacchi classici e SCACCHIO.
/// I pezzi sono glifi Unicode colorati, le case hanno gli angoli
/// arrotondati e la selezione è animata.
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth;
        final fontSize = size / 8 * 0.74;
        return AspectRatio(
          aspectRatio: 1,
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
                            for (var dc = 0; dc < 8; dc++)
                              _square(dr, dc, fontSize),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (showSeam)
                Positioned(
                  left: 0,
                  right: 0,
                  top: size / 2 - 1.5,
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

  Widget _square(int displayRow, int displayCol, double fontSize) {
    final r = orientationWhite ? displayRow : 7 - displayRow;
    final c = orientationWhite ? displayCol : 7 - displayCol;
    final light = (r + c) % 2 == 0;
    final piece = board[r][c];
    final isSelected = selected == (r, c);
    final isLastMove = lastMove != null &&
        ((lastMove!.fromRow == r && lastMove!.fromCol == c) ||
            (lastMove!.toRow == r && lastMove!.toCol == c));
    final isCheck = inCheckSquare == (r, c);
    final isTarget = legalTargets.contains((r, c));

    Color base = light ? theme.light : theme.dark;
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
    } else if (displayRow == 0 && displayCol == 7) {
      radius = const BorderRadius.only(topRight: corner);
    } else if (displayRow == 7 && displayCol == 0) {
      radius = const BorderRadius.only(bottomLeft: corner);
    } else if (displayRow == 7 && displayCol == 7) {
      radius = const BorderRadius.only(bottomRight: corner);
    }

    return Expanded(
      child: GestureDetector(
        onTap: () => onSquareTap(r, c),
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
                    child: Text(
                      glyphFor(piece.symbol, pieceStyle,
                          isWhite: piece.white),
                      key: ValueKey(
                          '${piece.symbol}_${piece.white}_${piece.type}'),
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.0,
                        color: piece.white
                            ? const Color(0xFFFFF6DB)
                            : const Color(0xFF191919),
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (isTarget)
                Center(
                  child: Container(
                    width: piece == null ? 14 : 30,
                    height: piece == null ? 14 : 30,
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
              if (displayRow == 7)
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
              if (displayCol == 0)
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
    );
  }
}
