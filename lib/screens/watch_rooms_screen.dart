import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../services/auth_service.dart';
import '../services/presence_service.dart';
import '../services/public_profile_service.dart';
import '../services/watch_room_service.dart';
import '../services/youtube_search_service.dart';
import '../widgets/online_access_card.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/user_profile_sheet.dart';

const _fox = Color(0xFFC2571B);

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

/// Decodifica lo snapshot del player (posizione, durata, stato).
///
/// Su Android `runJavaScriptReturningResult` restituisce le
/// stringhe come JSON tra virgolette: se la funzione JS ritorna
/// a sua volta una stringa JSON, il risultato arriva doppiamente
/// codificato (`"{\"position\":12,...}"`) e una sola
/// `jsonDecode` dà una String, non una Map. Qui si decodifica
/// finché serve, così tempo e slider si aggiornano davvero.
Map<String, dynamic>? decodePlayerSnapshot(Object? result) {
  Object? value = result;
  for (var i = 0; i < 3 && value is String; i++) {
    try {
      value = jsonDecode(value);
    } catch (_) {
      return null;
    }
  }
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), v));
  }
  return null;
}

/// Stato YouTube (1 play, 2 pausa, 0 fine) da trasmettere agli
/// altri quando l'utente tocca il player, o null se non va
/// trasmesso: stato non rilevante, già uguale a quello remoto,
/// o appena trasmesso da qui (niente loop).
WatchPlayerState? stateToPropagate(
  int? ytState, {
  required WatchPlayerState remoteState,
  required WatchPlayerState? lastSentState,
  required int msSinceLastSent,
}) {
  final WatchPlayerState? next = switch (ytState) {
    1 => WatchPlayerState.playing,
    2 => WatchPlayerState.paused,
    0 => WatchPlayerState.ended,
    _ => null,
  };
  if (next == null || next == remoteState) return null;
  if (lastSentState == next && msSinceLastSent < 2000) return null;
  return next;
}

/// Stanze video: crea una stanza, condividi il codice con gli
/// amici ed entrate tutti a guardare lo stesso video YouTube
/// con player sincronizzato. Solo per chi ha fatto l'accesso.
class WatchRoomsScreen extends StatefulWidget {
  const WatchRoomsScreen({super.key});

  @override
  State<WatchRoomsScreen> createState() => _WatchRoomsScreenState();
}

