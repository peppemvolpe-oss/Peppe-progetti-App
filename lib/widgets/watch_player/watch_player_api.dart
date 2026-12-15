import 'package:flutter/widgets.dart';

/// Messaggi dal player alla stanza, uguali su Android e web:
/// `{type: ready|error|state|tick, state, position, duration}`.
typedef WatchPlayerMessageHandler = void Function(Map<String, dynamic> data);

/// Player YouTube delle Stanze video, indipendente dalla
/// piattaforma: su Android è una WebView con la pagina locale
/// del player, su web un iframe YouTube incorporato nella
/// pagina. La sincronizzazione (stato remoto, play/pausa,
/// seek, deriva) resta nella schermata e non cambia.
abstract class WatchPlayerController {
  void loadVideo(String videoId, double startSec, bool autoplay);
  void playAt(double startSec);
  void pauseAt(double startSec);
  void justPlay();
  void justPause();
  void seekTo(double seconds);

  /// Ultimo snapshot (posizione, durata, stato) in forma grezza,
  /// da passare a `decodePlayerSnapshot`.
  Future<Object?> snapshotRaw();

  Widget buildView();
  void dispose();
}

/// Il player deve restare dentro l'app: nel frame principale sono
/// consentite solo la pagina locale del player e le pagine embed
/// di YouTube. Link a watch, youtu.be o altri siti (per esempio
/// toccando titolo o logo YouTube) vengono bloccati. I frame
/// secondari (iframe del player e sue risorse) passano.
bool isAllowedPlayerNavigation(Uri url, {required bool isMainFrame}) {
  if (!isMainFrame) return true;
  if (url.scheme == 'about' || url.scheme == 'data' || url.scheme == 'blob') {
    return true;
  }
  final host = url.host.toLowerCase();
  final isYouTube = host == 'youtube.com' ||
      host == 'www.youtube.com' ||
      host == 'm.youtube.com' ||
      host == 'youtube-nocookie.com' ||
      host == 'www.youtube-nocookie.com';
  if (isYouTube) {
    return url.path.startsWith('/embed/') || url.path == '/iframe_api';
  }
  return false;
}
