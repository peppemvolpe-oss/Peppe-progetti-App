import 'dart:convert';

import 'chess_engine.dart';
import 'scacchio_engine.dart';
import '../l10n/app_locale.dart';

/// Formato di una stanza SCACCHIO sul nodo `rooms`.
enum ScacchioRoomFormat {
  /// Schema canonico v2 condiviso app/sito.
  v2,

  /// Vecchia stanza creata dal sito: host/guest e data JSON.
  legacySite,

  /// Vecchia stanza creata dall'app: seats e data testo.
  legacyApp,
}

class ScacchioRoomException implements Exception {
  ScacchioRoomException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dati opachi del sito conservati dall'app senza ricalcolarli:
/// note, storico, registro mosse, crediti, orologi e catturati.
class ScacchioOpaqueData {
  ScacchioOpaqueData({
    List<dynamic>? notes,
    List<dynamic>? history,
    List<dynamic>? log,
    Map<String, dynamic>? credits,
    Object? clocks,
    Map<String, dynamic>? capturedBy,
  })  : notes = notes ?? <dynamic>[],
        history = history ?? <dynamic>[],
        log = log ?? <dynamic>[],
        credits = credits ?? {'w': 0, 'b': 0},
        clocks = clocks,
        capturedBy = capturedBy ??
            {
              'w': <dynamic>[],
              'b': <dynamic>[],
            };

  List<dynamic> notes;
  List<dynamic> history;
  List<dynamic> log;
  Map<String, dynamic> credits;
  Object? clocks;
  Map<String, dynamic> capturedBy;

  ScacchioOpaqueData copy() => ScacchioOpaqueData(
        notes: List<dynamic>.from(notes),
        history: List<dynamic>.from(history),
        log: List<dynamic>.from(log),
        credits: Map<String, dynamic>.from(credits),
        clocks:
            clocks is Map ? Map<String, dynamic>.from(clocks as Map) : clocks,
        capturedBy: {
          for (final e in capturedBy.entries)
            e.key:
                e.value is List ? List<dynamic>.from(e.value as List) : e.value,
        },
      );
}

/// Stato partita decodificato e validato, pronto per il motore.
class ScacchioDecodedState {
  ScacchioDecodedState({
    required this.board,
    required this.whiteToMove,
    required this.offset,
    required this.castling,
    required this.epRow,
    required this.epAbs,
    required this.halfmove,
    required this.lastShiftByWhite,
    required this.lastShiftPrevOffset,
    required this.over,
    required this.result,
    required this.opaque,
  });

  final List<List<Piece?>> board;
  final bool whiteToMove;
  final int offset;
  final ({bool wK, bool wQ, bool bK, bool bQ}) castling;
  final int? epRow;
  final int? epAbs;
  final int halfmove;
  final bool? lastShiftByWhite;
  final int lastShiftPrevOffset;
  final bool over;
  final String result;
  final ScacchioOpaqueData opaque;

  void applyTo(ScacchioEngine engine) {
    engine.loadCanonical(
      newBoard: board,
      whiteToMove: whiteToMove,
      newOffset: offset,
      castlingRights: castling,
      epRow: epRow,
      epAbs: epAbs,
      halfmove: halfmove,
      lastShiftByWhite: lastShiftByWhite,
      lastShiftPrevOffset: lastShiftPrevOffset,
      isOver: over,
      resultText: result,
    );
  }
}

/// Vista normalizzata di una stanza `rooms`, qualunque formato sia.
class ScacchioRoomInfo {
  ScacchioRoomInfo({
    required this.format,
    required this.status,
    required this.rev,
    required this.ply,
    required this.data,
    required this.hostUid,
    required this.hostName,
    required this.guestUid,
    required this.guestName,
    required this.hostWhite,
    required this.seatUids,
  });

  final ScacchioRoomFormat format;

  /// waiting / playing / over, con finished legacy normalizzato a over.
  final String status;
  final int rev;
  final int ply;
  final String data;
  final String hostUid;
  final String hostName;
  final String guestUid;
  final String guestName;

  /// Colore dell'host: true Bianco, false Nero.
  final bool hostWhite;

  /// UID per colore nelle vecchie stanze app: indice 0 Bianco, 1 Nero.
  final List<String> seatUids;

