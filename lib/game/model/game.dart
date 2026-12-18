import 'dart:math';

import 'board.dart';
import 'piece.dart';
import 'piece_bag.dart';

enum GameStatus { playing, paused, over }

/// A snapshot of one game. Immutable; [Game] produces the next snapshot.
class GameState {
  const GameState({
    required this.board,
    required this.active,
    required this.next,
    this.nextRotation = 0,
    this.nextKeystone,
    this.score = 0,
    this.lines = 0,
    this.status = GameStatus.playing,
    this.clearedRows = const [],
    this.clearedColumns = const [],
    this.chain = 0,
    this.beforeClear,
    this.falls = const [],
  });

  final Board board;

  /// Rows removed by the first clear of the lock that produced this state,
  /// as rows of [beforeClear]. Empty on every other state, so a non-empty list marks the
  /// exact moment of a clear.
  final List<int> clearedRows;

  /// Columns that keystones in [clearedRows] removed, top to bottom, by the
  /// same first clear. Empty on every other state.
  final List<int> clearedColumns;

  /// How many clears the lock that produced this state set off: 1 for a
  /// plain clear, 2 or more when falling pebbles filled further rows, 0 on
  /// every other state.
  final int chain;

  /// On the state a clearing lock produced: the board as the piece landed,
  /// before any row cleared. Null on every other state.
  final Board? beforeClear;

  /// With [beforeClear]: for each cell of [board], how many rows its pebble
  /// fell between [beforeClear] and [board], across every clear.
  final List<int> falls;

  final ActivePiece active;
  final PieceType next;

  /// How [next] will be turned when it appears (0–3, clockwise).
  final int nextRotation;

  /// Which pebble of [next] is a keystone (an index into its cells), or null.
  final int? nextKeystone;
  final int score;
  final int lines;
  final GameStatus status;

  /// Starts at 1 and rises every 10 cleared lines.
  int get level => lines ~/ 10 + 1;

  /// Time between automatic one-row drops: 15% faster per level, floored.
  Duration get dropInterval => Duration(milliseconds: max(80, (800 * pow(0.85, level - 1)).round()));

  /// True when the active piece is resting on the floor or a block.
  bool get isGrounded => !board.fits(active.moved(dRow: 1));

  /// Where the active piece would land if hard-dropped.
  ActivePiece get ghost {
    var piece = active;
    while (board.fits(piece.moved(dRow: 1))) {
      piece = piece.moved(dRow: 1);
    }
    return piece;
  }

  GameState copyWith({
    Board? board,
    ActivePiece? active,
    PieceType? next,
    int? nextRotation,
    int? score,
    int? lines,
    GameStatus? status,
  }) => GameState(
    board: board ?? this.board,
    active: active ?? this.active,
    next: next ?? this.next,
    nextRotation: nextRotation ?? this.nextRotation,
    nextKeystone: nextKeystone,
    score: score ?? this.score,
    lines: lines ?? this.lines,
    status: status ?? this.status,
  );
}

/// The rules. Each action takes a state and returns the next one; actions
/// on a game that is not [GameStatus.playing] return the state unchanged.
class Game {
  /// [random] decides both the shape order and each piece's starting turn;
  /// pass a seeded one for a repeatable game.
  Game({Random? random}) : this._(random ?? Random());

  Game._(this._random) : _bag = PieceBag(_random);

  final Random _random;
  final PieceBag _bag;

  /// Points for clearing 1–4 rows at once, multiplied by the level and by
  /// the step of the chain (×2 for the second clear, ×3 for the third…).
  static const lineScores = [0, 100, 300, 500, 800];

  /// Falling pebbles can fill more than four rows at once; each row past
  /// four is worth a quarter of a four-row clear.
  static int rowScore(int rows) => rows <= 4 ? lineScores[rows] : lineScores[4] * rows ~/ 4;

  /// About one stone in [keystoneOdds] is dealt with a keystone pebble.
  static const keystoneOdds = 8;

  /// Points for each pebble a keystone's column takes beyond its cleared
  /// rows, multiplied like a row clear by the level and the chain step.
  static const keystonePebbleScore = 50;

  /// Column/row nudges tried, in order, when a rotation collides.
  static const _kicks = [(0, 0), (0, -1), (0, 1), (0, -2), (0, 2), (-1, 0)];

