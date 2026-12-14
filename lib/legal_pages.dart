import 'package:material_ui/material_ui.dart';

import 'app_style.dart';

class LegalSection {
  const LegalSection(this.heading, this.body);

  final String heading;
  final String body;
}

const privacyPolicy = <LegalSection>[
  LegalSection(
    'Your data stays on your phone',
    'Lafz is an offline dictionary. It has no accounts, no ads and no '
        'tracking, and it does not collect personal information or send your '
        'data to us or to anyone else.',
  ),
  LegalSection(
    'What the app keeps on your device',
    'Words you save, words you hide from the Word of the Day, your recently '
        'viewed words (the last 50) and your theme choice. You can remove '
        'saved and hidden words from their lists, clear your recent words '
        'from the Recent words page, or delete everything by uninstalling '
        'the app.',
  ),
  LegalSection(
    'Pronunciation',
    'When you tap the speaker, the word is read aloud by the text-to-speech '
        'engine already installed on your phone. That engine belongs to your '
        'device or its maker and follows their own privacy terms.',
  ),
  LegalSection(
    'Changes',
    'If this ever changes, we will update this page inside the app before '
        'the change takes effect.\n\nLast updated: December 2026.',
  ),
];

const termsOfService = <LegalSection>[
  LegalSection(
    'Using Lafz',
    'Lafz is free to use for personal, non-commercial purposes. By using the '
        'app you agree to these terms.',
  ),
  LegalSection(
    'Accuracy',
    'Meanings, translations and pronunciations are provided in good faith, '
        'but they may contain mistakes. Please do not rely on the app for '
        'legal, medical or other official translations.',
  ),
  LegalSection(
    'What you may not do',
    'Do not copy, scrape, resell or redistribute the dictionary content, and '
        'do not try to reverse engineer the app.',
  ),
  LegalSection(
    'Ownership',
    'The app and its dictionary content belong to their respective owners '
        'and are protected by copyright.',
  ),
  LegalSection(
    'No warranty',
    'The app is provided “as is”, without warranties of any kind. To the '
        'extent the law allows, we are not liable for any loss arising from '
        'using it.',
  ),
  LegalSection(
    'Changes',
    'We may update the app or these terms from time to time. Continuing to '
        'use the app means you accept the updated terms.\n\n'
        'Last updated: December 2026.',
  ),
];

class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.title, required this.sections});

  final String title;
  final List<LegalSection> sections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
            children: [
              for (final section in sections) ...[
                Text(
                  section.heading,
                  style: serifStyle(
                    theme.textTheme.titleLarge,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  section.body,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                ),
                const SizedBox(height: 26),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
