import 'package:characters/characters.dart';
import 'dart:convert';
import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const football = 'Times do Brasileirão';
const anatomy = 'Sistemas do corpo humano';
const custom = 'Minha cruzadinha';

class Game {
  Game(this.title, this.layout);
  final String title;
  final CrosswordLayout layout;
  final values = <Cell, String>{};
  int index = 0;
  bool assisted = false;

  PlacedWord get word => layout.words[index];
  bool get solved =>
      layout.cells.isNotEmpty &&
      layout.cells.entries.every((e) => values[e.key] == e.value);
  String get text => List.generate(
    word.letters.length,
    (i) => values[word.cellAt(i)] ?? ' ',
  ).join().trimRight();
  Map<String, dynamic> toJson() => {
    'board': layout.toJson(),
    'index': index,
    'assisted': assisted,
    'values': [
      for (final e in values.entries) [e.key.$1, e.key.$2, e.value],
    ],
  };

  factory Game.restore(String title, Map<String, dynamic> json) {
    final game = Game(
      title,
      CrosswordLayout.fromJson(json['board'] as Map<String, dynamic>),
    );
    if (game.layout.words.isEmpty) throw const FormatException('Empty board.');
    final index = json['index'];
    if (index is int && index >= 0 && index < game.layout.words.length) {
      game.index = index;
    }
    game.assisted = json['assisted'] == true;
    for (final item in json['values'] as List) {
      if (item case [
        int r,
        int c,
        String letter,
      ] when game.layout.cells.containsKey((r, c))) {
        if (gridAnswer(letter) == letter && letter.characters.length == 1) {
          game.values[(r, c)] = letter;
        }
      }
    }
    return game;
  }
}

CrosswordLayout buildCustom(List<CrosswordEntry> entries) =>
    generateLayout(entries, timeout: const Duration(milliseconds: 800));

class PuzzleStore {
  PuzzleStore(this.preferences);
  final SharedPreferences preferences;
  String get last => preferences.getString('crossword.last') ?? football;
  bool get hasCustom => preferences.containsKey('crossword.$custom');

  Future<Game> open(String title) async {
    final saved = preferences.getString('crossword.$title');
    if (saved != null) {
      try {
        return Game.restore(title, jsonDecode(saved) as Map<String, dynamic>);
      } on Object {
        /* Re-open the bundled puzzle when a snapshot is unreadable. */
      }
    }
    if (title == anatomy) {
      final entries =
          jsonDecode(await rootBundle.loadString('assets/anatomy.json'))
              as List;
      return Game(
        title,
        CrosswordLayout.fromJson({
          'words': [
            for (final e in entries)
              {
                'answer': e['answer'],
                'clue': e['clue'],
                'startx': e['x'],
                'starty': e['y'],
                'orientation': e['direction'],
              },
          ],
        }),
      );
    }
    final entries =
        jsonDecode(await rootBundle.loadString('assets/football.json')) as List;
    return Game(
      football,
      await compute(_footballLayout, entries.cast<Map<String, dynamic>>()),
    );
  }

  Future<void> save(Game game) async {
    final data = jsonEncode(game.toJson());
    await Future.wait([
      preferences.setString('crossword.${game.title}', data),
      preferences.setString('crossword.last', game.title),
    ]);
  }
}

CrosswordLayout _footballLayout(List<Map<String, dynamic>> words) =>
    generateLayout(words.map(CrosswordEntry.fromJson), seed: 31);
