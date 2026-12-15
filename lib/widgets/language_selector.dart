import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';

/// Scelta della lingua dell'interfaccia: Italiano / English.
///
/// I nomi delle lingue restano nella loro lingua, come si usa di
/// solito nei selettori. Il cambio è immediato e la scelta si salva.
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({super.key});

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    AppLocale.watch(context);
    return ValueListenableBuilder<String>(
      valueListenable: AppLocale.code,
      builder: (context, language, _) {
        return SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: AppLocale.italian, label: Text('Italiano')),
            ButtonSegment(value: AppLocale.english, label: Text('English')),
          ],
          selected: {language},
          onSelectionChanged: (values) => AppLocale.setLanguage(values.first),
        );
      },
    );
  }
}
