import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/multiplayer_engine.dart';
import '../models/multiplayer_online.dart';
import '../services/auth_service.dart';
import '../services/online_service.dart';
import '../services/presence_service.dart';
import '../services/progress_service.dart';
import '../widgets/fox_worker_animation.dart';
import '../widgets/multiplayer_board.dart';
import '../widgets/online_access_card.dart';
import '../l10n/app_locale.dart';

/// Scacchi Multigiocatore: scacchiera 12x12, 3-6 giocatori in locale
/// (si passa il dispositivo) e massimo 4 giocatori online.
/// Ogni esercito: Re, Regina, Torre, Alfiere, Cavallo e 4 Pedoni.
/// Niente arrocco, niente en passant. Promozione automatica a Regina.
/// Il Re si cattura davvero: chi perde il Re esce con tutto l'esercito.
/// Vince l'ultimo giocatore vivo. Lo scacco è solo un avviso.
class MultiplayerGameScreen extends StatefulWidget {
  const MultiplayerGameScreen({
    super.key,
    this.joinRoomCode,
    this.autoCreateRoom = false,
    this.onRoomCreated,
  });

  /// Codice stanza da un invito accettato: entra subito.
  final String? joinRoomCode;

  /// Crea subito una stanza online (invito da inviare),
  /// con 2 giocatori umani e 2 Bot.
  final bool autoCreateRoom;

  /// Chiamata col codice appena la stanza è creata.
  final ValueChanged<String>? onRoomCreated;

  @override
  State<MultiplayerGameScreen> createState() => _MultiplayerGameScreenState();
}

enum _Mode { locale, online }

enum _OnlineAction { crea, entra }

const List<String> _botLevelNames = [
  'Facile',
  'Normale',
  'Difficile',
  'Maestro',
];

class _MultiplayerGameScreenState extends State<MultiplayerGameScreen> {
  final _engine = MultiplayerEngine();
  final _random = Random();

  // --- Impostazione partita ---
  _Mode _mode = _Mode.locale;
  _OnlineAction _onlineAction = _OnlineAction.crea;
  int _playerCount = 4;
  final List<TextEditingController> _nameCtrls = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<bool> _isBot = [false, true, true, true, true, true];
  int _botLevel = 1;
  final _codeCtrl = TextEditingController();

  // --- Partita in corso ---
  bool _started = false;
  bool _joining = false;
  bool _online = false;
  String? _roomCode;
  int? _mySeat;
  bool _isHost = false;
  int _rev = 0;
  bool _stateLoaded = false;
  StreamSubscription<Map<String, dynamic>>? _roomSub;
  DateTime? _startedAt;
  bool _overRecorded = false;

  // --- Selezione sulla scacchiera ---
  (int, int)? _selected;
  Set<(int, int)> _targets = {};
  MpMove? _lastMove;

