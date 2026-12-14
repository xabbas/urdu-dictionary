import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'word_of_day_filter.dart';

class Meaning {
  const Meaning({required this.text, required this.roman});

  final String text;
  final String roman;
}

class EntrySummary {
  const EntrySummary({
    required this.id,
    required this.word,
    required this.firstMeaning,
  });

  final int id;
  final String word;
  final String? firstMeaning;

  factory EntrySummary.fromMap(Map<String, Object?> row) {
    return EntrySummary(
      id: row['id']! as int,
      word: row['word']! as String,
      firstMeaning: row['first_meaning'] as String?,
    );
  }
}

class DictionaryEntry {
  const DictionaryEntry({
    required this.id,
    required this.word,
    required this.partOfSpeech,
    required this.pronunciation,
    required this.definition,
    required this.synonyms,
    required this.antonyms,
    required this.relatedWords,
    required this.meanings,
  });

  final int id;
  final String word;
  final String partOfSpeech;
  final String pronunciation;
  final String definition;
  final String synonyms;
  final String antonyms;
  final String relatedWords;
  final List<Meaning> meanings;
}

abstract interface class DictionaryDataSource {
  Future<void> open();
  Future<List<EntrySummary>> search(String query);
  Future<List<EntrySummary>> getFavorites();
  Future<DictionaryEntry?> getEntry(int id);
  Future<bool> isFavorite(String word);
  Future<void> setFavorite(String word, bool isFavorite);
}

/// Word of the Day and hidden words. Kept apart from [DictionaryDataSource]
/// so that test fakes of the main interface keep compiling.
abstract interface class WordOfDayDataSource {
  /// The same word for the whole calendar day, never a blocked or hidden one.
  Future<EntrySummary?> getWordOfTheDay(DateTime date);
  Future<List<String>> getHiddenWords();
  Future<void> hideWord(String word);
  Future<void> unhideWord(String word);
}

/// Browsing, random picks and the persistent "recent words" list.
abstract interface class ExploreDataSource {
  Future<List<EntrySummary>> getRandomWords(int count);

  /// A few words that stay the same for the whole calendar day.
  Future<List<EntrySummary>> getDailyPicks(DateTime date, int count);

  /// Alphabetical listing, optionally by first letter, part of speech, or
  /// multi-word entries only.
  Future<List<EntrySummary>> browse({
    String? letter,
    String? partOfSpeech,
    bool phrasesOnly = false,
    int limit = 60,
    int offset = 0,
  });

  Future<List<EntrySummary>> getRecents();
  Future<void> recordRecent(String word);
  Future<void> clearRecents();
}

/// Small key/value settings kept on the device (colour theme, dark mode).
abstract interface class SettingsDataSource {
  Future<String?> getSetting(String name);
  Future<void> setSetting(String name, String value);
}

/// What the home screen shows: today's word and picks, ready to display.
class HomeSnapshot {
  const HomeSnapshot({
    required this.wordOfDay,
    required this.wordOfDayEntry,
    required this.picks,
  });

  final EntrySummary? wordOfDay;
  final DictionaryEntry? wordOfDayEntry;
  final List<EntrySummary> picks;
}

/// Today's home content, remembered on the device so it opens instantly.
abstract interface class HomeDataSource {
  Future<HomeSnapshot> getHomeSnapshot(DateTime date);
}

/// Bump this whenever a file in assets/dictionary is replaced. While it
/// matches the installed copy, startup skips reading the databases out of the
/// asset bundle (several MB each time) and opens the installed files directly.
const _assetRevision = '1';

