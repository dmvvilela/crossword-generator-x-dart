import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'puzzles.dart';

class _ClueFields {
  final answer = TextEditingController();
  final clue = TextEditingController();
  void dispose() {
    answer.dispose();
    clue.dispose();
  }
}

class PuzzleEditor extends StatefulWidget {
  const PuzzleEditor({super.key});
  @override
  State<PuzzleEditor> createState() => _PuzzleEditorState();
}

class _PuzzleEditorState extends State<PuzzleEditor> {
  final rows = [_ClueFields(), _ClueFields()];
  String? error;
  bool busy = false;

  @override
  void dispose() {
    for (final row in rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> generate() async {
    final entries = [
      for (final row in rows)
        if (row.answer.text.trim().isNotEmpty ||
            row.clue.text.trim().isNotEmpty)
          CrosswordEntry(row.answer.text.trim(), clue: row.clue.text.trim()),
    ];
    if (entries.length < 2 ||
        entries.any(
          (e) => gridAnswer(e.answer).characters.length < 2 || e.clue.isEmpty,
        )) {
      setState(
        () => error =
            'Preencha pelo menos dois pares de resposta e pista. Cada resposta precisa de duas letras.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final layout = await compute(buildCustom, entries);
      if (!mounted) return;
      if (layout.words.isEmpty) {
        setState(
          () => error =
              'Nenhum cruzamento encontrado. Tente respostas com letras em comum.',
        );
        return;
      }
      if (layout.unplaced.isNotEmpty) {
        final accept = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Algumas palavras ficaram de fora'),
            content: Text(layout.unplaced.map((w) => w.answer).join(', ')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Editar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Jogar com ${layout.words.length}'),
              ),
            ],
          ),
        );
        if (accept != true || !mounted) return;
      }
      Navigator.pop(context, layout);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Criar cruzadinha')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Palavras e pistas',
                style: TextStyle(fontFamily: 'DM Serif Text', fontSize: 32),
              ),
              const SizedBox(height: 18),
              for (final (i, row) in rows.indexed)
                Padding(
                  key: ObjectKey(row),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: row.answer,
                              enabled: !busy,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                labelText: 'Resposta ${i + 1}',
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remover palavra',
                            onPressed: busy || rows.length <= 2
                                ? null
                                : () {
                                    setState(() => rows.remove(row));
                                    row.dispose();
                                  },
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                        ],
                      ),
                      TextField(
                        controller: row.clue,
                        enabled: !busy,
                        decoration: InputDecoration(
                          labelText: 'Pista ${i + 1}',
                        ),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Adicionar palavra'),
                  onPressed: busy
                      ? null
                      : () => setState(() => rows.add(_ClueFields())),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: busy ? null : generate,
                icon: const Icon(Icons.grid_on),
                label: Text(busy ? 'Gerando…' : 'Gerar cruzadinha'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
