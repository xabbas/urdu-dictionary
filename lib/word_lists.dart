import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';

typedef WordPageLoader =
    Future<List<EntrySummary>> Function(int offset, int limit);

/// Use as `pageSize` for lists that are loaded in one go.
const allAtOnce = 1 << 30;

/// A plain list of words: no icons, no dividers. Loads in pages as you scroll.
class WordListPage extends StatefulWidget {
  const WordListPage({
    super.key,
    required this.title,
    required this.loader,
    required this.onOpenEntry,
    this.emptyText = 'Nothing here yet',
    this.pageSize = 60,
    this.refreshOnReturn = true,
    this.onClear,
  });

  final String title;
  final WordPageLoader loader;
  final OpenEntry onOpenEntry;
  final String emptyText;
  final int pageSize;

  /// Reload after coming back from a word (right for Saved and Recent, wrong
  /// for long alphabetical lists where it would reset the scroll position).
  final bool refreshOnReturn;
  final Future<void> Function()? onClear;

  @override
  State<WordListPage> createState() => _WordListPageState();
}

class _WordListPageState extends State<WordListPage> {
  final _items = <EntrySummary>[];
  final _scroll = ScrollController();
  bool _loading = true;
  bool _loadingMore = false;
  bool _done = false;
  String? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    unawaited(_reload());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      unawaited(_loadMore());
    }
  }

  Future<void> _reload() async {
    final token = ++_token;
    setState(() {
      _error = null;
      if (_items.isEmpty) _loading = true;
    });
    try {
      final page = await widget.loader(0, widget.pageSize);
      if (!mounted || token != _token) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page);
        _done = page.length < widget.pageSize;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted || token != _token) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _done) return;
    final token = _token;
    setState(() => _loadingMore = true);
    try {
      final page = await widget.loader(_items.length, widget.pageSize);
      if (!mounted || token != _token) return;
      setState(() {
        _items.addAll(page);
        _done = page.isEmpty || page.length < widget.pageSize;
        _loadingMore = false;
      });
    } on Exception {
      if (mounted) {
        setState(() {
          _loadingMore = false;
          _done = true;
        });
      }
    }
  }

  Future<void> _open(EntrySummary entry) async {
    await widget.onOpenEntry(entry);
    if (mounted && widget.refreshOnReturn) unawaited(_reload());
  }

  Future<void> _clear() async {
    await widget.onClear?.call();
    if (mounted) unawaited(_reload());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.onClear != null && _items.isNotEmpty)
            TextButton(onPressed: _clear, child: const Text('Clear')),
        ],
      ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: MessageCard(
          title: 'Could not load words',
          message: _error!,
          actionLabel: 'Try again',
          onAction: () => unawaited(_reload()),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            widget.emptyText,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 32),
          itemCount: _items.length + (_loadingMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index >= _items.length) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final entry = _items[index];
            return WordTile(
              key: ValueKey('word-${entry.id}'),
              result: entry,
              onTap: () => unawaited(_open(entry)),
            );
          },
        ),
      ),
    );
  }
}

/// Words hidden from the Word of the Day. Tap the X to bring one back.
class HiddenWordsPage extends StatefulWidget {
  const HiddenWordsPage({super.key, required this.source});

  final WordOfDayDataSource source;

  @override
  State<HiddenWordsPage> createState() => _HiddenWordsPageState();
}

class _HiddenWordsPageState extends State<HiddenWordsPage> {
  List<String>? _words;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final words = await widget.source.getHiddenWords();
      if (mounted) setState(() => _words = words);
    } on Exception {
      if (mounted) setState(() => _words = const []);
    }
  }

  Future<void> _remove(String word) async {
    setState(() => _words = [...?_words]..remove(word));
    try {
      await widget.source.unhideWord(word);
    } on Exception {
      if (mounted) unawaited(_load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = _words;

    return Scaffold(
      appBar: AppBar(title: const Text('Hidden words')),
      body: words == null
          ? const SizedBox.shrink()
          : words.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Words you hide from the Word of the Day will be listed here',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 32),
                  itemCount: words.length,
                  itemBuilder: (context, index) {
                    final word = words[index];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 8, 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              word,
                              style: serifStyle(
                                theme.textTheme.titleLarge,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove from hidden words',
                            onPressed: () => unawaited(_remove(word)),
                            icon: Icon(
                              Icons.close_rounded,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}

// ---- Openers shared by the home screen and the profile tab ----

Future<void> openSavedWords(
  BuildContext context,
  DictionaryDataSource repository,
  OpenEntry onOpenEntry,
) {
  return Navigator.of(context).push(
    LafzRoute<void>(
      builder: (_) => WordListPage(
        title: 'Saved words',
        emptyText: 'Words you bookmark will appear here',
        pageSize: allAtOnce,
        onOpenEntry: onOpenEntry,
        loader: (offset, _) => offset > 0
            ? Future.value(const <EntrySummary>[])
            : repository.getFavorites(),
      ),
    ),
  );
}

Future<void> openRecentWords(
  BuildContext context,
  ExploreDataSource explore,
  OpenEntry onOpenEntry,
) {
  return Navigator.of(context).push(
    LafzRoute<void>(
      builder: (_) => WordListPage(
        title: 'Recent words',
        emptyText: 'Words you look up will appear here',
        pageSize: allAtOnce,
        onOpenEntry: onOpenEntry,
        onClear: explore.clearRecents,
        loader: (offset, _) => offset > 0
            ? Future.value(const <EntrySummary>[])
            : explore.getRecents(),
      ),
    ),
  );
}

Future<void> openPhrases(
  BuildContext context,
  ExploreDataSource explore,
  OpenEntry onOpenEntry,
) {
  return Navigator.of(context).push(
    LafzRoute<void>(
      builder: (_) => WordListPage(
        title: 'Phrases',
        emptyText: 'No phrases found',
        refreshOnReturn: false,
        onOpenEntry: onOpenEntry,
        loader: (offset, limit) =>
            explore.browse(phrasesOnly: true, offset: offset, limit: limit),
      ),
    ),
  );
}

Future<void> openHiddenWords(BuildContext context, WordOfDayDataSource source) {
  return Navigator.of(
    context,
  ).push(LafzRoute<void>(builder: (_) => HiddenWordsPage(source: source)));
}
