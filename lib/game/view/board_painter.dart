import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../model/game.dart';
import '../model/piece.dart';

/// Colours for the well, plus one original hue per shape. Every shape also
/// carries its own inner mark, so pieces read without relying on colour.
class BoardColors {
  const BoardColors._(this.well, this.emptyCell, this.flash);

  factory BoardColors.of(Brightness brightness) => brightness == Brightness.dark
      ? const BoardColors._(Color(0xFF16181D), Color(0xFF1D2027), Color(0xFFFFFFFF))
      : const BoardColors._(Color(0xFFE3E5EB), Color(0xFFF1F2F5), Color(0xFF5B8DEF));

  final Color well;
  final Color emptyCell;
  final Color flash;

  static const Map<PieceType, Color> pieces = {
    PieceType.pebble: Color(0xFF5B8DEF), // periwinkle
    PieceType.wedge: Color(0xFFE86A92), // rose
    PieceType.arch: Color(0xFF3FBF9B), // mint
    PieceType.cross: Color(0xFFF0A23B), // amber
    PieceType.hook: Color(0xFF8C7CF0), // lavender
    PieceType.ledge: Color(0xFFEE7B57), // coral
    PieceType.pillar: Color(0xFF38AED6), // sky
  };
}

/// Corner roundness for each shape's stones (top-left, top-right,
/// bottom-right, bottom-left, as a share of the stone's width). Slightly
/// uneven, so stones look worn rather than cut; fixed per shape, so a
/// stone never changes outline as it falls.
const Map<PieceType, List<double>> _corners = {
  PieceType.pebble: [0.44, 0.36, 0.42, 0.34],
  PieceType.wedge: [0.36, 0.46, 0.34, 0.42],
  PieceType.arch: [0.40, 0.34, 0.46, 0.38],
  PieceType.cross: [0.46, 0.40, 0.36, 0.44],
  PieceType.hook: [0.34, 0.42, 0.40, 0.46],
  PieceType.ledge: [0.42, 0.44, 0.34, 0.38],
  PieceType.pillar: [0.38, 0.34, 0.44, 0.40],
};

/// Faint flecks in each stone, as (x, y, size) shares of its width.
const Map<PieceType, List<(double, double, double)>> _flecks = {
  PieceType.pebble: [(0.24, 0.70, 0.05), (0.74, 0.30, 0.04), (0.70, 0.76, 0.035)],
  PieceType.wedge: [(0.28, 0.28, 0.04), (0.76, 0.66, 0.05), (0.30, 0.78, 0.035)],
  PieceType.arch: [(0.72, 0.26, 0.045), (0.24, 0.66, 0.04), (0.76, 0.74, 0.035)],
  PieceType.cross: [(0.26, 0.30, 0.035), (0.70, 0.74, 0.05), (0.78, 0.40, 0.04)],
  PieceType.hook: [(0.30, 0.74, 0.045), (0.76, 0.30, 0.035), (0.66, 0.78, 0.04)],
  PieceType.ledge: [(0.22, 0.44, 0.04), (0.70, 0.24, 0.04), (0.62, 0.78, 0.05)],
  PieceType.pillar: [(0.76, 0.56, 0.045), (0.28, 0.26, 0.035), (0.30, 0.76, 0.04)],
};

/// The worn, rounded outline every stone shares for [type] inside [r].
RRect stoneShape(Rect r, PieceType type) {
  final k = _corners[type]!;
  Radius at(double share) => Radius.circular(r.width * share);
  return RRect.fromRectAndCorners(
    r,
    topLeft: at(k[0]),
    topRight: at(k[1]),
    bottomRight: at(k[2]),
    bottomLeft: at(k[3]),
  );
}

/// Warm light around a keystone pebble, and the colour of its mark.
const keystoneGlow = Color(0xFFFFC94D);
const _keystoneMark = Color(0xFFFFF6DC);

