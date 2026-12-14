import 'piece.dart';

/// The well of settled blocks. Immutable: every change returns a new board.
class Board {
  /// Cairn's well: 11 columns by 22 rows.
  static const columns = 11;
  static const rows = 22;

  Board.empty({this.width = columns, this.height = rows}) : _cells = List.filled(width * height, null);

  Board._(this.width, this.height, this._cells);

  /// Builds a board from rows of text, top row first: `.` is empty, any other
  /// character is a settled block (stored as [PieceType.wedge]). The width
  /// is the first row's length. Test helper.
  factory Board.fromRows(List<String> rows) {
    final width = rows.first.length;
    final cells = <PieceType?>[
      for (final row in rows)
        for (var c = 0; c < width; c++) row[c] == '.' ? null : PieceType.wedge,
    ];
    return Board._(width, rows.length, cells);
  }

  final int width;
  final int height;
  final List<PieceType?> _cells;

  PieceType? at(int row, int col) => _cells[row * width + col];

  bool isInside(int row, int col) => row >= 0 && row < height && col >= 0 && col < width;

  /// True when every cell of [piece] is inside the well and unoccupied.
  bool fits(ActivePiece piece) =>
      piece.cells.every((c) => isInside(c.row, c.col) && at(c.row, c.col) == null);

  /// Settles [piece] into the board.
  Board lock(ActivePiece piece) {
    final cells = List.of(_cells);
    for (final c in piece.cells) {
      cells[c.row * width + c.col] = piece.type;
    }
    return Board._(width, height, cells);
  }

  /// Removes full rows and drops the rows above them. [rows] lists the
  /// indices of the removed rows as they were before the drop.
  ({Board board, List<int> rows}) clearFullRows() {
    final kept = <List<PieceType?>>[];
    final rows = <int>[];
    for (var r = 0; r < height; r++) {
      final row = _cells.sublist(r * width, (r + 1) * width);
      row.contains(null) ? kept.add(row) : rows.add(r);
    }
    if (rows.isEmpty) return (board: this, rows: const []);
    final cells = [...List<PieceType?>.filled(rows.length * width, null), for (final row in kept) ...row];
    return (board: Board._(width, height, cells), rows: rows);
  }

  /// Loose stones fall: every block drops straight down its column until it
  /// rests on the floor or another block, so no gaps are left under any
  /// stone. Run after a clear; it can fill rows and set off a chain.
  Board settle() {
    final cells = List<PieceType?>.filled(width * height, null);
    for (var c = 0; c < width; c++) {
      var landing = height - 1;
      for (var r = height - 1; r >= 0; r--) {
        final cell = at(r, c);
        if (cell == null) continue;
        cells[landing * width + c] = cell;
        landing--;
      }
    }
    return Board._(width, height, cells);
  }
}