  @override
  void initState() {
    super.initState();
    final defaults = [
      'Peppe',
      'Manuel',
      'B',
      'Ale',
      tr('Giocatore 5'),
      tr('Giocatore 6'),
    ];
    for (var i = 0; i < 6; i++) {
      _nameCtrls[i].text = defaults[i];
    }
    final me = AuthService.instance.displayName;
    if (AuthService.instance.isSignedIn && me.isNotEmpty) {
      _nameCtrls[0].text = me;
    }
    PresenceService.instance.setGame(PresenceGame.multi);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.joinRoomCode != null) {
        _codeCtrl.text = widget.joinRoomCode!;
        _joinOnline();
      } else if (widget.autoCreateRoom) {
        // Invito: io, l'invitato e due Bot a riempire la scacchiera.
        _playerCount = 4;
        _isBot[0] = false;
        _isBot[1] = false;
        _isBot[2] = true;
        _isBot[3] = true;
        _startOnlineCreate();
      }
    });
  }

  @override
  void dispose() {
    PresenceService.instance.setGame(null);
    _roomSub?.cancel();
    for (final c in _nameCtrls) {
      c.dispose();
    }
    _codeCtrl.dispose();
    super.dispose();
  }

  ProgressService get _progress => ProgressService.instance;

  List<String> get _names => [
        for (var i = 0; i < _playerCount; i++) _nameCtrls[i].text.trim(),
      ];

  List<bool> get _bots => [for (var i = 0; i < _playerCount; i++) _isBot[i]];

  int get _humanCount => _bots.where((b) => !b).length;

  String get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(message))));
  }

  // ------------------------------------------------------------------
  // Avvio partita in locale
  // ------------------------------------------------------------------

  Future<void> _startLocal() async {
    final names = _names.map((n) => n.isEmpty ? tr('Giocatore') : n).toList();
    if (_humanCount < 1) {
      _snack(tr('Serve almeno un giocatore umano.'));
      return;
    }
    if (_bots.any((bot) => bot)) {
      await withFoxLoading(
        context,
        tr('La volpe sta preparando la stanza con i Bot.'),
        () async {},
      );
      if (!mounted) return;
    }
    _engine.setup(playerCount: _playerCount, names: names, isBot: _bots);
    setState(() {
      _online = false;
      _roomCode = null;
      _mySeat = null;
      _isHost = false;
      _started = true;
      _startedAt = DateTime.now();
      _overRecorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
    });
    _scheduleBotMove();
  }

  // ------------------------------------------------------------------
  // Online: crea stanza / entra con codice
  // ------------------------------------------------------------------

  Future<void> _startOnlineCreate() async {
    if (!OnlineService.instance.available) {
      _snack(tr('Servizio online momentaneamente non disponibile.'));
      return;
    }
    if (!AuthService.instance.isSignedIn) {
      _snack(tr('Accedi con il tuo account per giocare online.'));
      return;
    }
    if (_humanCount < 2) {
      _snack(tr('Online servono almeno 2 giocatori umani.'));
      return;
    }
    if (_isBot[0]) {
      _snack(tr('Online il Giocatore 1 è l\'host e deve essere umano.'));
      return;
    }
    final names = _names.map((n) => n.isEmpty ? tr('Giocatore') : n).toList();
    _engine.setup(playerCount: _playerCount, names: names, isBot: _bots);
    final seats = <String, dynamic>{
      for (var i = 0; i < _playerCount; i++)
        '$i': {
          'name': names[i],
          'bot': _bots[i],
          'uid': _bots[i] ? 'bot' : (i == 0 ? _uid : ''),
        },
    };
    final code = await withFoxLoading(
      context,
      tr('La volpe sta creando la stanza multigiocatore online.'),
      () => OnlineService.instance.createRoom(
        node: 'mp-rooms',
        initialData: OnlineService.encodeState(MpOnlineCodec.encode(_engine)),
        seats: seats,
      ),
    );
    if (code == null) {
      _snack(tr('Non riesco a creare la stanza. Controlla la connessione.'
          '${AuthService.instance.diagnosticCode == 'nessuno' ? '' : ' (codice: ${AuthService.instance.diagnosticCode})'}'));
      return;
    }
    setState(() {
      _online = true;
      _roomCode = code;
      _mySeat = 0;
      _isHost = true;
      _rev = 0;
      _stateLoaded = true;
      _started = true;
      _startedAt = DateTime.now();
      _overRecorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
    });
    _listenRoom();
    widget.onRoomCreated?.call(code);
    _snack(tr('Stanza creata! Codice: $code'));
  }

  Future<void> _joinOnline() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != 6) {
      _snack(tr('Il codice della stanza ha 6 caratteri.'));
      return;
    }
    if (!OnlineService.instance.available) {
      _snack(tr('Servizio online momentaneamente non disponibile.'));
      return;
    }
    if (!AuthService.instance.isSignedIn) {
      _snack(tr('Accedi con il tuo account per giocare online.'));
      return;
    }
    setState(() => _joining = true);
    final seat = await OnlineService.instance.joinRoom(
      node: 'mp-rooms',
      code: code,
    );
    if (seat < 0) {
      if (mounted) setState(() => _joining = false);
      _snack(AuthService.instance.diagnosticCode == 'nessuno'
          ? tr('Stanza non trovata o al completo.')
          : tr('Non è stato possibile entrare nella stanza.'
              ' (codice: ${AuthService.instance.diagnosticCode})'));
      return;
    }
    setState(() {
      _online = true;
      _roomCode = code;
      _mySeat = seat;
      _isHost = false;
      _rev = 0;
      _stateLoaded = false;
      _overRecorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
    });
    _listenRoom();
  }

  void _listenRoom() {
    final code = _roomCode;
    if (code == null) return;
    _roomSub?.cancel();
    _roomSub = OnlineService.instance.listenRoom('mp-rooms', code).listen((
      snap,
    ) {
      if (!mounted) return;
      if (snap.isEmpty) {
        if (_started) {
          _snack(tr('La stanza è stata chiusa.'));
          _backToSetup(leave: false);
        }
        return;
      }
      final hostUid = snap['hostUid'] as String?;
      if (hostUid != null && hostUid.isNotEmpty) {
        _isHost = hostUid == _uid;
      }
      final rev = snap['rev'] as int? ?? 0;
      if (_stateLoaded && rev <= _rev) return;
      final dataStr = snap['data'] as String?;
      if (dataStr == null) return;
      final decoded = OnlineService.decodeState(dataStr);
      if (decoded == null) return;
      if (!MpOnlineCodec.decodeInto(_engine, decoded)) return;
      _rev = rev;
      final wasLoaded = _stateLoaded;
      _stateLoaded = true;
      setState(() {
        _lastMove = null;
        _selected = null;
        _targets = {};
        if (!wasLoaded && _joining) {
          _joining = false;
          _started = true;
          _startedAt = DateTime.now();
        }
      });
      if (_engine.over) {
        _finishGame();
      } else {
        _scheduleBotMove();
      }
    });
  }

  Future<void> _pushState() async {
    final code = _roomCode;
    if (!_online || code == null) return;
    _rev++;
    await OnlineService.instance.pushState(
      node: 'mp-rooms',
      code: code,
      data: OnlineService.encodeState(MpOnlineCodec.encode(_engine)),
      ply: _engine.moveNo,
      status: _engine.over ? 'over' : 'playing',
      rev: _rev,
    );
  }

  // ------------------------------------------------------------------
  // Mosse
  // ------------------------------------------------------------------

  bool get _myTurn {
    if (_engine.over) return false;
    if (!_online) return !_engine.players[_engine.current].isBot;
    return _engine.current == _mySeat;
  }

  void _onSquareTap(int row, int col) {
    if (!_started || _engine.over) return;
    if (!_myTurn) return;
    final current = _engine.current;

    if (_selected != null && _targets.contains((row, col))) {
      final moves = _engine.legalMovesFor(
        current,
        _selected!.$1,
        _selected!.$2,
      );
      final move = moves.firstWhere(
        (m) => m.toRow == row && m.toCol == col,
        orElse: () => moves.first,
      );
      _applyMove(move);
      return;
    }

    final piece = _engine.pieceAt(row, col);
    if (piece != null && piece.player == current) {
      final moves = _engine.legalMovesFor(current, row, col);
      setState(() {
        _selected = (row, col);
        _targets = {for (final m in moves) (m.toRow, m.toCol)};
      });
    } else {
      setState(() {
        _selected = null;
        _targets = {};
      });
    }
  }

  void _applyMove(MpMove move) {
    final done = _engine.makeMove(move);
    setState(() {
      _lastMove = done;
      _selected = null;
      _targets = {};
    });
    if (done.eliminatedPlayer != null) {
      final name = _engine.players[done.eliminatedPlayer!].name;
      _snack(tr('$name è stato eliminato! Il suo Re è stato catturato.'));
    } else if (done.promoted) {
      _snack(tr('Pedone promosso a Regina!'));
    }
    if (_online) _pushState();
    if (_engine.over) {
      _finishGame();
    } else {
      _scheduleBotMove();
    }
  }

  void _scheduleBotMove() {
    if (_engine.over) return;
    final player = _engine.players[_engine.current];
    if (!player.isBot) return;
    if (_online && !_isHost) return;
    final before = OnlineService.encodeState(_engine.toJson());
    final playerId = player.id;
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted || _engine.over) return;
      if (_engine.current != playerId) return;
      if (OnlineService.encodeState(_engine.toJson()) != before) return;
      final move = MpBot.pickMove(_engine, playerId, _botLevel, _random);
      if (move == null) return;
      _applyMove(move);
    });
  }

  // ------------------------------------------------------------------
  // Abbandono e fine partita
  // ------------------------------------------------------------------

  Future<void> _resign() async {
    if (!_started || _engine.over) return;
    if (_online && !_myTurn) {
      _snack(tr('Puoi abbandonare solo al tuo turno.'));
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Abbandonare la partita?')),
        content: Text(
          tr('Il tuo Re viene rimosso e il tuo esercito esce dalla partita.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('Annulla')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('Abbandona')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    _engine.resignCurrent();
    setState(() {
      _selected = null;
      _targets = {};
      _lastMove = null;
    });
    if (_online) await _pushState();
    if (_engine.over) {
      _finishGame();
    } else {
      _scheduleBotMove();
    }
  }

  Future<void> _finishGame() async {
    if (_overRecorded || !_started) return;
    _overRecorded = true;
    final winnerId = _engine.winner;
    final minutes = _startedAt == null
        ? 0
        : (DateTime.now().difference(_startedAt!).inSeconds / 60).ceil();
    bool won = false;
    if (winnerId != null) {
      won = _online ? winnerId == _mySeat : !_engine.players[winnerId].isBot;
    }
    final unlocked = await _progress.recordGameFinished(
      game: 'multi',
      won: won,
      minutesPlayed: minutes,
    );
    if (!mounted) return;
    if (unlocked.isNotEmpty) {
      _snack(tr('Tema sbloccato: ${unlocked.map((t) => t.name).join(', ')}!'));
    }
    final winnerName =
        winnerId == null ? tr('Nessuno') : _engine.players[winnerId].name;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(won ? tr('Hai vinto!') : tr('$winnerName ha vinto!')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Classifica finale:')),
              const SizedBox(height: 8),
              for (var i = 0; i < _engine.ranking.length; i++)
                _RankingRow(
                  position: i + 1,
                  player: _engine.ranking[i],
                  isCurrent: false,
                  showStatus: true,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('Vedi scacchiera')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              _backToSetup();
            },
            child: Text(tr('Nuova partita')),
          ),
        ],
      ),
    );
  }

  Future<void> _backToSetup({bool leave = true}) async {
    if (leave && _online && _roomCode != null && _mySeat != null) {
      await OnlineService.instance.leaveRoom('mp-rooms', _roomCode!, _mySeat!);
    }
    await _roomSub?.cancel();
    _roomSub = null;
    if (!mounted) return;
    setState(() {
      _started = false;
      _joining = false;
      _online = false;
      _roomCode = null;
      _mySeat = null;
      _isHost = false;
      _rev = 0;
      _stateLoaded = false;
      _overRecorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
    });
  }

  // ------------------------------------------------------------------
  // Interfaccia: impostazione partita
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Scacchi Multigiocatore'))),
      body: _started ? _buildGame(context) : _buildSetup(context),
    );
  }

  Widget _buildSetup(BuildContext context) {
    final maxPlayers = _mode == _Mode.online ? 4 : 6;
    final onlineBlocked = _mode == _Mode.online &&
        (!OnlineService.instance.available || !AuthService.instance.isSignedIn);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<_Mode>(
            segments: [
              ButtonSegment(
                value: _Mode.locale,
                label: Text(tr('Locale'), maxLines: 1, softWrap: false),
                icon: Icon(Icons.people),
              ),
              ButtonSegment(
                value: _Mode.online,
                label: Text(tr('Online'), maxLines: 1, softWrap: false),
                icon: Icon(Icons.wifi),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (values) {
              setState(() {
                _mode = values.first;
                if (_mode == _Mode.online && _playerCount > 4) {
                  _playerCount = 4;
                }
              });
            },
          ),
          const SizedBox(height: 20),
          Text(
            tr('Numero di giocatori'),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (var n = 3; n <= maxPlayers; n++)
                ChoiceChip(
                  label: Text(tr('$n giocatori')),
                  selected: _playerCount == n,
                  onSelected: (_) => setState(() => _playerCount = n),
                ),
            ],
          ),
          if (_mode == _Mode.online)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                tr('Online si gioca al massimo in 4.'),
                style: TextStyle(color: Colors.grey),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            tr('Giocatori'),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            tr('In locale si passa lo stesso dispositivo. Almeno un giocatore deve essere umano.'),
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _playerCount; i++)
            _PlayerRow(
              index: i,
              controller: _nameCtrls[i],
              isBot: _isBot[i],
              isHostSeat: _mode == _Mode.online && i == 0,
              onBotChanged: (value) => setState(() => _isBot[i] = value),
            ),
          const SizedBox(height: 20),
          Text(
            tr('Livello dei Bot'),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (var level = 0; level < _botLevelNames.length; level++)
                ChoiceChip(
                  label: Text(tr(_botLevelNames[level])),
                  selected: _botLevel == level,
                  onSelected: (_) => setState(() => _botLevel = level),
                ),
            ],
          ),
          if (_mode == _Mode.online) ...[
            const SizedBox(height: 20),
            Text(
              tr('Stanza online'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tr('Crea stanza')),
                  selected: _onlineAction == _OnlineAction.crea,
                  onSelected: (_) =>
                      setState(() => _onlineAction = _OnlineAction.crea),
                ),
                ChoiceChip(
                  label: Text(tr('Entra con codice')),
                  selected: _onlineAction == _OnlineAction.entra,
                  onSelected: (_) =>
                      setState(() => _onlineAction = _OnlineAction.entra),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_onlineAction == _OnlineAction.entra)
              TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: tr('Codice stanza'),
                  hintText: tr('Es. K7Q2XA'),
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              )
            else
              Text(
                tr('Servono almeno 2 giocatori umani e un account. Il codice della stanza ha 6 caratteri: condividilo con gli altri giocatori.'),
                style: TextStyle(color: Colors.grey),
              ),
          ],
          if (onlineBlocked)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: OnlineAccessCard(
                    onChanged: () {
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _joining
                ? null
                : _mode == _Mode.locale
                    ? _startLocal
                    : _onlineAction == _OnlineAction.crea
                        ? _startOnlineCreate
                        : _joinOnline,
            icon: const Icon(Icons.play_arrow),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _joining
                    ? tr('Accesso alla stanza…')
                    : _mode == _Mode.locale
                        ? tr('Inizia la partita')
                        : _onlineAction == _OnlineAction.crea
                            ? tr('Crea stanza e gioca')
                            : tr('Entra nella stanza'),
                style: const TextStyle(fontSize: 17),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                tr('Come si gioca: scacchiera 12x12, un esercito a testa con Re, Regina, Torre, Alfiere, Cavallo e 4 Pedoni. Niente arrocco. Il pedone che arriva al bordo diventa Regina. Il Re si cattura davvero: chi lo perde esce con tutto l\'esercito. Vince l\'ultimo giocatore vivo. Lo scacco è solo un avviso.'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Interfaccia: partita in corso
  // ------------------------------------------------------------------

  Widget _buildGame(BuildContext context) {
    final theme = _progress.boardTheme;
    final style = _progress.pieceStyle;
    final currentPlayer = _engine.players[_engine.current];
    final inCheck =
        _engine.isKingInCheck(_engine.current) ? _engine.current : null;
    final width = MediaQuery.of(context).size.width;
    final boardSize = width - 32 > 480 ? 480.0 : width - 32;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_online && _roomCode != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.wifi),
                title: Text(tr('Codice stanza: $_roomCode')),
                subtitle: Text(tr('Condividilo con gli altri giocatori')),
                trailing: IconButton(
                  icon: const Icon(Icons.copy),
                  tooltip: tr('Copia codice'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _roomCode!));
                    _snack(tr('Codice copiato.'));
                  },
                ),
              ),
            ),
          Card(
            color: Color(currentPlayer.color).withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Color(currentPlayer.color),
                        radius: 12,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _engine.over
                              ? tr('Partita finita')
                              : _myTurn
                                  ? tr('Tocca a ${currentPlayer.name}')
                                  : tr(
                                      'Tocca a ${currentPlayer.name} ${currentPlayer.isBot ? '(Bot)' : ''}'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(tr('Mossa ${_engine.moveNo + 1}')),
                    ],
                  ),
                  if (inCheck != null && !_engine.over)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        tr('Scacco a ${currentPlayer.name}! Attenzione al Re.'),
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  if (_lastMove != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        tr('Ultima mossa: ${_lastMove!.fromSquare} → ${_lastMove!.toSquare}'),
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              width: boardSize,
              height: boardSize,
              child: MultiplayerBoardWidget(
                board: _engine.board,
                players: _engine.players,
                theme: theme,
                pieceStyle: style,
                selected: _selected,
                legalTargets: _targets,
                lastMove: _lastMove,
                kingInCheckPlayer: inCheck,
                onSquareTap: _onSquareTap,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Classifica'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  for (var i = 0; i < _engine.ranking.length; i++)
                    _RankingRow(
                      position: i + 1,
                      player: _engine.ranking[i],
                      isCurrent: _engine.ranking[i].id == _engine.current &&
                          !_engine.over,
                      showStatus: true,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _engine.over ? null : _resign,
                  icon: const Icon(Icons.flag),
                  label: Text(tr('Abbandona')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _backToSetup(),
                  icon: const Icon(Icons.replay),
                  label: Text(tr('Nuova partita')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_online && !_myTurn && !_engine.over)
            Center(
              child: Text(
                tr('Aspetta il tuo turno per giocare.'),
                style: TextStyle(color: Colors.grey),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.index,
    required this.controller,
    required this.isBot,
    required this.isHostSeat,
    required this.onBotChanged,
  });

  final int index;
  final TextEditingController controller;
  final bool isBot;
  final bool isHostSeat;
  final ValueChanged<bool> onBotChanged;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Color(
              mpDefaultColors[index % mpDefaultColors.length],
            ),
            radius: 14,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: tr('Giocatore ${index + 1}'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: Text(tr('Umano')),
            selected: !isBot,
            onSelected: isHostSeat ? null : (_) => onBotChanged(false),
          ),
          const SizedBox(width: 4),
          ChoiceChip(
            label: Text(tr('Bot')),
            selected: isBot,
            onSelected: isHostSeat ? null : (_) => onBotChanged(true),
          ),
        ],
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.position,
    required this.player,
    required this.isCurrent,
    required this.showStatus,
  });

  final int position;
  final MpPlayer player;
  final bool isCurrent;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$position.',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          CircleAvatar(backgroundColor: Color(player.color), radius: 10),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              player.name + (player.isBot ? tr(' (Bot)') : ''),
              style: TextStyle(
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          if (isCurrent)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.play_arrow, size: 18),
            ),
          Text(tr('${player.score} punti')),
          if (showStatus) ...[
            const SizedBox(width: 8),
            Text(
              player.alive ? tr('Vivo') : tr('Eliminato'),
              style: TextStyle(
                color: player.alive ? Colors.green : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