/// Draws one stone: a soft contact shadow, a domed body lit from the upper
/// left, a few flecks, a highlight, and its shape's mark. A [keystone]
/// glows warmly and carries a bright diamond instead of the mark.
void paintBlock(Canvas canvas, Rect cell, PieceType type, {bool keystone = false}) {
  final gap = math.max(1.0, cell.width * 0.06);
  final r = cell.deflate(gap);
  final w = r.width;
  final base = BoardColors.pieces[type]!;
  final shape = stoneShape(r, type);

  if (keystone) {
    canvas.drawRRect(
      shape.inflate(w * 0.04),
      Paint()
        ..color = keystoneGlow.withValues(alpha: 0.85)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(1.0, w * 0.14)),
    );
  }

  canvas.drawRRect(shape.shift(Offset(0, w * 0.06)), Paint()..color = const Color(0x40000000));
  canvas.drawRRect(
    shape,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45),
        radius: 1.05,
        colors: [Color.lerp(base, Colors.white, 0.22)!, base, Color.lerp(base, Colors.black, 0.28)!],
        stops: const [0, 0.55, 1],
      ).createShader(r),
  );

  final fleck = Paint()..color = Color.lerp(base, Colors.black, 0.35)!.withValues(alpha: 0.55);
  for (final (x, y, size) in _flecks[type]!) {
    canvas.drawCircle(Offset(r.left + w * x, r.top + w * y), math.max(0.6, w * size), fleck);
  }

  canvas.drawOval(
    Rect.fromCenter(center: Offset(r.left + w * 0.34, r.top + w * 0.24), width: w * 0.34, height: w * 0.16),
    Paint()
      ..color = const Color(0x38FFFFFF)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(0.5, w * 0.04)),
  );
  if (keystone) {
    canvas.drawRRect(
      shape.deflate(w * 0.03),
      Paint()
        ..color = keystoneGlow
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.07),
    );
    _paintKeystoneMark(canvas, r);
  } else {
    _paintMark(canvas, r, type);
  }
}

void _paintKeystoneMark(Canvas canvas, Rect r) {
  final c = r.center;
  final s = r.width * 0.26;
  final diamond = Path()
    ..moveTo(c.dx, c.dy - s)
    ..lineTo(c.dx + s * 0.72, c.dy)
    ..lineTo(c.dx, c.dy + s)
    ..lineTo(c.dx - s * 0.72, c.dy)
    ..close();
  canvas.drawPath(
    diamond,
    Paint()
      ..color = keystoneGlow
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(0.5, r.width * 0.06)),
  );
  canvas.drawPath(diamond, Paint()..color = _keystoneMark);
}

void _paintMark(Canvas canvas, Rect r, PieceType type) {
  final c = r.center;
  final s = r.width * 0.18;
  final paint = Paint()
    ..color = const Color(0x66FFFFFF)
    ..strokeWidth = math.max(1.0, r.width * 0.09)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  switch (type) {
    case PieceType.pebble:
      canvas.drawLine(c.translate(-s, 0), c.translate(s, 0), paint);
    case PieceType.wedge:
      canvas.drawRect(Rect.fromCenter(center: c, width: s * 1.6, height: s * 1.6), paint);
    case PieceType.arch:
      canvas.drawCircle(c, s * 0.55, paint..style = PaintingStyle.fill);
    case PieceType.cross:
      canvas.drawLine(c.translate(-s, s), c.translate(s, -s), paint);
    case PieceType.hook:
      canvas.drawLine(c.translate(-s, -s), c.translate(s, s), paint);
    case PieceType.ledge:
      canvas.drawLine(c.translate(0, -s), c.translate(0, s), paint);
    case PieceType.pillar:
      canvas.drawCircle(c, s * 0.85, paint);
  }
}

