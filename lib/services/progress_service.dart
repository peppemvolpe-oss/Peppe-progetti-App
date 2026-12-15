import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../theme/board_themes.dart';

/// Progresso salvato sul telefono: partite, tempo di gioco, tema scelto.
/// Vale per tutti e tre i giochi insieme. Funziona anche offline;
/// la sincronizzazione cloud è in CloudProfileService.
class ProgressService {
  ProgressService._();
  static final ProgressService instance = ProgressService._();

  static const _kGames = 'gamesPlayed';
  static const _kWins = 'gamesWon';
  static const _kMinutes = 'playMinutes';
  static const _kTheme = 'boardThemeId';
  static const _kPieceStyle = 'pieceStyle';
  static const _kDarkMode = 'darkMode';
  static const _kClassicGames = 'classicGames';
  static const _kScacchioGames = 'scacchioGames';
  static const _kMultiGames = 'multiGames';
  static const _kClassicWins = 'classicWins';
  static const _kScacchioWins = 'scacchioWins';
  static const _kMultiWins = 'multiWins';
  static const _kWelcomeSeen = 'welcomeSeen';
  static const _kAppColorId = 'appColorId';

  SharedPreferences? _prefs;

  /// Notifica i cambi di aspetto (tema chiaro/scuro, colore dell'app)
  /// così la schermata principale si aggiorna subito.
  final ValueNotifier<int> appearanceVersion = ValueNotifier<int>(0);

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  SharedPreferences get _p {
    final p = _prefs;
    if (p == null) throw StateError('ProgressService non inizializzato');
    return p;
  }

  int get gamesPlayed => _p.getInt(_kGames) ?? 0;
  int get gamesWon => _p.getInt(_kWins) ?? 0;
  int get playMinutes => _p.getInt(_kMinutes) ?? 0;
  int get classicGames => _p.getInt(_kClassicGames) ?? 0;
  int get scacchioGames => _p.getInt(_kScacchioGames) ?? 0;
  int get multiGames => _p.getInt(_kMultiGames) ?? 0;

  String get boardThemeId => _p.getString(_kTheme) ?? 'legno';
  BoardTheme get boardTheme => themeById(boardThemeId);

  PieceStyle get pieceStyle {
    final v = _p.getString(_kPieceStyle) ?? 'classico';
    return PieceStyle.values.firstWhere(
      (s) => s.name == v,
      orElse: () => PieceStyle.classico,
    );
  }

  bool get darkMode => _p.getBool(_kDarkMode) ?? true;

  /// La schermata di presentazione è già stata vista.
  bool get welcomeSeen => _p.getBool(_kWelcomeSeen) ?? false;

  Future<void> setWelcomeSeen() async {
    await _p.setBool(_kWelcomeSeen, true);
  }

  /// Colore principale dell'app scelto da chi la usa.
  String get appColorId => _p.getString(_kAppColorId) ?? 'viola';

  Color get appColor => appColorById(appColorId).color;

  Future<void> setAppColor(String id) async {
    await _p.setString(_kAppColorId, id);
    appearanceVersion.value++;
  }

  Future<void> setBoardTheme(String id) async {
    await _p.setString(_kTheme, id);
  }

  Future<void> setPieceStyle(PieceStyle style) async {
    await _p.setString(_kPieceStyle, style.name);
  }

  Future<void> setDarkMode(bool value) async {
    await _p.setBool(_kDarkMode, value);
    appearanceVersion.value++;
  }

  /// Temi sbloccati in base al progresso attuale.
  List<BoardTheme> unlockedThemes() {
    return boardThemes
        .where((t) => t.unlockedBy(gamesPlayed, playMinutes))
        .toList();
  }

  bool isThemeUnlocked(BoardTheme theme) {
    return theme.unlockedBy(gamesPlayed, playMinutes);
  }

