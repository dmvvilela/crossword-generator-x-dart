# crossword_generator_x

[Play the Flutter example](https://dmvvilela.github.io/crossword-generator-x-dart/) · [Package on pub.dev](https://pub.dev/packages/crossword_generator_x)

Generate a connected crossword from your own answers and clues in pure Dart. The engine scores candidate crossings, backtracks when the best move leaves words out, and retries with different anchors until it places every eligible word or reaches its budget. It works offline in Dart CLI programs, servers, and Flutter apps.

Port of [crossword-generator-x for JavaScript](https://github.com/dmvvilela/crossword-generator-x). The Dart API uses immutable layouts and numbered, zero-based board positions.

Install with `dart pub add crossword_generator_x`.

```dart
import 'package:crossword_generator_x/crossword_generator_x.dart';

void main() {
  final layout = generateLayout(const [
    CrosswordEntry('coração', clue: 'Bombeia o sangue'),
    CrosswordEntry('aorta', clue: 'Maior artéria do corpo'),
    CrosswordEntry('átrio', clue: 'Câmara que recebe o sangue'),
  ], seed: 42);

  print(layout.tableString);
  for (final word in layout.words) {
    print('${word.number} ${word.direction.name} ${word.entry.clue}');
  }
  print(layout.unplaced.map((entry) => entry.answer).join(', '));
}
```

## Generation

- Read occupied squares from `layout.cells[(row, column)]`. Every shared square contains the same letter in both words. Touching parallel entries and end-to-end joins are excluded. Starts are numbered in reading order; two answers starting on one square share its number.
- The original spelling stays in `entry.answer`. Grid letters are uppercase grapheme clusters, with Latin accents folded and punctuation and whitespace removed. For example, “coração” occupies seven cells spelling CORACAO.
- Set `maxAttempts`, `timeout`, `seed`, `gridFactor`, or the named `weights` for crossings, centrality, orientation balance, and length. A seed controls the search order. A time limit can interrupt that order at different points on different devices.
- Results can be partial. Inspect `unplaced` to see exactly which inputs were omitted, including answers shorter than two grid letters. One eligible answer can form a single-word board. If multiple eligible answers have no legal crossing, the result is empty.
- `generateLayout` is synchronous. In Flutter, run larger searches off the UI isolate on native platforms. The example uses `compute` and a short budget for custom puzzles.

## Saved boards

Use `layout.toJson()` and `CrosswordLayout.fromJson(...)` to reopen the exact layout. The reader also accepts Chutômetro’s `words` and the npm generator’s `result` shape. On the wire, `startx` and `starty` are **one-based column and row**. In Dart, `word.start` is **zero-based (row, column)**. Saved clue numbers are preserved. Answers written on the board must use the same normalization as the reader.

## Play the Flutter example

```sh
cd example
flutter pub get
flutter run
```

Play the football crossword, open the saved AFH anatomy board from the menu, or choose **Criar** to enter clues and generate your own. Tap a square or select a clue, then type the answer. Tap a crossing to switch direction. Pinch to zoom. The example saves the board and your letters on the device.

## Verify

Run `dart test` at the package root. Run `flutter test` in `example/` for the player, and `flutter test integration_test -d DEVICE_ID` for the device smoke test.
