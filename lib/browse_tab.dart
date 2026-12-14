import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';
import 'word_lists.dart';

/// Browse the dictionary by first letter, optionally narrowed to one part of
/// speech. Everything comes from data already in the dictionary.
class BrowseTab extends StatefulWidget {
  const BrowseTab({
    super.key,
    required this.repository,
    required this.onOpenEntry,
  });

  final DictionaryDataSource repository;
  final OpenEntry onOpenEntry;

  @override
  State<BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<BrowseTab> {
  static const _types = <(String, String?)>[
    ('All', null),
    ('Nouns', 'noun'),
    ('Verbs', 'verb'),
    ('Adjectives', 'adjective'),
    ('Adverbs', 'adverb'),
  ];
  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  String? _type;

  ExploreDataSource? get _explore {
    final repository = widget.repository;
    return repository is ExploreDataSource
        ? repository as ExploreDataSource
        : null;
  }

  void _openLetter(String letter) {
    final explore = _explore;
    if (explore == null) return;
    final type = _type;
    final typeLabel = _types.firstWhere((t) => t.$2 == type).$1;
    unawaited(
      Navigator.of(context).push(
        LafzRoute<void>(
          builder: (_) => WordListPage(
            title: type == null ? letter : '$letter · $typeLabel',
            emptyText: 'No words found',
            refreshOnReturn: false,
            onOpenEntry: widget.onOpenEntry,
            loader: (offset, limit) => explore.browse(
              letter: letter.toLowerCase(),
              partOfSpeech: type,
              offset: offset,
              limit: limit,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            children: [
              Text(
                'Browse',
                style: serifStyle(
                  theme.textTheme.headlineMedium,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pick a letter to explore the dictionary',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, value) in _types)
                    ChoiceChip(
                      label: Text(label),
                      selected: _type == value,
                      onSelected: (_) => setState(() => _type = value),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              if (_explore == null)
                Text(
                  'Browsing is not available',
                  style: theme.textTheme.bodyLarge,
                )
              else
                GridView.count(
                  crossAxisCount: 6,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    for (final letter in _letters.split(''))
                      Material(
                        color: scheme.surface,
                        shape: cardShape(scheme, radius: 14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openLetter(letter),
                          child: Center(
                            child: Text(
                              letter,
                              style: serifStyle(
                                theme.textTheme.titleLarge,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
