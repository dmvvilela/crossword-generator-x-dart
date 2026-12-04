import 'package:crossword_generator_x/crossword_generator_x.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'answer_input.dart';
import 'board.dart';
import 'editor.dart';
import 'puzzles.dart';

void main() => runApp(const CrosswordApp());

class CrosswordApp extends StatelessWidget {
  const CrosswordApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Cruzadas',
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'DM Sans',
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: paper,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: const GamePage(),
  );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late PuzzleStore store;
  Game? game;
  final input = TextEditingController();
  final focus = FocusNode();
  String? failure;
  bool checked = false, loading = true;

  @override
  void initState() {
    super.initState();
    input.addListener(edit);
    start();
  }

  Future<void> start() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      store = PuzzleStore(prefs);
      await load(store.last);
    } catch (_) {
      if (mounted) {
        setState(() {
          failure = 'Não foi possível abrir a cruzadinha.';
          loading = false;
        });
      }
    }
  }

  Future<void> load(String title) async {
    focus.unfocus();
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      final next = await store.open(title);
      if (mounted) install(next);
    } catch (_) {
      if (mounted) {
        setState(() {
          failure = 'Não foi possível abrir a cruzadinha.';
          loading = false;
        });
      }
    }
  }

  void install(Game next) {
    setState(() {
      game = next;
      loading = false;
      checked = false;
    });
    syncInput();
    save();
  }

  Future<void> save() async {
    try {
      await store.save(game!);
    } catch (_) {
      if (mounted) notify('O progresso não pôde ser salvo neste dispositivo.');
    }
  }

  void notify(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void syncInput({int? offset}) {
    final g = game!;
    var text = g.text;
    final blank = List.generate(
      g.word.letters.length,
      (i) => g.values[g.word.cellAt(i)] == null,
    ).indexOf(true);
    final cursor = offset ?? (blank < 0 ? 0 : blank);
    final cells = text.characters.toList();
    while (cells.length < cursor + (offset == null ? 0 : 1)) {
      cells.add(' ');
    }
    text = cells.join();
    final start = cells.take(cursor).join().length;
    final end = offset == null ? start : cells.take(cursor + 1).join().length;
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: start, extentOffset: end),
    );
  }

  void select(int i, {int? offset}) {
    final g = game!;
    setState(() => g.index = i % g.layout.words.length);
    syncInput(offset: offset);
    save();
  }

  void tapCell(Cell cell) {
    final g = game!;
    final matches = <int, int>{};
    for (final (i, w) in g.layout.words.indexed) {
      for (var j = 0; j < w.letters.length; j++) {
        if (w.cellAt(j) == cell) matches[i] = j;
      }
    }
    final current = matches.keys.toList().indexOf(g.index);
    final i = matches.keys.elementAt((current + 1) % matches.length);
    select(i, offset: matches[i]);
    focus.requestFocus();
  }

  void edit() {
    final g = game;
    if (g == null ||
        !input.value.composing.isCollapsed ||
        input.text.trimRight() == g.text) {
      return;
    }
    final letters = input.text.characters.toList();
    setState(() {
      checked = false;
      for (var i = 0; i < g.word.letters.length; i++) {
        final cell = g.word.cellAt(i);
        if (i < letters.length && letters[i] != ' ') {
          g.values[cell] = letters[i];
        } else {
          g.values.remove(cell);
        }
      }
    });
    save();
  }

  void check() {
    final g = game!;
    setState(() => checked = true);
    final wrong = g.values.entries
        .where((e) => g.layout.cells[e.key] != e.value)
        .length;
    if (wrong > 0) {
      notify('Letras incorretas: $wrong.');
    } else if (!g.solved) {
      notify(
        'Tudo certo até aqui. Casas vazias: ${g.layout.cells.length - g.values.length}.',
      );
    } else {
      focus.unfocus();
      notify(
        g.assisted
            ? 'Respostas reveladas para estudo.'
            : 'Você resolveu a cruzadinha!',
      );
    }
  }

  Future<void> action(String item) async {
    final g = game!;
    switch (item) {
      case 'create':
        focus.unfocus();
        final board = await Navigator.push<CrosswordLayout>(
          context,
          MaterialPageRoute(builder: (_) => const PuzzleEditor()),
        );
        if (board != null && mounted) install(Game(custom, board));
      case 'reset' || 'reveal':
        final reveal = item == 'reveal';
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              reveal ? 'Revelar as respostas?' : 'Recomeçar esta cruzadinha?',
            ),
            content: Text(
              reveal
                  ? 'A solução ficará marcada como revelada.'
                  : 'As letras desta tentativa serão apagadas.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(reveal ? 'Revelar' : 'Recomeçar'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        focus.unfocus();
        setState(() {
          g.values.clear();
          g.assisted = reveal;
          checked = false;
          g.index = 0;
          if (reveal) g.values.addAll(g.layout.cells);
        });
        syncInput();
        save();
      default:
        await load(item);
    }
  }

  String direction(PlacedWord w) =>
      w.direction == Direction.across ? 'Horizontal' : 'Vertical';

  Future<void> clues() async {
    final g = game!;
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Pistas',
                style: TextStyle(fontFamily: 'DM Serif Text', fontSize: 28),
              ),
            ),
            for (final (i, w) in g.layout.words.indexed)
              ListTile(
                selected: i == g.index,
                leading: Text('${w.number}'),
                title: Text(w.entry.clue),
                subtitle: Text('${direction(w)} · ${w.letters.length} letras'),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) select(picked);
  }

  @override
  void dispose() {
    input.removeListener(edit);
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = game;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: keyboard ? 42 : 52,
        centerTitle: false,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.grid_4x4, size: 23, color: green),
            SizedBox(width: 8),
            Text(
              'Cruzadas',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
          ],
        ),
        actions: [
          if (!loading && g != null && !keyboard)
            TextButton.icon(
              onPressed: () => action('create'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Criar'),
            ),
          if (!loading && g != null)
            PopupMenuButton<String>(
              tooltip: 'Menu de cruzadas',
              onSelected: action,
              itemBuilder: (_) => [
                const PopupMenuItem(value: football, child: Text(football)),
                const PopupMenuItem(
                  value: anatomy,
                  child: Text('Abrir anatomia (AFH)'),
                ),
                if (store.hasCustom)
                  const PopupMenuItem(value: custom, child: Text(custom)),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'reveal',
                  child: Text('Revelar respostas'),
                ),
                const PopupMenuItem(value: 'reset', child: Text('Recomeçar')),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : failure != null
            ? Center(
                child: TextButton(
                  onPressed: start,
                  child: Text('$failure Tentar novamente'),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, keyboard ? 0 : 6, 16, 8),
                    child: LayoutBuilder(
                      builder: (ctx, limits) {
                        final compact = keyboard || limits.maxHeight < 500;
                        final header = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!compact)
                              Text(
                                g!.title,
                                style: const TextStyle(
                                  fontFamily: 'DM Serif Text',
                                  color: ink,
                                  fontSize: 36,
                                  height: 1.08,
                                  letterSpacing: -1.1,
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    g!.solved
                                        ? (g.assisted
                                              ? 'Solução revelada'
                                              : 'Cruzadinha resolvida!')
                                        : '${g.values.length} de ${g.layout.cells.length} casas',
                                    style: const TextStyle(
                                      color: green,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: clues,
                                  icon: const Icon(Icons.list, size: 18),
                                  label: Text(
                                    '${g.layout.words.length} pistas',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                        final board = PuzzleBoard(
                          key: ObjectKey(g),
                          game: g,
                          checked: checked,
                          onCell: tapCell,
                        );
                        final card = Container(
                          padding: EdgeInsets.all(compact ? 10 : 14),
                          decoration: BoxDecoration(
                            color: const Color(0xfffffdf7),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${g.word.number}  ${direction(g.word).toUpperCase()}  ·  ${g.word.letters.length} LETRAS',
                                      style: const TextStyle(
                                        color: green,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        letterSpacing: 1.4,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Pista anterior',
                                    onPressed: () => select(g.index - 1),
                                    icon: const Icon(Icons.arrow_back_rounded),
                                  ),
                                  IconButton(
                                    tooltip: 'Próxima pista',
                                    onPressed: () => select(g.index + 1),
                                    icon: const Icon(
                                      Icons.arrow_forward_rounded,
                                    ),
                                  ),
                                ],
                              ),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: compact ? 75 : 116,
                                ),
                                child: SingleChildScrollView(
                                  key: ValueKey(g.word),
                                  child: Text(
                                    g.word.entry.clue,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.2,
                                      color: ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('answer'),
                                      controller: input,
                                      focusNode: focus,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      textInputAction: TextInputAction.next,
                                      inputFormatters: [
                                        AnswerFormatter(g.word.letters.length),
                                      ],

                                      onSubmitted: (_) {
                                        select(g.index + 1);
                                        focus.requestFocus();
                                      },
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 2,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Resposta',
                                        hintText:
                                            '${g.word.letters.length} letras',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.filled(
                                    tooltip: 'Conferir respostas',
                                    onPressed: check,
                                    icon: const Icon(Icons.check_rounded),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                        if (limits.maxHeight < 360 ||
                            MediaQuery.textScalerOf(ctx).scale(18) > 25) {
                          return ListView(
                            children: [
                              header,
                              SizedBox(height: 210, child: board),
                              const SizedBox(height: 8),
                              card,
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header,
                            Expanded(child: board),
                            SizedBox(height: compact ? 6 : 12),
                            card,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
