import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/models/chess_engine.dart';
import 'package:peppe_progetti/models/multiplayer_engine.dart';
import 'package:peppe_progetti/theme/board_themes.dart';
import 'package:peppe_progetti/widgets/chess_board.dart';
import 'package:peppe_progetti/widgets/chess_piece.dart';
import 'package:peppe_progetti/widgets/multiplayer_board.dart';

Widget _sheet() {
  const types = ['K', 'Q', 'R', 'B', 'N', 'P'];
  return MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          for (final theme in boardThemes)
            SizedBox(
              height: 92,
              child: Row(
                children: [
                  for (var i = 0; i < types.length; i++) ...[
                    Container(
                      width: 46,
                      height: 92,
                      color: i.isEven ? theme.light : theme.dark,
                      child: Column(
                        children: [
                          ChessPieceWidget(
                              type: types[i], isWhite: false, size: 46),
                          ChessPieceWidget(
                              type: types[i], isWhite: true, size: 46),
                        ],
                      ),
                    ),
                  ],
                  Expanded(
                    child: Container(
                      color: theme.dark,
                      alignment: Alignment.center,
                      child: Text(theme.name,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// I golden PNG sono render di controllo locali: se non ci sono
/// (es. checkout pulito) i test visivi vengono saltati.
bool get _hasGoldens => File('test/goldens/pezzi_temi.png').existsSync();

void main() {
  testWidgets('pezzi leggibili in tutti i temi', skip: !_hasGoldens,
      (tester) async {
    tester.view.physicalSize = const Size(760, 736);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_sheet());
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/pezzi_temi.png'),
    );
  });

  testWidgets('scacchiera iniziale classica', skip: !_hasGoldens,
      (tester) async {
    tester.view.physicalSize = const Size(412, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final engine = ChessEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ChessBoardWidget(
              board: engine.board,
              theme: boardThemes.first,
              pieceStyle: PieceStyle.classico,
              onSquareTap: (r, c) {},
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/scacchiera_iniziale.png'),
    );
  });

  testWidgets('multigiocatore e stili pezzi', skip: !_hasGoldens,
      (tester) async {
    tester.view.physicalSize = const Size(412, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final engine = MultiplayerEngine()
      ..setup(
        playerCount: 4,
        names: const ['Uno', 'Due', 'Tre', 'Quattro'],
        isBot: const [false, false, false, false],
      );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                MultiplayerBoardWidget(
                  board: engine.board,
                  players: engine.players,
                  theme: boardThemes[1],
                  pieceStyle: PieceStyle.classico,
                  selected: null,
                  legalTargets: const {},
                  lastMove: null,
                  kingInCheckPlayer: null,
                  onSquareTap: (r, c) {},
                ),
                const SizedBox(height: 16),
                for (final style in PieceStyle.values)
                  Container(
                    color: const Color(0xFF6F8F5A),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final type in ['K', 'Q', 'R', 'B', 'N', 'P'])
                          ChessPieceWidget(
                            type: type,
                            isWhite: true,
                            size: 44,
                            style: style,
                          ),
                        for (final type in ['K', 'P'])
                          ChessPieceWidget(
                            type: type,
                            isWhite: false,
                            size: 44,
                            style: style,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/multigiocatore_stili.png'),
    );
  });

  testWidgets('ogni pezzo ha etichetta semantica', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ChessPieceWidget(type: 'P', isWhite: true, size: 48),
      ),
    );
    expect(find.bySemanticsLabel('Pedone bianco'), findsOneWidget);
  });
}
