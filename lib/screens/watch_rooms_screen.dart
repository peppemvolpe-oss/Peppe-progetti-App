import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/presence_service.dart';
import '../services/public_profile_service.dart';
import '../services/watch_room_service.dart';
import '../services/youtube_search_service.dart';
import '../widgets/online_access_card.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/user_profile_sheet.dart';
import '../widgets/watch_player/watch_player.dart';
import '../l10n/app_locale.dart';

export '../widgets/watch_player/watch_player_api.dart'
    show isAllowedPlayerNavigation;

const _fox = Color(0xFFC2571B);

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
        .showSnackBar(SnackBar(content: Text(tr(message))));
  }

  Future<void> _create() async {
    setState(() => _creating = true);
    final code =
        await WatchRoomService.instance.createRoom(_nameController.text);
    if (!mounted) return;
    setState(() => _creating = false);
    if (code == null) {
      _snack(tr('Stanza non creata: servizio non disponibile, riprova.'));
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
      _snack(tr('Codice non valido: servono 6 lettere o numeri.'));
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
    AppLocale.watch(context);
    final loggedIn = WatchRoomService.instance.available;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Stanze video'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr('Guardate un video insieme, sincronizzati'),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            tr('Crea una stanza, condividi il codice nella chat con '
                'gli amici: entrate tutti e il video parte, si ferma '
                'e avanza insieme per tutti.'),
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
                    Text(tr('Crea una stanza'),
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameController,
                      maxLength: 60,
                      decoration: InputDecoration(
                        labelText: tr('Nome della stanza (facoltativo)'),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _creating ? null : _create,
                      icon: const Icon(Icons.meeting_room),
                      label: Text(_creating
                          ? tr('Creo la stanza…')
                          : tr('Crea stanza')),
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
                    Text(tr('Entra in una stanza'),
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText: tr('Codice stanza'),
                        hintText: tr('Es. K7QX2M'),
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _join(),
                    ),
                    FilledButton.icon(
                      onPressed: _join,
                      icon: const Icon(Icons.login),
                      label: Text(tr('Entra')),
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
  late final WatchPlayerController _player;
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
    _player = createWatchPlayerController(onMessage: _onPlayerMessage);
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
    _player.dispose();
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
        .showSnackBar(SnackBar(content: Text(tr(message))));
  }

  // ---------------- Player ----------------

  void _onPlayerMessage(Map<String, dynamic> data) {
    try {
      switch (data['type']) {
        case 'ready':
          if (mounted) setState(() => _playerReady = true);
          _appliedSignature = '';
          final room = _lastRoom;
          if (room != null) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _applyRemote(room, force: true),
            );
          }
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
      final result = await _player.snapshotRaw();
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
  void _applyRemote(WatchRoom room, {bool force = false}) {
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
      _player.loadVideo(player.videoId, target, autoplay);
      return;
    }
    if (_appliedSignature == signature) {
      // Stesso aggiornamento: correggi solo la deriva grossa.
      if (player.state == WatchPlayerState.playing &&
          (_localPosition - target).abs() > 2.5) {
        _player.seekTo(target);
      }
      return;
    }
    _appliedSignature = signature;
    if (!force && player.updatedByUid == _uid) return;
    switch (player.state) {
      case WatchPlayerState.playing:
        _player.playAt(target);
        break;
      case WatchPlayerState.paused:
      case WatchPlayerState.ended:
        _player.pauseAt(target);
        break;
    }
  }

  Future<void> _togglePlay(WatchRoom room) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!room.canControl(_uid)) {
      // Chi non controlla si sincronizza da solo, senza comandare
      // il player degli altri.
      if (_localPlaying) {
        _player.justPause();
      } else {
        _player.playAt(room.player.positionAt(now));
      }
      return;
    }
    final next =
        _localPlaying ? WatchPlayerState.paused : WatchPlayerState.playing;
    final position =
        _localPlaying ? _localPosition : room.player.positionAt(now);
    if (next == WatchPlayerState.playing) {
      _player.justPlay();
    } else {
      _player.justPause();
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
    _player.seekTo(seconds);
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
    _snack(tr('$label copiato: incollalo nella chat con gli amici.'));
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
        _snack(tr('Video in riproduzione per tutti.'));
      } else {
        _snack(tr('Link non valido o servizio non disponibile.'));
      }
      return;
    }
    final ok = await _service.addToQueue(widget.code, linkOrId, title: title);
    if (!mounted) return;
    if (ok) {
      if (fromLink) _videoController.clear();
      _snack(tr('Video aggiunto alla playlist.'));
      _tabs.animateTo(1);
    } else {
      _snack(tr('Link non valido o servizio non disponibile.'));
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
      _snack(tr('Video in riproduzione per tutti.'));
    } else {
      _snack(tr('Link non valido o servizio non disponibile.'));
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
      _snack(tr('Messaggio non inviato: riprova.'));
    }
  }

  Future<void> _closeRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Chiudere la stanza?')),
        content: Text(tr('La stanza si chiude per tutti i partecipanti.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Annulla')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Chiudi stanza')),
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
    AppLocale.watch(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Stanza ${widget.code}'))),
      body: StreamBuilder<WatchRoom?>(
        stream: _service.watchRoom(widget.code),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  tr('Servizio non disponibile, riprova tra poco.'),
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
            return Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  tr('Stanza non trovata: controlla il codice e riprova.'),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (room.closed) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  tr('Il proprietario ha chiuso questa stanza.'),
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
            Tab(text: tr('Chat')),
            Tab(text: tr('Playlist (${room.queue.length})')),
            Tab(text: tr('Persone (${room.participants.length})')),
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
                tooltip: tr('Copia codice ${room.code}'),
                onPressed: () => _copy(room.code, tr('Codice')),
              ),
              IconButton(
                icon: const Icon(Icons.link, size: 20),
                tooltip: tr('Copia link'),
                onPressed: () => _copy(room.shareLink, tr('Link')),
              ),
            ],
          ),
          Text(
            tr('Codice ${room.code} · ${room.participants.length} in stanza · '
                '${room.controllerMode == 'all' ? 'controllano tutti' : 'controlla il proprietario'}'),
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
                            '${person.uid == room.ownerUid ? '★ ' : ''}${person.nickname}${person.uid == _uid ? tr(' (Tu)') : ''}'),
                        onPressed: () => showUserProfileSheet(
                          context,
                          uid: person.uid,
                          nickname: person.nickname,
                          profile: _profiles[person.uid],
                          presenceLabel: person.uid == room.ownerUid
                              ? tr('Proprietario della stanza')
                              : tr('In stanza video'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!_joined)
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                tr('Presenza non registrata: servizio non disponibile, '
                    'potresti non comparire tra i partecipanti.'),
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
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        tr('Video non caricabile qui: potrebbe essere '
                            'bloccato per la riproduzione incorporata. '
                            'Provate con un altro video.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      _player.buildView(),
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
                                ? tr('Play per tutti')
                                : tr('Guarda sincronizzato'),
                            onPressed: () => _togglePlay(room),
                          ),
                        ),
                    ],
                  ))
            : Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    tr('Nessun video ancora: aggiungine uno qui sotto.'),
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
                ? (_localPlaying ? tr('Pausa per tutti') : tr('Play per tutti'))
                : tr('Sincronizzati'),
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
                  decoration: InputDecoration(
                    labelText: tr('Cerca un video'),
                    hintText: tr('Titolo, artista, argomento…'),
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
                child: Text(_searching ? tr('Cerco…') : tr('Cerca')),
              ),
            ],
          ),
          if (_searching)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            )
          else if (_searchFailed)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                tr('Ricerca non disponibile, incolla il link qui sotto.'),
                style: TextStyle(color: _fox, fontSize: 13),
              ),
            )
          else if (_searchDone && _searchResults.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                tr('Nessun video trovato: prova con altre parole o '
                    'incolla il link qui sotto.'),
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
                  decoration: InputDecoration(
                    labelText: tr('Aggiungi video: incolla un link YouTube'),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _addVideo(room),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _addVideo(room),
                child: Text(tr('Aggiungi')),
              ),
              if (canControl)
                IconButton(
                  icon: const Icon(Icons.play_circle_outline),
                  tooltip: tr('Guarda ora per tutti'),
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
              ? Center(
                  child: Text(tr('Ancora nessun messaggio: saluta gli altri.')))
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
                              tooltip: tr('Cancella messaggio'),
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
                  decoration: InputDecoration(
                    labelText: tr('Scrivi in chat'),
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
                child: Text(tr('Invia')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistTab(WatchRoom room, bool canControl) {
    if (room.queue.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            tr('Playlist vuota. Incolla un link YouTube qui sopra: '
                'i video in coda partono uno dopo l\'altro.'),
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
            subtitle: Text(tr(
                '${i == 0 ? 'Prossimo · ' : ''}aggiunto da ${item.addedByNickname}')),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canControl)
                  IconButton(
                    icon: const Icon(Icons.play_arrow),
                    tooltip: tr('Fai partire per tutti'),
                    onPressed: () async {
                      final ok =
                          await _service.playFromQueue(widget.code, item);
                      if (!mounted) return;
                      if (!ok) _snack(tr('Video non avviato: riprova.'));
                    },
                  ),
                if (room.canRemoveFromQueue(_uid, item))
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: tr('Togli dalla playlist'),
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
          Text(tr('Nessuno risulta presente in questo momento.'))
        else
          for (final person in room.participants)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ProfileAvatar(profile: _profiles[person.uid]),
              title: Text(
                  '${person.uid == room.ownerUid ? '★ ' : ''}${person.nickname}${person.uid == _uid ? tr(' (Tu)') : ''}'),
              subtitle: Text([
                person.uid == room.ownerUid
                    ? tr('Proprietario della stanza')
                    : tr('In stanza'),
                if ((_profiles[person.uid]?.status ?? '').isNotEmpty)
                  _profiles[person.uid]!.status,
              ].join(' · ')),
              onTap: () => showUserProfileSheet(
                context,
                uid: person.uid,
                nickname: person.nickname,
                profile: _profiles[person.uid],
                presenceLabel: person.uid == room.ownerUid
                    ? tr('Proprietario della stanza')
                    : tr('In stanza video'),
              ),
            ),
        const Divider(height: 32),
        Text(
          tr('Condividi il codice nella chat con gli amici: lo '
              'inseriscono in "Stanze video" ed entrano. Il link porta '
              'al sito, il codice si mette in app.'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(room.code, tr('Codice')),
                icon: const Icon(Icons.copy),
                label: Text(tr('Copia ${room.code}')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(room.shareLink, tr('Link')),
                icon: const Icon(Icons.link),
                label: Text(tr('Copia link')),
              ),
            ),
          ],
        ),
        if (isOwner) ...[
          const SizedBox(height: 20),
          Text(tr('Gestione stanza'),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Tutti possono controllare il player')),
            value: room.controllerMode == 'all',
            onChanged: (all) =>
                _service.setControllerMode(widget.code, all ? 'all' : 'owner'),
          ),
          OutlinedButton.icon(
            onPressed: _closeRoom,
            icon: const Icon(Icons.close),
            label: Text(tr('Chiudi la stanza')),
          ),
        ],
      ],
    );
  }
}