  /// Registra una partita finita. Ritorna i temi appena sbloccati.
  /// [game] è 'classic', 'scacchio' oppure 'multi'.
  Future<List<BoardTheme>> recordGameFinished({
    required String game,
    required bool won,
    int minutesPlayed = 0,
  }) async {
    final before = unlockedThemes().map((t) => t.id).toSet();
    await _p.setInt(_kGames, gamesPlayed + 1);
    if (won) await _p.setInt(_kWins, gamesWon + 1);
    if (minutesPlayed > 0) {
      await _p.setInt(_kMinutes, playMinutes + minutesPlayed);
    }
    switch (game) {
      case 'classic':
        await _p.setInt(_kClassicGames, classicGames + 1);
        if (won)
          await _p.setInt(_kClassicWins, (_p.getInt(_kClassicWins) ?? 0) + 1);
        break;
      case 'scacchio':
        await _p.setInt(_kScacchioGames, scacchioGames + 1);
        if (won)
          await _p.setInt(_kScacchioWins, (_p.getInt(_kScacchioWins) ?? 0) + 1);
        break;
      case 'multi':
        await _p.setInt(_kMultiGames, multiGames + 1);
        if (won)
          await _p.setInt(_kMultiWins, (_p.getInt(_kMultiWins) ?? 0) + 1);
        break;
    }
    final after = unlockedThemes();
    return after.where((t) => !before.contains(t.id)).toList();
  }

  /// Cancella i dati locali dell'app su questo telefono.
  /// Usata dopo la cancellazione account; la presentazione iniziale
  /// resta segnata come vista.
  Future<void> clearLocalData() async {
    final seen = welcomeSeen;
    await _p.clear();
    await _p.setBool(_kWelcomeSeen, seen);
    appearanceVersion.value++;
  }

  Future<void> addPlayMinutes(int minutes) async {
    if (minutes <= 0) return;
    await _p.setInt(_kMinutes, playMinutes + minutes);
  }

  /// Applica i valori scaricati dal cloud, solo se più recenti.
  Future<void> applyCloudValues(Map<String, dynamic> values) async {
    Future<void> setInt(String key, dynamic v) async {
      if (v is int) await _p.setInt(key, v);
    }

    await setInt(_kGames, values['gamesPlayed']);
    await setInt(_kWins, values['gamesWon']);
    await setInt(_kMinutes, values['playMinutes']);
    await setInt(_kClassicGames, values['classicGames']);
    await setInt(_kScacchioGames, values['scacchioGames']);
    await setInt(_kMultiGames, values['multiGames']);
    final theme = values['boardThemeId'];
    if (theme is String && theme.isNotEmpty) {
      await _p.setString(_kTheme, theme);
    }
    final style = values['pieceStyle'];
    if (style is String && style.isNotEmpty) {
      await _p.setString(_kPieceStyle, style);
    }
    final dark = values['darkMode'];
    if (dark is bool) await _p.setBool(_kDarkMode, dark);
    final appColor = values['appColorId'];
    if (appColor is String && appColor.isNotEmpty) {
      await _p.setString(_kAppColorId, appColor);
    }
  }

  /// Valori da inviare al cloud.
  Map<String, dynamic> toCloudMap(
      {required String username,
      required String email,
      required bool isAdmin}) {
    return {
      'username': username,
      'email': email,
      'isAdmin': isAdmin,
      'role': isAdmin ? 'admin' : 'player',
      'boardThemeId': boardThemeId,
      'pieceStyle': pieceStyle.name,
      'darkMode': darkMode,
      'appColorId': appColorId,
      'gamesPlayed': gamesPlayed,
      'gamesWon': gamesWon,
      'playMinutes': playMinutes,
      'classicGames': classicGames,
      'scacchioGames': scacchioGames,
      'multiGames': multiGames,
      'classicWins': _p.getInt(_kClassicWins) ?? 0,
      'scacchioWins': _p.getInt(_kScacchioWins) ?? 0,
      'multiWins': _p.getInt(_kMultiWins) ?? 0,
      'unlockedThemes': {
        for (final t in unlockedThemes()) t.id: true,
      },
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    };
  }
}
