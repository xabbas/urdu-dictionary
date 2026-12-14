import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lafz_dictionary/data/dictionary_repository.dart';
import 'package:lafz_dictionary/main.dart';

class _FakeDictionary implements DictionaryDataSource {
  static const _entry = DictionaryEntry(
    id: 1,
    word: 'more',
    partOfSpeech: 'adjective · adverb',
    pronunciation: '/mɔːr/',
    definition: '1. adj. A greater quantity.\n2. adv. To a larger extent.',
    synonyms: 'additional, extra',
    antonyms: 'less',
    relatedWords: 'many, enough',
    meanings: [
      Meaning(text: 'زیادہ', roman: 'zyada'),
      Meaning(text: 'مزید', roman: 'mazeed'),
    ],
  );

  bool _isFavorite = false;

  @override
  Future<void> open() async {}

  @override
  Future<List<EntrySummary>> getFavorites() async => _isFavorite
      ? const [EntrySummary(id: 1, word: 'more', firstMeaning: 'زیادہ')]
      : const [];

  @override
  Future<List<EntrySummary>> search(String query) async {
    final normalized = query.toLowerCase();
    if ('more'.startsWith(normalized) ||
        normalized == 'زیادہ' ||
        normalized == 'zyada') {
      return const [EntrySummary(id: 1, word: 'more', firstMeaning: 'زیادہ')];
    }
    return const [];
  }

  @override
  Future<DictionaryEntry?> getEntry(int id) async => id == 1 ? _entry : null;

  @override
  Future<bool> isFavorite(String word) async => _isFavorite;

  @override
  Future<void> setFavorite(String word, bool isFavorite) async {
    _isFavorite = isFavorite;
  }
}

void main() {
  testWidgets('search opens a detail with swipeable Urdu meanings', (
    tester,
  ) async {
    await tester.pumpWidget(LafzApp(repository: _FakeDictionary()));
    await tester.pumpAndSettle();

    expect(find.text('Lafz'), findsWidgets);
    expect(find.text('A few words to start'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('dictionary-search')),
      'more',
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('entry-result-1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('entry-result-1')));
    await tester.pumpAndSettle();

    expect(find.text('زیادہ'), findsOneWidget);
    expect(find.text('English definition'), findsOneWidget);
    expect(find.text('adj. A greater quantity.'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('meaning-pager')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('مزید'), findsOneWidget);
    expect(find.text('adj. A greater quantity.'), findsOneWidget);
  });

  testWidgets('related-word chips open details without changing search', (
    tester,
  ) async {
    await tester.pumpWidget(LafzApp(repository: _FakeDictionary()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('dictionary-search')),
      'more',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('entry-result-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('extra'));
    await tester.pumpAndSettle();

    expect(find.text('English definition'), findsOneWidget);
    expect(find.byKey(const ValueKey('dictionary-search')), findsNothing);
  });
}
