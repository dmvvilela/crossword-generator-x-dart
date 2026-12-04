import 'package:crossword_example/board.dart';
import 'package:crossword_example/main.dart';
import 'package:crossword_example/puzzles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setPrefix('flutter.crossword_smoke.');
  testWidgets('generate football, load AFH, author, solve and resume', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    for (final k
        in prefs.getKeys().where((k) => k.startsWith('crossword.')).toList()) {
      await prefs.remove(k);
    }
    await tester.pumpWidget(const CrosswordApp());
    await tester.pumpAndSettle();
    Game current() => tester.widget<PuzzleBoard>(find.byType(PuzzleBoard)).game;
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(current().layout.words.length, 10);
    expect(
      current().layout.words.any((w) => w.entry.answer == 'Corinthians'),
      isTrue,
    );
    final answer = find.byKey(const Key('answer'));
    await tap(answer);
    await tester.enterText(answer, current().word.entry.answer);
    await tester.pumpAndSettle();
    final firstLetters = Map.of(current().values);
    expect(firstLetters.length, current().word.letters.length);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await tap(find.byTooltip('Menu de cruzadas'));
    await tap(find.text('Abrir anatomia (AFH)'));
    expect(current().layout.words.length, 13);
    final digestive = current().layout.words.firstWhere(
      (w) => w.entry.answer == 'digestório',
    );
    expect(digestive.start, (0, 1));
    for (var i = 0; i < 13; i++) {
      await tap(answer);
      await tester.enterText(answer, current().word.entry.answer);
      await tester.pumpAndSettle();
      if (i < 12) await tap(find.byTooltip('Próxima pista'));
    }
    await tap(find.byTooltip('Conferir respostas'));
    expect(find.text('Cruzadinha resolvida!'), findsOneWidget);

    await tap(find.byTooltip('Menu de cruzadas'));
    await tap(find.text(football));
    expect(current().values, firstLetters);
    await tap(find.text('Criar'));
    final fields = find.byType(TextField);
    for (final (i, text) in [
      'sol',
      'Estrela próxima',
      'sal',
      'Tempero',
    ].indexed) {
      await tester.ensureVisible(fields.at(i));
      await tester.enterText(fields.at(i), text);
      await tester.pumpAndSettle();
    }
    await tap(find.text('Gerar cruzadinha'));
    expect(current().title, custom);
    expect(current().layout.words.length, 2);
    for (var i = 0; i < 2; i++) {
      await tester.enterText(answer, current().word.entry.answer);
      await tester.pumpAndSettle();
      if (i == 0) await tap(find.byTooltip('Próxima pista'));
    }
    expect(current().solved, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const CrosswordApp());
    await tester.pumpAndSettle();
    expect(current().title, custom);
    expect(current().solved, isTrue);
  });
}