/// Paints the well: empty cells, settled pebbles, the ghost and the
/// falling piece. After a clear, [settle] runs from 0 to 1: first the full
/// line, and any column a keystone took with it, fades and shrinks away,
/// then the pebbles above fall into place.
/// The falling piece and its ghost stay hidden until they have landed.
class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.state,
    required this.colors,
    required this.settle,
    this.showGhost = true,
  }) : super(repaint: settle);

  final GameState state;
  final BoardColors colors;
  final Animation<double> settle;
  final bool showGhost;

  @override
  void paint(Canvas canvas, Size size) {
    final board = state.board;
    final cell = size.width / board.width;
    Rect rectAt(num row, int col) => Rect.fromLTWH(col * cell, row * cell, cell, cell);

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(cell * 0.35)),
      Paint()..color = colors.well,
    );

    // Pick this frame's picture: a board, how many rows above its resting
    // place each pebble still is, and any line fading out.
    final t = settle.value;
    final before = state.beforeClear;
    final clearing = before != null && t < 1;
    const vanishEnd = 0.35;
    var shown = board;
    double Function(int i) liftOf = (_) => 0;
    var fadingRows = const <int>[];
    var fadingColumns = const <int>[];
    var fade = 0.0;
    if (clearing && t < vanishEnd) {
      shown = before;
      fadingRows = state.clearedRows;
      fadingColumns = state.clearedColumns;
      fade = t / vanishEnd;
    } else if (clearing) {
      final p = Curves.easeIn.transform((t - vanishEnd) / (1 - vanishEnd));
      liftOf = (i) => state.falls[i] * (1 - p);
    }
    bool fading(int row, int col) => fadingRows.contains(row) || fadingColumns.contains(col);

    // An empty socket shows wherever no pebble rests.
    final empty = Paint()..color = colors.emptyCell;
    for (var row = 0; row < shown.height; row++) {
      for (var col = 0; col < shown.width; col++) {
        final i = row * shown.width + col;
        if (shown.at(row, col) != null && liftOf(i) == 0 && !fading(row, col)) continue;
        final r = rectAt(row, col).deflate(math.max(1.0, cell * 0.06));
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.3)), empty);
      }
    }

    for (var row = 0; row < shown.height; row++) {
      for (var col = 0; col < shown.width; col++) {
        final type = shown.at(row, col);
        if (type == null) continue;
        final rect = rectAt(row - liftOf(row * shown.width + col), col);
        final keystone = shown.isKeystone(row, col);
        if (!fading(row, col)) {
          paintBlock(canvas, rect, type, keystone: keystone);
          continue;
        }
        final scale = 1 - 0.5 * Curves.easeIn.transform(fade);
        canvas.saveLayer(rect.inflate(cell * 0.2), Paint()..color = Color.fromRGBO(0, 0, 0, 1 - fade));
        paintBlock(
          canvas,
          Rect.fromCenter(center: rect.center, width: cell * scale, height: cell * scale),
          type,
          keystone: keystone,
        );
        canvas.restore();
      }
    }
    final light = Paint()..color = colors.flash.withValues(alpha: 0.35 * (1 - fade));
    for (final row in fadingRows) {
      canvas.drawRect(Rect.fromLTWH(0, row * cell, shown.width * cell, cell), light);
    }
    final glow = Paint()..color = keystoneGlow.withValues(alpha: 0.2 * (1 - fade));
    for (final col in fadingColumns) {
      canvas.drawRect(Rect.fromLTWH(col * cell, 0, cell, shown.height * cell), glow);
    }

    if (clearing || state.status == GameStatus.over) return;
    if (showGhost) {
      final ghostPaint = Paint()
        ..color = BoardColors.pieces[state.active.type]!.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, cell * 0.06);
      for (final c in state.ghost.cells) {
        final r = rectAt(c.row, c.col).deflate(cell * 0.1);
        canvas.drawRRect(stoneShape(r, state.active.type), ghostPaint);
      }
    }
    final key = state.active.keystoneCell;
    for (final c in state.active.cells) {
      paintBlock(canvas, rectAt(c.row, c.col), state.active.type, keystone: c == key);
    }
  }

  @override
  bool shouldRepaint(BoardPainter old) =>
      !identical(old.state, state) || old.colors != colors || old.showGhost != showGhost;
}

/// The small preview of the next shape, turned the way it will appear and
/// centred in a 4×2 box; upright shapes scale down to fit its height.
class NextPiecePainter extends CustomPainter {
  const NextPiecePainter(this.type, [this.rotation = 0, this.keystone]);

  final PieceType type;
  final int rotation;

  /// Index into [type]'s cells of the keystone pebble, if any.
  final int? keystone;

  @override
  void paint(Canvas canvas, Size size) {
    final cells = type.cells(rotation);
    final minRow = cells.map((c) => c.row).reduce(math.min);
    final minCol = cells.map((c) => c.col).reduce(math.min);
    final rows = cells.map((c) => c.row).reduce(math.max) - minRow + 1;
    final cols = cells.map((c) => c.col).reduce(math.max) - minCol + 1;
    final cell = math.min(size.width / math.max(4, cols), size.height / math.max(2, rows));
    final origin = Offset((size.width - cols * cell) / 2, (size.height - rows * cell) / 2);
    for (final (i, c) in cells.indexed) {
      paintBlock(
        canvas,
        Rect.fromLTWH(origin.dx + (c.col - minCol) * cell, origin.dy + (c.row - minRow) * cell, cell, cell),
        type,
        keystone: i == keystone,
      );
    }
  }

  @override
  bool shouldRepaint(NextPiecePainter old) =>
      old.type != type || old.rotation != rotation || old.keystone != keystone;
}
