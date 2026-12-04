import 'dart:convert';

import 'package:crossword_example/answer_input.dart';
import 'package:crossword_example/board.dart';
import 'package:crossword_example/main.dart';
import 'package:crossword_example/puzzles.dart';
import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('editing a square preserves later crossing letters', () {
    final formatter = AnswerFormatter(5);
    TextEditingValue field(String text, int at) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    );
    expect(
      formatter.formatEditUpdate(field('  R A', 0), field('á  R A', 1)).text,
      'A R A',
    );
    expect(
      formatter.formatEditUpdate(field('ABR A', 2), field('AR A', 1)).text,
      'A R A',
    );
  });

  test('replacing a selected word keeps repeated letters at the caret', () {
    final formatter = AnswerFormatter(4);
    final previous = TextEditingValue(
      text: 'CASA',
      selection: TextSelection(baseOffset: 0, extentOffset: 4),
    );
    final edit = TextEditingValue(
      text: 'A',
      selection: TextSelection.collapsed(offset: 1),
    );
    expect(formatter.formatEditUpdate(previous, edit).text, 'A');
    final composing = TextEditingValue(
      text: 'á',
      composing: TextRange(start: 0, end: 1),
      selection: TextSelection.collapsed(offset: 1),
    );
    expect(
      formatter
          .formatEditUpdate(
            composing,
            composing.copyWith(composing: TextRange.empty),
          )
          .text,
      'A',
    );
  });

  testWidgets('a saved layout can be played, checked, revealed and reset', (
    tester,
  ) async {
    final board = CrosswordLayout.fromJson({
      'words': [
        {
          'answer': 'SOL',
          'clue': 'Estrela próxima',
          'startx': 1,
          'starty': 1,
          'orientation': 'across',
        },
        {
          'answer': 'SAL',
          'clue': 'Tempero',
          'startx': 1,
          'starty': 1,
          'orientation': 'down',
        },
      ],
    });
    SharedPreferences.setMockInitialValues({
      'crossword.$football': jsonEncode(Game(football, board).toJson()),
    });
    await tester.pumpWidget(const CrosswordApp());
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('answer'));
    await tester.enterText(field, 'sól');
    await tester.pump();
    await tester.tap(find.byTooltip('Próxima pista'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'S');
    await tester.enterText(field, 'sal');
    await tester.pump();
    expect(find.text('Cruzadinha resolvida!'), findsOneWidget);
    await tester.tap(find.byTooltip('Conferir respostas'));
    await tester.pumpAndSettle();
    expect(find.text('Você resolveu a cruzadinha!'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect((await PuzzleStore(prefs).open(football)).solved, isTrue);
    for (final (menu, button) in [
      ('Revelar respostas', 'Revelar'),
      ('Recomeçar', 'Recomeçar'),
    ]) {
      await tester.tap(find.byTooltip('Menu de cruzadas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(menu));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, button));
      await tester.pumpAndSettle();
      final game = tester.widget<PuzzleBoard>(find.byType(PuzzleBoard)).game;
      expect(game.assisted, button == 'Revelar');
      expect(game.values.isEmpty, button == 'Recomeçar');
    }
  });
}
