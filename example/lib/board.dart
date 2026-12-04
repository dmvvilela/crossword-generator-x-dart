import 'dart:math' as math;
import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:material_ui/material_ui.dart';
import 'puzzles.dart';

const ink = Color(0xff172e29);
const green = Color(0xff22614c);
const paper = Color(0xfff9f7ef);
const pale = Color(0xffdfecce);
const line = Color(0xffc9cfc0);

class PuzzleBoard extends StatelessWidget {
  const PuzzleBoard({
    super.key,
    required this.game,
    required this.checked,
    required this.onCell,
  });
  final Game game;
  final bool checked;
  final ValueChanged<Cell> onCell;

  @override
  Widget build(BuildContext context) {
    final layout = game.layout;
    final numbers = {for (final word in layout.words) word.start: word.number};
    final active = {
      for (var i = 0; i < game.word.letters.length; i++) game.word.cellAt(i),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: const Color(0xffe8ebdf),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final size = math.min(
              46.0,
              math.min(
                (bounds.maxWidth - 16) / layout.cols,
                (bounds.maxHeight - 16) / layout.rows,
              ),
            );
            if (size <= 0) return const SizedBox.shrink();
            return InteractiveViewer(
              maxScale: 5,
              minScale: 1,
              child: Center(
                child: SizedBox(
                  width: size * layout.cols,
                  height: size * layout.rows,
                  child: Stack(
                    children: [
                      for (final cell in layout.cells.keys)
                        Positioned(
                          left: cell.$2 * size,
                          top: cell.$1 * size,
                          width: size,
                          height: size,
                          child: Builder(
                            builder: (_) {
                              final number = numbers[cell],
                                  value = game.values[cell] ?? '';
                              final selected = active.contains(cell),
                                  start = cell == game.word.start;
                              final wrong =
                                  checked &&
                                  value.isNotEmpty &&
                                  layout.cells[cell] != value;
                              final foreground = start ? Colors.white : ink;
                              return Semantics(
                                button: true,
                                selected: selected,
                                label:
                                    'Linha ${cell.$1 + 1}, coluna ${cell.$2 + 1}, ${value.isEmpty ? 'vazia' : value}',
                                excludeSemantics: true,
                                child: GestureDetector(
                                  onTap: () => onCell(cell),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: wrong
                                          ? const Color(0xffffd7c8)
                                          : start
                                          ? green
                                          : selected
                                          ? pale
                                          : const Color(0xfffffdf7),
                                      border: Border.all(
                                        color: const Color(0xff708479),
                                        width: .5,
                                      ),
                                    ),
                                    child: Stack(
                                      children: [
                                        if (number != null)
                                          Positioned(
                                            left: size * .065,
                                            top: 0,
                                            child: Text(
                                              '$number',
                                              textScaler: TextScaler.noScaling,
                                              style: TextStyle(
                                                fontSize: size * .34,
                                                height: 1.12,
                                                fontWeight: FontWeight.w700,
                                                color: wrong ? ink : foreground,
                                              ),
                                            ),
                                          ),
                                        Center(
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              top: size * .14,
                                            ),
                                            child: Text(
                                              value,
                                              textScaler: TextScaler.noScaling,
                                              style: TextStyle(
                                                fontSize: size * .60,
                                                height: 1,
                                                fontWeight: FontWeight.w600,
                                                color: wrong
                                                    ? const Color(0xff9a301d)
                                                    : foreground,
                                                decoration: wrong
                                                    ? TextDecoration.underline
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
