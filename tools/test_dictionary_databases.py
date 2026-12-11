import sqlite3
import tempfile
import unittest
from pathlib import Path

from build_dictionary_databases import DATABASE_VERSION, build_databases


def _encode_headword(word):
    return "".join(chr(ord(character) - 15) for character in word)


class DictionaryDatabasesTest(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.source_dir = self.root / "source"
        self.output_dir = self.root / "output"
        self.source_dir.mkdir()
        self._create_dictionary_source()
        self._create_merriam_source()
        self._create_thesaurus_source()
        self.result = build_databases(self.output_dir, self.source_dir)
        self.paths = self.result["paths"]
        self.databases = {
            name: sqlite3.connect(path) for name, path in self.paths.items()
        }

    def tearDown(self):
        for database in self.databases.values():
            database.close()
        self.temporary_directory.cleanup()

    def _create_dictionary_source(self):
        database = sqlite3.connect(self.source_dir / "dictionary.db")
        database.executescript(
            """
            CREATE TABLE words (
                id INTEGER PRIMARY KEY,
                word TEXT,
                definition TEXT,
                synonyms TEXT,
                antonyms TEXT,
                near_by_words TEXT
            );
            CREATE TABLE meaning (
                id INTEGER PRIMARY KEY,
                id_word INTEGER,
                mean TEXT,
                roman TEXT
            );
            """
        )
        database.executemany(
            "INSERT INTO words VALUES (?, ?, ?, ?, ?, ?)",
            [
                (
                    1,
                    _encode_headword("more"),
                    "1. a. greater amount",
                    "extra, further",
                    "less",
                    "many, plenty",
                ),
                (
                    2,
                    _encode_headword("book"),
                    "1. n. a set of written pages",
                    "",
                    "",
                    "",
                ),
                (3, "\x7f", "corrupt headword", "", "", ""),
            ],
        )
        database.executemany(
            "INSERT INTO meaning VALUES (?, ?, ?, ?)",
            [
                (1, 1, "زیادہ", "zyada"),
                (2, 1, "مزید", "mazeed"),
                (3, 1, "زیادہ", "zyada"),
                (4, 3, "خراب", "kharab"),
            ],
        )
        database.commit()
        database.close()

    def _create_merriam_source(self):
        database = sqlite3.connect(self.source_dir / "mw_extracted.db")
        database.executescript(
            """
            CREATE TABLE mw_senses (
                content_id INTEGER,
                edition TEXT,
                headword TEXT,
                pos TEXT,
                pronunciation TEXT,
                sense_num TEXT,
                definition TEXT,
                example TEXT,
                usage TEXT,
                inflections TEXT,
                etymology TEXT,
                first_use TEXT,
                flags TEXT
            );
            """
        )
        database.executemany(
            "INSERT INTO mw_senses VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            [
                (
                    1,
                    "collegiate",
                    "more",
                    "adjective",
                    "ˈmȯr",
                    "1",
                    "greater",
                    "//something more than expected",
                    "",
                    "",
                    "",
                    "",
                    "dictionary",
                ),
                (
                    2,
                    "collegiate",
                    "more",
                    "adjective",
                    "ˈmȯr",
                    "2",
                    "additional, further",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "thesaurus,dictionary",
                ),
                (
                    3,
                    "thesaurus",
                    "more",
                    "adverb",
                    "",
                    "1",
                    "not included",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "thesaurus",
                ),
                (
                    4,
                    "collegiate",
                    "welcome",
                    "interjection",
                    "ˈwel-kəm",
                    "1",
                    "a greeting",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "dictionary",
                ),
            ],
        )
        database.commit()
        database.close()

    def _create_thesaurus_source(self):
        database = sqlite3.connect(self.source_dir / "enten_dict.db")
        database.executescript(
            """
            CREATE TABLE words (_id INTEGER PRIMARY KEY, word TEXT);
            CREATE TABLE thesaurus (
                _id INTEGER,
                definition TEXT,
                category TEXT,
                synonyms TEXT,
                hyponyms TEXT,
                instanceHyponyms TEXT,
                hypernyms TEXT,
                instanceHypernyms TEXT,
                partHolonyms TEXT,
                memberHolonyms TEXT,
                substanceHolonyms TEXT,
                partMeronyms TEXT,
                memberMeronyms TEXT,
                substanceMeronyms TEXT,
                examples TEXT,
                antonyms TEXT,
                similar TEXT,
                also TEXT,
                members TEXT
            );
            """
        )
        database.executemany(
            "INSERT INTO words VALUES (?, ?)",
            [(1, "more"), (2, "light"), (3, "bright")],
        )
        database.executemany(
            "INSERT INTO thesaurus VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            [
                (
                    1,
                    "an additional amount",
                    "n",
                    "more\nextra",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "less",
                    "",
                    "",
                    "",
                ),
                (
                    2,
                    "brightness",
                    "n",
                    "light",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "bright\nglow",
                    "",
                    "",
                ),
                (
                    3,
                    "giving off light",
                    "a",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                    "",
                ),
            ],
        )
        database.commit()
        database.close()

    def test_builds_versioned_split_databases_from_local_sources(self):
        self.assertEqual(
            set(self.paths),
            {"headwords.db", "translations.db", "relations.db"},
        )
        for database in self.databases.values():
            self.assertEqual(
                database.execute("PRAGMA user_version").fetchone()[0],
                DATABASE_VERSION,
            )
        self.assertEqual(
            self.databases["headwords.db"]
            .execute("SELECT COUNT(*) FROM entries")
            .fetchone()[0],
            5,
        )

    def test_decodes_headwords_and_prefers_merriam_senses(self):
        row = self.databases["headwords.db"].execute(
            """
            SELECT part_of_speech, pronunciation, definition
            FROM entries WHERE word = 'more'
            """
        ).fetchone()
        self.assertEqual(row[0], "adjective")
        self.assertEqual(row[1], "/ˈmȯr/")
        self.assertEqual(
            row[2],
            "1. greater — “something more than expected”\n"
            "2. additional, further",
        )

    def test_keeps_urdu_and_roman_urdu_meanings_and_deduplicates(self):
        meanings = self.databases["translations.db"].execute(
            """
            SELECT text, roman FROM meanings
            WHERE entry_id = 1 ORDER BY id
            """
        ).fetchall()
        self.assertEqual(meanings, [("زیادہ", "zyada"), ("مزید", "mazeed")])
        self.assertEqual(self.result["duplicate_meanings"], 1)

    def test_keeps_source_definitions_and_merriam_only_headwords(self):
        entries = self.databases["headwords.db"]
        self.assertEqual(
            entries.execute(
                "SELECT definition FROM entries WHERE word = 'book'"
            ).fetchone()[0],
            "1. n. a set of written pages",
        )
        self.assertEqual(
            entries.execute(
                "SELECT definition FROM entries WHERE word = 'welcome'"
            ).fetchone()[0],
            "1. a greeting",
        )

    def test_adds_thesaurus_headwords_and_relations(self):
        entries = self.databases["headwords.db"]
        light_id = entries.execute(
            "SELECT id FROM entries WHERE word = 'light'"
        ).fetchone()[0]
        self.assertEqual(
            entries.execute(
                "SELECT definition FROM entries WHERE id = ?", (light_id,)
            ).fetchone()[0],
            "brightness",
        )
        relations = self.databases["relations.db"]
        self.assertEqual(
            relations.execute(
                """
                SELECT word FROM relations
                WHERE entry_id = ? AND relation_type = 'related'
                ORDER BY word
                """,
                (light_id,),
            ).fetchall(),
            [("bright, glow",)],
        )
        self.assertEqual(
            relations.execute(
                """
                SELECT word FROM relations
                WHERE entry_id = 1 AND relation_type = 'synonym'
                """
            ).fetchall(),
            [("extra, further",)],
        )

    def test_skips_invalid_encoded_headwords(self):
        self.assertEqual(self.result["invalid_headwords"], 1)
        self.assertIsNone(
            self.databases["headwords.db"].execute(
                "SELECT id FROM entries WHERE word = 'corrupt headword'"
            ).fetchone()
        )

    def test_build_replaces_existing_database_assets(self):
        build_databases(self.output_dir, self.source_dir)
        database = sqlite3.connect(self.paths["translations.db"])
        try:
            self.assertEqual(
                database.execute("SELECT COUNT(*) FROM meanings").fetchone()[0],
                2,
            )
        finally:
            database.close()


if __name__ == "__main__":
    unittest.main()
