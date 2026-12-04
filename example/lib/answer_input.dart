import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:flutter/services.dart';
import 'package:characters/characters.dart';

/// Edits fixed crossword squares. Typing or deleting inside a word leaves
/// letters in later squares at their original coordinates.
class AnswerFormatter extends TextInputFormatter {
  AnswerFormatter(this.length);
  final int length;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    if (!oldValue.composing.isCollapsed && oldValue.composing.isValid) {
      oldValue = oldValue.copyWith(
        selection: TextSelection(
          baseOffset: oldValue.composing.start,
          extentOffset: oldValue.composing.end,
        ),
      );
    }
    final old = oldValue.text.characters.toList(),
        fresh = newValue.text.characters.toList();
    final caret = oldValue.selection.isValid
        ? oldValue.text.substring(0, oldValue.selection.start).characters.length
        : old.length;
    final selectedEnd = oldValue.selection.isValid
        ? oldValue.text.substring(0, oldValue.selection.end).characters.length
        : caret;
    final newCaret = newValue.selection.isValid
        ? newValue.text.substring(0, newValue.selection.end).characters.length
        : fresh.length;
    var from = 0;
    while (from < caret &&
        from < newCaret &&
        from < old.length &&
        from < fresh.length &&
        old[from] == fresh[from]) {
      from++;
    }
    var endOld = old.length, endNew = fresh.length;
    while (endOld > selectedEnd &&
        endOld > from &&
        endNew > newCaret &&
        endNew > from &&
        old[endOld - 1] == fresh[endNew - 1]) {
      endOld--;
      endNew--;
    }
    final added = <String>[
      for (final g in fresh.sublist(from, endNew))
        if (g == ' ') ' ' else ...gridAnswer(g).characters,
    ];
    final cells = List.generate(length, (i) => i < old.length ? old[i] : ' ');
    for (var i = from; i < endOld && i < length; i++) {
      cells[i] = ' ';
    }
    var pos = from.clamp(0, length);
    for (final letter in added) {
      if (pos >= length) break;
      cells[pos++] = letter;
    }
    final cursor = cells.take(pos).join().length;
    final text = cells.join().trimRight().padRight(cursor);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}
