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

  /// Indices of the rows with no empty cell, top first.
  List<int> fullRows() => [
    for (var r = 0; r < height; r++)
      if (!_cells.sublist(r * width, (r + 1) * width).contains(null)) r,
  ];

  /// Removes the rows in [removing], then lets every pebble that has
  /// nothing beneath it fall straight down until it rests on the floor or
  /// on another pebble. [falls] gives, for each cell of the new board, how
  /// many rows its pebble fell (0 for empty cells and pebbles that stayed).
  ({Board board, List<int> falls}) settle({List<int> removing = const []}) {
    final cells = List<PieceType?>.filled(width * height, null);
    final falls = List.filled(width * height, 0);
    for (var c = 0; c < width; c++) {
      var landing = height - 1;
      for (var r = height - 1; r >= 0; r--) {
        final cell = at(r, c);
        if (cell == null || removing.contains(r)) continue;
        cells[landing * width + c] = cell;
        falls[landing * width + c] = landing - r;
        landing--;
      }
    }
    return (board: Board._(width, height, cells), falls: falls);
  }
}
