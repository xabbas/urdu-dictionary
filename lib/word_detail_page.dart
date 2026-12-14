import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';
import 'pronunciation_service.dart';

/// Shows one word. Following a synonym or related word swaps the content in
/// place instead of stacking new pages, and the page keeps a short trail of
/// the words followed: back steps through that trail one word at a time and
/// only then leaves the page. The trail is capped so it never grows long.
class WordDetailPage extends StatefulWidget {
  const WordDetailPage({
    super.key,
    required this.repository,
    required this.summary,
    required this.onVisit,
  });

  final DictionaryDataSource repository;
  final EntrySummary summary;
  final ValueChanged<EntrySummary> onVisit;

  @override
  State<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends State<WordDetailPage> {
  static const _maxTrail = 6;

  late final List<EntrySummary> _trail = [widget.summary];
  DictionaryEntry? _entry;
  bool _isFavorite = false;
  String? _error;
  int _loadToken = 0;
  int _meaningIndex = 0;

  EntrySummary get _current => _trail.last;

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  Future<void> _fetch() async {
    final target = _current;
    final token = ++_loadToken;
    try {
      final (entry, favorite) = await (
        widget.repository.getEntry(target.id),
        widget.repository.isFavorite(target.word),
      ).wait;
      if (!mounted || token != _loadToken) return;
      setState(() {
        if (entry == null) {
          _error = 'This word is no longer available';
        } else {
          _entry = entry;
          _isFavorite = favorite;
        }
      });
    } on Object catch (error) {
      if (!mounted || token != _loadToken) return;
      setState(() => _error = 'The word could not be opened: $error');
    }
  }

  void _changeTrail(void Function() change) {
    setState(() {
      change();
      _meaningIndex = 0;
      _entry = null;
      _error = null;
      _isFavorite = false;
    });
    unawaited(_fetch());
  }

  void _stepBack() {
    if (_trail.length <= 1) return;
    _changeTrail(_trail.removeLast);
  }

  Future<void> _followWord(String word) async {
    final normalized = word.trim().toLowerCase();

    // Already on the trail: jump back to it instead of growing the trail.
    final seen = _trail.indexWhere(
      (entry) => entry.word.trim().toLowerCase() == normalized,
    );
    if (seen != -1) {
      if (seen == _trail.length - 1) return;
      _changeTrail(() => _trail.removeRange(seen + 1, _trail.length));
      return;
    }

    try {
      final matches = await widget.repository.search(word);
      if (!mounted) return;
      EntrySummary? hit;
      for (final match in matches) {
        if (match.word.trim().toLowerCase() == normalized) {
          hit = match;
          break;
        }
      }
      if (hit == null) {
        _toast('No dictionary entry found for “$word”');
        return;
      }
      final found = hit;
      widget.onVisit(found);
      _changeTrail(() {
        _trail.add(found);
        if (_trail.length > _maxTrail) _trail.removeAt(0);
      });
    } on Exception catch (error) {
      if (mounted) _toast('Could not open “$word”: $error');
    }
  }

  Future<void> _toggleFavorite() async {
    final entry = _entry;
    if (entry == null) return;
    final next = !_isFavorite;
    setState(() => _isFavorite = next);
    try {
      await widget.repository.setFavorite(entry.word, next);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _isFavorite = !next);
      _toast('Bookmark could not be saved: $error');
    }
  }

  Future<void> _copy() async {
    final entry = _entry;
    if (entry == null) return;
    final meanings = entry.meanings;
    final urdu = meanings.isEmpty
        ? ''
        : '\n${meanings[_meaningIndex.clamp(0, meanings.length - 1)].text}';
    await Clipboard.setData(ClipboardData(text: '${entry.word}$urdu'));
    if (mounted) _toast('Copied');
  }

  @override
  void dispose() {
    unawaited(PronunciationService.instance.stop());
    super.dispose();
  }

