part of '../crossword_generator_x.dart';

final _latinMarks = RegExp(r'(\p{Script=Latin})\p{M}+', unicode: true);
final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Uppercases the answer, folds Latin accents and removes separators.
/// Other scripts retain combining marks inside their grapheme clusters.
String gridAnswer(String answer) {
  final decomposed = unicode.nfd(answer.toUpperCase());
  return unicode
      .nfc(decomposed.replaceAllMapped(_latinMarks, (m) => m[1]!))
      .characters
      .where(_letterOrDigit.hasMatch)
      .join();
}

/// A clue and its original, human-readable answer.
class CrosswordEntry {
  const CrosswordEntry(this.answer, {this.clue = ''});
  final String answer;
  final String clue;

  factory CrosswordEntry.fromJson(Map<String, dynamic> json) =>
      CrosswordEntry(json['answer'] as String,
          clue: json['clue'] as String? ?? '');

  Map<String, dynamic> toJson() => {'answer': answer, 'clue': clue};
}

enum Direction { across, down }

/// Zero-based (row, column).
typedef Cell = (int, int);

Cell _offset(Cell start, Direction direction, int distance) =>
    direction == Direction.across
        ? (start.$1, start.$2 + distance)
        : (start.$1 + distance, start.$2);

/// A numbered entry in the trimmed grid.
class PlacedWord {
  PlacedWord._(
      this.entry, this.start, this.direction, this.number, this.letters);
  final CrosswordEntry entry;
  final Cell start;
  final Direction direction;
  final int number;
  final List<String> letters;

  Cell cellAt(int index) => _offset(start, direction, index);
}

typedef _Draft = ({
  CrosswordEntry entry,
  Cell start,
  Direction direction,
  List<String> letters,
  int? number
});

/// An immutable board. Words are sorted by clue number and direction.
class CrosswordLayout {
  CrosswordLayout._(
      this.rows, this.cols, this.words, this.unplaced, this.cells);
  final int rows;
  final int cols;
  final List<PlacedWord> words;
  final List<CrosswordEntry> unplaced;
  final Map<Cell, String> cells;

  /// Text representation with a dash for each empty square.
  String get tableString => List.generate(
          rows, (r) => List.generate(cols, (c) => cells[(r, c)] ?? '-').join())
      .join('\n');

  /// Reads this package's format, a Chutômetro board, or an npm layout result.
  /// JSON coordinates use one-based startx/starty. Supplied numbers are kept.
  factory CrosswordLayout.fromJson(Map<String, dynamic> json) {
    final drafts = <_Draft>[];
    final rawUnplaced = json['unplaced'];
    final omitted = <CrosswordEntry>[
      if (rawUnplaced is List)
        for (final item in rawUnplaced)
          CrosswordEntry.fromJson(item as Map<String, dynamic>)
    ];
    final entries = json['words'] ?? json['result'];
    if (entries is! List) {
      throw const FormatException('Expected a list of words.');
    }
    for (final item in entries) {
      final data = item as Map<String, dynamic>;
      final entry = CrosswordEntry.fromJson(data);
      if (data['orientation'] == 'none') {
        omitted.add(entry);
        continue;
      }
      final direction = switch (data['orientation']) {
        'across' => Direction.across,
        'down' => Direction.down,
        _ => throw const FormatException('Unknown word direction.')
      };
      final x = data['startx'], y = data['starty'];
      if (x is! int || y is! int || x < 1 || y < 1) {
        throw const FormatException('Expected positive start coordinates.');
      }
      final letters = gridAnswer(entry.answer).characters.toList();
      if (letters.isEmpty) throw const FormatException('Empty grid answer.');
      drafts.add((
        entry: entry,
        start: (y - 1, x - 1),
        direction: direction,
        letters: letters,
        number: data['position'] as int?
      ));
    }
    return _build(drafts, omitted,
        rows: json['rows'] as int?, cols: json['cols'] as int?);
  }

  /// Saves original spellings, coordinates, numbering and unplaced entries.
  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'words': [
          for (final w in words)
            {
              ...w.entry.toJson(),
              'startx': w.start.$2 + 1,
              'starty': w.start.$1 + 1,
              'orientation': w.direction.name,
              'position': w.number
            }
        ],
        'unplaced': [for (final e in unplaced) e.toJson()],
      };

  static CrosswordLayout _build(
      List<_Draft> drafts, List<CrosswordEntry> omitted,
      {int? rows, int? cols}) {
    final cells = <Cell, String>{};
    final occupied = <(Cell, Direction)>{};
    final numbers = <Cell, int>{};
    final used = <int, Cell>{};
    var height = 0, width = 0;
    drafts.sort((a, b) {
      final row = a.start.$1.compareTo(b.start.$1);
      return row == 0 ? a.start.$2.compareTo(b.start.$2) : row;
    });
    for (final w in drafts) {
      final n = w.number;
      if (n != null) {
        if (n < 1 ||
            numbers.putIfAbsent(w.start, () => n) != n ||
            used.putIfAbsent(n, () => w.start) != w.start) {
          throw const FormatException('Conflicting clue numbers.');
        }
      }
      for (var i = 0; i < w.letters.length; i++) {
        final cell = _offset(w.start, w.direction, i);
        if (!occupied.add((cell, w.direction)) ||
            cells.putIfAbsent(cell, () => w.letters[i]) != w.letters[i]) {
          throw const FormatException('Conflicting words on the board.');
        }
        height = math.max(height, cell.$1 + 1);
        width = math.max(width, cell.$2 + 1);
      }
    }
    if ((rows != null && rows < height) || (cols != null && cols < width)) {
      throw const FormatException('Words exceed the saved dimensions.');
    }
    var next = 1;
    final placed = <PlacedWord>[];
    for (final w in drafts) {
      final number = numbers.putIfAbsent(w.start, () {
        while (used.containsKey(next)) {
          next++;
        }
        return next++;
      });
      placed.add(PlacedWord._(
          w.entry, w.start, w.direction, number, List.unmodifiable(w.letters)));
    }
    placed.sort((a, b) => a.number != b.number
        ? a.number.compareTo(b.number)
        : a.direction.index.compareTo(b.direction.index));
    return CrosswordLayout._(
        rows ?? height,
        cols ?? width,
        List.unmodifiable(placed),
        List.unmodifiable(omitted),
        Map.unmodifiable(cells));
  }
}
