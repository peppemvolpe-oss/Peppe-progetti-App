import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale.dart';
import '../screens/radio_project_screen.dart';
import '../services/radio_player_service.dart';
import 'radio_logo.dart';

/// Sezione Radio in Home: Fox Radio in onda dentro l'app.
class RadioCard extends StatefulWidget {
  const RadioCard({super.key, this.showProjectButton = true});
  final bool showProjectButton;

  @override
  State<RadioCard> createState() => _RadioCardState();
}

class _RadioCardState extends State<RadioCard> {
  static const _statusUrl =
      'https://eu1.playnhost.com:8443/25948/status-json.xsl';
  static const _siteUrl = 'https://peppemvolpe-oss.github.io/Fox-Radio/';

  AudioPlayer get _player => RadioPlayerService.instance.player;
  Timer? _timer;
  bool _busy = false;
  bool _refreshing = false;
  String? _track;
  int? _listeners;
  double _volume = 1;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    RadioPlayerService.instance.loadVolume().then((v) {
      if (mounted) setState(() => _volume = v);
    });
    _timer =
        Timer.periodic(const Duration(seconds: 2), (_) => _refreshStatus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    // Il player è condiviso e non si chiude uscendo dalla Home:
    // la radio continua in background e a schermo spento.
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final response = await http
          .get(Uri.parse(_statusUrl))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final source =
          (data['icestats'] as Map<String, dynamic>?)?['source'];
      final map = source is List
          ? (source.isEmpty ? null : source.first)
          : source;
      if (map is! Map || !mounted) return;
      setState(() {
        _track = map['title']?.toString();
        _listeners = (map['listeners'] as num?)?.toInt();
      });
    } catch (_) {
      // Senza metadati la radio resta ascoltatile.
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await RadioPlayerService.instance.toggle(track: _track);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Radio non raggiungibile, riprova.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Fascia oraria corrente, ora di Roma (CET/CEST).
  String _slot() {
    final nowUtc = DateTime.now().toUtc();
    final year = nowUtc.year;
    DateTime lastSunday(int month) {
      var day = DateTime.utc(year, month + 1, 0);
      while (day.weekday != DateTime.sunday) {
        day = day.subtract(const Duration(days: 1));
      }
      return DateTime.utc(year, month, day.day, 1);
    }

    final summer =
        nowUtc.isAfter(lastSunday(3)) && nowUtc.isBefore(lastSunday(10));
    final rome = nowUtc.add(Duration(hours: summer ? 2 : 1));
    final hour = rome.hour;
    final minute = rome.minute;
    if (hour >= 6 && hour < 10) return tr('Mattina · Jazz e Blues');
    if (hour >= 10 && hour < 18) return tr('Pomeriggio · Funk, Reggae e Dub');
    if (hour >= 18 && (hour < 19 || (hour == 19 && minute < 30))) {
      return tr('Solo Peppe · Le mie canzoni');
    }
    if (hour >= 19 && hour < 23) {
      return tr('Trap Dark · Trap e Phonk');
    }
    return tr('Notte · Rock e Metal');
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Card(
      color: const Color(0xFF101A33),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    base64Decode(radioLogoBase64),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Radio'),
                          style: const TextStyle(
                              color: Color(0xFFF2B544),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2)),
                      const Text('Fox Radio',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold)),
                      Text(tr('Storie, musica e gente vera'),
                          style: const TextStyle(color: Color(0xFFF3EAD6))),
                    ],
                  ),
                ),
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, snapshot) {
                    final playing = snapshot.data?.playing ?? false;
                    final loading = _busy ||
                        snapshot.data?.processingState ==
                            ProcessingState.loading ||
                        snapshot.data?.processingState ==
                            ProcessingState.buffering;
                    return FilledButton(
                      onPressed: _busy ? null : _toggle,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF97316),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                      ),
                      child: loading && !playing
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white))
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(
                                  playing
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                  size: 24),
                              const SizedBox(width: 6),
                              Text(playing ? tr('Pausa') : tr('Ascolta')),
                            ]),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              _track == null || _track!.isEmpty
                  ? tr('In onda ora')
                  : tr('In onda: {0}').replaceAll('{0}', _track!),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              _listeners == null
                  ? _slot()
                  : '${_slot()} · ${tr('{0} in ascolto').replaceAll('{0}', '$_listeners')}',
              style: const TextStyle(color: Color(0xFFC9D2E8)),
            ),
            const SizedBox(height: 6),
            Text(
              tr('Suona anche in background e a schermo spento.'),
              style: const TextStyle(color: Color(0xFFC9D2E8), fontSize: 13),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  tooltip: tr('Silenzia'),
                  onPressed: () async {
                    await RadioPlayerService.instance.setVolume(0);
                    if (mounted) setState(() => _volume = 0);
                  },
                  icon: const Icon(Icons.volume_off, color: Colors.white),
                ),
                Expanded(
                  child: Semantics(
                    label: tr('Volume radio'),
                    value: '${(_volume * 100).round()}%',
                    child: Slider(
                      value: _volume,
                      min: 0,
                      max: 1,
                      divisions: 20,
                      label: '${(_volume * 100).round()}%',
                      activeColor: const Color(0xFFF97316),
                      onChanged: (v) {
                        setState(() => _volume = v);
                        RadioPlayerService.instance.setVolume(v);
                      },
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Volume massimo'),
                  onPressed: () async {
                    await RadioPlayerService.instance.setVolume(1);
                    if (mounted) setState(() => _volume = 1);
                  },
                  icon: const Icon(Icons.volume_up, color: Colors.white),
                ),
                SizedBox(
                  width: 44,
                  child: Text('${(_volume * 100).round()}%',
                      style: const TextStyle(color: Colors.white)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              if (widget.showProjectButton)
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const RadioProjectScreen()),
                  ),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF2B544),
                      foregroundColor: const Color(0xFF101A33)),
                  icon: const Icon(Icons.radio, size: 18),
                  label: Text(tr('Scopri il progetto radio')),
                ),
              OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(_siteUrl),
                  mode: LaunchMode.externalApplication),
              style:
                  OutlinedButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(tr('Apri il sito della radio')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
