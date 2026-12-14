import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';
import 'pronunciation_service.dart';

enum _Stage { menu, running, done }

/// Flashcards. Words you miss go to the back of the deck and come around again.
class PracticeTab extends StatefulWidget {
  const PracticeTab({super.key, required this.repository});

  final DictionaryDataSource repository;

  @override
  State<PracticeTab> createState() => _PracticeTabState();
}

class _PracticeTabState extends State<PracticeTab> {
  static const _deckSize = 10;

  _Stage _stage = _Stage.menu;
  final List<EntrySummary> _queue = [];
  int _total = 0;
  int _misses = 0;
  bool _flipped = false;
  bool _loading = false;
  String? _message;
  Future<DictionaryEntry?>? _detail;

  ExploreDataSource? get _explore {
    final repository = widget.repository;
    return repository is ExploreDataSource
        ? repository as ExploreDataSource
        : null;
  }

  Future<void> _start({required bool saved}) async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      List<EntrySummary> words;
      if (saved) {
        words = (await widget.repository.getFavorites())
            .where((word) => word.firstMeaning != null)
            .toList()
          ..shuffle();
      } else {
        words = await _explore?.getRandomWords(_deckSize) ?? const [];
      }
      if (!mounted) return;
      if (words.isEmpty) {
        setState(() {
          _loading = false;
          _message = saved
              ? 'Bookmark some words first, then come back to review them'
              : 'No words are available right now';
        });
        return;
      }
      final deck = words.take(_deckSize).toList();
      setState(() {
        _loading = false;
        _queue
          ..clear()
          ..addAll(deck);
        _total = deck.length;
        _misses = 0;
        _flipped = false;
        _detail = null;
        _stage = _Stage.running;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _message = 'Could not start practice: $error';
        });
      }
    }
  }

  void _flip() {
    if (_queue.isEmpty) return;
    setState(() {
      _flipped = true;
      _detail = widget.repository.getEntry(_queue.first.id);
    });
  }

  void _answer({required bool knewIt}) {
    setState(() {
      final card = _queue.removeAt(0);
      if (!knewIt) {
        _misses++;
        _queue.add(card);
      }
      _flipped = false;
      _detail = null;
      if (_queue.isEmpty) _stage = _Stage.done;
    });
  }

  void _toMenu() => setState(() {
    _stage = _Stage.menu;
    _queue.clear();
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: switch (_stage) {
              _Stage.menu => _buildMenu(theme),
              _Stage.running => _buildRunning(theme),
              _Stage.done => _buildDone(theme),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(ThemeData theme) {
    final scheme = theme.colorScheme;
    return ListView(
      children: [
        Text(
          'Practice',
          style: serifStyle(
            theme.textTheme.headlineMedium,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Flip through flashcards. Words you miss come back around.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        _PracticeOption(
          icon: Icons.bookmark_border_rounded,
          title: 'Saved words',
          subtitle: 'Review what you bookmarked',
          onTap: _loading ? null : () => unawaited(_start(saved: true)),
        ),
        const SizedBox(height: 12),
        _PracticeOption(
          icon: Icons.shuffle_rounded,
          title: 'Random words',
          subtitle: '$_deckSize new words to learn',
          onTap: _loading || _explore == null
              ? null
              : () => unawaited(_start(saved: false)),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(
              _message!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRunning(ThemeData theme) {
    final scheme = theme.colorScheme;
    final card = _queue.first;
    final finished = _total - _queue.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'End session',
              onPressed: _toMenu,
              icon: const Icon(Icons.close_rounded),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: finished / _total,
                  minHeight: 6,
                  color: scheme.primary,
                  backgroundColor: scheme.outlineVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text('$finished / $_total', style: theme.textTheme.labelMedium),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: SizedBox.expand(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _flipped ? null : _flip,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _FlashCard(
                      key: ValueKey('${card.id}-$_flipped'),
                      card: card,
                      flipped: _flipped,
                      detail: _detail,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_flipped)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _answer(knewIt: false),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Again'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _answer(knewIt: true),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Got it'),
                ),
              ),
            ],
          )
        else
          FilledButton.tonal(
            onPressed: _flip,
            child: const Text('Show meaning'),
          ),
      ],
    );
  }

  Widget _buildDone(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline_rounded, size: 56, color: scheme.primary),
          const SizedBox(height: 16),
          Text(
            'Nice work',
            style: serifStyle(
              theme.textTheme.headlineMedium,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _misses == 0
                ? 'You knew all $_total words first time'
                : 'You went through $_total words, with $_misses to repeat',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _toMenu, child: const Text('Practice again')),
        ],
      ),
    );
  }
}

class _PracticeOption extends StatelessWidget {
  const _PracticeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      shape: cardShape(scheme),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlashCard extends StatelessWidget {
  const _FlashCard({
    super.key,
    required this.card,
    required this.flipped,
    required this.detail,
  });

  final EntrySummary card;
  final bool flipped;
  final Future<DictionaryEntry?>? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surface,
      shape: cardShape(scheme, radius: 28),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: flipped ? _back(theme) : _front(theme),
        ),
      ),
    );
  }

  Widget _front(ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            card.word,
            maxLines: 1,
            style: serifStyle(
              theme.textTheme.displaySmall,
              fontSize: 46,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SpeakerButton(
          size: 40,
          onTap: () => unawaited(PronunciationService.instance.speak(card.word)),
        ),
        const SizedBox(height: 20),
        Text(
          'Tap to see the meaning',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _back(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          card.word,
          style: serifStyle(
            theme.textTheme.titleMedium,
            fontStyle: FontStyle.italic,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        if (card.firstMeaning != null)
          UrduText(
            card.firstMeaning!,
            maxLines: 3,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 40,
              height: 1.6,
              color: scheme.primary,
            ),
          ),
        const SizedBox(height: 12),
        FutureBuilder<DictionaryEntry?>(
          future: detail,
          builder: (context, snapshot) {
            final entry = snapshot.data;
            final definition = entry == null
                ? null
                : firstDefinition(entry.definition);
            if (definition == null) return const SizedBox.shrink();
            return Text(
              definition,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            );
          },
        ),
      ],
    );
  }
}
