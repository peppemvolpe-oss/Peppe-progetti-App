import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale.dart';
import '../widgets/radio_card.dart';

/// Sezione dedicata al progetto radio Titoli di Coda.
class RadioProjectScreen extends StatelessWidget {
  const RadioProjectScreen({super.key});

  static const _siteUrl = 'https://peppemvolpe-oss.github.io/Fox-Radio/';

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Titoli di Coda')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(tr('La mia radio online'),
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            tr('Titoli di Coda è la radio online che ho creato a Grotte, in Sicilia: suona tutto il giorno, tutti i giorni, con musica per lo più strumentale divisa in fasce orarie. Storie, musica e gente vera.'),
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 18),
          const RadioCard(showProjectButton: false),
          const SizedBox(height: 22),
          _title(context, tr('Le fasce orarie')),
          _slot('06:00 – 10:00', tr('Mattina · Jazz e Blues')),
          _slot('10:00 – 15:00', tr('Pomeriggio · Funk, Reggae e Dub')),
          _slot('15:00 – 19:00', tr('Tramonto · Giapponese e Classica')),
          _slot('19:00 – 23:00', tr('Sera · Hip Hop, Rap e Drum and Bass')),
          _slot('23:00 – 06:00', tr('Notte · Rock e Metal')),
          const SizedBox(height: 18),
          _title(context, tr('In auto e in background')),
          Text(
            tr('La radio suona anche in auto, collegando il telefono alla macchina, e continua in background e a schermo spento: premi play, metti il telefono in tasca e ascolta.'),
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 18),
          _title(context, tr('Il podcast La Tana')),
          Text(
            tr('Dentro Titoli di Coda c’è anche La Tana, il podcast di storie, paese, giovani, giochi e gente vera. Le nuove puntate arrivano sul sito della radio.'),
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 22),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(
              onPressed: () => launchUrl(Uri.parse(_siteUrl),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new),
              label: Text(tr('Apri il sito della radio')),
            ),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                  Uri.parse('mailto:peppevolpe@outlook.com')),
              icon: const Icon(Icons.mail_outline),
              label: Text(tr('Scrivimi')),
            ),
          ]),
          const SizedBox(height: 12),
          const Text('peppevolpe@outlook.com'),
        ],
      ),
    );
  }

  Widget _title(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );

  Widget _slot(String time, String label) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.schedule),
        title: Text(label),
        subtitle: Text(time),
      );
}