  bool get guestJoined => guestUid.isNotEmpty;

  /// Posto colore dell'utente: 0 Bianco, 1 Nero, -1 estraneo.
  int seatFor(String uid) {
    if (uid.isEmpty) return -1;
    if (format == ScacchioRoomFormat.legacyApp) {
      final i = seatUids.indexOf(uid);
      return i;
    }
    if (uid == hostUid) return hostWhite ? 0 : 1;
    if (uid == guestUid) return hostWhite ? 1 : 0;
    return -1;
  }

  bool isHost(String uid) => uid.isNotEmpty && uid == hostUid;
}

/// Codec canonico v2 e lettori delle forme precedenti.
class ScacchioOnlineCodec {
  static String get variantMessage =>
      tr('Questa stanza usa regole speciali: aprila dal sito, '
          'nell\u2019app si gioca con le regole base.');
  static String get invalidMessage => tr(
      'Stanza non valida o non compatibile con questa versione dell\u2019app.');

  static Map<String, dynamic> baseOptions() => {
        'mode': 'pvp',
        'step': 1,
        'maxshift': 4,
        'clock': 0,
        'blockcheck': false,
        'antiloop': true,
        'ownhalf': false,
        'swap': false,
        'earn': false,
        'bishop4': false,
        'botlevel': 'normale',
        'sound': true,
      };

  static String _typeCode(PieceType type) => switch (type) {
        PieceType.king => 'k',
        PieceType.queen => 'q',
        PieceType.rook => 'r',
        PieceType.bishop => 'b',
        PieceType.knight => 'n',
        PieceType.pawn => 'p',
      };

  static PieceType? _typeFromCode(String code) => switch (code) {
        'k' => PieceType.king,
        'q' => PieceType.queen,
        'r' => PieceType.rook,
        'b' => PieceType.bishop,
        'n' => PieceType.knight,
        'p' => PieceType.pawn,
        _ => null,
      };

  /// Mappa stato `s` nel formato del sito.
  static Map<String, dynamic> encodeStateMap(
    ScacchioEngine engine, {
    ScacchioOpaqueData? opaque,
  }) {
    final o = opaque ?? ScacchioOpaqueData();
    final castling = engine.castling;
    final epRow = engine.enPassantRow;
    final epAbs = engine.enPassantAbsCol;
    return <String, dynamic>{
      'board': [
        for (final row in engine.board)
          [
            for (final p in row)
              p == null
                  ? null
                  : {'t': _typeCode(p.type), 'c': p.white ? 'w' : 'b'},
          ],
      ],
      'offset': engine.offset,
      'turn': engine.whiteToMove ? 'w' : 'b',
      'castling': {
        'wK': castling.wK,
        'wQ': castling.wQ,
        'bK': castling.bK,
        'bQ': castling.bQ,
      },
      'ep': (epRow == null || epAbs == null)
          ? null
          : {
              'r': epRow,
              'ax': epAbs,
              // Casa del pedone che ha fatto il doppio passo:
              // informativa per il sito, derivata dal turno.
              'pr': engine.whiteToMove ? epRow - 1 : epRow + 1,
              'pax': epAbs,
            },
      'halfmove': engine.halfmoveClock,
      'credits': o.credits,
      'lastShift': engine.lastShiftByWhite == null
          ? null
          : {
              'by': engine.lastShiftByWhite! ? 'w' : 'b',
              'prevOffset': engine.lastShiftPrevOffset,
            },
      'over': engine.over,
      'result': engine.result,
      'clocks': o.clocks,
      'capturedBy': o.capturedBy,
      '_counted': false,
      '_sounded': false,
    };
  }

  /// Codifica lo stato nel JSON del sito `{g,s,n,h,l}`.
  /// [opaque] conserva note/storico/registro ricevuti dal sito.
  static String encode(
    ScacchioEngine engine, {
    ScacchioOpaqueData? opaque,
  }) {
    final o = opaque ?? ScacchioOpaqueData();
    return jsonEncode({
      'g': baseOptions(),
      's': encodeStateMap(engine, opaque: o),
      'n': o.notes,
      'h': o.history,
      'l': o.log,
    });
  }

