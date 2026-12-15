import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chess_engine.dart';
import '../models/scacchio_engine.dart';
import '../models/scacchio_online.dart';
import '../services/auth_service.dart';
import '../services/online_service.dart';
import '../services/presence_service.dart';
import '../services/progress_service.dart';
import '../theme/board_themes.dart';
import '../widgets/chess_board.dart';
import '../widgets/chess_piece.dart';
import '../widgets/fox_worker_animation.dart';
import '../widgets/online_access_card.dart';
import '../l10n/app_locale.dart';

enum _Mode { local, bot, online }

/// SCACCHIO: scacchi classici con lo spostamento della metà superiore.
/// In locale (due giocatori o contro il Bot) oppure online in una
/// stanza con codice (nodo "rooms").
class ScacchioGameScreen extends StatefulWidget {
  const ScacchioGameScreen({
    super.key,
    this.joinRoomCode,
    this.autoCreateRoom = false,
    this.onRoomCreated,
  });

  /// Codice stanza da un invito accettato: entra subito.
  final String? joinRoomCode;

  /// Crea subito una stanza online (invito da inviare).
  final bool autoCreateRoom;

  /// Chiamata col codice appena la stanza è creata.
  final ValueChanged<String>? onRoomCreated;

  @override
  State<ScacchioGameScreen> createState() => _ScacchioGameScreenState();
}

class _ScacchioGameScreenState extends State<ScacchioGameScreen> {
  final ScacchioEngine _engine = ScacchioEngine();
  final TextEditingController _codeController = TextEditingController();
  final Random _random = Random();

  bool _started = false;
  _Mode _mode = _Mode.local;
  int _botLevel = 1;

  (int, int)? _selected;
  Set<(int, int)> _targets = {};
  List<ChessMove> _selectionMoves = [];
  ChessMove? _lastMove;

  bool _over = false;
  String _result = '';
  bool _recorded = false;
  DateTime _startTime = DateTime.now();

  String? _roomCode;
  int _mySeat = -1;
  int _ply = 0;
  int _rev = 0;
  String _lastData = '';
  bool _opponentJoined = false;
  bool _leftRoom = false;
  ScacchioRoomFormat _roomFormat = ScacchioRoomFormat.v2;
  String _roomStatus = 'waiting';
  bool _isHost = false;
  bool _createAsWhite = true;
  ScacchioOpaqueData _opaque = ScacchioOpaqueData();
  Map<String, dynamic>? _pendingLogEntry;
  String _pendingNote = '';
  StreamSubscription<Map<String, dynamic>>? _roomSub;

  BoardTheme get _theme => ProgressService.instance.boardTheme;

  bool get _onlineAvailable =>
      OnlineService.instance.available && AuthService.instance.isSignedIn;

  bool get _isMyTurn {
    if (_mode != _Mode.online) return true;
    if (!_opponentJoined) return false;
    return (_engine.whiteToMove && _mySeat == 0) ||
        (!_engine.whiteToMove && _mySeat == 1);
  }

  bool get _orientationWhite => _mode != _Mode.online || _mySeat == 0;

