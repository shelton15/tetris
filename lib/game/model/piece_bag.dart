import 'dart:math';

import 'piece.dart';

/// Deals pieces from shuffled bags holding one of each shape, so no shape
/// is ever absent for long.
class PieceBag {
  PieceBag([Random? random]) : _random = random ?? Random();

  final Random _random;
  final List<PieceType> _pending = [];

  PieceType next() {
    if (_pending.isEmpty) {
      _pending.addAll(List.of(PieceType.values)..shuffle(_random));
    }
    return _pending.removeAt(0);
  }
}
