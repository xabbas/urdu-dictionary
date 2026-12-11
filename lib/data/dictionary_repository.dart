import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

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
    required this.definition,
    required this.synonyms,
    required this.antonyms,
    required this.relatedWords,
    required this.meanings,
  });

  final int id;
  final String word;
  final String definition;
  final String synonyms;
  final String antonyms;
  final String relatedWords;
  final List<Meaning> meanings;
}

abstract interface class DictionaryDataSource {
  Future<void> open();
  Future<List<EntrySummary>> search(String query);
  Future<DictionaryEntry?> getEntry(int id);
  Future<bool> isFavorite(String word);
  Future<void> setFavorite(String word, bool isFavorite);
}

class DictionaryRepository implements DictionaryDataSource {
  Database? _database;
  Future<Database>? _opening;

  Future<Database> get _db async {
    if (_database != null) return _database!;

    final opening = _opening ??= _openDatabase();
    try {
      final database = await opening;
      _database = database;
      return database;
    } finally {
      _opening = null;
    }
  }

  @override
  Future<void> open() async {
    await _db;
  }

  @override
  Future<List<EntrySummary>> search(String query) async {
    final term = query.trim();
    if (term.isEmpty) return const [];

    final database = await _db;
    final escapedTerm = _escapeLike(term);
    final englishPrefixResults = await _queryEntries(
      database,
      '$escapedTerm%',
      term,
    );
    if (englishPrefixResults.isNotEmpty) return englishPrefixResults;

    if (term.length > 1) {
      final englishContainsResults = await _queryEntries(
        database,
        '%$escapedTerm%',
        term,
      );
      if (englishContainsResults.isNotEmpty) return englishContainsResults;
    }

    final urduPrefixResults = await _queryMeanings(database, '$escapedTerm%');
    if (urduPrefixResults.isNotEmpty || term.length < 2) {
      return urduPrefixResults;
    }
    return _queryMeanings(database, '%$escapedTerm%');
  }

  @override
  Future<DictionaryEntry?> getEntry(int id) async {
    final database = await _db;
    final rows = await database.query(
      'entries',
      columns: [
        'id',
        'word',
        'definition',
        'synonyms',
        'antonyms',
        'related_words',
      ],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final meanings = await database.query(
      'meanings',
      columns: ['text', 'roman'],
      where: 'entry_id = ?',
      whereArgs: [id],
      orderBy: 'id',
    );

    return DictionaryEntry(
      id: row['id']! as int,
      word: row['word']! as String,
      definition: row['definition']! as String,
      synonyms: row['synonyms']! as String,
      antonyms: row['antonyms']! as String,
      relatedWords: row['related_words']! as String,
      meanings: meanings
          .map(
            (meaning) => Meaning(
              text: meaning['text']! as String,
              roman: meaning['roman']! as String,
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<bool> isFavorite(String word) async {
    final rows = await (await _db).query(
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
    final database = await _db;
    if (isFavorite) {
      await database.insert('favorites', {
        'word': word,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await database.delete('favorites', where: 'word = ?', whereArgs: [word]);
    }
  }

  Future<List<EntrySummary>> _queryEntries(
    Database database,
    String pattern,
    String exactTerm,
  ) async {
    final rows = await database.rawQuery(
      r'''
      SELECT e.id, e.word, (
          SELECT m.text
          FROM meanings AS m
          WHERE m.entry_id = e.id
          ORDER BY m.id
          LIMIT 1
      ) AS first_meaning
      FROM entries AS e
      WHERE e.word LIKE ? ESCAPE '\'
      ORDER BY CASE WHEN e.word = ? COLLATE NOCASE THEN 0 ELSE 1 END,
               e.word COLLATE NOCASE
      LIMIT 25
      ''',
      [pattern, exactTerm],
    );
    return rows.map(EntrySummary.fromMap).toList(growable: false);
  }

  Future<List<EntrySummary>> _queryMeanings(
    Database database,
    String pattern,
  ) async {
    final rows = await database.rawQuery(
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
      SELECT e.id, e.word, m.text AS first_meaning
      FROM matching_entries AS matches
      JOIN entries AS e ON e.id = matches.entry_id
      JOIN meanings AS m ON m.id = matches.meaning_id
      ORDER BY e.word COLLATE NOCASE
      LIMIT 25
      ''',
      [pattern, pattern],
    );
    return rows.map(EntrySummary.fromMap).toList(growable: false);
  }

  Future<Database> _openDatabase() async {
    final asset = await rootBundle.load('assets/lexicon.db');
    final bytes = asset.buffer.asUint8List(
      asset.offsetInBytes,
      asset.lengthInBytes,
    );
    final databasePath = path.join(await getDatabasesPath(), 'lafz_lexicon.db');
    final databaseFile = File(databasePath);

    await databaseFile.parent.create(recursive: true);
    if (!await databaseFile.exists() ||
        await databaseFile.length() != bytes.length) {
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

    return openDatabase(
      databasePath,
      version: 1,
      onOpen: (database) async {
        await database.execute(
          'CREATE TABLE IF NOT EXISTS favorites (word TEXT PRIMARY KEY)',
        );
      },
    );
  }

  String _escapeLike(String value) {
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }
}