  Future<void> _speak() async {
    final word = _entry?.word ?? _current.word;
    final ok = await PronunciationService.instance.speak(word);
    if (!ok && mounted) _toast('Pronunciation is not available on this device');
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _trail.length <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stepBack();
      },
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: KeyedSubtree(
            key: ValueKey(_current.id),
            child: _buildPage(context),
          ),
        ),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final entry = _entry;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _buildHero(context, theme, entry),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else if (entry != null)
          _FadeIn(child: _buildBody(entry))
        else
          const SizedBox(height: 240),
      ],
    );
  }

  Widget _buildHero(BuildContext context, ThemeData theme, DictionaryEntry? entry) {
    final scheme = theme.colorScheme;
    final ink = scheme.onPrimaryContainer;
    final summary = _current;

    // Until the full entry arrives, show what the summary already knows.
    final meanings =
        entry?.meanings ??
        [
          if (summary.firstMeaning != null)
            Meaning(text: summary.firstMeaning!, roman: ''),
        ];
    final pronunciation = entry?.pronunciation ?? '';

    Widget rule(double thickness) => Container(
      height: thickness,
      color: scheme.primary.withValues(alpha: 0.35),
    );

    return Container(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(38)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _RoundButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        tooltip: 'Back',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      if (_trail.length > 1)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              _trail[_trail.length - 2].word,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: serifStyle(
                                theme.textTheme.bodyMedium,
                                fontStyle: FontStyle.italic,
                                color: ink.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      _RoundButton(
                        icon: Icons.content_copy_rounded,
                        tooltip: 'Copy word and meaning',
                        onTap: entry == null ? null : _copy,
                      ),
                      const SizedBox(width: 10),
                      _RoundButton(
                        icon: _isFavorite
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        tooltip: _isFavorite ? 'Remove bookmark' : 'Bookmark word',
                        active: _isFavorite,
                        onTap: entry == null ? null : _toggleFavorite,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 30, 10, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            summary.word,
                            maxLines: 1,
                            style: serifStyle(
                              theme.textTheme.displayMedium,
                              fontSize: 56,
                              height: 1.05,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1,
                              color: ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (pronunciation.isNotEmpty) ...[
                              Flexible(
                                child: Text(
                                  pronunciation,
                                  style: serifStyle(
                                    theme.textTheme.titleMedium,
                                    fontStyle: FontStyle.italic,
                                    color: ink.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            SpeakerButton(onTap: _speak),
                          ],
                        ),
                        const SizedBox(height: 22),
                        rule(1.2),
                        const SizedBox(height: 3),
                        rule(0.6),
                        const SizedBox(height: 18),
                        _MeaningSwitcher(
                          key: ValueKey('meanings-${summary.id}-${entry != null}'),
                          meanings: meanings,
                          showEmptyNote: entry != null,
                          onIndexChanged: (i) => _meaningIndex = i,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(DictionaryEntry entry) {
    final synonyms = _splitWords(entry.synonyms);
    final related = _splitWords(entry.relatedWords).take(16).toList();
    final antonyms = _splitWords(entry.antonyms);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 36, 26, 64),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Section(
                title: entry.partOfSpeech.trim().isEmpty
                    ? 'Definition'
                    : 'Definition · ${entry.partOfSpeech.trim()}',
                child: _DefinitionList(entry.definition),
              ),
              if (synonyms.isNotEmpty) ...[
                const SizedBox(height: 38),
                _Section(
                  title: 'Synonyms',
                  child: _WordLinks(words: synonyms, onTap: _followWord),
                ),
              ],
              if (related.isNotEmpty) ...[
                const SizedBox(height: 38),
                _Section(
                  title: 'Related',
                  child: _WordLinks(words: related, onTap: _followWord),
                ),
              ],
              if (antonyms.isNotEmpty) ...[
                const SizedBox(height: 38),
                _Section(
                  title: 'Opposites',
                  child: _WordLinks(words: antonyms, onTap: _followWord),
                ),
              ],
            ],
          ),
        ),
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

class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
      side: BorderSide(
        color: active ? scheme.primary : scheme.primary.withValues(alpha: 0.2),
      ),
    );
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? scheme.primary
            : scheme.surface.withValues(alpha: 0.55),
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(
              icon,
              size: 21,
              color: onTap == null
                  ? scheme.onSurface.withValues(alpha: 0.3)
                  : (active ? scheme.onPrimary : scheme.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

/// Urdu meanings, one at a time, in a tile of fixed height so the page never
/// jumps when swiping. Swipe sideways or tap a dot to change.
class _MeaningSwitcher extends StatefulWidget {
  const _MeaningSwitcher({
    super.key,
    required this.meanings,
    required this.showEmptyNote,
    required this.onIndexChanged,
  });

  final List<Meaning> meanings;
  final bool showEmptyNote;
  final ValueChanged<int> onIndexChanged;

  @override
  State<_MeaningSwitcher> createState() => _MeaningSwitcherState();
}

class _MeaningSwitcherState extends State<_MeaningSwitcher> {
  static const _tileHeight = 148.0;

  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    unawaited(
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = scheme.onPrimaryContainer;
    final meanings = widget.meanings;

    if (meanings.isEmpty) {
      return widget.showEmptyNote
          ? Text(
              'No Urdu translation is available for this entry',
              style: serifStyle(
                theme.textTheme.bodyMedium,
                fontStyle: FontStyle.italic,
                color: ink.withValues(alpha: 0.7),
              ),
            )
          : const SizedBox(height: _tileHeight);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _tileHeight,
          child: PageView.builder(
            controller: _controller,
            itemCount: meanings.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              widget.onIndexChanged(i);
            },
            itemBuilder: (context, i) {
              final meaning = meanings[i];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: UrduText(
                        meaning.text,
                        maxLines: 2,
                        textAlign: TextAlign.start,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 34,
                          height: 1.6,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 24,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        meaning.roman,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: serifStyle(
                          theme.textTheme.bodyLarge,
                          fontStyle: FontStyle.italic,
                          color: ink.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (meanings.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  '${_index + 1} / ${meanings.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: ink.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(width: 10),
                for (var i = 0; i < meanings.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _goTo(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 8,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: i == _index ? 20 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == _index
                              ? scheme.primary
                              : ink.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Divider(height: 1, color: scheme.outlineVariant)),
          ],
        ),
        const SizedBox(height: 18),
        child,
      ],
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
        style: serifStyle(
          theme.textTheme.bodyLarge,
          fontStyle: FontStyle.italic,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Column(
      children: [
        for (var index = 0; index < lines.length; index++)
          Padding(
            padding: EdgeInsets.only(bottom: index == lines.length - 1 ? 0 : 20),
            child: _DefinitionLine(
              number: index + 1,
              text: lines[index],
              showNumber: lines.length > 1,
            ),
          ),
      ],
    );
  }
}

class _DefinitionLine extends StatelessWidget {
  const _DefinitionLine({
    required this.number,
    required this.text,
    required this.showNumber,
  });

  final int number;
  final String text;
  final bool showNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final match = RegExp(r'^(\d+)\.\s*(.*)$').firstMatch(text);
    final label = match == null ? '$number' : match.group(1)!;
    final definition = match == null ? text : match.group(2)!;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showNumber || match != null)
          SizedBox(
            width: 34,
            child: Text(
              label,
              style: serifStyle(
                theme.textTheme.titleLarge,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        Expanded(
          child: Text(
            definition,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: 17,
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }
}

/// Words as quiet underlined links rather than boxed chips.
class _WordLinks extends StatelessWidget {
  const _WordLinks({required this.words, required this.onTap});

  final List<String> words;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: [
        for (final word in words)
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => onTap(word),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Container(
                padding: const EdgeInsets.only(bottom: 2),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: scheme.primary.withValues(alpha: 0.45),
                      width: 1.2,
                    ),
                  ),
                ),
                child: Text(
                  word,
                  style: serifStyle(
                    theme.textTheme.titleMedium,
                    fontSize: 19,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
