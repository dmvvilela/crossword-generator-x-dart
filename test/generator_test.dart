import 'dart:convert';
import 'dart:io';
import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:test/test.dart';

void verifyBoard(CrosswordLayout board) {
  final occupied = <Cell, List<PlacedWord>>{};
  final neighbors = {for (final word in board.words) word: <PlacedWord>{}};
  for (final word in board.words) {
    expect(board.cells[word.cellAt(-1)], isNull);
    expect(board.cells[word.cellAt(word.letters.length)], isNull);
    for (var i = 0; i < word.letters.length; i++) {
      final cell = word.cellAt(i);
      expect(board.cells[cell], word.letters[i]);
      final owners = occupied.putIfAbsent(cell, () => []);
      for (final previous in owners) {
        expect(previous.direction, isNot(word.direction));
        neighbors[previous]!.add(word);
        neighbors[word]!.add(previous);
      }
      owners.add(word);
    }
  }
  expect(occupied.keys.toSet(), board.cells.keys.toSet());
  for (final cell in occupied.keys) {
    for (final next in [(cell.$1 + 1, cell.$2), (cell.$1, cell.$2 + 1)]) {
      if (occupied.containsKey(next)) {
        expect(occupied[cell]!.any(occupied[next]!.contains), isTrue,
            reason: 'Unclued adjacency at $cell');
      }
    }
  }
  final seen = <PlacedWord>{};
  void visit(PlacedWord w) {
    if (seen.add(w)) neighbors[w]!.forEach(visit);
  }

  if (board.words.isNotEmpty) visit(board.words.first);
  expect(seen.length, board.words.length);
}

void main() {
  final sets =
      jsonDecode(File('test/fixtures/word_sets.json').readAsStringSync())
          as Map;
  for (final set in sets.entries) {
    test('places every answer in ${set.key}', () {
      final entries =
          (set.value as List).cast<String>().map((s) => CrosswordEntry(s));
      final board = generateLayout(entries, seed: 42);
      expect(board.unplaced, isEmpty);
      expect(board.words.length, entries.length);
      verifyBoard(board);
      expect(CrosswordLayout.fromJson(board.toJson()).toJson(), board.toJson());
    });
  }

  test('normalization keeps display spelling and handles combining marks', () {
    expect(gridAnswer('coraça\u0303o'), 'CORACAO');
    expect(gridAnswer("d’água-viva"), 'DAGUAVIVA');
    expect(gridAnswer('東京'), '東京');
    const entry = CrosswordEntry('coração');
    expect(generateLayout([entry]).words.single.entry.answer, 'coração');
  });

  test('returns a connected partial board and retains every omitted input', () {
    final result = generateLayout(
        ['AT', 'CAT', 'ZZZ', 'Q', ''].map(CrosswordEntry.new),
        seed: 8);
    expect(result.words.length, 2);
    expect(result.unplaced.map((e) => e.answer), ['ZZZ', 'Q', '']);
    verifyBoard(result);
    expect(
        generateLayout(const [CrosswordEntry('YY'), CrosswordEntry('BB')])
            .words,
        isEmpty);
    expect(generateLayout([]).rows, 0);
  });

  test('budget, seed and invalid options', () {
    final entries =
        ['CAT', 'ACT', 'CART', 'ART', 'RAT'].map(CrosswordEntry.new);
    expect(generateLayout(entries, seed: 12).toJson(),
        generateLayout(entries, seed: 12).toJson());
    expect(generateLayout(entries, timeout: Duration.zero).unplaced.length, 5);
    expect(() => generateLayout(entries, maxAttempts: 0), throwsArgumentError);
    expect(() => generateLayout(entries, gridFactor: 0), throwsArgumentError);
  });

  test('imports npm numbering, unplaced words and shared starts', () {
    final data = {
      'result': [
        {
          'answer': 'CASA',
          'orientation': 'across',
          'startx': 1,
          'starty': 1,
          'position': 9
        },
        {
          'answer': 'CÃO',
          'orientation': 'down',
          'startx': 1,
          'starty': 1,
          'position': 9
        },
        {'answer': 'ZZ', 'orientation': 'none'}
      ],
      'unplaced': 1
    };
    final board = CrosswordLayout.fromJson(data);
    expect(board.words.map((w) => w.number), [9, 9]);
    expect(board.cells[(1, 0)], 'A');
    expect(board.unplaced.single.answer, 'ZZ');
    final json = board.toJson();
    json['words'][1]['answer'] = 'SOL';
    expect(() => CrosswordLayout.fromJson(json), throwsFormatException);
  });
}
