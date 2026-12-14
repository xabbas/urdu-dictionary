import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';
import 'word_lists.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.repository,
    required this.onOpenEntry,
    this.initialHome,
  });

  final DictionaryDataSource repository;
  final OpenEntry onOpenEntry;

  /// Today's content, already loaded before the first frame.
  final HomeSnapshot? initialHome;

  @override
  State<HomeTab> createState() => HomeTabState();
}

class _WordOfDay {
  const _WordOfDay(this.summary, this.entry);

  final EntrySummary summary;
  final DictionaryEntry entry;
}

class HomeTabState extends State<HomeTab> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  List<EntrySummary> _results = const [];
  List<EntrySummary> _saved = const [];
  List<EntrySummary> _picks = const [];
  _WordOfDay? _wordOfDay;
  Timer? _debounce;
  String? _databaseError;
  String? _searchError;
  bool _isReady = false;
  bool _isSearching = false;
  bool _wordOfDayDone = false;

  WordOfDayDataSource? get _wordSource {
    final repository = widget.repository;
    return repository is WordOfDayDataSource
        ? repository as WordOfDayDataSource
        : null;
  }

  HomeDataSource? get _homeSource {
    final repository = widget.repository;
    return repository is HomeDataSource ? repository as HomeDataSource : null;
  }

  ExploreDataSource? get _explore {
    final repository = widget.repository;
    return repository is ExploreDataSource
        ? repository as ExploreDataSource
        : null;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialHome;
    if (initial != null) {
      _applySnapshot(initial);
      _isReady = true;
      _wordOfDayDone = true;
    }
    unawaited(_openDictionary());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Called by the shell when the Words tab is shown again.
  void refresh() {
    if (!_isReady) return;
    unawaited(_refreshSaved());
    unawaited(_loadHome());
  }

  /// Back button: clear the search first. Returns true if it did something.
  bool consumeBack() {
    if (_searchController.text.trim().isNotEmpty) {
      _searchController.clear();
      _onQueryChanged('');
      _searchFocus.unfocus();
      return true;
    }
    if (_searchFocus.hasFocus) {
      _searchFocus.unfocus();
      return true;
    }
    return false;
  }

  Future<void> _openDictionary() async {
    setState(() => _databaseError = null);
    try {
      await widget.repository.open();
      if (!mounted) return;
      setState(() => _isReady = true);
      unawaited(_refreshSaved());
      if (_wordOfDay == null) unawaited(_loadHome());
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
      // The saved list page reports its own errors.
    }
  }

  void _applySnapshot(HomeSnapshot snapshot) {
    final summary = snapshot.wordOfDay;
    final entry = snapshot.wordOfDayEntry;
    if (summary != null && entry != null) {
      _wordOfDay = _WordOfDay(summary, entry);
    }
    _picks = snapshot.picks;
  }

  /// Today's word and picks, from the on-device cache when it has them.
  Future<void> _loadHome() async {
    final source = _homeSource;
    if (source == null) {
      await _loadWordOfTheDay();
      await _loadPicks();
      return;
    }
    try {
      final snapshot = await source.getHomeSnapshot(DateTime.now());
      if (!mounted) return;
      setState(() {
        _applySnapshot(snapshot);
        _wordOfDayDone = true;
      });
    } on Exception {
      if (mounted) setState(() => _wordOfDayDone = true);
    }
  }

  Future<void> _loadPicks() async {
    final explore = _explore;
    if (explore == null) return;
    try {
      final picks = await explore.getDailyPicks(DateTime.now(), 8);
      if (mounted) setState(() => _picks = picks);
    } on Exception {
      // Picks are optional.
    }
  }

  Future<void> _loadWordOfTheDay() async {
    final source = _wordSource;
    if (source == null) {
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

  Future<void> _toggleWordOfDaySaved() async {
    final current = _wordOfDay;
    if (current == null) return;
    final word = current.entry.word;
    final lower = word.toLowerCase();
    final wasSaved = _saved.any((saved) => saved.word.toLowerCase() == lower);

    setState(() {
      _saved = wasSaved
          ? _saved.where((saved) => saved.word.toLowerCase() != lower).toList()
          : [..._saved, current.summary];
    });
    try {
      await widget.repository.setFavorite(word, !wasSaved);
    } on Exception catch (error) {
      if (!mounted) return;
      _toast('Bookmark could not be saved: $error');
    }
    if (mounted) unawaited(_refreshSaved());
  }

  Future<void> _hideWordOfTheDay() async {
    final current = _wordOfDay;
    final source = _wordSource;
    if (current == null || source == null) return;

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
    unawaited(_loadHome());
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
              unawaited(_loadHome());
            },
          ),
        ),
      );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _onQueryChanged(String value) {
    final term = value.trim();
    _debounce?.cancel();
    setState(() {
      _searchError = null;
      if (term.isEmpty) _results = const [];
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

  Future<void> _open(EntrySummary entry) async {
    _searchFocus.unfocus();
    await widget.onOpenEntry(entry);
    if (mounted) unawaited(_refreshSaved());
  }

  Future<void> _openRandom() async {
    final explore = _explore;
    if (explore == null) return;
    try {
      final words = await explore.getRandomWords(1);
      if (!mounted) return;
      if (words.isEmpty) {
        _toast('No words available right now');
        return;
      }
      await _open(words.first);
    } on Exception catch (error) {
      if (mounted) _toast('Could not pick a word: $error');
    }
  }

  void _voiceSearchSoon() => _toast('Voice search is coming soon');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim();
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: _buildBody(theme, query),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme, String query) {
    if (_databaseError != null) {
      return Center(
        child: MessageCard(
          title: 'Dictionary unavailable',
          message: _databaseError!,
          actionLabel: 'Try again',
          onAction: () => unawaited(_openDictionary()),
        ),
      );
    }

    final searching = query.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSearchField(theme, query),
        const SizedBox(height: 18),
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

  Widget _buildSearchField(ThemeData theme, String query) {
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('search-shell'),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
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
                hintText: 'Search a word...',
                hintStyle: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(22, 19, 8, 19),
              ),
            ),
          ),
          if (query.isNotEmpty)
            IconButton(
              tooltip: 'Clear search',
              onPressed: () {
                _searchController.clear();
                _onQueryChanged('');
              },
              icon: const Icon(Icons.close_rounded),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Tooltip(
              message: 'Voice search',
              child: Material(
                color: scheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: scheme.primary.withValues(alpha: 0.22),
                  ),
                ),
                child: InkWell(
                  customBorder: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onTap: _voiceSearchSoon,
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      Icons.mic_none_rounded,
                      size: 22,
                      color: scheme.onSurfaceVariant,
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

  Widget _buildHome(ThemeData theme) {
    final scheme = theme.colorScheme;
    final wordOfDay = _wordOfDay;
    final explore = _explore;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (wordOfDay != null)
          _WordOfDayCard(
            entry: wordOfDay.entry,
            date: DateTime.now(),
            isSaved: _saved.any(
              (saved) =>
                  saved.word.toLowerCase() ==
                  wordOfDay.entry.word.toLowerCase(),
            ),
            onTap: () => unawaited(_open(wordOfDay.summary)),
            onToggleSaved: () => unawaited(_toggleWordOfDaySaved()),
            onHide: _wordSource != null
                ? () => unawaited(_hideWordOfTheDay())
                : null,
          )
        else if (!_wordOfDayDone)
          Container(
            height: 220,
            decoration: ShapeDecoration(
              color: scheme.surface,
              shape: cardShape(scheme, radius: 28),
            ),
          ),
        const SizedBox(height: 26),
        const SectionLabel('Explore'),
        const SizedBox(height: 12),
        Row(
          children: [
            _ExploreTile(
              icon: Icons.schedule_rounded,
              label: 'Recent',
              onTap: explore == null
                  ? null
                  : () => unawaited(
                      openRecentWords(context, explore, widget.onOpenEntry),
                    ),
            ),
            const SizedBox(width: 10),
            _ExploreTile(
              icon: Icons.bookmark_border_rounded,
              label: 'Bookmarked',
              onTap: () => unawaited(
                openSavedWords(context, widget.repository, widget.onOpenEntry)
                    .then((_) {
                      if (mounted) unawaited(_refreshSaved());
                    }),
              ),
            ),
            const SizedBox(width: 10),
            _ExploreTile(
              icon: Icons.auto_awesome_outlined,
              label: 'Phrases',
              onTap: explore == null
                  ? null
                  : () => unawaited(
                      openPhrases(context, explore, widget.onOpenEntry),
                    ),
            ),
            const SizedBox(width: 10),
            _ExploreTile(
              icon: Icons.shuffle_rounded,
              label: 'Random',
              onTap: explore == null ? null : () => unawaited(_openRandom()),
            ),
          ],
        ),
        if (_picks.isNotEmpty) ...[
          const SizedBox(height: 26),
          const SectionLabel('Today’s picks'),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final pick in _picks)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: WordPill(
                      label: pick.word,
                      onTap: () => unawaited(_open(pick)),
                    ),
                  ),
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
        child: MessageCard(
          title: 'Search could not be completed',
          message: _searchError!,
        ),
      );
    }
    if (_results.isEmpty) {
      return _isSearching ? const SizedBox.shrink() : _buildEmptyState(theme, query);
    }

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Material(
            color: scheme.surface,
            shape: cardShape(scheme),
            clipBehavior: Clip.antiAlias,
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: _results.length,
              itemBuilder: (context, index) {
                final result = _results[index];
                return WordTile(
                  key: ValueKey('entry-result-${result.id}'),
                  result: result,
                  query: query,
                  onTap: () => unawaited(_open(result)),
                );
              },
            ),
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

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Expanded(
      child: Material(
        color: scheme.surface,
        shape: cardShape(scheme, radius: 18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 88,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 26, color: scheme.primary),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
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

class _WordOfDayCard extends StatelessWidget {
  const _WordOfDayCard({
    required this.entry,
    required this.date,
    required this.isSaved,
    required this.onTap,
    required this.onToggleSaved,
    this.onHide,
  });

  final DictionaryEntry entry;
  final DateTime date;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback onToggleSaved;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final ink = scheme.onPrimaryContainer;
    final meaning = entry.meanings.isEmpty ? null : entry.meanings.first;
    final definition = firstDefinition(entry.definition);
    final pos = shortPartOfSpeech(entry.partOfSpeech);
    final initial = entry.word.isEmpty ? '' : entry.word[0].toUpperCase();

    final shape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(12),
        bottomRight: Radius.circular(38),
        bottomLeft: Radius.circular(20),
      ),
      side: BorderSide(color: scheme.primary.withValues(alpha: 0.28)),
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
                  ? const [Color(0xFF30230F), Color(0xFF1F1810)]
                  : const [Color(0xFFF7E8C6), Color(0xFFEDCF99)],
            ),
          ),
          child: InkWell(
            key: const ValueKey('word-of-the-day'),
            onTap: onTap,
            child: Stack(
              children: [
                Positioned(
                  right: 6,
                  bottom: -34,
                  child: IgnorePointer(
                    child: Text(
                      initial,
                      style: serifStyle(
                        null,
                        fontSize: 170,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary.withValues(alpha: 0.10),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Row(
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
                              shortDateLabel(date),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: ink.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Column(
                          children: [
                            Container(
                              height: 0.8,
                              color: scheme.primary.withValues(alpha: 0.35),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              height: 0.8,
                              color: scheme.primary.withValues(alpha: 0.2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Flexible(
                              flex: 5,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        entry.word,
                                        maxLines: 1,
                                        style: serifStyle(
                                          theme.textTheme.displaySmall,
                                          fontSize: 46,
                                          height: 1.05,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.6,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (pos.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        pos,
                                        style: serifStyle(
                                          theme.textTheme.titleMedium,
                                          fontStyle: FontStyle.italic,
                                          color: scheme.primary.withValues(
                                            alpha: 0.85,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (meaning != null)
                              Flexible(
                                flex: 3,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: UrduText(
                                    meaning.text,
                                    maxLines: 1,
                                    textAlign: TextAlign.end,
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(
                                          fontSize: 30,
                                          height: 1.5,
                                          color: scheme.primary,
                                        ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (definition != null) ...[
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            definition,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              height: 1.4,
                              color: ink.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(
                            'Read full entry',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const Spacer(),
                          if (onHide != null)
                            _CardIcon(
                              icon: Icons.visibility_off_outlined,
                              tooltip: 'Do not show this word again',
                              onTap: onHide!,
                            ),
                          _CardIcon(
                            icon: isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            tooltip: isSaved
                                ? 'Remove bookmark'
                                : 'Bookmark word',
                            active: isSaved,
                            onTap: onToggleSaved,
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

class _CardIcon extends StatelessWidget {
  const _CardIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        icon,
        size: 24,
        color: active ? scheme.primary : scheme.onSurfaceVariant,
      ),
    );
  }
}