class _WatchRoomsScreenState extends State<WatchRoomsScreen> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _create() async {
    setState(() => _creating = true);
    final code =
        await WatchRoomService.instance.createRoom(_nameController.text);
    if (!mounted) return;
    setState(() => _creating = false);
    if (code == null) {
      _snack('Stanza non creata: servizio non disponibile, riprova.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WatchRoomScreen(code: code)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _join() async {
    final code = WatchRoomService.normalizeCode(_codeController.text);
    if (code == null) {
      _snack('Codice non valido: servono 6 lettere o numeri.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WatchRoomScreen(code: code)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = WatchRoomService.instance.available;
    return Scaffold(
      appBar: AppBar(title: const Text('Stanze video')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Guardate un video insieme, sincronizzati',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Crea una stanza, condividi il codice nella chat con '
            'gli amici: entrate tutti e il video parte, si ferma '
            'e avanza insieme per tutti.',
          ),
          const SizedBox(height: 16),
          if (!loggedIn)
            OnlineAccessCard(onChanged: () => setState(() {}))
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Crea una stanza',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameController,
                      maxLength: 60,
                      decoration: const InputDecoration(
                        labelText: 'Nome della stanza (facoltativo)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _creating ? null : _create,
                      icon: const Icon(Icons.meeting_room),
                      label:
                          Text(_creating ? 'Creo la stanza…' : 'Crea stanza'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Entra in una stanza',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'Codice stanza',
                        hintText: 'Es. K7QX2M',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _join(),
                    ),
                    FilledButton.icon(
                      onPressed: _join,
                      icon: const Icon(Icons.login),
                      label: const Text('Entra'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dentro una stanza video: player sincronizzato, partecipanti,
/// chat interna e condivisione del codice.
class WatchRoomScreen extends StatefulWidget {
  const WatchRoomScreen({super.key, required this.code});

  final String code;

  @override
  State<WatchRoomScreen> createState() => _WatchRoomScreenState();
}

class _WatchRoomScreenState extends State<WatchRoomScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _chatController = TextEditingController();
  final _videoController = TextEditingController();
  final _searchController = TextEditingController();

  /// Ricerca video: risultati correnti e stato. La ricerca parte
  /// solo su invio o pulsante, per non sprecare quota giornaliera.
  List<YouTubeSearchResult> _searchResults = const [];
  bool _searching = false;
  bool _searchFailed = false;
  bool _searchDone = false;
  late final WebViewController _webController;
  Timer? _heartbeat;
  Timer? _poll;
  bool _joined = false;
  bool _playerReady = false;
  bool _playerFailed = false;
  String _loadedVideoId = '';
  String _appliedSignature = '';
  double _localPosition = 0;
  double _duration = 0;
  bool _localPlaying = false;
  double? _seekingTo;

  /// Ultima stanza ricevuta: serve per trasmettere agli altri
  /// play/pausa fatti toccando il player.
  WatchRoom? _lastRoom;

  /// Ultimo stato trasmesso da qui, per non rimandarlo in loop
  /// quando arriva l'evento del player locale.
  WatchPlayerState? _lastSentState;
  int _lastSentAtMs = 0;

  /// Firma dell'ultimo fine-video per cui abbiamo già fatto
  /// partire il prossimo della coda: niente doppioni.
  String _autoAdvancedFor = '';

  Map<String, PublicProfile> _profiles = const {};
  StreamSubscription<Map<String, PublicProfile>>? _profilesSub;

  WatchRoomService get _service => WatchRoomService.instance;
  String get _uid => _service.currentUid;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel(
        'PlayerBridge',
        onMessageReceived: _onPlayerMessage,
      )
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final url = Uri.tryParse(request.url);
          if (url != null &&
              isAllowedPlayerNavigation(url,
                  isMainFrame: request.isMainFrame)) {
            return NavigationDecision.navigate;
          }
          // Niente uscite dal player: titolo, logo o link YouTube
          // non devono portare fuori dall'app.
          return NavigationDecision.prevent;
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) {
            if (mounted) setState(() => _playerFailed = true);
          }
        },
      ))
      ..loadHtmlString(_playerHtml,
          baseUrl: 'https://peppemvolpe-oss.github.io');
    // Il Play toccato nei controlli Flutter non è un gesto
    // utente dentro la WebView: senza questo, Android/YouTube
    // bloccano la riproduzione con audio e il video non parte.
    final platform = _webController.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
    _profilesSub = PublicProfileService.instance.watchProfiles().listen(
      (profiles) {
        if (mounted) setState(() => _profiles = profiles);
      },
      onError: (_) {},
    );
    _enter();
    _heartbeat = Timer.periodic(const Duration(seconds: 30), (_) {
      _service.heartbeat(widget.code);
    });
    _poll = Timer.periodic(const Duration(seconds: 1), (_) => _pollPlayer());
  }

  Future<void> _enter() async {
    final ok = await _service.joinRoom(widget.code);
    if (!mounted) return;
    setState(() => _joined = ok);
    PresenceService.instance.setGame(PresenceGame.watch);
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _poll?.cancel();
    _profilesSub?.cancel();
    _chatController.dispose();
    _videoController.dispose();
    _searchController.dispose();
    _tabs.dispose();
    _service.leaveRoom(widget.code);
    PresenceService.instance.setGame(null);
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------- Player ----------------

  static const String _playerHtml = '''
<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;padding:0;background:#000;height:100%}
#player{width:100%;height:100%}</style></head><body>
<div id="player"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player=null, ready=false, pending=[];
function send(o){ if(window.PlayerBridge) PlayerBridge.postMessage(JSON.stringify(o)); }
function whenReady(fn){ if(ready) fn(); else pending.push(fn); }
function onYouTubeIframeAPIReady(){
  player=new YT.Player('player',{
    width:'100%',height:'100%',
    playerVars:{controls:0,rel:0,playsinline:1,fs:1,
      origin:'https://peppemvolpe-oss.github.io'},
    events:{
      onReady:function(){ ready=true; send({type:'ready'});
        var queued=pending; pending=[];
        queued.forEach(function(fn){ fn(); });
        setInterval(tick,500); },
      onStateChange:function(e){
        send({type:'state',state:e.data,
          position:player.getCurrentTime?player.getCurrentTime():0,
          duration:player.getDuration?player.getDuration()||0:0});
      },
      onError:function(e){ send({type:'error',code:e.data}); }
    }});
}
function loadVideo(id,start,autoplay){
  whenReady(function(){
    if(autoplay){ player.loadVideoById({videoId:id,startSeconds:start}); }
    else { player.cueVideoById({videoId:id,startSeconds:start}); }
  });
}
function playAt(start){ whenReady(function(){ player.seekTo(start,true); player.playVideo(); }); }
function pauseAt(start){ whenReady(function(){ player.seekTo(start,true); player.pauseVideo(); }); }
function justPlay(){ whenReady(function(){ player.playVideo(); }); }
function justPause(){ whenReady(function(){ player.pauseVideo(); }); }
function seekTo(s){ whenReady(function(){ player.seekTo(s,true); }); }
function snapshotData(){
  if(!ready||!player.getCurrentTime) return {position:0,duration:0,state:-1};
  return {position:player.getCurrentTime()||0,
    duration:player.getDuration?player.getDuration()||0:0,
    state:player.getPlayerState?player.getPlayerState():-1};
}
function snapshot(){ return JSON.stringify(snapshotData()); }
function tick(){ var d=snapshotData(); d.type='tick'; send(d); }
</script></body></html>''';

  void _onPlayerMessage(JavaScriptMessage message) {
    try {
      final data = jsonDecode(message.message) as Map<String, dynamic>;
      switch (data['type']) {
        case 'ready':
          if (mounted) setState(() => _playerReady = true);
          _appliedSignature = '';
          break;
        case 'error':
          if (mounted) setState(() => _playerFailed = true);
          break;
        case 'state':
        case 'tick':
          // Il player manda posizione e durata due volte al
          // secondo: tempo e slider avanzano durante la visione.
          if (mounted) {
            setState(() {
              _localPlaying = data['state'] == 1;
              final position = (data['position'] as num?)?.toDouble();
              if (position != null) _localPosition = position;
              final duration = (data['duration'] as num?)?.toDouble();
              if (duration != null && duration > 0) _duration = duration;
            });
          }
          if (data['type'] == 'state') {
            _propagateLocalState(data['state'] as int?);
          }
          break;
      }
    } catch (_) {}
  }

  /// Play/pausa fatti toccando il player vanno trasmessi agli
  /// altri come quelli dai controlli custom, se l'utente può
  /// controllare. Niente loop: se lo stato remoto è già quello
  /// locale (per esempio appena applicato da un altro) o lo
  /// abbiamo appena trasmesso noi, non si riscrive nulla.
  void _propagateLocalState(int? ytState) {
    final room = _lastRoom;
    if (room == null || !room.player.hasVideo || !room.canControl(_uid)) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final next = stateToPropagate(
      ytState,
      remoteState: room.player.state,
      lastSentState: _lastSentState,
      msSinceLastSent: now - _lastSentAtMs,
    );
    if (next == null) return;
    _lastSentState = next;
    _lastSentAtMs = now;
    _service.updatePlayer(
      widget.code,
      videoId: room.player.videoId,
      state: next,
      positionSec: _localPosition,
    );
  }

  Future<void> _pollPlayer() async {
    if (!_playerReady) return;
    try {
      final result =
          await _webController.runJavaScriptReturningResult('snapshot()');
      final data = decodePlayerSnapshot(result);
      if (!mounted || data == null) return;
      setState(() {
        _localPosition = (data['position'] as num?)?.toDouble() ?? 0;
        final duration = (data['duration'] as num?)?.toDouble() ?? 0;
        if (duration > 0) _duration = duration;
        _localPlaying = data['state'] == 1;
      });
    } catch (_) {}
  }

  /// Applica lo stato remoto al player locale, con tolleranza:
  /// riallinea solo se lo scarto supera i 2 secondi.
  void _applyRemote(WatchRoom room) {
    if (!_playerReady || !room.player.hasVideo) return;
    final player = room.player;
    final signature =
        '${player.videoId}|${player.state.id}|${player.updatedAt}';
    final now = DateTime.now().millisecondsSinceEpoch;
    final target = player.positionAt(now);

    if (_loadedVideoId != player.videoId) {
      _loadedVideoId = player.videoId;
      _appliedSignature = signature;
      _playerFailed = false;
      final autoplay = player.state == WatchPlayerState.playing;
      _webController.runJavaScript(
          "loadVideo('${player.videoId}', ${target.toStringAsFixed(1)}, $autoplay)");
      return;
    }
    if (_appliedSignature == signature) {
      // Stesso aggiornamento: correggi solo la deriva grossa.
      if (player.state == WatchPlayerState.playing &&
          (_localPosition - target).abs() > 2.5) {
        _webController.runJavaScript('seekTo(${target.toStringAsFixed(1)})');
      }
      return;
    }
    _appliedSignature = signature;
    if (player.updatedByUid == _uid) return;
    switch (player.state) {
      case WatchPlayerState.playing:
        _webController.runJavaScript('playAt(${target.toStringAsFixed(1)})');
        break;
      case WatchPlayerState.paused:
      case WatchPlayerState.ended:
        _webController.runJavaScript('pauseAt(${target.toStringAsFixed(1)})');
        break;
    }
  }

  Future<void> _togglePlay(WatchRoom room) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!room.canControl(_uid)) {
      // Chi non controlla si sincronizza da solo, senza comandare
      // il player degli altri.
      if (_localPlaying) {
        _webController.runJavaScript('justPause()');
      } else {
        final target = room.player.positionAt(now);
        _webController.runJavaScript('playAt(${target.toStringAsFixed(1)})');
      }
      return;
    }
    final next =
        _localPlaying ? WatchPlayerState.paused : WatchPlayerState.playing;
    final position =
        _localPlaying ? _localPosition : room.player.positionAt(now);
    if (next == WatchPlayerState.playing) {
      _webController.runJavaScript('justPlay()');
    } else {
      _webController.runJavaScript('justPause()');
    }
    _lastSentState = next;
    _lastSentAtMs = now;
    await _service.updatePlayer(
      widget.code,
      videoId: room.player.videoId,
      state: next,
      positionSec: position,
    );
  }

  Future<void> _seek(WatchRoom room, double seconds) async {
    _webController.runJavaScript('seekTo(${seconds.toStringAsFixed(1)})');
    if (!room.canControl(_uid)) return;
    await _service.updatePlayer(
      widget.code,
      videoId: room.player.videoId,
      state: _localPlaying ? WatchPlayerState.playing : WatchPlayerState.paused,
      positionSec: seconds,
    );
  }

  String _fmt(double seconds) {
    final s = seconds.round();
    final m = s ~/ 60;
    final rest = (s % 60).toString().padLeft(2, '0');
    return '$m:$rest';
  }

  // ---------------- Azioni stanza ----------------

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack('$label copiato: incollalo nella chat con gli amici.');
  }

  /// Aggiungi video da link: se la stanza è ferma e controlli
  /// il player parte subito, altrimenti va in coda.
  Future<void> _addVideo(WatchRoom room) =>
      _addVideoId(room, _videoController.text, title: '', fromLink: true);

  /// Aggiunge un video (link o risultato di ricerca, col titolo
  /// vero se arriva dalla ricerca): parte subito se la stanza è
  /// ferma e controlli il player, altrimenti va in playlist.
  Future<void> _addVideoId(WatchRoom room, String linkOrId,
      {required String title, bool fromLink = false}) async {
    final roomIdle =
        !room.player.hasVideo || room.player.state == WatchPlayerState.ended;
    if (room.canControl(_uid) && roomIdle) {
      final ok = await _service.playVideoNow(widget.code, linkOrId);
      if (!mounted) return;
      if (ok) {
        if (fromLink) _videoController.clear();
        _snack('Video in riproduzione per tutti.');
      } else {
        _snack('Link non valido o servizio non disponibile.');
      }
      return;
    }
    final ok = await _service.addToQueue(widget.code, linkOrId, title: title);
    if (!mounted) return;
    if (ok) {
      if (fromLink) _videoController.clear();
      _snack('Video aggiunto alla playlist.');
      _tabs.animateTo(1);
    } else {
      _snack('Link non valido o servizio non disponibile.');
    }
  }

  /// Ricerca video YouTube: parte solo su invio o pulsante,
  /// ogni ricerca consuma quota giornaliera.
  Future<void> _searchVideos() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _searchFailed = false;
    });
    final results = await YouTubeSearchService.instance.search(query);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _searchDone = true;
      _searchFailed = results == null;
      _searchResults = results ?? const [];
    });
  }

  /// Tocca un risultato: va in playlist col titolo vero, o parte
  /// subito se controlli e la stanza è ferma.
  Future<void> _pickResult(WatchRoom room, YouTubeSearchResult result) async {
    setState(() {
      _searchResults = const [];
      _searchDone = false;
      _searchController.clear();
    });
    await _addVideoId(room, result.videoId, title: result.title);
  }

  Future<void> _playNow(WatchRoom room) async {
    if (!room.canControl(_uid)) return;
    final ok = await _service.playVideoNow(widget.code, _videoController.text);
    if (!mounted) return;
    if (ok) {
      _videoController.clear();
      _snack('Video in riproduzione per tutti.');
    } else {
      _snack('Link non valido o servizio non disponibile.');
    }
  }

  /// A fine video, chi controlla fa partire il prossimo della
  /// coda una volta sola (guard sulla firma del fine-video).
  void _maybeAutoAdvance(WatchRoom room) {
    if (room.player.state != WatchPlayerState.ended) return;
    final next = room.nextInQueue;
    if (next == null || !room.canControl(_uid)) return;
    final signature =
        '${room.player.videoId}|${room.player.updatedAt}|${next.id}';
    if (_autoAdvancedFor == signature) return;
    _autoAdvancedFor = signature;
    _service.playFromQueue(widget.code, next);
  }

  Future<void> _sendChat() async {
    final ok = await _service.sendChat(widget.code, _chatController.text);
    if (!mounted) return;
    if (ok) {
      _chatController.clear();
    } else {
      _snack('Messaggio non inviato: riprova.');
    }
  }

  Future<void> _closeRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chiudere la stanza?'),
        content: const Text('La stanza si chiude per tutti i partecipanti.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Chiudi stanza'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final ok = await _service.closeRoom(widget.code);
    if (mounted && ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Stanza ${widget.code}')),
      body: StreamBuilder<WatchRoom?>(
        stream: _service.watchRoom(widget.code),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Servizio non disponibile, riprova tra poco.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final room = snapshot.data;
          if (room == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Stanza non trovata: controlla il codice e riprova.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (room.closed) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Il proprietario ha chiuso questa stanza.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _applyRemote(room);
            _maybeAutoAdvance(room);
          });
          return _buildRoom(room);
        },
      ),
    );
  }

  Widget _buildRoom(WatchRoom room) {
    _lastRoom = room;
    final canControl = room.canControl(_uid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(room),
        _buildPlayer(room, canControl),
        if (room.player.hasVideo) _buildControls(room, canControl),
        _buildAddVideo(room, canControl),
        TabBar(
          controller: _tabs,
          tabs: [
            const Tab(text: 'Chat'),
            Tab(text: 'Playlist (${room.queue.length})'),
            Tab(text: 'Persone (${room.participants.length})'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _buildChatTab(room),
              _buildPlaylistTab(room, canControl),
              _buildPeopleTab(room),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(WatchRoom room) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(room.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 20),
                tooltip: 'Copia codice ${room.code}',
                onPressed: () => _copy(room.code, 'Codice'),
              ),
              IconButton(
                icon: const Icon(Icons.link, size: 20),
                tooltip: 'Copia link',
                onPressed: () => _copy(room.shareLink, 'Link'),
              ),
            ],
          ),
          Text(
            'Codice ${room.code} · ${room.participants.length} in stanza · '
            '${room.controllerMode == 'all' ? 'controllano tutti' : 'controlla il proprietario'}',
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 6),
          if (room.participants.isNotEmpty)
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final person in room.participants)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: ProfileAvatar(
                            profile: _profiles[person.uid], radius: 12),
                        label: Text(
                            '${person.uid == room.ownerUid ? '★ ' : ''}${person.nickname}${person.uid == _uid ? ' (Tu)' : ''}'),
                        onPressed: () => showUserProfileSheet(
                          context,
                          uid: person.uid,
                          nickname: person.nickname,
                          profile: _profiles[person.uid],
                          presenceLabel: person.uid == room.ownerUid
                              ? 'Proprietario della stanza'
                              : 'In stanza video',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!_joined)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Presenza non registrata: servizio non disponibile, '
                'potresti non comparire tra i partecipanti.',
                style: TextStyle(color: _fox, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlayer(WatchRoom room, bool canControl) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: room.player.hasVideo
            ? (_playerFailed
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Video non caricabile qui: potrebbe essere '
                        'bloccato per la riproduzione incorporata. '
                        'Provate con un altro video.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      WebViewWidget(controller: _webController),
                      if (!_localPlaying)
                        Center(
                          child: IconButton(
                            iconSize: 84,
                            color: Colors.white,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                            ),
                            icon: const Icon(Icons.play_arrow),
                            tooltip: canControl
                                ? 'Play per tutti'
                                : 'Guarda sincronizzato',
                            onPressed: () => _togglePlay(room),
                          ),
                        ),
                    ],
                  ))
            : const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Nessun video ancora: aggiungine uno qui sotto.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildControls(WatchRoom room, bool canControl) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            iconSize: 36,
            icon: Icon(_localPlaying
                ? Icons.pause_circle_filled
                : Icons.play_circle_filled),
            tooltip: canControl
                ? (_localPlaying ? 'Pausa per tutti' : 'Play per tutti')
                : 'Sincronizzati',
            onPressed: () => _togglePlay(room),
          ),
          Text('${_fmt(_seekingTo ?? _localPosition)}'
              '${_duration > 0 ? ' / ${_fmt(_duration)}' : ''}'),
          Expanded(
            child: Slider(
              value: (_seekingTo ?? _localPosition)
                  .clamp(0, _duration > 0 ? _duration : 1)
                  .toDouble(),
              max: _duration > 0 ? _duration : 1,
              onChanged:
                  canControl ? (v) => setState(() => _seekingTo = v) : null,
              onChangeEnd: canControl
                  ? (v) {
                      setState(() => _seekingTo = null);
                      _seek(room, v);
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddVideo(WatchRoom room, bool canControl) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Cerca un video',
                    hintText: 'Titolo, artista, argomento…',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: (_) => _searchVideos(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _searching ? null : _searchVideos,
                child: Text(_searching ? 'Cerco…' : 'Cerca'),
              ),
            ],
          ),
          if (_searching)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            )
          else if (_searchFailed)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Ricerca non disponibile, incolla il link qui sotto.',
                style: TextStyle(color: _fox, fontSize: 13),
              ),
            )
          else if (_searchDone && _searchResults.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Nessun video trovato: prova con altre parole o '
                'incolla il link qui sotto.',
                style: TextStyle(fontSize: 13),
              ),
            )
          else if (_searchResults.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: const BoxConstraints(maxHeight: 264),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                itemBuilder: (context, i) {
                  final result = _searchResults[i];
                  return ListTile(
                    dense: true,
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.network(
                        result.thumbnailUrl,
                        width: 72,
                        height: 42,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 72,
                          height: 42,
                          color: _fox.withValues(alpha: 0.15),
                          child: const Icon(Icons.play_circle_outline,
                              color: _fox),
                        ),
                      ),
                    ),
                    title: Text(result.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: result.channelTitle.isEmpty
                        ? null
                        : Text(result.channelTitle,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.playlist_add),
                    onTap: () => _pickResult(room, result),
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _videoController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Aggiungi video: incolla un link YouTube',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _addVideo(room),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _addVideo(room),
                child: const Text('Aggiungi'),
              ),
              if (canControl)
                IconButton(
                  icon: const Icon(Icons.play_circle_outline),
                  tooltip: 'Guarda ora per tutti',
                  onPressed: () => _playNow(room),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChatTab(WatchRoom room) {
    return Column(
      children: [
        Expanded(
          child: room.chat.isEmpty
              ? const Center(
                  child: Text('Ancora nessun messaggio: saluta gli altri.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: room.chat.length,
                  itemBuilder: (context, i) {
                    final message = room.chat[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: ProfileAvatar(
                          profile: _profiles[message.uid], radius: 16),
                      title: Text(message.text),
                      onTap: () => showUserProfileSheet(
                        context,
                        uid: message.uid,
                        nickname: message.nickname,
                        profile: _profiles[message.uid],
                      ),
                      subtitle: Text(message.nickname),
                      trailing: (message.uid == _uid ||
                              AuthService.instance.isAdmin)
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              tooltip: 'Cancella messaggio',
                              onPressed: () =>
                                  _service.deleteChat(widget.code, message.id),
                            )
                          : null,
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatController,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Scrivi in chat',
                    border: OutlineInputBorder(),
                    isDense: true,
                    counterText: '',
                  ),
                  onSubmitted: (_) => _sendChat(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _sendChat,
                child: const Text('Invia'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistTab(WatchRoom room, bool canControl) {
    if (room.queue.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Playlist vuota. Incolla un link YouTube qui sopra: '
            'i video in coda partono uno dopo l\'altro.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: room.queue.length,
      itemBuilder: (context, i) {
        final item = room.queue[i];
        return Card(
          child: ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.network(
                item.thumbnailUrl,
                width: 72,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(
                  width: 72,
                  height: 44,
                  child: Icon(Icons.play_circle_outline),
                ),
              ),
            ),
            title: Text(item.displayTitle,
                maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(
                '${i == 0 ? 'Prossimo · ' : ''}aggiunto da ${item.addedByNickname}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canControl)
                  IconButton(
                    icon: const Icon(Icons.play_arrow),
                    tooltip: 'Fai partire per tutti',
                    onPressed: () async {
                      final ok =
                          await _service.playFromQueue(widget.code, item);
                      if (!mounted) return;
                      if (!ok) _snack('Video non avviato: riprova.');
                    },
                  ),
                if (room.canRemoveFromQueue(_uid, item))
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Togli dalla playlist',
                    onPressed: () =>
                        _service.removeFromQueue(widget.code, item.id),
                  ),
              ],
            ),
            onTap: canControl
                ? () => _service.playFromQueue(widget.code, item)
                : null,
          ),
        );
      },
    );
  }

  Widget _buildPeopleTab(WatchRoom room) {
    final isOwner = room.isOwner(_uid);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (room.participants.isEmpty)
          const Text('Nessuno risulta presente in questo momento.')
        else
          for (final person in room.participants)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ProfileAvatar(profile: _profiles[person.uid]),
              title: Text(
                  '${person.uid == room.ownerUid ? '★ ' : ''}${person.nickname}${person.uid == _uid ? ' (Tu)' : ''}'),
              subtitle: Text([
                person.uid == room.ownerUid
                    ? 'Proprietario della stanza'
                    : 'In stanza',
                if ((_profiles[person.uid]?.status ?? '').isNotEmpty)
                  _profiles[person.uid]!.status,
              ].join(' · ')),
              onTap: () => showUserProfileSheet(
                context,
                uid: person.uid,
                nickname: person.nickname,
                profile: _profiles[person.uid],
                presenceLabel: person.uid == room.ownerUid
                    ? 'Proprietario della stanza'
                    : 'In stanza video',
              ),
            ),
        const Divider(height: 32),
        const Text(
          'Condividi il codice nella chat con gli amici: lo '
          'inseriscono in "Stanze video" ed entrano. Il link porta '
          'al sito, il codice si mette in app.',
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(room.code, 'Codice'),
                icon: const Icon(Icons.copy),
                label: Text('Copia ${room.code}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(room.shareLink, 'Link'),
                icon: const Icon(Icons.link),
                label: const Text('Copia link'),
              ),
            ),
          ],
        ),
        if (isOwner) ...[
          const SizedBox(height: 20),
          const Text('Gestione stanza',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tutti possono controllare il player'),
            value: room.controllerMode == 'all',
            onChanged: (all) =>
                _service.setControllerMode(widget.code, all ? 'all' : 'owner'),
          ),
          OutlinedButton.icon(
            onPressed: _closeRoom,
            icon: const Icon(Icons.close),
            label: const Text('Chiudi la stanza'),
          ),
        ],
      ],
    );
  }
}
