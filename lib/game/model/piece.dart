/// Cairn's seven stones and their rotation states: two small three-square
/// stones and five large five-square ones. No four-square shapes.
///
/// Coordinates are `(row, col)` inside each shape's bounding box, row 0 at
/// the top. Rotation states are derived by turning the spawn state clockwise
/// inside its box, so every shape rotates around a fixed centre.
library;

typedef Cell = ({int row, int col});

enum PieceType {
  /// Three in a row.
  pebble(3, [(row: 1, col: 0), (row: 1, col: 1), (row: 1, col: 2)]),

  /// Three in a corner.
  wedge(2, [(row: 0, col: 0), (row: 1, col: 0), (row: 1, col: 1)]),

  /// Five in a U, open at the top.
  arch(3, [(row: 0, col: 0), (row: 0, col: 2), (row: 1, col: 0), (row: 1, col: 1), (row: 1, col: 2)]),

  /// Five in a plus.
  cross(3, [(row: 0, col: 1), (row: 1, col: 0), (row: 1, col: 1), (row: 1, col: 2), (row: 2, col: 1)]),

  /// A square of four with one more below.
  hook(3, [(row: 0, col: 0), (row: 0, col: 1), (row: 1, col: 0), (row: 1, col: 1), (row: 2, col: 0)]),

  /// Four in a row with one more raised at the end.
  ledge(4, [(row: 0, col: 3), (row: 1, col: 0), (row: 1, col: 1), (row: 1, col: 2), (row: 1, col: 3)]),

  /// Five in a row.
  pillar(5, [(row: 2, col: 0), (row: 2, col: 1), (row: 2, col: 2), (row: 2, col: 3), (row: 2, col: 4)]);

  const PieceType(this.boxSize, this._spawnCells);

  /// Side length of the square box the shape rotates in.
  final int boxSize;
  final List<Cell> _spawnCells;

  /// Cells for rotation state 0–3 (clockwise), relative to the box origin.
  List<Cell> cells(int rotation) => _rotations[this]![rotation % 4];

  static final Map<PieceType, List<List<Cell>>> _rotations = {
    for (final type in PieceType.values) type: _buildRotations(type),
  };

  static List<List<Cell>> _buildRotations(PieceType type) {
    final states = <List<Cell>>[List.unmodifiable(type._spawnCells)];
    for (var r = 1; r < 4; r++) {
      final n = type.boxSize;
      states.add(List.unmodifiable([for (final c in states.last) (row: c.col, col: n - 1 - c.row)]));
    }
    return List.unmodifiable(states);
  }
}

/// A shape placed on the board: its box's top-left corner and rotation.
/// [keystone], when set, is the index in [PieceType.cells] of the pebble
/// that is a keystone; it stays with that pebble as the shape turns.
class ActivePiece {
  const ActivePiece(
    this.type, {
    required this.row,
    required this.col,
    this.rotation = 0,
    this.keystone,
  });

  /// Spawns centred horizontally at the top of a board [boardWidth] wide,
  /// turned to [rotation]. The box stays where an unturned piece's would, so
  /// a piece dealt turned looks exactly like one the player turned.
  factory ActivePiece.spawn(
    PieceType type,
    int boardWidth, {
    int rotation = 0,
    int? keystone,
  }) => ActivePiece(
    type,
    row: 0,
    col: (boardWidth - type.boxSize) ~/ 2,
    rotation: rotation,
    keystone: keystone,
  );

  final PieceType type;
  final int row;
  final int col;
  final int rotation;
  final int? keystone;

  /// Absolute board cells this piece covers.
  Iterable<Cell> get cells =>
      type.cells(rotation).map((c) => (row: row + c.row, col: col + c.col));

  /// The board cell of the keystone pebble, if this piece has one.
  Cell? get keystoneCell {
    final k = keystone;
    if (k == null) return null;
    final c = type.cells(rotation)[k];
    return (row: row + c.row, col: col + c.col);
  }

  ActivePiece moved({int dRow = 0, int dCol = 0}) => ActivePiece(
    type,
    row: row + dRow,
    col: col + dCol,
    rotation: rotation,
    keystone: keystone,
  );

  ActivePiece rotated() => ActivePiece(
    type,
    row: row,
    col: col,
    rotation: (rotation + 1) % 4,
    keystone: keystone,
  );
}