  /// Appende un'azione app a note/storico/registro nel formato sito,
  /// solo se lo storico ricevuto è coerente (h = l + 1). Così il
  /// `ply` del sito, pari alla lunghezza del registro, non va indietro.
  static ScacchioOpaqueData appendAction(
    ScacchioEngine engine,
    ScacchioOpaqueData opaque, {
    required Map<String, dynamic> logEntry,
    required String note,
  }) {
    final next = opaque.copy();
    if (next.history.length != next.log.length + 1) return next;
    next.log.add(logEntry);
    next.notes.add(note);
    next.history.add(encodeStateMap(engine, opaque: next));
    return next;
  }

  static bool _isBaseOptions(Map<dynamic, dynamic> g) {
    bool flag(String key) => g[key] == true;
    return g['mode'] == 'pvp' &&
        g['step'] == 1 &&
        g['maxshift'] == 4 &&
        g['clock'] == 0 &&
        !flag('blockcheck') &&
        g['antiloop'] != false &&
        !flag('ownhalf') &&
        !flag('swap') &&
        !flag('earn') &&
        !flag('bishop4');
  }

  /// Decodifica e valida il JSON sito/v2.
  /// Lancia [ScacchioRoomException] con messaggio chiaro se la stanza
  /// usa regole speciali o i dati non sono validi.
  static ScacchioDecodedState decode(String data) {
    Object? raw;
    try {
      raw = jsonDecode(data);
    } catch (_) {
      throw ScacchioRoomException(invalidMessage);
    }
    if (raw is! Map) throw ScacchioRoomException(invalidMessage);
    final g = raw['g'];
    final s = raw['s'];
    if (g is! Map || s is! Map) {
      throw ScacchioRoomException(invalidMessage);
    }
    if (!_isBaseOptions(g)) {
      throw ScacchioRoomException(variantMessage);
    }
    final rawBoard = s['board'];
    if (rawBoard is! List || rawBoard.length != 8) {
      throw ScacchioRoomException(invalidMessage);
    }
    final board = <List<Piece?>>[];
    var whiteKings = 0;
    var blackKings = 0;
    for (final rawRow in rawBoard) {
      if (rawRow is! List || rawRow.length != 8) {
        throw ScacchioRoomException(invalidMessage);
      }
      final row = <Piece?>[];
      for (final cell in rawRow) {
        if (cell == null) {
          row.add(null);
          continue;
        }
        if (cell is! Map) throw ScacchioRoomException(invalidMessage);
        final type = _typeFromCode('${cell['t']}');
        final color = cell['c'];
        if (type == null || (color != 'w' && color != 'b')) {
          throw ScacchioRoomException(invalidMessage);
        }
        final white = color == 'w';
        if (type == PieceType.king) {
          if (white) {
            whiteKings++;
          } else {
            blackKings++;
          }
        }
        row.add(Piece(type, white, moved: true));
      }
      board.add(row);
    }
    if (whiteKings != 1 || blackKings != 1) {
      throw ScacchioRoomException(invalidMessage);
    }
    int intIn(Object? v, int min, int max, int fallback) {
      if (v is num && v.isFinite) {
        return v.round().clamp(min, max);
      }
      return fallback;
    }

    final offsetRaw = s['offset'];
    if (offsetRaw is! num || offsetRaw < -4 || offsetRaw > 4) {
      throw ScacchioRoomException(invalidMessage);
    }
    final castlingRaw = s['castling'];
    bool cast(String key) => castlingRaw is Map && castlingRaw[key] == true;
    int? epRow;
    int? epAbs;
    final ep = s['ep'];
    if (ep is Map) {
      final r = ep['r'];
      final ax = ep['ax'];
      if (r is num && ax is num && r >= 0 && r <= 7 && ax >= -4 && ax <= 11) {
        epRow = r.round();
        epAbs = ax.round();
      }
    }
    bool? lastByWhite;
    var lastPrev = 0;
    final lastShift = s['lastShift'];
    if (lastShift is Map &&
        (lastShift['by'] == 'w' || lastShift['by'] == 'b')) {
      lastByWhite = lastShift['by'] == 'w';
      lastPrev = intIn(lastShift['prevOffset'], -4, 4, 0);
    }
    List<dynamic> listOrEmpty(Object? v, int max) =>
        v is List ? v.take(max).toList() : <dynamic>[];
    Map<String, dynamic> mapOr(Object? v, Map<String, dynamic> fallback) => v
            is Map
        ? Map<String, dynamic>.from(v.map((k, value) => MapEntry('$k', value)))
        : fallback;
    final capturedRaw = s['capturedBy'];
    return ScacchioDecodedState(
      board: board,
      whiteToMove: s['turn'] != 'b',
      offset: offsetRaw.round(),
      castling: (
        wK: cast('wK'),
        wQ: cast('wQ'),
        bK: cast('bK'),
        bQ: cast('bQ'),
      ),
      epRow: epRow,
      epAbs: epAbs,
      halfmove: intIn(s['halfmove'], 0, 100000, 0),
      lastShiftByWhite: lastByWhite,
      lastShiftPrevOffset: lastPrev,
      over: s['over'] == true,
      result: s['result'] is String
          ? (s['result'] as String).substring(
              0,
              (s['result'] as String).length > 200
                  ? 200
                  : (s['result'] as String).length,
            )
          : '',
      opaque: ScacchioOpaqueData(
        notes: listOrEmpty(raw['n'], 500),
        history: listOrEmpty(raw['h'], 500),
        log: listOrEmpty(raw['l'], 500),
        credits: mapOr(s['credits'], {'w': 0, 'b': 0}),
        clocks: s['clocks'] is Map
            ? Map<String, dynamic>.from(
                (s['clocks'] as Map).map((k, v) => MapEntry('$k', v)))
            : null,
        capturedBy: capturedRaw is Map
            ? {
                'w': listOrEmpty(capturedRaw['w'], 16),
                'b': listOrEmpty(capturedRaw['b'], 16),
              }
            : {
                'w': <dynamic>[],
                'b': <dynamic>[],
              },
      ),
    );
  }

