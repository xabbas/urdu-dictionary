# Lafz

Lafz is a Flutter English–Urdu dictionary app. Search supports English
headwords, Urdu meanings, and Roman Urdu. A word detail puts swipeable Urdu
meanings above the English definitions, pronunciation, and lexical relations.

The app's dictionary data is stored in separate, versioned SQLite databases:

| File | Table | Purpose |
|---|---|---|
| `assets/dictionary/headwords.db` | `entries(id, word, part_of_speech, pronunciation, definition)` | English headwords and definitions |
| `assets/dictionary/translations.db` | `meanings(id, entry_id, text, roman)` | Urdu and Roman Urdu meanings |
| `assets/dictionary/relations.db` | `relations(id, entry_id, relation_type, word)` | Synonyms, antonyms, and related words |
| App-private `lafz_user_data.db` | `favorites(word)` | User bookmarks |

The local database builder reads `dictionary.db`, `mw_extracted.db`, and
`enten_dict.db` from `../APKs/Extracted/DBs/`. It decodes the English
headwords, combines the English–Urdu entries with Merriam collegiate
definitions, adds thesaurus-only headwords, and builds indexed split databases.
It does not modify the source databases. The generated assets are bundled with
the app; source APK databases are not runtime dependencies.

To rebuild the bundled databases from the local source files:

```bash
python3 tools/build_dictionary_databases.py
```

Use `--source-dir` and `--output-dir` to select different input and output
directories. The builder writes temporary files first, then replaces the
bundled databases after a successful conversion. Bump `DATABASE_VERSION` in
the builder when changing their schemas.

Each bundled dictionary database has its own SQLite `user_version` and search
indexes. The app copies versioned assets into its private database directory
and opens dictionary data read-only. User bookmarks remain in the separate
app-private database.

## Run

Use Flutter 3.50 or newer. From this directory:

```bash
flutter pub get
flutter run
```

To test the local database conversion:

```bash
python3 -m unittest discover -s tools -p 'test_*.py'
```
