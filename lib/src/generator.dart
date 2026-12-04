part of '../crossword_generator_x.dart';

/// Relative weights for the four greedy placement heuristics.
typedef PlacementWeights = ({
  double crossings,
  double centrality,
  double balance,
  double length
});

/// Generates the best connected board found within the attempt and time limits.
///
/// Each attempt follows the highest-scoring legal placements first. If it gets
/// stuck, it undoes placements and explores alternatives before trying a new
/// starting word. A seed repeats the search order for a given package version.
/// A wall-clock cutoff can change where a seeded search stops.
///
/// Entries with fewer than two grid letters are returned in [CrosswordLayout.unplaced].
/// A sole eligible word is playable. Several mutually disjoint words remain unplaced.
CrosswordLayout generateLayout(
  Iterable<CrosswordEntry> entries, {
  int? seed,
  int maxAttempts = 50,
  Duration timeout = const Duration(seconds: 2),
  int gridFactor = 3,
  PlacementWeights weights = (
    crossings: .70,
    centrality: .15,
    balance: .10,
    length: .05
  ),
}) {
  if (maxAttempts < 1) throw ArgumentError.value(maxAttempts, 'maxAttempts');
  if (gridFactor < 1) throw ArgumentError.value(gridFactor, 'gridFactor');
  if (timeout.isNegative) throw ArgumentError.value(timeout, 'timeout');
  if ([weights.crossings, weights.centrality, weights.balance, weights.length]
      .any((w) => !w.isFinite || w < 0)) {
    throw ArgumentError.value(weights, 'weights');
  }
  final watch = Stopwatch()..start();
  final input = entries.toList();
  final words = <_Word>[];
  for (var i = 0; i < input.length; i++) {
    final letters = gridAnswer(input[i].answer).characters.toList();
    if (letters.length >= 2) words.add(_Word(i, letters));
  }
  if (words.isEmpty || timeout == Duration.zero) {
    return CrosswordLayout._build([], input);
  }
  words.sort((a, b) {
    final length = b.letters.length.compareTo(a.letters.length);
    return length == 0 ? a.index.compareTo(b.index) : length;
  });
  final size = words.first.letters.length * gridFactor;
  final search =
      _Search(size, words.length, weights, () => watch.elapsed >= timeout);
  final random = math.Random(seed);
  for (var attempt = 0; attempt < maxAttempts && !search.done; attempt++) {
    if (attempt > 0 || seed != null) words.shuffle(random);
    final word = words.first;
    final start = (size ~/ 2, (size - word.letters.length) ~/ 2);
    final anchor =
        (word: word, start: start, dir: Direction.across, score: 0.0);
    search.apply(anchor);
    // Bound alternatives per attempt so one poor anchor does not consume every retry.
    search.remainingNodes = math.max(64, words.length * 4);
    search.explore(words);
    search.undo(anchor);
  }
  final best = search.best;
  final minRow =
      best.isEmpty ? 0 : best.map((p) => p.start.$1).reduce(math.min);
  final minCol =
      best.isEmpty ? 0 : best.map((p) => p.start.$2).reduce(math.min);
  final placed = best.map((p) => p.word.index).toSet();
  return CrosswordLayout._build([
    for (final p in best)
      (
        entry: input[p.word.index],
        start: (p.start.$1 - minRow, p.start.$2 - minCol),
        direction: p.dir,
        letters: p.word.letters,
        number: null
      )
  ], [
    for (var i = 0; i < input.length; i++)
      if (!placed.contains(i)) input[i]
  ]);
}

class _Word {
  _Word(this.index, this.letters) {
    for (var i = 0; i < letters.length; i++) {
      offsets.putIfAbsent(letters[i], () => []).add(i);
    }
  }
  final int index;
  final List<String> letters;
  final offsets = <String, List<int>>{};
}

typedef _Move = ({_Word word, Cell start, Direction dir, double score});
typedef _Square = ({String letter, int directions});

