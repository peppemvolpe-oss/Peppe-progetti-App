import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_translations_en.dart';

/// Lingua dell'interfaccia: italiano o inglese.
///
/// La scelta si salva sul dispositivo. Senza una scelta salvata si
/// usa la lingua del dispositivo se è italiano o inglese, altrimenti
/// l'italiano. Il cambio è immediato: [AppLocaleScope] avvisa le
/// schermate che lo ascoltano con [AppLocale.watch] e i testi si
/// ridisegnano nella nuova lingua senza riavviare l'app.
class AppLocale {
  AppLocale._();

  static const String italian = 'it';
  static const String english = 'en';
  static const String _preferenceKey = 'app_language';

  /// Codice lingua corrente ('it' o 'en'). Parte dall'italiano:
  /// [init] lo allinea a scelta salvata o lingua del dispositivo
  /// prima che l'app parta.
  static final ValueNotifier<String> code = ValueNotifier<String>(italian);

  static bool _initialized = false;

  static String get current => code.value;

  static bool get isEnglish => code.value == english;

  /// Lingua da usare senza una scelta salvata: quella del
  /// dispositivo se è italiano o inglese, altrimenti italiano.
  static String resolveDefaultLanguage(String? deviceLanguageCode) {
    return deviceLanguageCode == english ? english : italian;
  }

  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    String? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getString(_preferenceKey);
    } catch (_) {
      saved = null;
    }
    if (saved == italian || saved == english) {
      code.value = saved!;
      return;
    }
    String? device;
    try {
      device = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    } catch (_) {
      device = null;
    }
    code.value = resolveDefaultLanguage(device);
  }

  /// Cambia lingua subito e salva la scelta sul dispositivo.
  static Future<void> setLanguage(String language) async {
    if (language != italian && language != english) return;
    code.value = language;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_preferenceKey, language);
    } catch (_) {
      // Se il salvataggio non riesce, la lingua resta cambiata
      // per questa apertura dell'app.
    }
  }

  /// Da chiamare all'inizio di ogni `build`: registra la schermata
  /// o il widget tra quelli da ridisegnare al cambio lingua.
  static void watch(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<_AppLocaleScope>();
  }

  @visibleForTesting
  static void resetForTest([String language = italian]) {
    _initialized = false;
    code.value = language;
  }
}

/// Traduce un testo dell'interfaccia scritto in italiano.
///
/// In italiano restituisce il testo così com'è. In inglese cerca la
/// traduzione esatta, poi i modelli con valori inseriti (`{0}`...);
/// se non trova niente restituisce il testo originale, così un
/// testo nuovo non rompe mai l'app.
String tr(String italianText) {
  if (!AppLocale.isEnglish) return italianText;
  final exact = englishTranslations[italianText];
  if (exact != null) return exact;
  for (final pattern in _patterns) {
    final translated = pattern.apply(italianText);
    if (translated != null) return translated;
  }
  return italianText;
}

class _TranslationPattern {
  _TranslationPattern(this.template, this.translation)
      : regex = _compile(template),
        longestLiteral = _longestLiteral(template);

  final String template;
  final String translation;
  final RegExp regex;

  /// Pezzo di testo più lungo del modello: se non è contenuto nel
  /// testo da tradurre, il modello non può corrispondere.
  final String longestLiteral;

  static final RegExp _placeholder = RegExp(r'\{(\d+)\}');

  static RegExp _compile(String template) {
    final buffer = StringBuffer('^');
    var last = 0;
    for (final match in _placeholder.allMatches(template)) {
      buffer.write(RegExp.escape(template.substring(last, match.start)));
      buffer.write('(.+?)');
      last = match.end;
    }
    buffer.write(RegExp.escape(template.substring(last)));
    buffer.write(r'$');
    return RegExp(buffer.toString(), dotAll: true);
  }

  static String _longestLiteral(String template) {
    var longest = '';
    for (final part in template.split(_placeholder)) {
      if (part.length > longest.length) longest = part;
    }
    return longest;
  }

  String? apply(String text) {
    if (longestLiteral.isNotEmpty && !text.contains(longestLiteral)) {
      return null;
    }
    final match = regex.firstMatch(text);
    if (match == null) return null;
    return translation.replaceAllMapped(_placeholder, (placeholder) {
      final index = int.parse(placeholder.group(1)!);
      return match.group(index + 1) ?? '';
    });
  }
}

/// Modelli con valori inseriti, dai più specifici ai più generici.
final List<_TranslationPattern> _patterns = [
  for (final entry in englishTranslations.entries)
    if (entry.key.contains('{')) _TranslationPattern(entry.key, entry.value),
]..sort((a, b) => b.template.length.compareTo(a.template.length));

/// Avvolge l'app e avvisa le schermate quando la lingua cambia.
class AppLocaleScope extends StatelessWidget {
  const AppLocaleScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLocale.code,
      builder: (context, language, _) =>
          _AppLocaleScope(language: language, child: child),
    );
  }
}

class _AppLocaleScope extends InheritedWidget {
  const _AppLocaleScope({required this.language, required super.child});

  final String language;

  @override
  bool updateShouldNotify(_AppLocaleScope oldWidget) =>
      language != oldWidget.language;
}
