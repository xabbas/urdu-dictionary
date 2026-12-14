import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'data/dictionary_repository.dart';
import 'menu_page.dart';
import 'word_detail_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = DictionaryRepository();
  // Start opening the databases while the first frame is being built.
  unawaited(repository.open().then<void>((_) {}, onError: (Object _) {}));
  runApp(LafzApp(repository: repository));
}

class LafzApp extends StatefulWidget {
  const LafzApp({super.key, required this.repository});

  final DictionaryDataSource repository;

  @override
  State<LafzApp> createState() => _LafzAppState();
}

class _LafzAppState extends State<LafzApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lafz',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: lafzTheme(Brightness.light),
      darkTheme: lafzTheme(Brightness.dark),
      home: DictionaryHomePage(
        repository: widget.repository,
        themeMode: _themeMode,
        onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
      ),
    );
  }
}

class DictionaryHomePage extends StatefulWidget {
  const DictionaryHomePage({
    super.key,
    required this.repository,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final DictionaryDataSource repository;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<DictionaryHomePage> createState() => _DictionaryHomePageState();
}

class _WordOfDay {
  const _WordOfDay(this.summary, this.entry);

  final EntrySummary summary;
  final DictionaryEntry entry;
}

class _DictionaryHomePageState extends State<DictionaryHomePage> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  List<EntrySummary> _results = const [];
  List<EntrySummary> _saved = const [];
  final List<EntrySummary> _recent = [];
  _WordOfDay? _wordOfDay;
  Timer? _debounce;
  Timer? _exitTimer;
  bool _exitArmed = false;
  String? _databaseError;
  String? _searchError;
  bool _isReady = false;
  bool _isSearching = false;
  bool _wordOfDayDone = false;

  @override
  void initState() {
    super.initState();
    unawaited(_openDictionary());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _exitTimer?.cancel();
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
      unawaited(_refreshSaved());
      unawaited(_loadWordOfTheDay());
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

  Future<void> _refreshSaved() async {
    try {
      final saved = await widget.repository.getFavorites();
      if (!mounted) return;
      setState(() => _saved = saved);
    } on Exception {
      // The saved preview is optional; the Saved words page reports errors.
    }
  }

  Future<void> _loadWordOfTheDay() async {
    final source = widget.repository;
    if (source is! WordOfDayDataSource) {
      if (mounted) setState(() => _wordOfDayDone = true);
      return;
    }
    try {
      final summary = await source.getWordOfTheDay(DateTime.now());
      final entry = summary == null
          ? null
          : await widget.repository.getEntry(summary.id);
      if (!mounted) return;
      setState(() {
        if (summary != null && entry != null) {
          _wordOfDay = _WordOfDay(summary, entry);
        }
        _wordOfDayDone = true;
      });
    } on Exception {
      if (mounted) setState(() => _wordOfDayDone = true);
    }
  }

  Future<void> _hideWordOfTheDay() async {
    final current = _wordOfDay;
    final source = widget.repository;
    if (current == null || source is! WordOfDayDataSource) return;

    final word = current.entry.word;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await source.hideWord(word);
    } on Exception catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not hide “$word”: $error')),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _wordOfDay = null;
      _wordOfDayDone = false;
    });
    unawaited(_loadWordOfTheDay());
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('“$word” will not be shown again'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              await source.unhideWord(word);
              if (!mounted) return;
              setState(() {
                _wordOfDay = null;
                _wordOfDayDone = false;
              });
              unawaited(_loadWordOfTheDay());
            },
          ),
        ),
      );
  }

  void _onQueryChanged(String value) {
    final term = value.trim();
    _debounce?.cancel();
    setState(() {
      _searchError = null;
      _results = const [];
      _isSearching = term.isNotEmpty && _isReady;
    });

    if (term.isEmpty || !_isReady) return;
    _debounce = Timer(
      const Duration(milliseconds: 140),
      () => unawaited(_search(term)),
    );
  }

  Future<void> _search(String value) async {
    final term = value.trim();
    if (term.isEmpty || !_isReady) return;

    setState(() => _searchError = null);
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

  Future<void> _openEntry(EntrySummary result) {
    return _pushEntry(result);
  }

  void _recordVisit(EntrySummary result) {
    if (!mounted) return;
    setState(() {
      _recent.removeWhere((entry) => entry.id == result.id);
      _recent.insert(0, result);
      if (_recent.length > 8) _recent.removeLast();
    });
  }

  Future<void> _pushEntry(EntrySummary result) async {
    _searchFocus.unfocus();
    _recordVisit(result);
    await Navigator.of(context).push(
      LafzRoute<void>(
        builder: (_) => WordDetailPage(
          repository: widget.repository,
          summary: result,
          onVisit: _recordVisit,
        ),
      ),
    );
    if (mounted) unawaited(_refreshSaved());
  }

  void _openSavedWords() {
    unawaited(
      Navigator.of(context).push(
        LafzRoute<void>(
          builder: (_) => SavedWordsPage(
            repository: widget.repository,
            initialEntries: _saved,
            onOpenEntry: _openEntry,
          ),
        ),
      ),
    );
  }

  void _openHiddenWords() {
    final source = widget.repository;
    if (source is! WordOfDayDataSource) return;
    unawaited(
      Navigator.of(context).push(
        LafzRoute<void>(builder: (_) => HiddenWordsPage(source: source)),
      ),
    );
  }

  void _openMenu() {
    _searchFocus.unfocus();
    unawaited(
      Navigator.of(context)
          .push(
            LafzRoute<void>(
              builder: (_) => MenuPage(
                themeMode: widget.themeMode,
                onThemeModeChanged: widget.onThemeModeChanged,
                onOpenSavedWords: _openSavedWords,
                onOpenHiddenWords: widget.repository is WordOfDayDataSource
                    ? _openHiddenWords
                    : null,
              ),
            ),
          )
          .then((_) {
            if (!mounted) return;
            unawaited(_refreshSaved());
            unawaited(_loadWordOfTheDay());
          }),
    );
  }

  /// Back on the home screen: first clear the search, then ask for a second
  /// press before leaving the app.
  void _onBackPressed() {
    if (_searchController.text.trim().isNotEmpty) {
      _searchController.clear();
      _onQueryChanged('');
      _searchFocus.unfocus();
      return;
    }
    if (_searchFocus.hasFocus) {
      _searchFocus.unfocus();
      return;
    }
    setState(() => _exitArmed = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: Duration(seconds: 2),
        ),
      );
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _exitArmed = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim();

    return PopScope(
      canPop: _exitArmed && query.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBackPressed();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: _buildBody(theme, query),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme, String query) {
    if (_databaseError != null) {
      return Center(
        child: _MessageCard(
          title: 'Dictionary unavailable',
          message: _databaseError!,
          actionLabel: 'Try again',
          onAction: () => unawaited(_openDictionary()),
        ),
      );
    }

    final searching = query.isNotEmpty;
    // The search field keeps the same slot in this column in both modes, so
    // it keeps focus and the keyboard stays up while the page below changes.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBar(theme),
        searching ? const SizedBox(height: 8) : _buildHeadline(theme),
        _buildSearchField(theme, query),
        const SizedBox(height: 14),
        Expanded(
          child: !_isReady
              ? const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Preparing the dictionary',
                  ),
                )
              : searching
              ? _buildSearchResults(theme, query)
              : _buildHome(theme),
        ),
      ],
    );
  }

  Widget _buildTopBar(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Lafz',
            style: serifStyle(
              theme.textTheme.headlineSmall,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(width: 8),
          UrduText(
            'لفظ',
            style: theme.textTheme.titleLarge?.copyWith(color: scheme.primary),
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: 'Open menu',
            child: Material(
              color: scheme.surface,
              shape: cardShape(scheme, radius: 15),
              child: InkWell(
                key: const ValueKey('open-menu'),
                customBorder: cardShape(scheme, radius: 15),
                onTap: _openMenu,
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(scheme.onSurface, 19),
                        const SizedBox(height: 5),
                        _bar(scheme.primary, 12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(Color color, double width) {
    return Container(
      width: width,
      height: 2.2,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildHeadline(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 26, 0, 24),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'a place for\n',
              style: serifStyle(
                theme.textTheme.displaySmall,
                fontSize: 37,
                height: 1.12,
                fontWeight: FontWeight.w300,
                color: scheme.onSurface,
              ),
            ),
            TextSpan(
              text: 'every word.',
              style: serifStyle(
                theme.textTheme.displaySmall,
                fontSize: 37,
                height: 1.12,
                fontWeight: FontWeight.w700,
                fontStyle: FontStyle.italic,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField(ThemeData theme, String query) {
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('search-shell'),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.10),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: TextField(
        key: const ValueKey('dictionary-search'),
        controller: _searchController,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        onChanged: _onQueryChanged,
        onSubmitted: (value) => unawaited(_search(value)),
        cursorColor: scheme.primary,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: 'Search a word',
          hintStyle: theme.textTheme.titleMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w400,
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 19),
          prefixIcon: Icon(Icons.search_rounded, color: scheme.primary),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    _onQueryChanged('');
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      ),
    );
  }

  Widget _buildHome(ThemeData theme) {
    final scheme = theme.colorScheme;
    final wordOfDay = _wordOfDay;
    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 36),
      children: [
        if (wordOfDay != null)
          _WordOfDayCard(
            entry: wordOfDay.entry,
            date: DateTime.now(),
            onTap: () => unawaited(_openEntry(wordOfDay.summary)),
            onHide: widget.repository is WordOfDayDataSource
                ? () => unawaited(_hideWordOfTheDay())
                : null,
          )
        else if (!_wordOfDayDone)
          Container(
            height: 250,
            decoration: ShapeDecoration(
              color: scheme.surface,
              shape: cardShape(scheme, radius: 28),
            ),
          ),
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: 30),
          const _SectionLabel('Recently viewed'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _recent)
                _WordPill(
                  label: entry.word,
                  onTap: () => unawaited(_openEntry(entry)),
                ),
            ],
          ),
        ],
        if (_saved.isNotEmpty) ...[
          const SizedBox(height: 30),
          _SectionLabel(
            'Saved',
            actionLabel: 'See all',
            onAction: _openSavedWords,
          ),
          const SizedBox(height: 10),
          Material(
            color: scheme.surface,
            shape: cardShape(scheme),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, entry) in _saved.take(4).indexed) ...[
                  if (index > 0)
                    Divider(
                      height: 1,
                      indent: 54,
                      color: scheme.outlineVariant,
                    ),
                  _SearchResultTile(
                    key: ValueKey('home-saved-${entry.id}'),
                    result: entry,
                    onTap: () => unawaited(_openEntry(entry)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchResults(ThemeData theme, String query) {
    final scheme = theme.colorScheme;
    if (_searchError != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: _MessageCard(
          title: 'Search could not be completed',
          message: _searchError!,
        ),
      );
    }
    if (_isSearching) return const SizedBox.shrink();
    if (_results.isEmpty) return _buildEmptyState(theme, query);

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Material(
          color: scheme.surface,
          shape: cardShape(scheme),
          clipBehavior: Clip.antiAlias,
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: _results.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, indent: 54, color: scheme.outlineVariant),
            itemBuilder: (context, index) {
              final result = _results[index];
              return _SearchResultTile(
                key: ValueKey('entry-result-${result.id}'),
                result: result,
                query: query,
                onTap: () => unawaited(_openEntry(result)),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, String query) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Text(
            'Nothing under “$query” yet',
            textAlign: TextAlign.center,
            style: serifStyle(
              theme.textTheme.titleLarge,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Check the spelling or try another word',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String? _firstDefinition(String definition) {
  for (final raw in definition.split('\n')) {
    final line = raw.trim().replaceFirst(RegExp(r'^\d+\.\s*'), '');
    if (line.isNotEmpty && line.toLowerCase() != 'not defined') return line;
  }
  return null;
}

class _WordOfDayCard extends StatelessWidget {
  const _WordOfDayCard({
    required this.entry,
    required this.date,
    required this.onTap,
    this.onHide,
  });

  final DictionaryEntry entry;
  final DateTime date;
  final VoidCallback onTap;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final ink = scheme.onPrimaryContainer;
    final meaning = entry.meanings.isEmpty ? null : entry.meanings.first;
    final definition = _firstDefinition(entry.definition);
    final subtitle = [
      entry.partOfSpeech,
      entry.pronunciation,
    ].where((value) => value.isNotEmpty).join('  ·  ');
    final dateLabel =
        '${_weekdays[date.weekday - 1]} · ${date.day} ${_months[date.month - 1]}';

    final shape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(30),
        bottomRight: Radius.circular(30),
        topRight: Radius.circular(8),
        bottomLeft: Radius.circular(8),
      ),
      side: BorderSide(color: scheme.primary.withValues(alpha: 0.22)),
    );

    Widget rule(double thickness) => Container(
      height: thickness,
      color: scheme.primary.withValues(alpha: 0.35),
    );

    return Semantics(
      button: true,
      label: 'Word of the day: ${entry.word}',
      child: Material(
        color: Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xFF3B2C1B), Color(0xFF281E14)]
                  : const [Color(0xFFF7E8C6), Color(0xFFEDCF99)],
            ),
          ),
          child: InkWell(
            key: const ValueKey('word-of-the-day'),
            onTap: onTap,
            child: Stack(
              children: [
                Positioned(
                  right: -4,
                  bottom: -46,
                  child: ExcludeSemantics(
                    child: Text(
                      entry.word.isEmpty
                          ? ''
                          : entry.word.substring(0, 1).toUpperCase(),
                      style: serifStyle(
                        null,
                        fontSize: 210,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary.withValues(alpha: 0.10),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'WORD OF THE DAY',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            dateLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ink.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      rule(1.2),
                      const SizedBox(height: 3),
                      rule(0.6),
                      const SizedBox(height: 18),
                      Text(
                        entry.word,
                        style: serifStyle(
                          theme.textTheme.displaySmall,
                          fontSize: 42,
                          height: 1.05,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: ink,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: serifStyle(
                            theme.textTheme.bodyLarge,
                            fontStyle: FontStyle.italic,
                            color: ink.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                      if (meaning != null) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: UrduText(
                            meaning.text,
                            maxLines: 2,
                            textAlign: TextAlign.start,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: 28,
                              height: 1.6,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                      if (definition != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          definition,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                            color: ink.withValues(alpha: 0.86),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Text(
                            'Read full entry',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const Spacer(),
                          if (onHide != null)
                            IconButton(
                              tooltip: 'Do not show this word again',
                              visualDensity: VisualDensity.compact,
                              onPressed: onHide,
                              icon: Icon(
                                Icons.visibility_off_outlined,
                                size: 20,
                                color: ink.withValues(alpha: 0.6),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                actionLabel!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _WordPill extends StatelessWidget {
  const _WordPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(label, style: serifStyle(theme.textTheme.bodyLarge)),
        ),
      ),
    );
  }
}

class SavedWordsPage extends StatefulWidget {
  const SavedWordsPage({
    super.key,
    required this.repository,
    required this.onOpenEntry,
    this.initialEntries,
  });

  final DictionaryDataSource repository;
  final Future<void> Function(EntrySummary) onOpenEntry;

  /// Already-loaded words, shown instantly while the list refreshes.
  final List<EntrySummary>? initialEntries;

  @override
  State<SavedWordsPage> createState() => _SavedWordsPageState();
}

class _SavedWordsPageState extends State<SavedWordsPage> {
  List<EntrySummary> _entries = const [];
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEntries;
    if (initial != null) {
      _entries = initial;
      _isLoading = false;
    }
    unawaited(_loadFavorites());
  }

  Future<void> _loadFavorites() async {
    setState(() {
      _isLoading = _entries.isEmpty && widget.initialEntries == null;
      _error = null;
    });
    try {
      final entries = await widget.repository.getFavorites();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _isLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Saved words could not be loaded: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _openAndRefresh(EntrySummary entry) async {
    await widget.onOpenEntry(entry);
    if (mounted) unawaited(_loadFavorites());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved words')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: _MessageCard(
                title: 'Saved words unavailable',
                message: _error!,
                actionLabel: 'Try again',
                onAction: () => unawaited(_loadFavorites()),
              ),
            )
          : _entries.isEmpty
          ? Center(
              child: Text(
                'Words you bookmark will appear here',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _entries.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                indent: 54,
                color: theme.colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final entry = _entries[index];
                return _SearchResultTile(
                  key: ValueKey('saved-entry-${entry.id}'),
                  result: entry,
                  onTap: () => unawaited(_openAndRefresh(entry)),
                );
              },
            ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    super.key,
    required this.result,
    required this.onTap,
    this.query = '',
  });

  final EntrySummary result;
  final VoidCallback onTap;

  /// The text typed so far. The matching start of the word is set in bold and
  /// the rest in regular weight; an empty query shows the whole word in bold.
  final String query;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final word = result.word;
    final typed = query.trim().toLowerCase();
    final boldLength = typed.isEmpty
        ? word.length
        : (word.toLowerCase().startsWith(typed)
              ? typed.length.clamp(0, word.length)
              : 0);
    final baseStyle = theme.textTheme.titleMedium?.copyWith(
      color: scheme.onSurface,
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 22, color: scheme.primary),
            const SizedBox(width: 16),
            Expanded(
              flex: 5,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: word.substring(0, boldLength),
                      style: baseStyle?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text: word.substring(boldLength),
                      style: baseStyle?.copyWith(fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (result.firstMeaning != null) ...[
              const SizedBox(width: 12),
              Flexible(
                flex: 4,
                child: UrduText(
                  result.firstMeaning!,
                  maxLines: 1,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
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

  Future<void> _unhide(String word) async {
    await widget.source.unhideWord(word);
    if (mounted) unawaited(_load());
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
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: words.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, indent: 24, color: scheme.outlineVariant),
              itemBuilder: (context, index) {
                final word = words[index];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 6, 12, 6),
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
                      TextButton(
                        onPressed: () => unawaited(_unhide(word)),
                        child: const Text('Show again'),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
