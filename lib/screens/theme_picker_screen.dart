import 'package:flutter/material.dart';

import '../services/progress_service.dart';
import '../theme/board_themes.dart';
import '../widgets/chess_piece.dart';
import '../l10n/app_locale.dart';

/// Scelta del tema scacchiera e dello stile dei pezzi.
/// Il tema scelto vale per tutte e tre le scacchiere insieme.
class ThemePickerScreen extends StatefulWidget {
  const ThemePickerScreen({super.key});

  @override
  State<ThemePickerScreen> createState() => _ThemePickerScreenState();
}

class _ThemePickerScreenState extends State<ThemePickerScreen> {
  ProgressService get _progress => ProgressService.instance;

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(message))));
  }

  Future<void> _pickTheme(BoardTheme theme) async {
    if (!_progress.isThemeUnlocked(theme)) {
      _snack(
        '${tr(theme.name)} ${tr('è bloccato')}: '
        '${tr(theme.remainingText(_progress.gamesPlayed, _progress.playMinutes))}.',
      );
      return;
    }
    await _progress.setBoardTheme(theme.id);
    setState(() {});
    _snack('${tr(theme.name)} ${tr('applicato a tutte le scacchiere.')}');
  }

  Future<void> _pickStyle(PieceStyle style) async {
    await _progress.setPieceStyle(style);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final currentThemeId = _progress.boardThemeId;
    final currentStyle = _progress.pieceStyle;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Temi scacchiera'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('Scegli il tema: vale per Scacchi classici, SCACCHIO e Multigiocatore.'),
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.82,
              ),
              itemCount: boardThemes.length,
              itemBuilder: (context, index) {
                final theme = boardThemes[index];
                final unlocked = _progress.isThemeUnlocked(theme);
                final inUse = theme.id == currentThemeId;
                return _ThemeCard(
                  theme: theme,
                  unlocked: unlocked,
                  inUse: inUse,
                  statusText: inUse
                      ? tr('In uso')
                      : unlocked
                          ? tr('Tocca per usare')
                          : tr(theme.remainingText(
                              _progress.gamesPlayed,
                              _progress.playMinutes,
                            )),
                  onTap: () => _pickTheme(theme),
                );
              },
            ),
            const SizedBox(height: 24),
            Text(
              tr('Stile dei pezzi'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final style in PieceStyle.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _PieceStyleCard(
                        style: style,
                        selected: style == currentStyle,
                        onTap: () => _pickStyle(style),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  tr('Hai giocato ${_progress.gamesPlayed} ${_progress.gamesPlayed == 1 ? 'partita' : 'partite'} '
                      'per ${_progress.playMinutes} minuti in totale. '
                      'I temi premium si sbloccano giocando, senza pagare niente.'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.theme,
    required this.unlocked,
    required this.inUse,
    required this.statusText,
    required this.onTap,
  });

  final BoardTheme theme;
  final bool unlocked;
  final bool inUse;
  final String statusText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side:
            inUse ? BorderSide(color: theme.accent, width: 2) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    _MiniBoard(theme: theme),
                    if (!unlocked)
                      Container(
                        color: Colors.black.withValues(alpha: 0.45),
                        child: const Center(
                          child: Icon(
                            Icons.lock,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr(theme.name),
                style: const TextStyle(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                tr(statusText),
                style: TextStyle(
                  color: inUse
                      ? theme.accent
                      : unlocked
                          ? Colors.grey
                          : Colors.orange,
                  fontWeight: inUse ? FontWeight.bold : FontWeight.normal,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mini-anteprima 8x8 del tema, con qualche pezzo di esempio.
class _MiniBoard extends StatelessWidget {
  const _MiniBoard({required this.theme});

  final BoardTheme theme;

  static const _pieces = <(int, int, String, bool)>[
    (0, 0, 'R', false),
    (0, 7, 'N', false),
    (7, 0, 'N', true),
    (7, 7, 'R', true),
    (0, 3, 'Q', false),
    (0, 4, 'K', false),
    (7, 3, 'Q', true),
    (7, 4, 'K', true),
    (1, 3, 'P', false),
    (6, 4, 'P', true),
  ];

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cell = constraints.maxWidth / 8;
          return Column(
            children: [
              for (var r = 0; r < 8; r++)
                Expanded(
                  child: Row(
                    children: [
                      for (var c = 0; c < 8; c++)
                        Expanded(
                          child: Container(
                            color: (r + c) % 2 == 0 ? theme.light : theme.dark,
                            child: Center(
                              child: _pieceAt(r, c, cell),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _pieceAt(int r, int c, double cell) {
    for (final (pr, pc, type, isWhite) in _pieces) {
      if (pr == r && pc == c) {
        return ChessPieceWidget(type: type, isWhite: isWhite, size: cell);
      }
    }
    return const SizedBox.shrink();
  }
}

class _PieceStyleCard extends StatelessWidget {
  const _PieceStyleCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final PieceStyle style;
  final bool selected;
  final VoidCallback onTap;

  String get _label => switch (style) {
        PieceStyle.classico => tr('Classico'),
        PieceStyle.contorno => tr('Contorno'),
        PieceStyle.semplice => tr('Semplice'),
      };

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: selected
            ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    children: [
                      Container(
                        color: const Color(0xFF6F8F5A),
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final type in ['K', 'Q', 'R', 'B', 'N', 'P'])
                              ChessPieceWidget(
                                type: type,
                                isWhite: true,
                                size: 17,
                                style: style,
                              ),
                          ],
                        ),
                      ),
                      Container(
                        color: const Color(0xFFECECD6),
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final type in ['K', 'Q', 'R', 'B', 'N', 'P'])
                              ChessPieceWidget(
                                type: type,
                                isWhite: false,
                                size: 17,
                                style: style,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              if (selected)
                Text(
                  tr('In uso'),
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
