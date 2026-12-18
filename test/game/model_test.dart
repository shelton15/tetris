import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tetris/game/model/board.dart';
import 'package:tetris/game/model/game.dart';
import 'package:tetris/game/model/piece.dart';
import 'package:tetris/game/model/piece_bag.dart';

/// A 10×20 board whose bottom rows are [bottom]; everything above is empty.
Board boardWith(List<String> bottom) =>
    Board.fromRows([for (var i = 0; i < 20 - bottom.length; i++) '..........', ...bottom]);

GameState stateWith(Board board, ActivePiece active, {PieceType next = PieceType.arch}) =>
    GameState(board: board, active: active, next: next);

void main() {
  group('PieceType', () {
    test('every stone has 3 or 5 cells, inside its box in every rotation', () {
      for (final type in PieceType.values) {
        expect(type.cells(0).length, anyOf(3, 5), reason: 'no four-square shapes');
        for (var r = 0; r < 4; r++) {
          final cells = type.cells(r);
          expect(cells.toSet(), hasLength(type.cells(0).length), reason: '$type r$r');
          for (final c in cells) {
            expect(c.row, inInclusiveRange(0, type.boxSize - 1));
            expect(c.col, inInclusiveRange(0, type.boxSize - 1));
          }
        }
      }
    });

    test('four clockwise turns return to the spawn state', () {
      for (final type in PieceType.values) {
        expect(type.cells(4), type.cells(0));
      }
    });

    test('stones have distinct rotation states', () {
      expect(PieceType.arch.cells(1).toSet(), isNot(PieceType.arch.cells(0).toSet()));
      expect(PieceType.pillar.cells(1), [for (var r = 0; r < 5; r++) (row: r, col: 2)]);
    });

    test('spawn is centred', () {
      expect(ActivePiece.spawn(PieceType.pillar, Board.columns).col, 3);
      expect(ActivePiece.spawn(PieceType.wedge, Board.columns).col, 4);
      expect(ActivePiece.spawn(PieceType.arch, Board.columns).col, 4);
    });
  });

  group('Board', () {
    test('fits rejects walls, floor and settled blocks', () {
      final board = boardWith(['#.........']);
      const o = PieceType.wedge;
      expect(board.fits(const ActivePiece(o, row: 0, col: 0)), isTrue);
      expect(board.fits(const ActivePiece(o, row: 0, col: -1)), isFalse);
      expect(board.fits(const ActivePiece(o, row: 0, col: 9)), isFalse);
      expect(board.fits(const ActivePiece(o, row: 19, col: 4)), isFalse);
      expect(board.fits(const ActivePiece(o, row: 18, col: 0)), isFalse);
      expect(board.fits(const ActivePiece(o, row: 18, col: 1)), isTrue);
    });

    test('a full line disappears and the pebbles above fall into the gaps beneath them', () {
      final board = boardWith(['#.........', '.#........', '##########', '#.#.......']);
      final (board: after, :rows, :falls, columns: _, keystoneCleared: _) = board.clearRows();
      expect(rows, [18]);
      expect(after.at(18, 0), isNotNull, reason: 'fell two rows, through the gap at 17');
      expect(after.at(18, 1), isNotNull, reason: 'fell one row into the cleared line');
      expect(after.at(17, 0), isNull);
      expect(falls[18 * 10 + 0], 2);
      expect(falls[18 * 10 + 1], 1);
      expect([after.at(19, 0), after.at(19, 1), after.at(19, 2)], [isNotNull, isNull, isNotNull],
          reason: 'pebbles below the cleared line never move');
      expect(falls[19 * 10 + 0], 0);
    });

    test('pebbles never fall below the cleared line, even into a gap there', () {
      final (board: after, rows: _, falls: _, columns: _, keystoneCleared: _) = boardWith(['#.........', '##########', '.#########']).clearRows();
      expect(after.at(18, 0), isNotNull);
      expect(after.at(19, 0), isNull, reason: 'the gap below the cleared line stays open');
    });

    test('no full rows returns the same board', () {
      final board = boardWith(['#########.']);
      final result = board.clearRows();
      expect(identical(result.board, board), isTrue);
      expect(result.rows, isEmpty);
      expect(result.falls, isEmpty);
    });
  });

  test('PieceBag deals every shape once per 7', () {
    final bag = PieceBag(Random(1));
    for (var round = 0; round < 3; round++) {
      final dealt = {for (var i = 0; i < 7; i++) bag.next()};
      expect(dealt, PieceType.values.toSet());
    }
  });

  group('Game', () {
    final game = Game(random: Random(1));

    test('start spawns a piece and a preview on an 11 × 22 well', () {
      final s = game.start();
      expect((s.board.width, s.board.height), (11, 22));
      expect(s.status, GameStatus.playing);
      expect(s.board.fits(s.active), isTrue);
      expect(s.active.row, 0);
      expect(s.level, 1);
    });

    test('pieces arrive turned at random, as the preview showed', () {
      final g = Game(random: Random(3));
      var s = g.start();
      final turns = <int>{};
      for (var i = 0; i < 40 && s.status == GameStatus.playing; i++) {
        final (next, turn) = (s.next, s.nextRotation);
        s = g.lock(s.copyWith(active: s.ghost));
        if (s.status != GameStatus.playing) break;
        expect(s.active.type, next);
        expect(s.active.rotation, turn, reason: 'spawns the way the preview showed');
        expect(s.active.row, 0);
        turns.add(turn);
      }
      expect(turns.length, greaterThan(1), reason: 'not always the same orientation');
    });

    test('every orientation of every shape fits at the spawn point', () {
      for (final type in PieceType.values) {
        for (var r = 0; r < 4; r++) {
          expect(Board.empty().fits(ActivePiece.spawn(type, Board.columns, rotation: r)), isTrue, reason: '$type turn $r');
        }
      }
    });

    test('moves are blocked by walls', () {
      var s = stateWith(Board.empty(), const ActivePiece(PieceType.wedge, row: 0, col: 0));
      s = game.moveLeft(s);
      expect(s.active.col, 0);
      s = game.moveRight(s);
      expect(s.active.col, 1);
    });

    test('rotation kicks off the wall', () {
      // Upright pillar hugging the right wall: laying it flat needs a nudge left.
      final s = stateWith(Board.empty(), const ActivePiece(PieceType.pillar, row: 5, col: 8, rotation: 1));
      final r = game.rotate(s);
      expect(r.active.rotation, 2);
      expect(r.active.col, 6);
      expect(r.board.fits(r.active), isTrue);
    });

    test('rotation is refused when no kick fits', () {
      // Vertical I in a 1-wide shaft: no flat position fits anywhere.
      final shaft = Board.fromRows([for (var i = 0; i < 20; i++) '####.#####']);
      final s = stateWith(shaft, const ActivePiece(PieceType.pillar, row: 4, col: 2, rotation: 1));
      expect(game.rotate(s), same(s));
    });

    test('hard drop locks, clears a line and scores', () {
      final s = stateWith(boardWith(['##.....###']), ActivePiece.spawn(PieceType.pillar, 10), next: PieceType.wedge);
      final after = game.hardDrop(s);
      expect(after.lines, 1);
      expect(after.clearedRows, [19]);
      expect(game.moveLeft(after).clearedRows, isEmpty);
      expect(after.score, 100, reason: 'only the cleared row scores');
      expect(after.active.type, PieceType.wedge);
      expect(after.board.at(19, 0), isNull, reason: 'the full row was removed');
    });

    test('tick falls, then waits on the floor until locked', () {
      var s = stateWith(boardWith([]), const ActivePiece(PieceType.wedge, row: 17, col: 0));
      s = game.tick(s);
      expect(s.active.row, 18);
      expect(s.isGrounded, isTrue);
      expect(game.tick(s), same(s));
      expect(game.softDrop(s), same(s), reason: 'soft drop never locks');
      s = game.lock(s);
      expect(s.board.at(19, 0), PieceType.wedge);
      expect(s.active.type, PieceType.arch);
    });

    test('game ends when the next piece cannot spawn', () {
      // Two columns stacked to one row below the top.
      final board = Board.fromRows(['..........', for (var i = 0; i < 19; i++) '....##....']);
      final s = stateWith(board, const ActivePiece(PieceType.wedge, row: 18, col: 0), next: PieceType.wedge);
      final over = game.lock(game.tick(s));
      expect(over.status, GameStatus.over);
      expect(game.moveLeft(over), same(over));
    });

    test('paused games ignore input until resumed', () {
      final s = game.togglePause(game.start());
      expect(s.status, GameStatus.paused);
      expect(game.tick(s), same(s));
      expect(game.togglePause(s).status, GameStatus.playing);
    });

    test('level rises every 10 lines and drops speed up', () {
      final s = game.start();
      expect(s.copyWith(lines: 9).level, 1);
      expect(s.copyWith(lines: 10).level, 2);
      expect(s.copyWith(lines: 10).dropInterval, lessThan(s.dropInterval));
      expect(s.copyWith(lines: 500).dropInterval, const Duration(milliseconds: 80));
    });

    test('moving and dropping without clearing scores nothing', () {
      var s = stateWith(Board.empty(), ActivePiece.spawn(PieceType.arch, Board.columns));
      s = game.softDrop(game.softDrop(game.moveLeft(s)));
      s = game.hardDrop(s);
      expect(s.score, 0);
    });

    test('a landing piece stays whole when it clears no line', () {
      // A cross landing on the floor: its two arms hang over open cells.
      final s = stateWith(boardWith([]), const ActivePiece(PieceType.cross, row: 17, col: 0));
      final after = game.lock(s);
      expect([after.board.at(18, 0), after.board.at(18, 2)], [PieceType.cross, PieceType.cross]);
      expect([after.board.at(19, 0), after.board.at(19, 2)], [isNull, isNull], reason: 'the gaps stay open');
      expect((after.chain, after.beforeClear, after.falls), (0, null, const <int>[]));
    });

    test('pebbles that fall to fill the cleared line can complete it again, as a chain', () {
      // The pillar completes row 18. When it clears, row 17 drops into it
      // and the pebble at the top right falls through row 17's gap to fill
      // the last space, so row 18 clears again. Row 19 never moves.
      final s = stateWith(
        boardWith(['.........#', '#########.', '##.....###', '#.########']),
        const ActivePiece(PieceType.pillar, row: 16, col: 2),
      );
      final after = game.lock(s);
      expect(after.chain, 2);
      expect(after.lines, 2);
      expect(after.clearedRows, [18], reason: 'the rows of the first clear');
      expect(after.score, 100 * 1 + 100 * 2, reason: 'the second clear of a chain scores double');
      expect(after.beforeClear!.at(18, 2), PieceType.pillar, reason: 'the board as the piece landed');
      expect([for (var c = 0; c < 10; c++) after.board.at(19, c) != null].where((x) => x), hasLength(9));
      expect(after.board.at(19, 1), isNull);
      expect([for (var r = 0; r < 19; r++) for (var c = 0; c < 10; c++) after.board.at(r, c)].nonNulls, isEmpty);
      final moved = game.moveLeft(after);
      expect(moved.chain, 0, reason: 'clear details mark only the lock that set them off');
      expect(moved.beforeClear, isNull);
      expect(moved.falls, isEmpty);
    });

    test('falls add up across a chain', () {
      // Row 18 clears and row 17 drops in, filling it again with the pebble
      // from row 15. The pebble at row 14 falls 3 rows in the first clear
      // and 1 more in the second, ending on row 18.
      final s = stateWith(
        boardWith(['.....#....', '#.........', '..........', '.#########', '##.....###', '.#########']),
        const ActivePiece(PieceType.pillar, row: 16, col: 2),
      );
      final after = game.lock(s);
      expect(after.chain, 2);
      expect(after.board.at(18, 5), isNotNull);
      expect(after.falls[18 * 10 + 5], 4);
    });

    test('a plain clear is a chain of one', () {
      final after = game.hardDrop(stateWith(boardWith(['##.....###']), ActivePiece.spawn(PieceType.pillar, 10)));
      expect(after.chain, 1);
    });

    test('falling pebbles can fill more than four rows; each extra row still scores', () {
      expect(Game.rowScore(4), 800);
      expect(Game.rowScore(5), 1000);
    });

    test('score multiplies by level', () {
      final s = stateWith(boardWith(['##.....###']), ActivePiece.spawn(PieceType.pillar, 10)).copyWith(lines: 20);
      final after = game.hardDrop(s);
      expect(after.score, 100 * 3);
    });
  });

  group('Keystones', () {
    final game = Game(random: Random(3));

    test('a keystone in a cleared row clears its whole column', () {
      // Row 19 is full and holds a keystone in column 4, which also has
      // pebbles above (rows 17–18) and is the only column with any.
      final board = boardWith(['....#.....', '....#.....', '####K#####']);
      final (board: after, :rows, :columns, :keystoneCleared, falls: _) = board.clearRows();
      expect(rows, [19]);
      expect(columns, [4]);
      expect(keystoneCleared, 2, reason: 'the two pebbles above, beyond the row itself');
      expect([for (var r = 0; r < 20; r++) for (var c = 0; c < 10; c++) after.at(r, c)].nonNulls, isEmpty);
    });

    test('the column goes top to bottom, below the cleared row too', () {
      final board = boardWith(['#.........', '##K#######', '#.##..####']);
      final (board: after, rows: _, :columns, :keystoneCleared, falls: _) = board.clearRows();
      expect(columns, [2]);
      expect(keystoneCleared, 1, reason: 'the pebble in row 19 under the keystone');
      expect(after.at(19, 2), isNull);
      expect(after.at(19, 0), isNotNull, reason: 'other columns keep their lower pebbles');
      expect(after.at(18, 0), isNotNull, reason: 'and their pebbles above still fall into the gap');
    });

    test('a keystone outside the cleared rows stays put and falls with its pebble', () {
      final board = boardWith(['...K......', '...#......', '##########']);
      final (board: after, :columns, falls: _, rows: _, keystoneCleared: _) = board.clearRows();
      expect(columns, isEmpty);
      expect(after.isKeystone(18, 3), isTrue, reason: 'fell one row with its pebble');
      expect(after.isKeystone(17, 3), isFalse);
    });

    test('a piece keeps its keystone pebble through turns and locks it in place', () {
      // The pillar's middle pebble (index 2) is the keystone.
      var s = stateWith(boardWith([]), const ActivePiece(PieceType.pillar, row: 5, col: 2, keystone: 2));
      expect(s.active.keystoneCell, (row: 7, col: 4));
      s = game.rotate(s);
      expect(s.active.keystoneCell, (row: 7, col: 4), reason: 'the middle stays the middle');
      s = game.rotate(game.rotate(game.rotate(game.moveLeft(s))));
      final landed = game.hardDrop(s);
      expect(landed.board.isKeystone(19, 3), isTrue);
      expect(landed.board.isKeystone(19, 2), isFalse);
    });

    test('a keystone clear scores its extra pebbles and records the column', () {
      final s = stateWith(
        boardWith(['......#...', '......#...', '##.....###']),
        const ActivePiece(PieceType.pillar, row: 17, col: 2, keystone: 4),
      );
      final after = game.lock(s);
      expect(after.clearedRows, [19]);
      expect(after.clearedColumns, [6]);
      expect(after.score, 100 + 2 * Game.keystonePebbleScore);
      expect(after.board.at(17, 6), isNull);
      expect(game.moveLeft(after).clearedColumns, isEmpty);
    });

    test('about one stone in eight is dealt with a keystone, shown before it plays', () {
      var s = game.start();
      var keystones = 0;
      for (var i = 0; i < 800; i++) {
        final (shownType, shownKey) = (s.next, s.nextKeystone);
        if (shownKey != null) {
          keystones++;
          expect(shownKey, inInclusiveRange(0, shownType.cells(0).length - 1));
        }
        s = game.lock(
          GameState(
            board: Board.empty(),
            active: s.active,
            next: s.next,
            nextRotation: s.nextRotation,
            nextKeystone: s.nextKeystone,
          ),
        );
        expect((s.active.type, s.active.keystone), (shownType, shownKey), reason: 'the preview tells the truth');
      }
      expect(keystones, inInclusiveRange(60, 150));
    });
  });
}
