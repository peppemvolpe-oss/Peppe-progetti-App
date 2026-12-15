/// Player delle Stanze video per piattaforma: WebView su
/// Android (dart:io), iframe YouTube su web, segnaposto altrove.
export 'watch_player_api.dart';
export 'watch_player_stub.dart'
    if (dart.library.io) 'watch_player_io.dart'
    if (dart.library.js_interop) 'watch_player_web.dart';
