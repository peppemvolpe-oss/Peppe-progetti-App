import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/models/multiplayer_engine.dart';
import 'package:peppe_progetti/theme/board_themes.dart';
import 'package:peppe_progetti/widgets/multiplayer_board.dart';

void main() {
  testWidgets(
    'le caselle di destinazione vuote restano alte come le altre',
    (tester) async {
      final board = List.generate(
        MultiplayerEngine.size,
        (_) => List<MpPiece?>.filled(MultiplayerEngine.size, null),
      );
      board[11][4] = MpPiece(0, 'K');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: MultiplayerBoardWidget(
                  board: board,
                  players: [
                    MpPlayer(
                      id: 0,
                      name: 'Peppe',
                      isBot: false,
                      color: 0xFFC62828,
                      dir: const (-1, 0),
                    ),
                  ],
                  theme: boardThemes.first,
                  pieceStyle: PieceStyle.classico,
                  selected: const (11, 4),
                  legalTargets: const {(11, 3), (10, 4), (10, 3)},
                  lastMove: null,
                  kingInCheckPlayer: null,
                  onSquareTap: (r, c) {},
                ),
              ),
            ),
          ),
        ),
      );

      final squares = find.byType(AnimatedContainer);
      expect(squares, findsNWidgets(144));

      final sizes = [
        for (var i = 0; i < 144; i++) tester.getSize(squares.at(i)),
      ];
      final cell = sizes.first.width;
      for (final size in sizes) {
        expect(size.width, closeTo(cell, 0.01));
        expect(size.height, closeTo(cell, 0.01));
      }
    },
  );
}