class _Search {
  _Search(this.size, this.target, this.weights, this.expired);
  final int size, target;
  final PlacementWeights weights;
  final bool Function() expired;
  final board = <Cell, _Square>{};
  final path = <_Move>[];
  final used = <int>{};
  List<_Move> best = [];
  int remainingNodes = 0;
  int acrossCount = 0;

  bool get done => best.length == target || expired();

  void explore(List<_Word> words) {
    if (path.length > best.length && (path.length > 1 || target == 1)) {
      best = List.of(path);
    }
    if (done || remainingNodes-- <= 0) return;
    final moves = <_Move>[];
    for (final word in words) {
      if (used.contains(word.index)) continue;
      final seen = <(Cell, Direction)>{};
      for (final square in board.entries) {
        if (expired()) return;
        if (square.value.directions == 3) continue;
        final offsets = word.offsets[square.value.letter];
        if (offsets == null) continue;
        final dir =
            square.value.directions == 1 ? Direction.down : Direction.across;
        for (final offset in offsets) {
          final start = _offset(square.key, dir, -offset);
          if (!seen.add((start, dir))) continue;
          final score = scoreAt(word, start, dir);
          if (score != null) {
            moves.add((word: word, start: start, dir: dir, score: score));
          }
        }
      }
    }
    moves.sort((a, b) => b.score.compareTo(a.score));
    for (final move in moves) {
      if (done || remainingNodes <= 0) break;
      apply(move);
      explore(words);
      undo(move);
    }
  }

  double? scoreAt(_Word word, Cell start, Direction dir) {
    final length = word.letters.length;
    final end = _offset(start, dir, length - 1);
    if (start.$1 < 0 || start.$2 < 0 || end.$1 >= size || end.$2 >= size) {
      return null;
    }
    if (board.containsKey(_offset(start, dir, -1)) ||
        board.containsKey(_offset(start, dir, length))) {
      return null;
    }
    final perpendicular =
        dir == Direction.across ? Direction.down : Direction.across;
    final bit = 1 << dir.index;
    var crossings = 0, previousCrossing = false;
    for (var i = 0; i < length; i++) {
      final cell = _offset(start, dir, i);
      final square = board[cell];
      if (square == null) {
        if (board.containsKey(_offset(cell, perpendicular, -1)) ||
            board.containsKey(_offset(cell, perpendicular, 1))) {
          return null;
        }
      } else {
        if (previousCrossing ||
            square.letter != word.letters[i] ||
            square.directions & bit != 0) {
          return null;
        }
        crossings++;
      }
      previousCrossing = square != null;
    }
    if (crossings == length) return null;
    final center = (size - 1) / 2;
    final distance = ((start.$1 + end.$1) / 2 - center).abs() +
        ((start.$2 + end.$2) / 2 - center).abs();
    final same =
        dir == Direction.across ? acrossCount : path.length - acrossCount;
    final balance =
        same * 2 == path.length ? .5 : (same * 2 < path.length ? 1.0 : 0.0);
    return weights.crossings * (2 * crossings / length) +
        weights.centrality * (1 - distance / size) +
        weights.balance * balance +
        weights.length * length / size;
  }

  void apply(_Move move) {
    path.add(move);
    used.add(move.word.index);
    if (move.dir == Direction.across) acrossCount++;
    final bit = 1 << move.dir.index;
    for (var i = 0; i < move.word.letters.length; i++) {
      final cell = _offset(move.start, move.dir, i);
      board[cell] = (
        letter: move.word.letters[i],
        directions: (board[cell]?.directions ?? 0) | bit
      );
    }
  }

  void undo(_Move move) {
    path.removeLast();
    used.remove(move.word.index);
    if (move.dir == Direction.across) acrossCount--;
    final bit = 1 << move.dir.index;
    for (var i = 0; i < move.word.letters.length; i++) {
      final cell = _offset(move.start, move.dir, i);
      final old = board[cell]!;
      if (old.directions == bit) {
        board.remove(cell);
      } else {
        board[cell] = (letter: old.letter, directions: old.directions ^ bit);
      }
    }
  }
}
