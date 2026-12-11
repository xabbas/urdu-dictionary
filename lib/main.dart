import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/dictionary_repository.dart';

const _seedColor = Color(0xFF176B63);
const _pageBackground = Color(0xFFF7F7F2);

void main() {
  runApp(LafzApp(repository: DictionaryRepository()));
}

class LafzApp extends StatelessWidget {
  const LafzApp({super.key, required this.repository});

  final DictionaryDataSource repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lafz',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: DictionaryHomePage(repository: repository),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: isLight
          ? _pageBackground
          : const Color(0xFF121A18),
      appBarTheme: AppBarTheme(
        backgroundColor: isLight ? _pageBackground : const Color(0xFF121A18),
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
    );
  }
}

class DictionaryHomePage extends StatefulWidget {
  const DictionaryHomePage({super.key, required this.repository});

  final DictionaryDataSource repository;

  @override
  State<DictionaryHomePage> createState() => _DictionaryHomePageState();
}

class _DictionaryHomePageState extends State<DictionaryHomePage> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  Timer? _debounce;
  List<EntrySummary> _results = const [];
  String? _databaseError;
  String? _searchError;
  bool _isReady = false;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    unawaited(_openDictionary());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _openDictionary() async {
    setState(() => _databaseError = null);
    try {
      await widget.repository.open();
      if (!mounted) return;
      setState(() => _isReady = true);
      if (_searchController.text.trim().isNotEmpty) {
        await _search(_searchController.text);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _databaseError = 'Could not open the dictionary: $error',
        );
      }
    } on FlutterError catch (error) {
      if (mounted) {
        setState(
          () => _databaseError = 'Could not load the dictionary: $error',
        );
      }
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    setState(() {
      _searchError = null;
      _results = const [];
      _isSearching = value.trim().isNotEmpty && _isReady;
    });

    final term = value.trim();
    if (term.isEmpty || !_isReady) return;
    _debounce = Timer(
      const Duration(milliseconds: 220),
      () => unawaited(_search(term)),
    );
  }

  Future<void> _search(String value) async {
    final term = value.trim();
    if (term.isEmpty || !_isReady) return;

    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    try {
      final results = await widget.repository.search(term);
      if (!mounted || _searchController.text.trim() != term) return;
      setState(() {
        _results = results;
        _isSearching = false;
      });
    } on Exception catch (error) {
      if (mounted && _searchController.text.trim() == term) {
        setState(() {
          _searchError = 'Search could not be completed: $error';
          _isSearching = false;
        });
      }
    }
  }

  void _chooseWord(String word) {
    _searchFocus.unfocus();
    _searchController.value = TextEditingValue(
      text: word,
      selection: TextSelection.collapsed(offset: word.length),
    );
    _onQueryChanged(word);
  }

  Future<void> _openEntry(EntrySummary result) {
    _searchFocus.unfocus();
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordDetailPage(
          repository: widget.repository,
          entryId: result.id,
          onRelatedWord: (word) {
            Navigator.of(context).pop();
            _chooseWord(word);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lafz',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'English · اردو',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              const SizedBox(height: 8),
              Text(
                'Find the right word',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Search in English, Urdu, or Roman Urdu',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                key: const ValueKey('dictionary-search'),
                controller: _searchController,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                onChanged: _onQueryChanged,
                onSubmitted: (value) {
                  _debounce?.cancel();
                  unawaited(_search(value));
                },
                decoration: InputDecoration(
                  labelText: 'Search words or meanings',
                  hintText: 'Try “more” or “زیادہ”',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            _onQueryChanged('');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              if (_databaseError != null)
                _MessageCard(
                  title: 'Dictionary unavailable',
                  message: _databaseError!,
                  actionLabel: 'Try again',
                  onAction: () => unawaited(_openDictionary()),
                )
              else if (!_isReady)
                const _LoadingIndicator(label: 'Preparing the dictionary')
              else if (query.isEmpty)
                _buildWelcome(theme)
              else if (_searchError != null)
                _MessageCard(
                  title: 'Search could not be completed',
                  message: _searchError!,
                )
              else if (_isSearching && _results.isEmpty)
                const _LoadingIndicator(label: 'Searching')
              else if (_results.isEmpty)
                _buildEmptyState(theme, query)
              else ...[
                Text(
                  'Search results',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                for (final result in _results)
                  _SearchResultTile(
                    key: ValueKey('entry-result-${result.id}'),
                    result: result,
                    onTap: () => unawaited(_openEntry(result)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcome(ThemeData theme) {
    const starterWords = ['more', 'book', 'light', 'hello'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A few words to start',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final word in starterWords)
              ActionChip(label: Text(word), onPressed: () => _chooseWord(word)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.swipe, color: theme.colorScheme.primary),
                const SizedBox(height: 10),
                Text(
                  'One word, more than one meaning',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Swipe through Urdu translations on a word’s detail page. '
                  'Its English definitions stay in place below.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(ThemeData theme, String query) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.search, color: theme.colorScheme.primary, size: 32),
            const SizedBox(height: 8),
            Text(
              'No results for “$query”',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Check the spelling or try another word',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    super.key,
    required this.result,
    required this.onTap,
  });

  final EntrySummary result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        title: Text(
          result.word,
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: result.firstMeaning == null
            ? null
            : _UrduText(
                result.firstMeaning!,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.start,
              ),
        trailing: const Icon(Icons.chevron_right),
        minVerticalPadding: 14,
      ),
    );
  }
}

class WordDetailPage extends StatefulWidget {
  const WordDetailPage({
    super.key,
    required this.repository,
    required this.entryId,
    required this.onRelatedWord,
  });

  final DictionaryDataSource repository;
  final int entryId;
  final ValueChanged<String> onRelatedWord;

  @override
  State<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends State<WordDetailPage> {
  final _pageController = PageController();
  DictionaryEntry? _entry;
  String? _error;
  String? _favoriteError;
  bool _isLoading = true;
  bool _isFavorite = false;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadEntry());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadEntry() async {
    try {
      final entry = await widget.repository.getEntry(widget.entryId);
      if (!mounted) return;
      if (entry == null) {
        setState(() {
          _error = 'This word is no longer available';
          _isLoading = false;
        });
        return;
      }
      final isFavorite = await widget.repository.isFavorite(entry.word);
      if (!mounted) return;
      setState(() {
        _entry = entry;
        _isFavorite = isFavorite;
        _isLoading = false;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _error = 'The word could not be opened: $error';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleFavorite() async {
    final entry = _entry;
    if (entry == null) return;

    final nextState = !_isFavorite;
    try {
      await widget.repository.setFavorite(entry.word, nextState);
      if (mounted) {
        setState(() {
          _isFavorite = nextState;
          _favoriteError = null;
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _favoriteError = 'Bookmark could not be saved: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = _entry;

    return Scaffold(
      appBar: AppBar(
        title: Text(entry?.word ?? 'Word details'),
        actions: [
          IconButton(
            tooltip: _isFavorite ? 'Remove bookmark' : 'Bookmark word',
            onPressed: entry == null ? null : _toggleFavorite,
            icon: Icon(_isFavorite ? Icons.bookmark : Icons.bookmark_border),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _MessageCard(
                  title: 'Word unavailable',
                  message: _error!,
                ),
              ),
            )
          : entry == null
          ? const SizedBox.shrink()
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                  children: [
                    _UrduMeaningPager(
                      entry: entry,
                      pageController: _pageController,
                      currentPage: _currentPage,
                      onPageChanged: (page) =>
                          setState(() => _currentPage = page),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'English definition',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.word,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (entry.partOfSpeech.isNotEmpty ||
                        entry.pronunciation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          entry.partOfSpeech,
                          entry.pronunciation,
                        ].where((value) => value.isNotEmpty).join('  ·  '),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Definitions',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _DefinitionList(entry.definition),
                    if (_splitWords(entry.synonyms).isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _WordChipSection(
                        title: 'Synonyms',
                        words: _splitWords(entry.synonyms),
                        onWordTap: widget.onRelatedWord,
                      ),
                    ],
                    if (_splitWords(entry.relatedWords).isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _WordChipSection(
                        title: 'Related words',
                        words: _splitWords(entry.relatedWords)
                            .take(16)
                            .toList(),
                        onWordTap: widget.onRelatedWord,
                      ),
                    ],
                    if (_splitWords(entry.antonyms).isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _WordChipSection(
                        title: 'Antonyms',
                        words: _splitWords(entry.antonyms),
                        onWordTap: widget.onRelatedWord,
                      ),
                    ],
                    if (_favoriteError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _favoriteError!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _UrduMeaningPager extends StatelessWidget {
  const _UrduMeaningPager({
    required this.entry,
    required this.pageController,
    required this.currentPage,
    required this.onPageChanged,
  });

  final DictionaryEntry entry;
  final PageController pageController;
  final int currentPage;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meanings = entry.meanings;

    return Card(
      key: const ValueKey('urdu-meaning-card'),
      color: scheme.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Urdu meaning',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.word,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  meanings.isEmpty
                      ? '0 of 0'
                      : '${currentPage + 1} of ${meanings.length}',
                  semanticsLabel: meanings.isEmpty
                      ? 'No Urdu meanings'
                      : 'Meaning ${currentPage + 1} of ${meanings.length}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (meanings.isEmpty)
              SizedBox(
                height: 150,
                child: Center(
                  child: Text(
                    'No Urdu translation is available for this entry',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              SizedBox(
                height: 166,
                child: PageView.builder(
                  key: const ValueKey('meaning-pager'),
                  controller: pageController,
                  itemCount: meanings.length,
                  onPageChanged: onPageChanged,
                  itemBuilder: (context, index) {
                    final meaning = meanings[index];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _UrduText(
                          meaning.text,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontSize: 30,
                            height: 1.45,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (meaning.roman.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            meaning.roman,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onPrimaryContainer.withValues(
                                alpha: 0.78,
                              ),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            if (meanings.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous Urdu meaning',
                    onPressed: currentPage == 0
                        ? null
                        : () => pageController.previousPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  for (var index = 0; index < meanings.length; index++)
                    Semantics(
                      label:
                          'Meaning ${index + 1}'
                          '${index == currentPage ? ', selected' : ''}',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: index == currentPage ? 18 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: index == currentPage
                              ? scheme.primary
                              : scheme.onPrimaryContainer.withValues(
                                  alpha: 0.28,
                                ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Next Urdu meaning',
                    onPressed: currentPage >= meanings.length - 1
                        ? null
                        : () => pageController.nextPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _UrduText extends StatelessWidget {
  const _UrduText(
    this.text, {
    required this.style,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(text, style: style, textAlign: textAlign),
    );
  }
}

class _DefinitionList extends StatelessWidget {
  const _DefinitionList(this.definition);

  final String definition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = definition
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    if (lines.isEmpty ||
        lines.every((line) => line.toLowerCase() == 'not defined')) {
      return Text(
        'No English definition is available for this entry',
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Column(
      children: [
        for (var index = 0; index < lines.length; index++) ...[
          if (index > 0) const SizedBox(height: 12),
          _DefinitionLine(number: index + 1, text: lines[index]),
        ],
      ],
    );
  }
}

class _DefinitionLine extends StatelessWidget {
  const _DefinitionLine({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final match = RegExp(r'^(\d+)\.\s*(.*)$').firstMatch(text);
    final number = match == null ? this.number.toString() : match.group(1)!;
    final definition = match == null ? text : match.group(2)!;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text(
            number,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(child: Text(definition, style: theme.textTheme.bodyLarge)),
      ],
    );
  }
}

class _WordChipSection extends StatelessWidget {
  const _WordChipSection({
    required this.title,
    required this.words,
    required this.onWordTap,
  });

  final String title;
  final List<String> words;
  final ValueChanged<String> onWordTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final word in words)
              ActionChip(label: Text(word), onPressed: () => onWordTap(word)),
          ],
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 8),
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class _LoadingIndicator extends StatelessWidget {
  const _LoadingIndicator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }
}

List<String> _splitWords(String value) {
  return value
      .split(RegExp(r'[,;]'))
      .map((word) => word.trim())
      .where((word) => word.isNotEmpty && word.toLowerCase() != 'not defined')
      .toSet()
      .toList();
}