class DictionaryRepository
    implements
        DictionaryDataSource,
        WordOfDayDataSource,
        ExploreDataSource,
        HomeDataSource,
        SettingsDataSource {
  final _entryCache = <int, DictionaryEntry>{};
  Database? _headwordsDatabase;
  Database? _translationsDatabase;
  Database? _relationsDatabase;
  Database? _userDatabase;
  Future<void>? _opening;

  Database get _headwords =>
      _headwordsDatabase ?? (throw StateError('Headword database is not open'));
  Database get _translations =>
      _translationsDatabase ??
      (throw StateError('Translation database is not open'));
  Database get _relations =>
      _relationsDatabase ??
      (throw StateError('Relations database is not open'));
  Database get _userData =>
      _userDatabase ?? (throw StateError('User database is not open'));

  @override
  Future<void> open() async {
    if (_headwordsDatabase != null &&
        _translationsDatabase != null &&
        _relationsDatabase != null &&
        _userDatabase != null) {
      return;
    }

    final opening = _opening ??= _openDatabases();
    try {
      await opening;
    } finally {
      _opening = null;
    }
  }

  Future<void> _openDatabases() async {
    final openedDatabases = <Database>[];
    try {
      _headwordsDatabase = await _openAssetDatabase(
        'assets/dictionary/headwords.db',
        'headwords.db',
      );
      openedDatabases.add(_headwordsDatabase!);

      _translationsDatabase = await _openAssetDatabase(
        'assets/dictionary/translations.db',
        'translations.db',
      );
      openedDatabases.add(_translationsDatabase!);

      _relationsDatabase = await _openAssetDatabase(
        'assets/dictionary/relations.db',
        'relations.db',
      );
      openedDatabases.add(_relationsDatabase!);

      final userDatabasePath = path.join(
        await getDatabasesPath(),
        'lafz_user_data.db',
      );
      _userDatabase = await openDatabase(
        userDatabasePath,
        version: 5,
        onCreate: (database, version) async {
          await database.execute(
            'CREATE TABLE favorites (word TEXT PRIMARY KEY)',
          );
          await database.execute(
            'CREATE TABLE hidden_words (word TEXT PRIMARY KEY)',
          );
          await database.execute(
            'CREATE TABLE recents '
            '(word TEXT PRIMARY KEY, visited_at INTEGER NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE daily_cache (day INTEGER PRIMARY KEY, '
            'wotd_id INTEGER, pick_ids TEXT NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE settings (name TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
        },
        onUpgrade: (database, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await database.execute(
              'CREATE TABLE IF NOT EXISTS hidden_words '
              '(word TEXT PRIMARY KEY)',
            );
          }
          if (oldVersion < 3) {
            await database.execute(
              'CREATE TABLE IF NOT EXISTS recents '
              '(word TEXT PRIMARY KEY, visited_at INTEGER NOT NULL)',
            );
          }
          if (oldVersion < 4) {
            await database.execute(
              'CREATE TABLE IF NOT EXISTS daily_cache (day INTEGER PRIMARY KEY, '
              'wotd_id INTEGER, pick_ids TEXT NOT NULL)',
            );
          }
          if (oldVersion < 5) {
            await database.execute(
              'CREATE TABLE IF NOT EXISTS settings '
              '(name TEXT PRIMARY KEY, value TEXT NOT NULL)',
            );
          }
        },
      );
    } catch (_) {
      for (final database in openedDatabases.reversed) {
        await database.close();
      }
      _headwordsDatabase = null;
      _translationsDatabase = null;
      _relationsDatabase = null;
      _userDatabase = null;
      rethrow;
    }
  }

  Future<Database> _openAssetDatabase(
    String assetName,
    String databaseName,
  ) async {
    final databasePath = path.join(await getDatabasesPath(), databaseName);
    final databaseFile = File(databasePath);
    final revisionFile = File('$databasePath.rev');

    if (await databaseFile.exists() &&
        await revisionFile.exists() &&
        (await revisionFile.readAsString()).trim() == _assetRevision) {
      return openDatabase(databasePath, readOnly: true);
    }

    final asset = await rootBundle.load(assetName);
    final bytes = asset.buffer.asUint8List(
      asset.offsetInBytes,
      asset.lengthInBytes,
    );
    if (bytes.lengthInBytes < 64) {
      throw FormatException(
        'Dictionary database asset is truncated: $assetName',
      );
    }
    final assetVersion = ByteData.sublistView(bytes).getUint32(60, Endian.big);

    await databaseFile.parent.create(recursive: true);

    var installAsset = !await databaseFile.exists();
    if (!installAsset) {
      installAsset = await databaseFile.length() != bytes.lengthInBytes;
    }
    if (!installAsset) {
      final installed = await openDatabase(databasePath, readOnly: true);
      try {
        final version = await installed.rawQuery('PRAGMA user_version');
        installAsset = version.single.values.single != assetVersion;
      } finally {
        await installed.close();
      }
    }

    if (installAsset) {
      final temporaryFile = File('$databasePath.tmp');
      try {
        await temporaryFile.writeAsBytes(bytes, flush: true);
        if (await databaseFile.exists()) await databaseFile.delete();
        await temporaryFile.rename(databasePath);
      } on FileSystemException {
        if (await temporaryFile.exists()) await temporaryFile.delete();
        rethrow;
      }
    }

    await revisionFile.writeAsString(_assetRevision, flush: true);
    return openDatabase(databasePath, readOnly: true);
  }

  @override
  Future<List<EntrySummary>> search(String query) async {
    final term = query.trim();
    if (term.isEmpty) return const [];

    await open();
    final escapedTerm = _escapeLike(term);
    final englishPrefixResults = await _queryEnglish('$escapedTerm%', term);
    if (englishPrefixResults.isNotEmpty) return englishPrefixResults;

    if (term.length > 1) {
      final englishContainsResults = await _queryEnglish(
        '%$escapedTerm%',
        term,
      );
      if (englishContainsResults.isNotEmpty) return englishContainsResults;
    }

    final urduPrefixResults = await _queryMeanings('$escapedTerm%');
    if (urduPrefixResults.isNotEmpty || term.length < 2) {
      return urduPrefixResults;
    }
    return _queryMeanings('%$escapedTerm%');
  }

  @override
  Future<List<EntrySummary>> getFavorites() async {
    await open();
    final favorites = await _userData.query(
      'favorites',
      columns: ['word'],
      orderBy: 'word COLLATE NOCASE',
    );
    final entries = <EntrySummary>[];
    for (final favorite in favorites) {
      final rows = await _headwords.query(
        'entries',
        columns: ['id', 'word'],
        where: 'word = ? COLLATE NOCASE',
        whereArgs: [favorite['word']],
        limit: 1,
      );
      entries.addAll(await _summariesForEntries(rows));
    }
    return entries;
  }

  Future<List<EntrySummary>> _queryEnglish(
    String pattern,
    String exactTerm,
  ) async {
    final entries = await _headwords.rawQuery(
      r'''
      SELECT id, word
      FROM entries
      WHERE word LIKE ? ESCAPE '\'
      ORDER BY CASE WHEN word = ? COLLATE NOCASE THEN 0 ELSE 1 END,
               word COLLATE NOCASE
      LIMIT 25
      ''',
      [pattern, exactTerm],
    );
    return _summariesForEntries(entries);
  }

  Future<List<EntrySummary>> _queryMeanings(String pattern) async {
    final matches = await _translations.rawQuery(
      r'''
      WITH matching_entries AS (
          SELECT entry_id, MIN(id) AS meaning_id
          FROM meanings
          WHERE text LIKE ? ESCAPE '\'
          GROUP BY entry_id
          UNION
          SELECT entry_id, MIN(id) AS meaning_id
          FROM meanings
          WHERE roman LIKE ? ESCAPE '\'
          GROUP BY entry_id
      )
      SELECT matches.entry_id, m.text AS first_meaning
      FROM matching_entries AS matches
      JOIN meanings AS m ON m.id = matches.meaning_id
      ORDER BY m.text COLLATE NOCASE
      LIMIT 25
      ''',
      [pattern, pattern],
    );
    if (matches.isEmpty) return const [];

    final ids = matches.map((row) => row['entry_id']! as int).toList();
    final entries = await _headwords.query(
      'entries',
      columns: ['id', 'word'],
      where: 'id IN (${List.filled(ids.length, '?').join(', ')})',
      whereArgs: ids,
    );
    final wordsById = {
      for (final entry in entries)
        entry['id']! as int: entry['word']! as String,
    };

    return [
      for (final match in matches)
        if (wordsById[match['entry_id']] case final word?)
          EntrySummary(
            id: match['entry_id']! as int,
            word: word,
            firstMeaning: match['first_meaning'] as String?,
          ),
    ];
  }

  Future<List<EntrySummary>> _summariesForEntries(
    List<Map<String, Object?>> entries,
  ) async {
    if (entries.isEmpty) return const [];
    final ids = entries.map((entry) => entry['id']! as int).toList();
    final meanings = await _translations.query(
      'meanings',
      columns: ['entry_id', 'text'],
      where: 'entry_id IN (${List.filled(ids.length, '?').join(', ')})',
      whereArgs: ids,
      orderBy: 'id',
    );
    final firstMeaningById = <int, String>{};
    for (final meaning in meanings) {
      firstMeaningById.putIfAbsent(
        meaning['entry_id']! as int,
        () => meaning['text']! as String,
      );
    }

    return [
      for (final entry in entries)
        EntrySummary(
          id: entry['id']! as int,
          word: entry['word']! as String,
          firstMeaning: firstMeaningById[entry['id']],
        ),
    ];
  }

  @override
  Future<DictionaryEntry?> getEntry(int id) async {
    final cached = _entryCache[id];
    if (cached != null) return cached;

    await open();
    final rows = await _headwords.query(
      'entries',
      columns: ['id', 'word', 'part_of_speech', 'pronunciation', 'definition'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final lookups = await Future.wait([
      _translations.query(
        'meanings',
        columns: ['text', 'roman'],
        where: 'entry_id = ?',
        whereArgs: [id],
        orderBy: 'id',
      ),
      _relations.query(
        'relations',
        columns: ['relation_type', 'word'],
        where: 'entry_id = ?',
        whereArgs: [id],
        orderBy: 'id',
      ),
    ]);
    final meanings = lookups[0];
    final relations = lookups[1];
    final wordsByType = <String, List<String>>{};
    for (final relation in relations) {
      wordsByType
          .putIfAbsent(relation['relation_type']! as String, () => [])
          .add(relation['word']! as String);
    }

    final entry = DictionaryEntry(
      id: row['id']! as int,
      word: row['word']! as String,
      partOfSpeech: row['part_of_speech']! as String,
      pronunciation: row['pronunciation']! as String,
      definition: row['definition']! as String,
      synonyms: (wordsByType['synonym'] ?? const []).join(', '),
      antonyms: (wordsByType['antonym'] ?? const []).join(', '),
      relatedWords: (wordsByType['related'] ?? const []).join(', '),
      meanings: meanings
          .map(
            (meaning) => Meaning(
              text: meaning['text']! as String,
              roman: meaning['roman']! as String,
            ),
          )
          .toList(growable: false),
    );
    if (_entryCache.length >= 64) {
      _entryCache.remove(_entryCache.keys.first);
    }
    _entryCache[id] = entry;
    return entry;
  }

  // Plain lowercase words of a sensible length that have a definition.
  static const _wordOfDayFilter =
      "lower(trim(definition)) != 'not defined' "
      'AND length(trim(definition)) > 0 '
      'AND length(word) BETWEEN 4 AND 12 '
      "AND word NOT GLOB '*[^a-z]*'";

  @override
  Future<EntrySummary?> getWordOfTheDay(DateTime date) async {
    await open();
    final hidden = (await getHiddenWords())
        .map((word) => word.toLowerCase())
        .toSet();

    final total =
        Sqflite.firstIntValue(
          await _headwords.rawQuery(
            'SELECT COUNT(*) FROM entries WHERE $_wordOfDayFilter',
          ),
        ) ??
        0;
    if (total == 0) return null;

    final daySeed =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;

    // First pass prefers rich entries (they have synonyms or related words);
    // the second pass accepts anything with an Urdu meaning.
    for (final requireRelations in [true, false]) {
      var index = (daySeed * 2654435761) % total;
      for (var attempt = 0; attempt < 80; attempt++) {
        final rows = await _headwords.rawQuery(
          'SELECT id, word FROM entries WHERE $_wordOfDayFilter '
          'ORDER BY id LIMIT 1 OFFSET ?',
          [index],
        );
        index = (index + 7919) % total;
        if (rows.isEmpty) continue;

        final word = rows.first['word']! as String;
        if (!isWordOfDayAllowed(word) || hidden.contains(word.toLowerCase())) {
          continue;
        }

        final summaries = await _summariesForEntries(rows);
        if (summaries.isEmpty || summaries.first.firstMeaning == null) {
          continue;
        }
        if (requireRelations) {
          final related = await _relations.query(
            'relations',
            columns: ['id'],
            where: 'entry_id = ?',
            whereArgs: [summaries.first.id],
            limit: 1,
          );
          if (related.isEmpty) continue;
        }
        return summaries.first;
      }
    }
    return null;
  }

  @override
  Future<List<String>> getHiddenWords() async {
    await open();
    final rows = await _userData.query(
      'hidden_words',
      columns: ['word'],
      orderBy: 'word COLLATE NOCASE',
    );
    return [for (final row in rows) row['word']! as String];
  }

  @override
  Future<void> hideWord(String word) async {
    await open();
    await _userData.insert('hidden_words', {
      'word': word,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> unhideWord(String word) async {
    await open();
    await _userData.delete(
      'hidden_words',
      where: 'word = ?',
      whereArgs: [word],
    );
    // Un-hiding can bring an earlier word back, so rebuild the daily picks.
    await _userData.delete('daily_cache');
  }

  @override
  Future<bool> isFavorite(String word) async {
    await open();
    final rows = await _userData.query(
      'favorites',
      columns: ['word'],
      where: 'word = ?',
      whereArgs: [word],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  @override
  Future<void> setFavorite(String word, bool isFavorite) async {
    await open();
    if (isFavorite) {
      await _userData.insert('favorites', {
        'word': word,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await _userData.delete('favorites', where: 'word = ?', whereArgs: [word]);
    }
  }


  // ---- Browse, random picks and recent words ----

  static const _recentLimit = 50;

  @override
  Future<void> recordRecent(String word) async {
    await open();
    await _userData.insert('recents', {
      'word': word,
      'visited_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _userData.rawDelete(
      'DELETE FROM recents WHERE word NOT IN '
      '(SELECT word FROM recents ORDER BY visited_at DESC LIMIT $_recentLimit)',
    );
  }

  @override
  Future<List<EntrySummary>> getRecents() async {
    await open();
    final rows = await _userData.query(
      'recents',
      columns: ['word'],
      orderBy: 'visited_at DESC',
      limit: _recentLimit,
    );
    final entries = <Map<String, Object?>>[];
    for (final row in rows) {
      final found = await _headwords.query(
        'entries',
        columns: ['id', 'word'],
        where: 'word = ?',
        whereArgs: [row['word']],
        limit: 1,
      );
      if (found.isNotEmpty) entries.add(found.first);
    }
    return _summariesForEntries(entries);
  }

  @override
  Future<void> clearRecents() async {
    await open();
    await _userData.delete('recents');
  }

  @override
  Future<List<EntrySummary>> browse({
    String? letter,
    String? partOfSpeech,
    bool phrasesOnly = false,
    int limit = 60,
    int offset = 0,
  }) async {
    await open();
    final where = <String>['length(trim(word)) > 0'];
    final args = <Object?>[];
    if (letter != null && letter.isNotEmpty) {
      where.add(r"word LIKE ? ESCAPE '\'");
      args.add('${_escapeLike(letter)}%');
    }
    if (partOfSpeech != null && partOfSpeech.isNotEmpty) {
      where.add(r"lower(part_of_speech) LIKE ? ESCAPE '\'");
      args.add('${_escapeLike(partOfSpeech.toLowerCase())}%');
    }
    if (phrasesOnly) where.add("instr(trim(word), ' ') > 0");

    final rows = await _headwords.query(
      'entries',
      columns: ['id', 'word'],
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'word COLLATE NOCASE',
      limit: limit,
      offset: offset,
    );
    return _summariesForEntries(rows);
  }

  @override
  Future<List<EntrySummary>> getRandomWords(int count) async {
    await open();
    final hidden = (await getHiddenWords())
        .map((word) => word.toLowerCase())
        .toSet();
    final rows = await _headwords.rawQuery(
      'SELECT id, word FROM entries WHERE $_wordOfDayFilter '
      'ORDER BY RANDOM() LIMIT ?',
      [count * 6],
    );
    final allowed = [
      for (final row in rows)
        if (isWordOfDayAllowed(row['word']! as String) &&
            !hidden.contains((row['word']! as String).toLowerCase()))
          row,
    ];
    final summaries = await _summariesForEntries(allowed);
    return summaries
        .where((summary) => summary.firstMeaning != null)
        .take(count)
        .toList();
  }

  @override
  Future<List<EntrySummary>> getDailyPicks(DateTime date, int count) async {
    await open();
    final hidden = (await getHiddenWords())
        .map((word) => word.toLowerCase())
        .toSet();
    final total =
        Sqflite.firstIntValue(
          await _headwords.rawQuery(
            'SELECT COUNT(*) FROM entries WHERE $_wordOfDayFilter',
          ),
        ) ??
        0;
    if (total == 0) return const [];

    final daySeed =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    var index = (daySeed * 40503 + 17) % total;
    final picked = <Map<String, Object?>>[];
    final seen = <int>{};
    for (var attempt = 0; attempt < count * 12 && picked.length < count; attempt++) {
      final rows = await _headwords.rawQuery(
        'SELECT id, word FROM entries WHERE $_wordOfDayFilter '
        'ORDER BY id LIMIT 1 OFFSET ?',
        [index],
      );
      index = (index + 104729) % total;
      if (rows.isEmpty) continue;
      final word = rows.first['word']! as String;
      if (!isWordOfDayAllowed(word) ||
          hidden.contains(word.toLowerCase()) ||
          !seen.add(rows.first['id']! as int)) {
        continue;
      }
      picked.add(rows.first);
    }
    final summaries = await _summariesForEntries(picked);
    return summaries.where((summary) => summary.firstMeaning != null).toList();
  }

  @override
  Future<String?> getSetting(String name) async {
    await open();
    final rows = await _userData.query(
      'settings',
      columns: ['value'],
      where: 'name = ?',
      whereArgs: [name],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  @override
  Future<void> setSetting(String name, String value) async {
    await open();
    await _userData.insert('settings', {
      'name': name,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---- Daily cache: today and tomorrow are worked out ahead of time ----

  static int _dayNumber(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  @override
  Future<HomeSnapshot> getHomeSnapshot(DateTime date) async {
    await open();
    final snapshot = await _homeFor(date);
    // Get tomorrow ready now, so the next morning opens instantly too.
    final tomorrow = DateTime(date.year, date.month, date.day + 1);
    unawaited(_homeFor(tomorrow).then<void>((_) {}, onError: (Object _) {}));
    return snapshot;
  }

  Future<HomeSnapshot> _homeFor(DateTime date) async {
    final day = _dayNumber(date);
    final hidden = (await getHiddenWords())
        .map((word) => word.toLowerCase())
        .toSet();

    EntrySummary? wordOfDay;
    var picks = const <EntrySummary>[];
    var cached = false;

    final rows = await _userData.query(
      'daily_cache',
      where: 'day = ?',
      whereArgs: [day],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final row = rows.first;
      final wotdId = row['wotd_id'] as int?;
      final pickIds = [
        for (final part in (row['pick_ids']! as String).split(','))
          if (part.isNotEmpty) int.parse(part),
      ];
      if (wotdId != null) {
        final found = await _summariesForIds([wotdId]);
        if (found.isNotEmpty) wordOfDay = found.first;
      }
      picks = (await _summariesForIds(pickIds))
          .where((pick) => !hidden.contains(pick.word.toLowerCase()))
          .toList();
      // A word hidden after it was cached is simply replaced.
      cached =
          wordOfDay != null && !hidden.contains(wordOfDay.word.toLowerCase());
    }

    if (!cached) {
      wordOfDay = await getWordOfTheDay(date);
      picks = await getDailyPicks(date, 8);
      await _userData.insert('daily_cache', {
        'day': day,
        'wotd_id': wordOfDay?.id,
        'pick_ids': picks.map((pick) => pick.id).join(','),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await _userData.delete(
        'daily_cache',
        where: 'day < ?',
        whereArgs: [day - 1],
      );
    }

    final entry = wordOfDay == null ? null : await getEntry(wordOfDay.id);
    return HomeSnapshot(
      wordOfDay: wordOfDay,
      wordOfDayEntry: entry,
      picks: picks,
    );
  }

  Future<List<EntrySummary>> _summariesForIds(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _headwords.query(
      'entries',
      columns: ['id', 'word'],
      where: 'id IN (${List.filled(ids.length, '?').join(', ')})',
      whereArgs: ids,
    );
    final byId = {for (final row in rows) row['id']! as int: row};
    return _summariesForEntries([
      for (final id in ids)
        if (byId[id] case final row?) row,
    ]);
  }

  String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}
