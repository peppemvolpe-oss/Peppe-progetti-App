import 'package:flutter/material.dart';

import 'watch_player_api.dart';
import '../../l10n/app_locale.dart';

/// Piattaforme senza WebView né iframe (non Android, non web):
/// la stanza resta usabile (chat, playlist, persone), il video
/// si guarda dall'app Android o dalla versione web.
WatchPlayerController createWatchPlayerController({
  required WatchPlayerMessageHandler onMessage,
}) {
  return _StubWatchPlayerController(onMessage);
}

class _StubWatchPlayerController implements WatchPlayerController {
  _StubWatchPlayerController(this._onMessage) {
    // Pronto subito: la stanza può applicare lo stato remoto,
    // qui semplicemente non si vede né si sente nulla.
    Future<void>.microtask(() => _onMessage({'type': 'ready'}));
  }

  final WatchPlayerMessageHandler _onMessage;

  @override
  void loadVideo(String videoId, double startSec, bool autoplay) {}

  @override
  void playAt(double startSec) {}

  @override
  void pauseAt(double startSec) {}

  @override
  void justPlay() {}

  @override
  void justPause() {}

  @override
  void seekTo(double seconds) {}

  @override
  Future<Object?> snapshotRaw() async =>
      {'position': 0, 'duration': 0, 'state': -1};

  @override
  Widget buildView() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          tr('Stanze video disponibili nell\'app Android '
              'e nella versione web.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  @override
  void dispose() {}
}