  GameState start({int width = Board.columns, int height = Board.rows}) {
    final board = Board.empty(width: width, height: height);
    final first = _bag.next();
    final next = _bag.next();
    return GameState(
      board: board,
      active: ActivePiece.spawn(first, width, rotation: _randomTurn(), keystone: _dealKeystone(first)),
      next: next,
      nextRotation: _randomTurn(),
      nextKeystone: _dealKeystone(next),
    );
  }

  /// A random pebble of [type], about one stone in [keystoneOdds]; else null.
  int? _dealKeystone(PieceType type) =>
      _random.nextInt(keystoneOdds) == 0 ? _random.nextInt(type.cells(0).length) : null;

  /// Each piece is dealt in one of its four orientations, chosen at random.
  int _randomTurn() => _random.nextInt(4);

  GameState moveLeft(GameState s) => _shift(s, -1);
  GameState moveRight(GameState s) => _shift(s, 1);

  GameState rotate(GameState s) {
    if (s.status != GameStatus.playing) return s;
    final turned = s.active.rotated();
    for (final (dRow, dCol) in _kicks) {
      final candidate = turned.moved(dRow: dRow, dCol: dCol);
      if (s.board.fits(candidate)) return s.copyWith(active: candidate);
    }
    return s;
  }

  /// Gravity: drop one row. A grounded piece stays put; settling it is
  /// [lock]'s job, so the caller can give the player a moment to slide it.
  GameState tick(GameState s) {
    if (s.status != GameStatus.playing || s.isGrounded) return s;
    return s.copyWith(active: s.active.moved(dRow: 1));
  }

  /// Player-driven drop of one row. Does nothing once grounded, so holding
  /// it never locks a piece early. Earns no points: only cleared rows score.
  GameState softDrop(GameState s) {
    if (s.status != GameStatus.playing || s.isGrounded) return s;
    return s.copyWith(active: s.active.moved(dRow: 1));
  }

  /// Drops straight to the ghost position and locks. Earns no points by
  /// itself: only cleared rows score.
  GameState hardDrop(GameState s) {
    if (s.status != GameStatus.playing) return s;
    return lock(s.copyWith(active: s.ghost));
  }

  GameState togglePause(GameState s) => switch (s.status) {
    GameStatus.playing => s.copyWith(status: GameStatus.paused),
    GameStatus.paused => s.copyWith(status: GameStatus.playing),
    GameStatus.over => s,
  };

  GameState _shift(GameState s, int dCol) {
    if (s.status != GameStatus.playing) return s;
    final moved = s.active.moved(dCol: dCol);
    return s.board.fits(moved) ? s.copyWith(active: moved) : s;
  }

  /// Sets the active piece down, whole, and spawns the next one. A full
  /// row disappears and the pebbles above it fall into the gaps beneath
  /// them, no lower than that row; nothing else moves. If they fill more
  /// rows those clear too, as a chain, each step scoring more than the
  /// last. A keystone in a cleared row takes its whole column with it,
  /// scoring each extra pebble. The game ends when the new piece has no room
  /// to appear.
  GameState lock(GameState s) {
    if (s.status != GameStatus.playing) return s;
    final landed = s.board.lock(s.active);
    var board = landed;
    var firstRows = const <int>[];
    var firstColumns = const <int>[];
    var falls = const <int>[];
    var chain = 0;
    var lines = 0;
    var points = 0;
    while (true) {
      final (board: cleared, :rows, :columns, :keystoneCleared, falls: step) = board.clearRows();
      if (rows.isEmpty) break;
      chain++;
      if (chain == 1) (firstRows, firstColumns) = (rows, columns);
      lines += rows.length;
      points += (rowScore(rows.length) + keystoneCleared * keystonePebbleScore) * s.level * chain;
      // A pebble's total fall: this step's, plus what it fell before it.
      falls = [
        for (var i = 0; i < step.length; i++)
          step[i] + (falls.isEmpty || cleared.at(i ~/ board.width, i % board.width) == null
              ? 0
              : falls[i - step[i] * board.width]),
      ];
      board = cleared;
    }
    final spawned = ActivePiece.spawn(s.next, board.width, rotation: s.nextRotation, keystone: s.nextKeystone);
    final next = _bag.next();
    return GameState(
      board: board,
      active: spawned,
      next: next,
      nextRotation: _randomTurn(),
      nextKeystone: _dealKeystone(next),
      score: s.score + points,
      lines: s.lines + lines,
      clearedRows: firstRows,
      clearedColumns: firstColumns,
      chain: chain,
      beforeClear: chain > 0 ? landed : null,
      falls: falls,
      status: board.fits(spawned) ? GameStatus.playing : GameStatus.over,
    );
  }
}
