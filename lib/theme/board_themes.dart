import 'package:flutter/material.dart';

/// Un tema scacchiera: colori delle caselle chiare/scure e accento.
/// I temi premium si sbloccano giocando, senza pagare niente.
/// Lo sblocco vale per tutti e tre i giochi insieme.
class BoardTheme {
  const BoardTheme({
    required this.id,
    required this.name,
    required this.light,
    required this.dark,
    required this.accent,
    this.requiredGames = 0,
    this.requiredMinutes = 0,
  });

  final String id;
  final String name;
  final Color light;
  final Color dark;
  final Color accent;

  /// Partite finite necessarie per sbloccarlo (0 = libero subito).
  final int requiredGames;

  /// Minuti di gioco totali necessari (0 = non richiesto).
  final int requiredMinutes;

  bool get isLocked => requiredGames > 0 || requiredMinutes > 0;

  /// Testo con quanto manca per sbloccarlo.
  String remainingText(int gamesPlayed, int playMinutes) {
    if (requiredGames > 0 && gamesPlayed < requiredGames) {
      final n = requiredGames - gamesPlayed;
      return 'Si sblocca tra $n ${n == 1 ? 'partita' : 'partite'}';
    }
    if (requiredMinutes > 0 && playMinutes < requiredMinutes) {
      final n = requiredMinutes - playMinutes;
      return 'Si sblocca tra $n minuti di gioco';
    }
    return 'Sbloccato';
  }

  bool unlockedBy(int gamesPlayed, int playMinutes) {
    if (requiredGames > 0 && gamesPlayed < requiredGames) return false;
    if (requiredMinutes > 0 && playMinutes < requiredMinutes) return false;
    return true;
  }
}

const List<BoardTheme> boardThemes = [
  BoardTheme(
    id: 'legno',
    name: 'Legno Classico',
    light: Color(0xFFECD9AE),
    dark: Color(0xFFA5713F),
    accent: Color(0xFFA07D24),
  ),
  BoardTheme(
    id: 'verde',
    name: 'Verde Club',
    light: Color(0xFFECECD6),
    dark: Color(0xFF6F8F5A),
    accent: Color(0xFF2E7D5B),
  ),
  BoardTheme(
    id: 'blu',
    name: 'Blu Oceano',
    light: Color(0xFFDDE7EF),
    dark: Color(0xFF5B7A99),
    accent: Color(0xFF2F5D8A),
  ),
  BoardTheme(
    id: 'notte',
    name: 'Scuro Notte',
    light: Color(0xFFC6CAD4),
    dark: Color(0xFF474E5E),
    accent: Color(0xFF5EEAD4),
  ),
  BoardTheme(
    id: 'marmo',
    name: 'Chiaro Marmo',
    light: Color(0xFFF5F1E8),
    dark: Color(0xFF9A9A92),
    accent: Color(0xFFB3392E),
    requiredGames: 5,
  ),
  BoardTheme(
    id: 'viola',
    name: 'Viola Reale',
    light: Color(0xFFE8DFF2),
    dark: Color(0xFF6D4FA1),
    accent: Color(0xFF6D4FA1),
    requiredGames: 10,
  ),
  BoardTheme(
    id: 'oro',
    name: 'Oro Peppe',
    light: Color(0xFFFFF3C4),
    dark: Color(0xFFC9A227),
    accent: Color(0xFFC9A227),
    requiredGames: 20,
  ),
  BoardTheme(
    id: 'tramonto',
    name: 'Tramonto',
    light: Color(0xFFFFE0B2),
    dark: Color(0xFFC26D1E),
    accent: Color(0xFFC26D1E),
    requiredMinutes: 60,
  ),
];

BoardTheme themeById(String id) {
  return boardThemes.firstWhere(
    (t) => t.id == id,
    orElse: () => boardThemes.first,
  );
}

/// Stili dei pezzi: glifi Unicode pieni, contorno o lettere semplici.
enum PieceStyle { classico, contorno, semplice }

const Map<String, Map<PieceStyle, String>> pieceGlyphs = {
  'K': {
    PieceStyle.classico: '♚',
    PieceStyle.contorno: '♔',
    PieceStyle.semplice: 'K',
  },
  'Q': {
    PieceStyle.classico: '♛',
    PieceStyle.contorno: '♕',
    PieceStyle.semplice: 'Q',
  },
  'R': {
    PieceStyle.classico: '♜',
    PieceStyle.contorno: '♖',
    PieceStyle.semplice: 'R',
  },
  'B': {
    PieceStyle.classico: '♝',
    PieceStyle.contorno: '♗',
    PieceStyle.semplice: 'B',
  },
  'N': {
    PieceStyle.classico: '♞',
    PieceStyle.contorno: '♘',
    PieceStyle.semplice: 'N',
  },
  'P': {
    PieceStyle.classico: '♟',
    PieceStyle.contorno: '♙',
    PieceStyle.semplice: 'P',
  },
};

String glyphFor(String type, PieceStyle style) {
  return pieceGlyphs[type]?[style] ?? type;
}
