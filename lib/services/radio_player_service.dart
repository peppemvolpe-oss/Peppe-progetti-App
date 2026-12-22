import 'dart:async';

import 'package:audio_service/audio_service.dart' show AudioService;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_locale.dart';

/// Player radio condiviso: resta vivo anche fuori dalla Home,
/// in background e a schermo spento.
class RadioPlayerService {
  RadioPlayerService._() {
    if (!kIsWeb) {
      _channel.setMethodCallHandler(_onNativeCall);
      // Se il servizio del plugin non riesce a partire, l'errore
      // arriva qui invece di sparire in silenzio: lo registriamo e
      // accendiamo il servizio di riserva, così notifica e ascolto
      // a schermo spento funzionano comunque.
      AudioService.asyncError.listen((error) {
        debugPrint('Fox Radio: servizio audio non partito: $error');
        _pluginServiceFailed = true;
        if (player.playing) {
          unawaited(_startFallbackService());
        }
      });
    }
  }

  static final RadioPlayerService instance = RadioPlayerService._();
  static const _streamUrl = 'https://eu1.playnhost.com:8443/25948/stream';
  static const _channel = MethodChannel('peppe_progetti/updater');

  final AudioPlayer player = AudioPlayer();
  bool _needsReload = true;
  bool _pluginServiceFailed = false;
  bool _fallbackActive = false;
  String? _lastTrack;
  double _volume = 1;
  double get volume => _volume;
  bool _volumeLoaded = false;

  Future<double> loadVolume() async {
    if (!_volumeLoaded) {
      final prefs = await SharedPreferences.getInstance();
      _volume = (prefs.getDouble('radio_volume') ?? 1).clamp(0, 1);
      await player.setVolume(_volume);
      _volumeLoaded = true;
    }
    return _volume;
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0, 1);
    await player.setVolume(_volume);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('radio_volume', _volume);
  }

  Future<void> toggle({String? track}) async {
    if (player.playing) {
      await _stop();
      return;
    }

    _lastTrack = track;
    await loadVolume();
    await _requestNotificationPermission();
    if (_needsReload) {
      await player.setAudioSource(
        AudioSource.uri(
          Uri.parse(_streamUrl),
          tag: MediaItem(
            id: _streamUrl,
            title: 'Fox Radio',
            album: "Fox'n Games",
            artist: (track == null || track.isEmpty)
                ? tr('Storie, musica e gente vera')
                : track,
            displayTitle: 'Fox Radio',
            displaySubtitle: tr('Storie, musica e gente vera'),
          ),
        ),
      );
      _needsReload = false;
    }
    await player.play();
    if (_pluginServiceFailed) {
      await _startFallbackService();
    }
  }

  /// Stop, non pausa: la connessione allo stream si chiude davvero,
  /// così Icecast smette di contarci tra gli ascoltatori. Con la
  /// sola pausa la connessione restava aperta e alla ripresa se ne
  /// apriva una seconda: un ascoltatore contato doppio.
  Future<void> _stop() async {
    await player.stop();
    _needsReload = true;
    await _stopFallbackService();
  }

  Future<dynamic> _onNativeCall(MethodCall call) async {
    // Pausa toccata nella notifica del servizio di riserva.
    if (call.method == 'radioPause' && player.playing) {
      _fallbackActive = false;
      await player.stop();
      _needsReload = true;
    }
    return null;
  }

  Future<void> _startFallbackService() async {
    if (kIsWeb || _fallbackActive) return;
    _fallbackActive = true;
    try {
      await _channel.invokeMethod<bool>('startRadioForeground', {
        'title': 'Fox Radio',
        'text': (_lastTrack == null || _lastTrack!.isEmpty)
            ? tr('Storie, musica e gente vera')
            : _lastTrack,
      });
    } catch (error) {
      _fallbackActive = false;
      debugPrint('Fox Radio: servizio di riserva non partito: $error');
    }
  }

  Future<void> _stopFallbackService() async {
    if (kIsWeb || !_fallbackActive) return;
    _fallbackActive = false;
    try {
      await _channel.invokeMethod<bool>('stopRadioForeground');
    } catch (error) {
      debugPrint('Fox Radio: servizio di riserva non fermato: $error');
    }
  }

  Future<void> _requestNotificationPermission() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('requestNotifications');
    } catch (error) {
      // Senza permesso la radio suona comunque; possono mancare
      // solo notifica e controlli a schermo spento.
      debugPrint('Fox Radio: permesso notifiche non richiesto: $error');
    }
  }
}
