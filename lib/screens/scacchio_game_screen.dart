import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chess_engine.dart';
import '../models/scacchio_engine.dart';
import '../services/auth_service.dart';
import '../services/online_service.dart';
import '../services/progress_service.dart';
import '../theme/board_themes.dart';
import '../widgets/chess_board.dart';
import '../widgets/chess_piece.dart';
import '../widgets/online_access_card.dart';

enum _Mode { local, bot, online }

/// SCACCHIO: scacchi classici con lo spostamento della metà superiore.
/// In locale (due giocatori o contro il Bot) oppure online in una
/// stanza con codice (nodo "rooms").
class ScacchioGameScreen extends StatefulWidget {
  const ScacchioGameScreen({super.key});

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
  bool _iResigned = false;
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
  void dispose() {
    _roomSub?.cancel();
    _codeController.dispose();
    if (_mode == _Mode.online && _roomCode != null && !_leftRoom) {
      OnlineService.instance.leaveRoom('rooms', _roomCode!, _mySeat);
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

  void _startBot() {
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

  Future<void> _createOnlineRoom() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      _snack(AuthService.instance.isSignedIn
          ? 'Servizio online momentaneamente non disponibile.'
          : 'Accedi con il tuo account per giocare online.');
      return;
    }
    final code = await OnlineService.instance.createRoom(
      node: 'rooms',
      initialData: _engine.serialize(),
      seats: {
        '0': {'uid': uid, 'name': OnlineService.instance.displayName},
        '1': {'uid': '', 'name': ''},
      },
    );
    if (code == null) {
      if (mounted)
        _snack('Non è stato possibile creare la stanza. '
            'Controlla la connessione e riprova.'
            '${AuthService.instance.diagnosticCode == 'nessuno' ? '' : ' (codice: ${AuthService.instance.diagnosticCode})'}');
      return;
    }
    setState(() {
      _engine.reset();
      _mode = _Mode.online;
      _roomCode = code;
      _mySeat = 0;
      _ply = 0;
      _rev = 0;
      _lastData = _engine.serialize();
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
  }

  Future<void> _joinOnlineRoom() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      _snack('Scrivi il codice della stanza.');
      return;
    }
    final seat = await OnlineService.instance.joinRoom(
      node: 'rooms',
      code: code,
    );
    if (seat < 0) {
      if (mounted)
        _snack(AuthService.instance.diagnosticCode == 'nessuno'
            ? 'Stanza non trovata o piena.'
            : 'Non è stato possibile entrare nella stanza. '
                'Controlla la connessione e riprova.'
                ' (codice: ${AuthService.instance.diagnosticCode})');
      return;
    }
    setState(() {
      _engine.reset();
      _mode = _Mode.online;
      _roomCode = code;
      _mySeat = seat;
      _ply = 0;
      _rev = 0;
      _lastData = '';
      _opponentJoined = true;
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
  }

  void _listenRoom() {
    _roomSub?.cancel();
    final code = _roomCode;
    if (code == null) return;
    _roomSub = OnlineService.instance.listenRoom('rooms', code).listen(
      (event) {
        if (!mounted || event.isEmpty) return;
        final data = event['data'] as String?;
        final status = event['status'] as String?;
        final seats = event['seats'] as Map?;
        var joined = _opponentJoined;
        if (seats != null) {
          final other = _mySeat == 0 ? '1' : '0';
          final seat = seats[other] as Map?;
          final uid = seat?['uid'] as String? ?? '';
          joined = uid.isNotEmpty;
        }
        if (data != null && data.isNotEmpty && data != _lastData) {
          _lastData = data;
          setState(() {
            _engine.loadSerialized(data);
            _selected = null;
            _targets = {};
            _selectionMoves = [];
            _lastMove = null;
            _opponentJoined = joined;
          });
          _checkRemoteEnd(status);
        } else if (joined != _opponentJoined) {
          setState(() => _opponentJoined = joined);
        } else if (status == 'finished' && !_over && !_iResigned) {
          // L'avversario ha abbandonato senza muovere: la scacchiera
          // non cambia, quindi arriva solo lo stato "finished".
          _finishGame(
            whiteWon: _mySeat == 0,
            result: 'L\u2019avversario ha abbandonato. Hai vinto!',
          );
        }
      },
    );
  }

  Future<void> _pushState(String status) async {
    if (_roomCode == null) return;
    _ply++;
    _rev++;
    final data = _engine.serialize();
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
    if (_engine.isCheckmate) {
      final whiteWon = !_engine.whiteToMove;
      _finishGame(
        whiteWon: whiteWon,
        result: '${whiteWon ? 'Bianco' : 'Nero'} vince per scacco matto!',
      );
    } else if (_engine.isStalemate) {
      _finishGame(whiteWon: null, result: 'Patta per stallo.');
    } else if (_engine.isDrawByFiftyMoves) {
      _finishGame(
          whiteWon: null, result: 'Patta per la regola delle 50 mosse.');
    } else if (status == 'finished') {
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
        title: const Text('Promozione'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Scegli il pezzo per il pedone promosso.'),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final (type, symbol, name) in const [
                  (PieceType.queen, 'Q', 'Regina'),
                  (PieceType.rook, 'R', 'Torre'),
                  (PieceType.bishop, 'B', 'Alfiere'),
                  (PieceType.knight, 'N', 'Cavallo'),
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
    final ok = _engine.applyShift(delta);
    if (!ok) {
      final reason = _engine.shiftBlockReason(delta);
      if (reason != null) _snack(reason);
      return;
    }
    setState(() {
      _lastMove = null;
      _selected = null;
      _targets = {};
      _selectionMoves = [];
    });
    _afterMove();
  }

  void _afterMove() {
    if (_engine.isCheckmate) {
      final whiteWon = !_engine.whiteToMove;
      _finishGame(
        whiteWon: whiteWon,
        result: '${whiteWon ? 'Bianco' : 'Nero'} vince per scacco matto!',
      );
    } else if (_engine.isStalemate) {
      _finishGame(whiteWon: null, result: 'Patta per stallo.');
    } else if (_engine.isDrawByFiftyMoves) {
      _finishGame(
          whiteWon: null, result: 'Patta per la regola delle 50 mosse.');
    } else if (_mode == _Mode.bot && !_engine.whiteToMove) {
      _scheduleBot();
    }
    if (_mode == _Mode.online) {
      _pushState(_over ? 'finished' : 'playing');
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
          _snack('Nuovo tema sbloccato: ${theme.name}!');
        }
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Partita finita'),
        content: Text(result),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _backToSetup();
            },
            child: const Text('Torna alla scelta'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _restartSameMode();
            },
            child: const Text('Nuova partita'),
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
        title: const Text('Abbandonare la partita?'),
        content: const Text('La partita finirà e sarà registrata.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Continua a giocare'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Abbandona'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final turnWhite = _engine.whiteToMove;
    if (_mode == _Mode.online) {
      _iResigned = true;
      await _pushState('finished');
      if (_roomCode != null && !_leftRoom) {
        _leftRoom = true;
        await OnlineService.instance.leaveRoom('rooms', _roomCode!, _mySeat);
      }
    }
    _finishGame(
      whiteWon: _mode == _Mode.bot ? false : !turnWhite,
      result: _mode == _Mode.bot
          ? 'Hai abbandonato. Vince il Nero.'
          : '${turnWhite ? 'Bianco' : 'Nero'} abbandona. '
              'Vince ${turnWhite ? 'Nero' : 'Bianco'}.',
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
      OnlineService.instance.leaveRoom('rooms', _roomCode!, _mySeat);
    }
    setState(() {
      _started = false;
      _roomCode = null;
      _mySeat = -1;
      _opponentJoined = false;
      _iResigned = false;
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
      SnackBar(content: Text(message)),
    );
  }

  // ---------- Interfaccia ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SCACCHIO'),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette),
            tooltip: 'Temi scacchiera',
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
        const Text(
          'Scegli come giocare',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'In locale',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text('Sullo stesso telefono, senza connessione.'),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _startLocal,
                  icon: const Icon(Icons.people),
                  label: const Text('Due giocatori'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Contro il Bot',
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
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('Facile', maxLines: 1, softWrap: false),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Normale', maxLines: 1, softWrap: false),
                    ),
                    ButtonSegment(
                      value: 2,
                      label: Text('Difficile', maxLines: 1, softWrap: false),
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
                  label: const Text('Gioca contro il Bot'),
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
                const Text(
                  'Online',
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
                  const Text('Crea una stanza e condividi il codice.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _createOnlineRoom,
                    icon: const Icon(Icons.add),
                    label: const Text('Crea stanza'),
                  ),
                  const SizedBox(height: 16),
                  const Text('Oppure entra con un codice:'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Codice stanza',
                      hintText: 'Es. K7Q2XA',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _joinOnlineRoom,
                    icon: const Icon(Icons.login),
                    label: const Text('Entra nella stanza'),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const ExpansionTile(
          title: Text('Come si gioca'),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'SCACCHIO sono gli scacchi classici con una regola in più. '
                'Al tuo turno, invece di muovere un pezzo, puoi spostare '
                'la metà superiore della scacchiera di una casa a sinistra '
                'o a destra. Lo sfasamento massimo è 4 case. Non puoi '
                'lasciare il tuo Re sotto scacco con lo spostamento e non '
                'puoi annullare subito lo spostamento appena fatto '
                'dall\u2019avversario. Lo spostamento può dare scacco o '
                'scacco matto.',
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
      status = 'In attesa dell\u2019avversario…';
    } else if (_mode == _Mode.online) {
      status = _isMyTurn
          ? 'Tocca a te (${_engine.whiteToMove ? 'Bianco' : 'Nero'})'
          : 'Tocca all\u2019avversario (${_engine.whiteToMove ? 'Bianco' : 'Nero'})';
    } else {
      status = 'Tocca al ${_engine.whiteToMove ? 'Bianco' : 'Nero'}';
    }
    if (!_over && inCheck) status += ' — Scacco!';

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
              status,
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
                      'Stanza: $_roomCode',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _roomCode!));
                      _snack('Codice copiato.');
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copia'),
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
                    const Text(
                      'Sposta la metà superiore',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Sfasamento: ${_engine.offset > 0 ? '+' : ''}${_engine.offset}',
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
                        child: const Text('◀ Sinistra'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: myTurn && rightReason == null
                            ? () => _doShift(ScacchioEngine.step)
                            : null,
                        child: const Text('Destra ▶'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  myTurn
                      ? (leftReason ??
                          rightReason ??
                          'Al tuo turno puoi spostare invece di muovere un pezzo.')
                      : 'Lo spostamento è disponibile solo al tuo turno.',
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
        const ExpansionTile(
          title: Text('Come si gioca'),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'SCACCHIO sono gli scacchi classici con una regola in più. '
                'Al tuo turno, invece di muovere un pezzo, puoi spostare '
                'la metà superiore della scacchiera di una casa a sinistra '
                'o a destra. Lo sfasamento massimo è 4 case. Non puoi '
                'lasciare il tuo Re sotto scacco con lo spostamento e non '
                'puoi annullare subito lo spostamento appena fatto '
                'dall\u2019avversario. Lo spostamento può dare scacco o '
                'scacco matto.',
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
                label: const Text('Abbandona'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _restartSameMode,
                icon: const Icon(Icons.refresh),
                label: const Text('Nuova partita'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _backToSetup,
          child: const Text('Torna alla scelta'),
        ),
      ],
    );
  }
}
