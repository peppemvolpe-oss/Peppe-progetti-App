import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../l10n/app_locale.dart';

/// Player radio condiviso: resta vivo anche fuori dalla Home,
/// in background e a schermo spento.
class RadioPlayerService {
  RadioPlayerService._();

  static final RadioPlayerService instance = RadioPlayerService._();
  static const _streamUrl = 'https://eu1.playnhost.com:8443/25948/stream';
  static const _channel = MethodChannel('peppe_progetti/updater');

  final AudioPlayer player = AudioPlayer();
  bool _needsReload = true;

  Future<void> toggle({String? track}) async {
    if (player.playing) {
      await player.pause();
      // Alla ripresa si ricarica lo stream: si torna subito in diretta
      // e la notifica mostra il brano corrente.
      _needsReload = true;
      return;
    }

    await _requestNotificationPermission();
    if (_needsReload) {
      await player.setAudioSource(
        AudioSource.uri(
          Uri.parse(_streamUrl),
          tag: MediaItem(
            id: _streamUrl,
            title: 'Titoli di Coda',
            album: "Fox'n Games",
            artist: (track == null || track.isEmpty)
                ? tr('Storie, musica e gente vera')
                : track,
            displayTitle: 'Titoli di Coda',
            displaySubtitle: tr('Storie, musica e gente vera'),
          ),
        ),
      );
      _needsReload = false;
    }
    await player.play();
  }

  Future<void> _requestNotificationPermission() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('requestNotifications');
    } catch (_) {
      // Senza permesso la radio suona comunque; possono mancare
      // solo notifica e controlli a schermo spento.
    }
  }
}
