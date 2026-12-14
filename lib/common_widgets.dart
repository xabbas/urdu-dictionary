import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'data/dictionary_repository.dart';

typedef OpenEntry = Future<void> Function(EntrySummary entry);

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Mon · 14 Dec"
String shortDateLabel(DateTime date) =>
    '${_weekdays[date.weekday - 1]} · ${date.day} ${_months[date.month - 1]}';

String? firstDefinition(String definition) {
  for (final raw in definition.split('\n')) {
    final line = raw.trim().replaceFirst(RegExp(r'^\d+\.\s*'), '');
    if (line.isNotEmpty && line.toLowerCase() != 'not defined') return line;
  }
  return null;
}

/// "noun" -> "n.", "adjective" -> "adj." and so on.
String shortPartOfSpeech(String value) {
  const abbreviations = {
    'noun': 'n.',
    'verb': 'v.',
    'adjective': 'adj.',
    'adverb': 'adv.',
    'pronoun': 'pron.',
    'preposition': 'prep.',
    'conjunction': 'conj.',
    'interjection': 'interj.',
    'article': 'art.',
    'determiner': 'det.',
    'numeral': 'num.',
    'abbreviation': 'abbr.',
    'prefix': 'pref.',
    'suffix': 'suff.',
  };
  final normalized = value.trim().toLowerCase().replaceAll('.', '');
  if (normalized.isEmpty) return '';
  final first = normalized.split(RegExp(r'[\s,;/]+')).first;
  final known = abbreviations[normalized] ?? abbreviations[first];
  if (known != null) return known;
  return first.length <= 4 ? '$first.' : '${first.substring(0, 4)}.';
}

/// One word in a list: the word on the left, its first Urdu meaning on the
/// right. No icon and no divider; spacing does the separating.
class WordTile extends StatelessWidget {
  const WordTile({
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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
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

class WordPill extends StatelessWidget {
  const WordPill({super.key, required this.label, required this.onTap});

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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(label, style: theme.textTheme.bodyLarge),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w400,
      ),
    );
  }
}

class MessageCard extends StatelessWidget {
  const MessageCard({
    super.key,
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

/// Small round speaker button that plays a word's pronunciation.
class SpeakerButton extends StatelessWidget {
  const SpeakerButton({super.key, required this.onTap, this.size = 34});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Listen',
      child: Material(
        color: scheme.primary.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              Icons.volume_up_rounded,
              size: size * 0.56,
              color: scheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}
