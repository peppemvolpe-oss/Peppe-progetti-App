import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'watch_player_api.dart';

/// Player web: iframe YouTube (embed con enablejsapi) dentro
/// la pagina, comandato via postMessage con lo stesso protocollo
/// dell'IFrame API: comandi `command` verso l'iframe, eventi
/// `onReady`/`onStateChange`/`infoDelivery`/`onError` in arrivo.
/// La sincronizzazione con gli altri resta quella della stanza.
///
/// Limite dei browser: l'autoplay con audio può essere bloccato
/// (soprattutto Safari su iPhone) finché l'utente non tocca il
/// video stesso; in quel caso parte dal tocco sul player e la
/// stanza lo riallinea.
WatchPlayerController createWatchPlayerController({
  required WatchPlayerMessageHandler onMessage,
}) {
  return _WebWatchPlayerController(onMessage);
}

class _WebWatchPlayerController implements WatchPlayerController {
  _WebWatchPlayerController(this._onMessage) {
    _viewType = 'fox-watch-player-${_nextViewId++}';
    _element = web.HTMLDivElement()
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.backgroundColor = '#000';
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _element,
    );
    _messageHandler = _onWindowMessage.toJS;
    web.window.addEventListener('message', _messageHandler);
    // Pronto subito: l'iframe nasce al primo video. La stanza
    // può così applicare lo stato remoto senza aspettare.
    scheduleMicrotask(() {
      if (!_disposed) _onMessage({'type': 'ready'});
    });
  }

  static int _nextViewId = 0;
  static const _youTubeOrigins = {
    'https://www.youtube.com',
    'https://www.youtube-nocookie.com',
  };

  final WatchPlayerMessageHandler _onMessage;
  late final String _viewType;
  late final web.HTMLDivElement _element;
  late final JSFunction _messageHandler;

  web.HTMLIFrameElement? _iframe;
  bool _iframeReady = false;
  bool _disposed = false;
  Timer? _listeningTimer;
  final List<Map<String, Object?>> _pendingCommands = [];

  int _lastTickForwardedMs = 0;
  double _position = 0;
  double _duration = 0;
  int _state = -1;

  @override
  void loadVideo(String videoId, double startSec, bool autoplay) {
    if (_iframe == null) {
      _createIframe(videoId, startSec, autoplay);
      return;
    }
    _command(autoplay ? 'loadVideoById' : 'cueVideoById', [
      {'videoId': videoId, 'startSeconds': startSec},
    ]);
  }

  void _createIframe(String videoId, double startSec, bool autoplay) {
    final origin = web.window.location.origin;
    final params = <String, String>{
      'enablejsapi': '1',
      'controls': '0',
      'rel': '0',
      'playsinline': '1',
      'fs': '1',
      'autoplay': autoplay ? '1' : '0',
      'start': '${startSec.floor()}',
      if (origin.isNotEmpty && origin != 'null') 'origin': origin,
    };
    final src = Uri.https(
      'www.youtube-nocookie.com',
      '/embed/$videoId',
      params,
    ).toString();
    final iframe = web.HTMLIFrameElement()
      ..src = src
      ..allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen'
      ..allowFullscreen = true
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.border = '0'
      ..style.display = 'block';
    iframe.setAttribute('title', 'Video YouTube');
    _iframe = iframe;
    _element.appendChild(iframe);
    _startListeningHandshake();
  }

  /// Il protocollo postMessage di YouTube richiede che la
  /// pagina padre annunci `listening` prima che il player
  /// invii `onReady` e gli aggiornamenti di stato/posizione.
  /// L'iframe può non essere ancora caricato al primo invio,
  /// quindi si ripete finché il player risponde.
  void _startListeningHandshake() {
    _listeningTimer?.cancel();
    _sendListening();
    _listeningTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) {
        if (_disposed || _iframeReady) {
          _listeningTimer?.cancel();
          _listeningTimer = null;
          return;
        }
        _sendListening();
      },
    );
  }

  void _sendListening() {
    _post({'event': 'listening', 'id': _viewType, 'channel': 'widget'});
  }

  @override
  void playAt(double startSec) {
    _command('seekTo', [startSec, true]);
    _command('playVideo', const []);
  }

  @override
  void pauseAt(double startSec) {
    _command('seekTo', [startSec, true]);
    _command('pauseVideo', const []);
  }

  @override
  void justPlay() => _command('playVideo', const []);

  @override
  void justPause() => _command('pauseVideo', const []);

  @override
  void seekTo(double seconds) => _command('seekTo', [seconds, true]);

  void _command(String func, List<Object?> args) {
    final message = <String, Object?>{
      'event': 'command',
      'func': func,
      'args': args,
    };
    if (_iframe == null || !_iframeReady) {
      _pendingCommands.add(message);
      return;
    }
    _post(message);
  }

  void _post(Map<String, Object?> message) {
    final target = _iframe?.contentWindow;
    if (target == null) return;
    target.postMessage(
        jsonEncode(message).toJS, 'https://www.youtube-nocookie.com'.toJS);
  }

  void _onWindowMessage(web.Event event) {
    if (_disposed || event is! web.MessageEvent) return;
    if (!_youTubeOrigins.contains(event.origin)) return;
    final data = _decodeData(event.data);
    if (data == null) return;
    switch (data['event']) {
      case 'onReady':
        _iframeReady = true;
        _listeningTimer?.cancel();
        _listeningTimer = null;
        final queued = List.of(_pendingCommands);
        _pendingCommands.clear();
        queued.forEach(_post);
        _onMessage({'type': 'ready'});
        break;
      case 'onStateChange':
        final state = (data['info'] as num?)?.toInt();
        if (state != null) _state = state;
        _onMessage({
          'type': 'state',
          'state': _state,
          'position': _position,
          'duration': _duration,
        });
        break;
      case 'infoDelivery':
      case 'initialDelivery':
        final info = data['info'];
        if (info is Map) {
          final position = (info['currentTime'] as num?)?.toDouble();
          if (position != null) _position = position;
          final duration = (info['duration'] as num?)?.toDouble();
          if (duration != null && duration > 0) _duration = duration;
          final state = (info['playerState'] as num?)?.toInt();
          if (state != null) _state = state;
          // Come su Android: tick alla stanza al massimo
          // due volte al secondo, niente ridisegni continui.
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (data['event'] == 'infoDelivery' &&
              nowMs - _lastTickForwardedMs >= 500) {
            _lastTickForwardedMs = nowMs;
            _onMessage({
              'type': 'tick',
              'state': _state,
              'position': _position,
              'duration': _duration,
            });
          }
        }
        break;
      case 'onError':
        _onMessage({'type': 'error', 'code': data['info']});
        break;
    }
  }

  Map<String, dynamic>? _decodeData(JSAny? raw) {
    if (raw == null) return null;
    try {
      final value = raw.dartify();
      if (value is String) {
        final decoded = jsonDecode(value);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
        return null;
      }
      if (value is Map) {
        return value.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<Object?> snapshotRaw() async => {
        'position': _position,
        'duration': _duration,
        'state': _state,
      };

  @override
  Widget buildView() => HtmlElementView(viewType: _viewType);

  @override
  void dispose() {
    _disposed = true;
    _listeningTimer?.cancel();
    web.window.removeEventListener('message', _messageHandler);
    // Ferma audio e video uscendo dalla stanza.
    _iframe?.src = 'about:blank';
    _iframe?.remove();
    _iframe = null;
  }
}