  /// Riconosce e normalizza una stanza in qualunque formato noto.
  static ScacchioRoomInfo parseRoom(Map<String, dynamic> room) {
    String str(Object? v) => v is String ? v : '';
    int integer(Object? v) => v is num ? v.round() : 0;
    Map<dynamic, dynamic> mapOf(Object? v) =>
        v is Map ? v : const <dynamic, dynamic>{};

    final rawStatus = str(room['status']);
    final status = switch (rawStatus) {
      'waiting' => 'waiting',
      'over' || 'finished' => 'over',
      _ => 'playing',
    };
    final host = mapOf(room['host']);
    final guest = mapOf(room['guest']);
    final seats = mapOf(room['seats']);
    final seatUids = <String>[
      str(mapOf(seats['0'])['uid']),
      str(mapOf(seats['1'])['uid']),
    ];
    final isV2 = room['v'] == 2;
    final hasSiteShape = room.containsKey('host');
    final format = isV2
        ? ScacchioRoomFormat.v2
        : hasSiteShape
            ? ScacchioRoomFormat.legacySite
            : ScacchioRoomFormat.legacyApp;
    final hostUid = str(room['hostUid']).isNotEmpty
        ? str(room['hostUid'])
        : str(host['uid']).isNotEmpty
            ? str(host['uid'])
            : seatUids[0];
    final guestUid = str(room['guestUid']).isNotEmpty
        ? str(room['guestUid'])
        : str(guest['uid']).isNotEmpty
            ? str(guest['uid'])
            : (format == ScacchioRoomFormat.legacyApp ? seatUids[1] : '');
    return ScacchioRoomInfo(
      format: format,
      status: status,
      rev: integer(room['rev']),
      ply: integer(room['ply']),
      data: str(room['data']),
      hostUid: hostUid,
      hostName: str(room['hostName']).isNotEmpty
          ? str(room['hostName'])
          : str(host['name']),
      guestUid: guestUid,
      guestName: str(guest['name']).isNotEmpty
          ? str(guest['name'])
          : str(mapOf(seats['1'])['name']),
      hostWhite: room['hostColor'] != 'b',
      seatUids: seatUids,
    );
  }

  /// Valida i dati partita di una stanza prima di entrarci.
  /// Le vecchie stanze app in testo sono accettate così come sono.
  static void validateRoomData(ScacchioRoomInfo info) {
    if (info.data.isEmpty) {
      throw ScacchioRoomException(invalidMessage);
    }
    if (info.format == ScacchioRoomFormat.legacyApp) return;
    decode(info.data);
  }
}
