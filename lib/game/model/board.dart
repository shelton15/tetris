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

  /// Removes full rows. Pebbles above the lowest removed row then fall
  /// straight down into any gap beneath them, but no lower than that row;
  /// pebbles below it never move. [rows] lists the removed rows; [falls]
  /// gives, for each cell of the new board, how many rows its pebble fell
  /// (0 for empty cells and pebbles that stayed put). Both are empty when no
  /// row was full, and [board] is then this board.
  ({Board board, List<int> rows, List<int> falls}) clearRows() {
    final rows = [
      for (var r = 0; r < height; r++)
        if (!_cells.sublist(r * width, (r + 1) * width).contains(null)) r,
    ];
    if (rows.isEmpty) return (board: this, rows: const [], falls: const []);
    final floor = rows.last;
    final cells = List.of(_cells)..fillRange(0, (floor + 1) * width, null);
    final falls = List.filled(width * height, 0);
    for (var c = 0; c < width; c++) {
      var landing = floor;
      for (var r = floor; r >= 0; r--) {
        final cell = at(r, c);
        if (cell == null || rows.contains(r)) continue;
        cells[landing * width + c] = cell;
        falls[landing * width + c] = landing - r;
        landing--;
      }
    }
    return (board: Board._(width, height, cells), rows: rows, falls: falls);
  }
}
