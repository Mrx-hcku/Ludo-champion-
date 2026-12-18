import 'dart:math';

/// Same rules as the server (used for offline mode).
class Ludo {
  static const colorNames = ['red', 'green', 'yellow', 'blue'];
  static const startCell = [0, 13, 26, 39];
  static const safeCells = {0, 8, 13, 21, 26, 34, 39, 47};
  static const lastTrack = 50;
  static const home = 56;
  static const seats = {
    2: [0, 2],
    3: [0, 1, 2],
    4: [0, 1, 2, 3],
  };

  static int abs(int color, int rel) => (startCell[color] + rel) % 52;
}

class MoveResult {
  final int from, to;
  final List<List<int>> captured; // [player, token]
  final bool finished, won, extra;
  MoveResult(this.from, this.to, this.captured, this.finished, this.won, this.extra);
}

class LocalGame {
  final List<int> colors; // color index of each player
  final List<List<int>> tokens;
  int turn = 0;
  String phase = 'roll';
  int? dice;
  int sixes = 0;
  List<int> valid = [];
  int? winner;

  LocalGame(int n)
      : colors = List<int>.from(Ludo.seats[n]!),
        tokens = List.generate(n, (_) => [-1, -1, -1, -1]);

  List<int> validMoves(int d) {
    final out = <int>[];
    final tk = tokens[turn];
    for (var i = 0; i < 4; i++) {
      final r = tk[i];
      if (r == Ludo.home) continue;
      if (r == -1) {
        if (d == 6) out.add(i);
      } else if (r + d <= Ludo.home) {
        out.add(i);
      }
    }
    return out;
  }

  List<List<int>> _opponentsAt(int absCell) {
    final out = <List<int>>[];
    for (var p = 0; p < tokens.length; p++) {
      if (p == turn) continue;
      for (var t = 0; t < 4; t++) {
        final r = tokens[p][t];
        if (r >= 0 && r <= Ludo.lastTrack && Ludo.abs(colors[p], r) == absCell) out.add([p, t]);
      }
    }
    return out;
  }

  MoveResult apply(int t, int d) {
    final from = tokens[turn][t];
    final to = from == -1 ? 0 : from + d;
    tokens[turn][t] = to;
    var captured = <List<int>>[];
    if (to <= Ludo.lastTrack) {
      final a = Ludo.abs(colors[turn], to);
      if (!Ludo.safeCells.contains(a)) {
        captured = _opponentsAt(a);
        for (final c in captured) {
          tokens[c[0]][c[1]] = -1;
        }
      }
    }
    final finished = to == Ludo.home;
    final won = tokens[turn].every((x) => x == Ludo.home);
    final extra = !won && (d == 6 || captured.isNotEmpty || finished);
    return MoveResult(from, to, captured, finished, won, extra);
  }

  int botPick(int d, List<int> moves) {
    var best = moves.first;
    var bestScore = -1e9;
    final rnd = Random();
    for (final i in moves) {
      final from = tokens[turn][i];
      final to = from == -1 ? 0 : from + d;
      double s = to.toDouble();
      if (to == Ludo.home) {
        s += 100;
      }
      if (to <= Ludo.lastTrack) {
        final a = Ludo.abs(colors[turn], to);
        if (Ludo.safeCells.contains(a)) {
          s += 10;
        } else if (_opponentsAt(a).isNotEmpty) {
          s += 80;
        }
      } else {
        s += 5;
      }
      if (from == -1) s += 40;
      if (from >= 0 && from <= Ludo.lastTrack && Ludo.safeCells.contains(Ludo.abs(colors[turn], from))) s -= 5;
      s += rnd.nextDouble(); // tie-breaker
      if (s > bestScore) {
        bestScore = s;
        best = i;
      }
    }
    return best;
  }
}
