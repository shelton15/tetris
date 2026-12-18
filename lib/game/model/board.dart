import 'piece.dart';

/// The well of settled blocks. Immutable: every change returns a new board.
class Board {
  /// Cairn's well: 11 columns by 22 rows.
  static const columns = 11;
  static const rows = 22;

  Board.empty({this.width = columns, this.height = rows})
    : _cells = List.filled(width * height, null),
      _keystones = const {};

  Board._(this.width, this.height, this._cells, [this._keystones = const {}]);

  /// Builds a board from rows of text, top row first: `.` is empty, `K` is a
  /// keystone, any other character is a settled block (stored as
  /// [PieceType.wedge]). The width is the first row's length. Test helper.
  factory Board.fromRows(List<String> rows) {
    final width = rows.first.length;
    final text = rows.join();
    final cells = <PieceType?>[
      for (final ch in text.split('')) ch == '.' ? null : PieceType.wedge,
    ];
    return Board._(width, rows.length, cells, {
      for (var i = 0; i < text.length; i++)
        if (text[i] == 'K') i,
    });
  }

  final int width;
  final int height;
  final List<PieceType?> _cells;

  /// Cells (row * width + col) holding a keystone pebble.
  final Set<int> _keystones;

  PieceType? at(int row, int col) => _cells[row * width + col];

  bool isKeystone(int row, int col) => _keystones.contains(row * width + col);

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
    final key = piece.keystoneCell;
    return Board._(width, height, cells, {
      ..._keystones,
      if (key != null) key.row * width + key.col,
    });
  }

  /// Removes full rows. A keystone in a removed row also removes its whole
  /// column, top to bottom. Pebbles above the lowest removed row then fall
  /// straight down into any gap beneath them, but no lower than that row;
  /// pebbles below it never move. [rows] lists the removed rows and
  /// [columns] the columns keystones removed; [keystoneCleared] counts the
  /// pebbles those columns took that no removed row did. [falls] gives, for
  /// each cell of the new board, how many rows its pebble fell (0 for empty
  /// cells and pebbles that stayed put). All are empty when no row was full,
  /// and [board] is then this board.
  ({
    Board board,
    List<int> rows,
    List<int> columns,
    int keystoneCleared,
    List<int> falls,
  })
  clearRows() {
    final rows = [
      for (var r = 0; r < height; r++)
        if (!_cells.sublist(r * width, (r + 1) * width).contains(null)) r,
    ];
    if (rows.isEmpty) {
      return (
        board: this,
        rows: const [],
        columns: const [],
        keystoneCleared: 0,
        falls: const [],
      );
    }
    final columns = [
      for (var c = 0; c < width; c++)
        if (rows.any((r) => isKeystone(r, c))) c,
    ];
    var keystoneCleared = 0;
    for (final c in columns) {
      for (var r = 0; r < height; r++) {
        if (at(r, c) != null && !rows.contains(r)) keystoneCleared++;
      }
    }
    final floor = rows.last;
    final cells = List.of(_cells)..fillRange(0, (floor + 1) * width, null);
    final keystones = {
      for (final i in _keystones)
        if (i ~/ width > floor) i,
    };
    final falls = List.filled(width * height, 0);
    for (var c = 0; c < width; c++) {
      if (columns.contains(c)) {
        for (var r = 0; r < height; r++) {
          cells[r * width + c] = null;
          keystones.remove(r * width + c);
        }
        continue;
      }
      var landing = floor;
      for (var r = floor; r >= 0; r--) {
        final cell = at(r, c);
        if (cell == null || rows.contains(r)) continue;
        cells[landing * width + c] = cell;
        falls[landing * width + c] = landing - r;
        if (isKeystone(r, c)) keystones.add(landing * width + c);
        landing--;
      }
    }
    return (
      board: Board._(width, height, cells, keystones),
      rows: rows,
      columns: columns,
      keystoneCleared: keystoneCleared,
      falls: falls,
    );
  }
}
