import 'package:flutter/material.dart';

import '../models/multiplayer_engine.dart';
import '../theme/board_themes.dart';

/// Scacchiera 12x12 riutilizzabile per gli Scacchi Multigiocatore.
/// I pezzi sono glifi colorati con il colore del giocatore, le caselle
/// chiare e scure vengono dal tema scelto. Niente WebView.
class MultiplayerBoardWidget extends StatelessWidget {
  const MultiplayerBoardWidget({
    super.key,
    required this.board,
    required this.players,
    required this.theme,
    required this.pieceStyle,
    required this.selected,
    required this.legalTargets,
    required this.lastMove,
    required this.kingInCheckPlayer,
    required this.onSquareTap,
  });

  final List<List<MpPiece?>> board;
  final List<MpPlayer> players;
  final BoardTheme theme;
  final PieceStyle pieceStyle;

  /// Casella selezionata (riga, colonna), se ce n'è una.
  final (int, int)? selected;

  /// Destinazioni legali del pezzo selezionato.
  final Set<(int, int)> legalTargets;

  /// Ultima mossa giocata, da evidenziare.
  final MpMove? lastMove;

  /// Giocatore con il Re sotto scacco (solo avviso), se ce n'è uno.
  final int? kingInCheckPlayer;

  final void Function(int row, int col) onSquareTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: theme.accent, width: 3),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellSize = constraints.maxWidth / MultiplayerEngine.size;
              final fontSize = cellSize * 0.62;
              final kingSquare = kingInCheckPlayer == null
                  ? null
                  : _kingSquare(kingInCheckPlayer!);
              return Column(
                children: [
                  for (var r = 0; r < MultiplayerEngine.size; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < MultiplayerEngine.size; c++)
                            Expanded(
                              child: _Square(
                                row: r,
                                col: c,
                                piece: board[r][c],
                                players: players,
                                theme: theme,
                                pieceStyle: pieceStyle,
                                fontSize: fontSize,
                                isSelected: selected == (r, c),
                                isLegalTarget: legalTargets.contains((r, c)),
                                isLastMove:
                                    lastMove != null &&
                                    ((lastMove!.fromRow == r &&
                                            lastMove!.fromCol == c) ||
                                        (lastMove!.toRow == r &&
                                            lastMove!.toCol == c)),
                                isKingInCheck: kingSquare == (r, c),
                                onTap: () => onSquareTap(r, c),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  (int, int)? _kingSquare(int player) {
    for (var r = 0; r < MultiplayerEngine.size; r++) {
      for (var c = 0; c < MultiplayerEngine.size; c++) {
        final p = board[r][c];
        if (p != null && p.player == player && p.type == 'K') {
          return (r, c);
        }
      }
    }
    return null;
  }
}

class _Square extends StatelessWidget {
  const _Square({
    required this.row,
    required this.col,
    required this.piece,
    required this.players,
    required this.theme,
    required this.pieceStyle,
    required this.fontSize,
    required this.isSelected,
    required this.isLegalTarget,
    required this.isLastMove,
    required this.isKingInCheck,
    required this.onTap,
  });

  final int row;
  final int col;
  final MpPiece? piece;
  final List<MpPlayer> players;
  final BoardTheme theme;
  final PieceStyle pieceStyle;
  final double fontSize;
  final bool isSelected;
  final bool isLegalTarget;
  final bool isLastMove;
  final bool isKingInCheck;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lightSquare = (row + col) % 2 == 0;
    var background = lightSquare ? theme.light : theme.dark;
    if (isLastMove) {
      background = Color.lerp(background, theme.accent, 0.35)!;
    }
    if (isSelected) {
      background = Color.lerp(background, theme.accent, 0.55)!;
    }
    if (isKingInCheck) {
      background = const Color(0xFFE53935);
    }

    final isCaptureTarget = isLegalTarget && piece != null;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: background,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (piece != null)
              Text(
                // Multigiocatore: i pezzi usano il glifo pieno,
                // colorato con il colore del giocatore.
                glyphFor(piece!.type, pieceStyle, isWhite: false),
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1,
                  color: Color(players[piece!.player].color),
                  shadows: const [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            if (isLegalTarget && !isCaptureTarget)
              Container(
                width: fontSize * 0.45,
                height: fontSize * 0.45,
                decoration: BoxDecoration(
                  color: theme.accent.withValues(alpha: 0.75),
                  shape: BoxShape.circle,
                ),
              ),
            if (isCaptureTarget)
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.accent, width: 3),
                ),
              ),
            if (isSelected)
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
