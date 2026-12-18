import 'dart:ui';

/// Board = 15x15 units. A cell (row, col) has its center at (col+.5, row+.5).
/// Corners: red top-left, green top-right, yellow bottom-right, blue bottom-left.
class Geo {
  // 52 common cells, clockwise, abs index 0 = red start
  static const List<List<int>> track = [
    [6, 1], [6, 2], [6, 3], [6, 4], [6, 5],
    [5, 6], [4, 6], [3, 6], [2, 6], [1, 6], [0, 6],
    [0, 7], [0, 8],
    [1, 8], [2, 8], [3, 8], [4, 8], [5, 8],
    [6, 9], [6, 10], [6, 11], [6, 12], [6, 13], [6, 14],
    [7, 14], [8, 14],
    [8, 13], [8, 12], [8, 11], [8, 10], [8, 9],
    [9, 8], [10, 8], [11, 8], [12, 8], [13, 8], [14, 8],
    [14, 7], [14, 6],
    [13, 6], [12, 6], [11, 6], [10, 6], [9, 6],
    [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0],
    [7, 0], [6, 0],
  ];

  // home column (rel 51..55) per color
  static const List<List<List<int>>> homeCol = [
    [[7, 1], [7, 2], [7, 3], [7, 4], [7, 5]], // red
    [[1, 7], [2, 7], [3, 7], [4, 7], [5, 7]], // green
    [[7, 13], [7, 12], [7, 11], [7, 10], [7, 9]], // yellow
    [[13, 7], [12, 7], [11, 7], [10, 7], [9, 7]], // blue
  ];

  static const startCell = [0, 13, 26, 39];
  static const starCells = [8, 21, 34, 47];

  static const _cornerCenter = [Offset(3, 3), Offset(12, 3), Offset(12, 12), Offset(3, 12)];
  static const _slotOff = [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1)];
  static const _dir = [Offset(-1, 0), Offset(0, -1), Offset(1, 0), Offset(0, 1)];

  static Offset cell(int r, int c) => Offset(c + 0.5, r + 0.5);

  static Offset cornerCenter(int color) => _cornerCenter[color];

  static Offset baseSlot(int color, int t) => _cornerCenter[color] + _slotOff[t];

  static Offset finished(int color, int t) {
    final d = _dir[color];
    final tangent = Offset(-d.dy, d.dx);
    return const Offset(7.5, 7.5) + d * 0.85 + tangent * ((t - 1.5) * 0.2);
  }

  /// rel: -1 base, 0..50 track, 51..55 home column, 56 finished
  static Offset tokenPos(int color, int rel, int t) {
    if (rel < 0) return baseSlot(color, t);
    if (rel <= 50) {
      final a = (startCell[color] + rel) % 52;
      return cell(track[a][0], track[a][1]);
    }
    if (rel <= 55) {
      final h = homeCol[color][rel - 51];
      return cell(h[0], h[1]);
    }
    return finished(color, t);
  }
}