  @override
  void initState() {
    super.initState();
    PresenceService.instance.setGame(PresenceGame.scacchio);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.joinRoomCode != null) {
        _codeController.text = widget.joinRoomCode!;
        _joinOnlineRoom();
      } else if (widget.autoCreateRoom) {
        _createOnlineRoom();
      }
    });
  }

  @override
  void dispose() {
    PresenceService.instance.setGame(null);
    _roomSub?.cancel();
    _codeController.dispose();
    if (_mode == _Mode.online && _roomCode != null && !_leftRoom) {
      OnlineService.instance.leaveScacchioRoomBeforeStart(
        _roomCode!,
        isHost: _isHost,
        status: _roomStatus,
      );
    }
    super.dispose();
  }

  // ---------- Avvio ----------

  void _startLocal() {
    setState(() {
      _engine.reset();
      _mode = _Mode.local;
      _started = true;
      _over = false;
      _result = '';
      _recorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
      _startTime = DateTime.now();
    });
  }

  Future<void> _startBot() async {
    await withFoxLoading(
      context,
      tr('La volpe sta preparando la stanza SCACCHIO contro il Bot.'),
      () async {},
    );
    if (!mounted) return;
    setState(() {
      _engine.reset();
      _mode = _Mode.bot;
      _started = true;
      _over = false;
      _result = '';
      _recorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
      _startTime = DateTime.now();
    });
  }

  String _encodeOnlineData() {
    if (_roomFormat == ScacchioRoomFormat.legacyApp) {
      return _engine.serialize();
    }
    return ScacchioOnlineCodec.encode(_engine, opaque: _opaque);
  }

  void _applyDecoded(ScacchioDecodedState decoded) {
    decoded.applyTo(_engine);
    _opaque = decoded.opaque;
  }

  Future<void> _createOnlineRoom() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      _snack(AuthService.instance.isSignedIn
          ? tr('Servizio online momentaneamente non disponibile.')
          : tr('Accedi con il tuo account per giocare online.'));
      return;
    }
    _engine.reset();
    _opaque = ScacchioOpaqueData(
      history: [ScacchioOnlineCodec.encodeStateMap(_engine)],
    );
    _roomFormat = ScacchioRoomFormat.v2;
    final initialData = _encodeOnlineData();
    final code = await withFoxLoading(
      context,
      tr('La volpe sta creando la stanza SCACCHIO online.'),
      () => OnlineService.instance.createScacchioRoom(
        initialData: initialData,
        hostWhite: _createAsWhite,
      ),
    );
    if (code == null) {
      if (mounted) {
        _snack(tr('Non è stato possibile creare la stanza. '
            'Controlla la connessione e riprova.'
            '${AuthService.instance.diagnosticCode == 'nessuno' ? '' : ' (codice: ${AuthService.instance.diagnosticCode})'}'));
      }
      return;
    }
    setState(() {
      _mode = _Mode.online;
      _roomCode = code;
      _mySeat = _createAsWhite ? 0 : 1;
      _isHost = true;
      _roomStatus = 'waiting';
      _ply = 0;
      _rev = 0;
      _lastData = initialData;
      _opponentJoined = false;
      _leftRoom = false;
      _started = true;
      _over = false;
      _result = '';
      _recorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
      _startTime = DateTime.now();
    });
    _listenRoom();
    widget.onRoomCreated?.call(code);
  }

  Future<void> _joinOnlineRoom() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      _snack(tr('Scrivi il codice della stanza.'));
      return;
    }
    ({int seat, ScacchioRoomInfo info})? joined;
    try {
      joined = await OnlineService.instance.joinScacchioRoom(code);
    } on ScacchioRoomException catch (e) {
      if (mounted) _snack(e.message);
      return;
    }
    if (joined == null) {
      if (mounted) {
        _snack(AuthService.instance.diagnosticCode == 'nessuno'
            ? tr('Stanza non trovata o piena.')
            : tr('Non è stato possibile entrare nella stanza. '
                'Controlla la connessione e riprova.'
                ' (codice: ${AuthService.instance.diagnosticCode})'));
      }
      return;
    }
    final info = joined.info;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    setState(() {
      _mode = _Mode.online;
      _roomCode = code;
      _mySeat = joined!.seat;
      _roomFormat = info.format;
      _roomStatus = info.status;
      _isHost = info.isHost(uid);
      _ply = info.ply;
      _rev = info.rev;
      _lastData = '';
      _opponentJoined = info.guestJoined || !_isHost;
      _leftRoom = false;
      _started = true;
      _over = false;
      _result = '';
      _recorded = false;
      _selected = null;
      _targets = {};
      _lastMove = null;
      _startTime = DateTime.now();
    });
    _applyRoomData(info, force: true);
    _listenRoom();
  }

  void _applyRoomData(ScacchioRoomInfo info, {bool force = false}) {
    if (!force && info.rev <= _rev && info.data == _lastData) return;
    if (!force && info.rev < _rev) return;
    _roomStatus = info.status;
    _opponentJoined = info.guestJoined;
    if (info.data.isEmpty || info.data == _lastData) {
      if (mounted) setState(() {});
      _checkRemoteEnd(info.status);
      return;
    }
    try {
      if (info.format == ScacchioRoomFormat.legacyApp) {
        _engine.loadSerialized(info.data);
        _opaque = ScacchioOpaqueData();
      } else {
        _applyDecoded(ScacchioOnlineCodec.decode(info.data));
      }
    } on ScacchioRoomException catch (e) {
      if (mounted) _snack(e.message);
      return;
    }
    _lastData = info.data;
    _rev = info.rev;
    _ply = info.ply;
    if (mounted) {
      setState(() {
        _selected = null;
        _targets = {};
        _selectionMoves = [];
        _lastMove = null;
      });
    }
    _checkRemoteEnd(info.status);
  }

  void _listenRoom() {
    _roomSub?.cancel();
    final code = _roomCode;
    if (code == null) return;
    _roomSub = OnlineService.instance.listenRoom('rooms', code).listen(
      (event) {
        if (!mounted || event.isEmpty) return;
        final info = ScacchioOnlineCodec.parseRoom(event);
        // Ingresso avversario e cambio stato possono arrivare con
        // lo stesso rev: aggiorna presenza/stato senza riapplicare dati.
        final presenceChanged =
            info.guestJoined != _opponentJoined || info.status != _roomStatus;
        if (info.rev > _rev || info.data != _lastData) {
          _applyRoomData(info);
        } else if (presenceChanged) {
          setState(() {
            _opponentJoined = info.guestJoined;
            _roomStatus = info.status;
          });
          _checkRemoteEnd(info.status);
        }
      },
    );
  }

  Future<void> _pushState(String status) async {
    if (_roomCode == null) return;
    _ply++;
    _rev++;
    _roomStatus = status;
    final data = _encodeOnlineData();
    _lastData = data;
    await OnlineService.instance.pushState(
      node: 'rooms',
      code: _roomCode!,
      data: data,
      ply: _ply,
      status: status,
      rev: _rev,
    );
  }

  void _checkRemoteEnd(String? status) {
    if (_over) return;
    if (_engine.over) {
      final result =
          _engine.result.isNotEmpty ? _engine.result : 'Partita finita.';
      final lower = result.toLowerCase();
      final bool? whiteWon =
          lower.contains('vince il bianco') || lower.contains('bianco vince')
              ? true
              : lower.contains('vince il nero') || lower.contains('nero vince')
                  ? false
                  : null;
      _finishGame(whiteWon: whiteWon, result: result);
    } else if (_engine.isCheckmate) {
      final whiteWon = !_engine.whiteToMove;
      _finishGame(
        whiteWon: whiteWon,
        result: '${whiteWon ? 'Bianco' : 'Nero'} vince per scacco matto!',
      );
    } else if (_engine.isStalemate) {
      _finishGame(
          whiteWon: null, result: 'Patta per stallo: nessuna mossa possibile.');
    } else if (_engine.isDrawByFiftyMoves) {
      _finishGame(
          whiteWon: null, result: 'Patta per la regola delle 50 mosse.');
    } else if (status == 'over' || status == 'finished') {
      _finishGame(
        whiteWon: _mySeat == 0,
        result: 'L\u2019avversario ha abbandonato. Hai vinto!',
      );
    }
  }

  // ---------- Mosse ----------

  void _onSquareTap(int r, int c) {
    if (!_started || _over) return;
    if (_mode == _Mode.bot && !_engine.whiteToMove) return;
    if (_mode == _Mode.online && !_isMyTurn) return;
    final piece = _engine.board[r][c];
    if (_selected == null) {
      if (piece != null && piece.white == _engine.whiteToMove) {
        _select(r, c);
      }
      return;
    }
    if (_selected == (r, c)) {
      setState(() {
        _selected = null;
        _targets = {};
        _selectionMoves = [];
      });
      return;
    }
    if (_targets.contains((r, c))) {
      _tryMove(_selected!, (r, c));
      return;
    }
    if (piece != null && piece.white == _engine.whiteToMove) {
      _select(r, c);
    } else {
      setState(() {
        _selected = null;
        _targets = {};
        _selectionMoves = [];
      });
    }
  }

  void _select(int r, int c) {
    final moves = _engine.legalMoves(row: r, col: c);
    setState(() {
      _selected = (r, c);
      _selectionMoves = moves;
      _targets = {for (final m in moves) (m.toRow, m.toCol)};
    });
  }

  Future<void> _tryMove((int, int) from, (int, int) to) async {
    final candidates = _selectionMoves
        .where((m) => m.toRow == to.$1 && m.toCol == to.$2)
        .toList();
    if (candidates.isEmpty) return;
    ChessMove move;
    if (candidates.length > 1) {
      final promo = await _askPromotion();
      if (promo == null) return;
      move = candidates.firstWhere(
        (m) => m.promotion == promo,
        orElse: () => candidates.first,
      );
    } else {
      move = candidates.first;
    }
    final movingWhite = _engine.whiteToMove;
    final moving = _engine.board[move.fromRow][move.fromCol];
    final captured =
        move.isEnPassant || _engine.board[move.toRow][move.toCol] != null;
    _pendingLogEntry = {
      'kind': 'move',
      'color': movingWhite ? 'w' : 'b',
      'label': '${move.fromSquare}-${move.toSquare}',
      'm': {
        'fr': move.fromRow,
        'fc': move.fromCol,
        'tr': move.toRow,
        'tax': _engine.absCol(move.toRow, move.toCol),
        'promo': move.promotion == null
            ? null
            : switch (move.promotion!) {
                PieceType.queen => 'q',
                PieceType.rook => 'r',
                PieceType.bishop => 'b',
                PieceType.knight => 'n',
                _ => null,
              },
        'cap': captured,
        'ep': move.isEnPassant,
        'castle': move.isCastleKingside
            ? 'K'
            : move.isCastleQueenside
                ? 'Q'
                : null,
        'dbl': moving?.type == PieceType.pawn &&
            (move.toRow - move.fromRow).abs() == 2,
      },
    };
    _pendingNote = '${move.fromSquare}-${move.toSquare}';
    setState(() {
      _engine.makeMove(move);
      _lastMove = move;
      _selected = null;
      _targets = {};
      _selectionMoves = [];
    });
    _afterMove();
  }

  Future<PieceType?> _askPromotion() {
    return showDialog<PieceType>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Promozione')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Scegli il pezzo per il pedone promosso.')),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final (type, symbol, name) in [
                  (PieceType.queen, 'Q', tr('Regina')),
                  (PieceType.rook, 'R', tr('Torre')),
                  (PieceType.bishop, 'B', tr('Alfiere')),
                  (PieceType.knight, 'N', tr('Cavallo')),
                ])
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(ctx).pop(type),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ChessPieceWidget(
                            type: symbol,
                            isWhite: _engine.whiteToMove,
                            size: 52,
                            style: ProgressService.instance.pieceStyle,
                          ),
                          Text(name, style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _doShift(int delta) {
    if (_over) return;
    if (_mode == _Mode.bot && !_engine.whiteToMove) return;
    if (_mode == _Mode.online && !_isMyTurn) return;
    final shiftWhite = _engine.whiteToMove;
    final ok = _engine.applyShift(delta);
    if (!ok) {
      final reason = _engine.shiftBlockReason(delta);
      if (reason != null) _snack(reason);
      return;
    }
    _pendingLogEntry = {
      'kind': 'shift',
      'color': shiftWhite ? 'w' : 'b',
      'label': delta > 0 ? 'Spostamento a destra' : 'Spostamento a sinistra',
      'd': delta,
    };
    _pendingNote =
        delta > 0 ? 'Spostamento a destra' : 'Spostamento a sinistra';
    setState(() {
      _lastMove = null;
      _selected = null;
      _targets = {};
      _selectionMoves = [];
    });
    _afterMove();
  }

  void _afterMove() {
    String? endResult;
    bool? endWhiteWon;
    if (_engine.isCheckmate) {
      endWhiteWon = !_engine.whiteToMove;
      endResult = '${endWhiteWon ? 'Bianco' : 'Nero'} vince per scacco matto!';
    } else if (_engine.isStalemate) {
      endResult = 'Patta per stallo: nessuna mossa possibile.';
    } else if (_engine.isDrawByFiftyMoves) {
      endResult = 'Patta per la regola delle 50 mosse.';
    }
    if (endResult != null) {
      _engine.markOver(endResult);
    }
    if (_mode == _Mode.online &&
        _roomFormat != ScacchioRoomFormat.legacyApp &&
        _pendingLogEntry != null) {
      _opaque = ScacchioOnlineCodec.appendAction(
        _engine,
        _opaque,
        logEntry: _pendingLogEntry!,
        note: _pendingNote,
      );
    }
    _pendingLogEntry = null;
    _pendingNote = '';
    if (_mode == _Mode.online) {
      final legacy = _roomFormat == ScacchioRoomFormat.legacyApp;
      _pushState(
          endResult != null ? (legacy ? 'finished' : 'over') : 'playing');
    }
    if (endResult != null) {
      _finishGame(whiteWon: endWhiteWon, result: endResult);
    } else if (_mode == _Mode.bot && !_engine.whiteToMove) {
      _scheduleBot();
    }
  }

  void _scheduleBot() {
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted || _over || _mode != _Mode.bot || _engine.whiteToMove) {
        return;
      }
      final action = _engine.pickBotAction(_botLevel, _random);
      setState(() {
        if (action.shift != null) {
          _engine.applyShift(action.shift!);
          _lastMove = null;
        } else if (action.move != null) {
          _engine.makeMove(action.move!);
          _lastMove = action.move;
        }
      });
      _afterMove();
    });
  }

  // ---------- Fine partita ----------

  Future<void> _finishGame(
      {required bool? whiteWon, required String result}) async {
    if (_over) return;
    final minutes = DateTime.now().difference(_startTime).inMinutes;
    final won = switch (_mode) {
      _Mode.bot => whiteWon == true,
      _Mode.online => whiteWon != null && whiteWon == (_mySeat == 0),
      _Mode.local => false,
    };
    setState(() {
      _over = true;
      _result = result;
      _selected = null;
      _targets = {};
      _selectionMoves = [];
    });
    if (!_recorded) {
      _recorded = true;
      final unlocked = await ProgressService.instance.recordGameFinished(
        game: 'scacchio',
        won: won,
        minutesPlayed: minutes,
      );
      if (mounted) {
        for (final theme in unlocked) {
          _snack(tr('Nuovo tema sbloccato: ${theme.name}!'));
        }
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Partita finita')),
        content: Text(tr(result)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _backToSetup();
            },
            child: Text(tr('Torna alla scelta')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _restartSameMode();
            },
            child: Text(tr('Nuova partita')),
          ),
        ],
      ),
    );
  }

  Future<void> _resign() async {
    if (_over) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Abbandonare la partita?')),
        content: Text(tr('La partita finirà e sarà registrata.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Continua a giocare')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Abbandona')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final loserWhite =
        _mode == _Mode.online ? _mySeat == 0 : _engine.whiteToMove;
    final resultText = _mode == _Mode.bot
        ? 'Hai abbandonato. Vince il Nero.'
        : '${loserWhite ? 'Il Bianco' : 'Il Nero'} abbandona: '
            'vince ${loserWhite ? 'il Nero' : 'il Bianco'}!';
    _engine.markOver(resultText);
    if (_mode == _Mode.online) {
      await _pushState(
        _roomFormat == ScacchioRoomFormat.legacyApp ? 'finished' : 'over',
      );
    }
    _finishGame(
      whiteWon: _mode == _Mode.bot ? false : !loserWhite,
      result: resultText,
    );
  }

  void _restartSameMode() {
    if (_mode == _Mode.online) {
      _backToSetup();
      return;
    }
    if (_mode == _Mode.bot) {
      _startBot();
    } else {
      _startLocal();
    }
  }

  void _backToSetup() {
    _roomSub?.cancel();
    if (_mode == _Mode.online && _roomCode != null && !_leftRoom) {
      _leftRoom = true;
      OnlineService.instance.leaveScacchioRoomBeforeStart(
        _roomCode!,
        isHost: _isHost,
        status: _roomStatus,
      );
    }
    setState(() {
      _started = false;
      _roomCode = null;
      _mySeat = -1;
      _opponentJoined = false;
      _engine.reset();
      _over = false;
      _result = '';
      _lastMove = null;
      _selected = null;
      _targets = {};
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr(message))),
    );
  }

  // ---------- Interfaccia ----------

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('SCACCHIO'),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette),
            tooltip: tr('Temi scacchiera'),
            onPressed: () {
              Navigator.of(context).pushNamed('/temi').then((_) {
                if (mounted) setState(() {});
              });
            },
          ),
        ],
      ),
      body: _started ? _buildGame() : _buildSetup(),
    );
  }

  Widget _buildSetup() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          tr('Scegli come giocare'),
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('In locale'),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(tr('Sullo stesso telefono, senza connessione.')),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _startLocal,
                  icon: const Icon(Icons.people),
                  label: Text(tr('Due giocatori')),
                ),
                const SizedBox(height: 12),
                Text(
                  tr('Contro il Bot'),
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: const TextStyle(fontSize: 14),
                  ),
                  segments: [
                    ButtonSegment(
                      value: 0,
                      label: Text(tr('Facile'), maxLines: 1, softWrap: false),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text(tr('Normale'), maxLines: 1, softWrap: false),
                    ),
                    ButtonSegment(
                      value: 2,
                      label:
                          Text(tr('Difficile'), maxLines: 1, softWrap: false),
                    ),
                  ],
                  selected: {_botLevel},
                  onSelectionChanged: (values) {
                    setState(() => _botLevel = values.first);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _startBot,
                  icon: const Icon(Icons.smart_toy),
                  label: Text(tr('Gioca contro il Bot')),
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
                Text(
                  tr('Online'),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                if (!_onlineAvailable) ...[
                  OnlineAccessCard(
                    onChanged: () {
                      if (mounted) setState(() {});
                    },
                    onPlayLocal: _startLocal,
                  ),
                ] else ...[
                  Text(tr('Crea una stanza e condividi il codice. '
                      'Online si gioca con le regole base.')),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: true,
                        label: Text(tr('Bianco'), maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text(tr('Nero'), maxLines: 1, softWrap: false),
                      ),
                    ],
                    selected: {_createAsWhite},
                    onSelectionChanged: (values) {
                      setState(() => _createAsWhite = values.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _createOnlineRoom,
                    icon: const Icon(Icons.add),
                    label: Text(tr('Crea stanza')),
                  ),
                  const SizedBox(height: 16),
                  Text(tr('Oppure entra con un codice:')),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: tr('Codice stanza'),
                      hintText: tr('Es. K7Q2XA'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _joinOnlineRoom,
                    icon: const Icon(Icons.login),
                    label: Text(tr('Entra nella stanza')),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          title: Text(tr('Come si gioca')),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                tr('SCACCHIO sono gli scacchi classici con una regola in più. '
                    'Al tuo turno, invece di muovere un pezzo, puoi spostare '
                    'la metà superiore della scacchiera di una casa a sinistra '
                    'o a destra. Lo sfasamento massimo è 4 case. Non puoi '
                    'lasciare il tuo Re sotto scacco con lo spostamento e non '
                    'puoi annullare subito lo spostamento appena fatto '
                    'dall\u2019avversario. Lo spostamento può dare scacco o '
                    'scacco matto.'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGame() {
    final inCheck = _engine.isInCheck(_engine.whiteToMove);
    final king = _engine.kingSquare(_engine.whiteToMove);
    String status;
    if (_over) {
      status = _result;
    } else if (_mode == _Mode.online && !_opponentJoined) {
      status = tr('In attesa dell\u2019avversario…');
    } else if (_mode == _Mode.online) {
      status = _isMyTurn
          ? tr('Tocca a te (${_engine.whiteToMove ? 'Bianco' : 'Nero'})')
          : tr(
              'Tocca all\u2019avversario (${_engine.whiteToMove ? 'Bianco' : 'Nero'})');
    } else {
      status = tr('Tocca al ${_engine.whiteToMove ? 'Bianco' : 'Nero'}');
    }
    if (!_over && inCheck) status += tr(' — Scacco!');

    final myTurn = !_over &&
        (_mode != _Mode.online && _mode != _Mode.bot ||
            _mode == _Mode.bot && _engine.whiteToMove ||
            _mode == _Mode.online && _isMyTurn);
    final leftReason = _engine.shiftBlockReason(-ScacchioEngine.step);
    final rightReason = _engine.shiftBlockReason(ScacchioEngine.step);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              tr(status),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_mode == _Mode.online && _roomCode != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Stanza: $_roomCode'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _roomCode!));
                      _snack(tr('Codice copiato.'));
                    },
                    icon: const Icon(Icons.copy),
                    label: Text(tr('Copia')),
                  ),
                ],
              ),
            ),
          ),
        if (_mode == _Mode.online && _roomCode != null)
          const SizedBox(height: 12),
        ChessBoardWidget(
          board: _engine.board,
          theme: _theme,
          pieceStyle: ProgressService.instance.pieceStyle,
          selected: _selected,
          legalTargets: _targets,
          lastMove: _lastMove,
          inCheckSquare: inCheck ? king : null,
          orientationWhite: _orientationWhite,
          showSeam: true,
          boardOffset: _engine.offset,
          onSquareTap: _onSquareTap,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tr('Sposta la metà superiore'),
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      tr('Sfasamento: ${_engine.offset > 0 ? '+' : ''}${_engine.offset}'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var v = -ScacchioEngine.maxShift;
                        v <= ScacchioEngine.maxShift;
                        v++)
                      Container(
                        width: 15,
                        height: 9,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: v == _engine.offset
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context)
                                  .colorScheme
                                  .outline
                                  .withValues(alpha: 0.5),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: myTurn && leftReason == null
                            ? () => _doShift(-ScacchioEngine.step)
                            : null,
                        child: Text(tr('◀ Sinistra')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: myTurn && rightReason == null
                            ? () => _doShift(ScacchioEngine.step)
                            : null,
                        child: Text(tr('Destra ▶')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  tr(myTurn
                      ? (leftReason ??
                          rightReason ??
                          'Al tuo turno puoi spostare invece di muovere un pezzo.')
                      : 'Lo spostamento è disponibile solo al tuo turno.'),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          title: Text(tr('Come si gioca')),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                tr('SCACCHIO sono gli scacchi classici con una regola in più. '
                    'Al tuo turno, invece di muovere un pezzo, puoi spostare '
                    'la metà superiore della scacchiera di una casa a sinistra '
                    'o a destra. Lo sfasamento massimo è 4 case. Non puoi '
                    'lasciare il tuo Re sotto scacco con lo spostamento e non '
                    'puoi annullare subito lo spostamento appena fatto '
                    'dall\u2019avversario. Lo spostamento può dare scacco o '
                    'scacco matto.'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _over ? null : _resign,
                icon: const Icon(Icons.flag),
                label: Text(tr('Abbandona')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _restartSameMode,
                icon: const Icon(Icons.refresh),
                label: Text(tr('Nuova partita')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _backToSetup,
          child: Text(tr('Torna alla scelta')),
        ),
      ],
    );
  }
}
