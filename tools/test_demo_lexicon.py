import sqlite3
import tempfile
import unittest
from pathlib import Path

from build_demo_lexicon import build_database


class DemoLexiconTest(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.database_path = Path(self.temporary_directory.name) / "lexicon.db"
        build_database(self.database_path)
        self.database = sqlite3.connect(self.database_path)

    def tearDown(self):
        self.database.close()
        self.temporary_directory.cleanup()

    def test_builds_entries_and_meanings(self):
        self.assertEqual(self.database.execute("SELECT COUNT(*) FROM entries").fetchone()[0], 4)
        self.assertEqual(self.database.execute("SELECT COUNT(*) FROM meanings").fetchone()[0], 9)

    def test_more_has_multiple_swipeable_translations(self):
        rows = self.database.execute(
            """
            SELECT text FROM meanings
            WHERE entry_id = (SELECT id FROM entries WHERE word = 'more')
            ORDER BY id
            """
        ).fetchall()
        self.assertEqual([row[0] for row in rows], ["زیادہ", "مزید", "اور"])

    def test_search_schema_supports_urdu_and_roman_urdu(self):
        for column, query in (("text", "روشنی"), ("roman", "roshni")):
            result = self.database.execute(
                f"""
                SELECT e.word
                FROM meanings AS m
                JOIN entries AS e ON e.id = m.entry_id
                WHERE m.{column} LIKE ?
                """,
                (query + "%",),
            ).fetchone()
            self.assertEqual(result[0], "light")


if __name__ == "__main__":
    unittest.main()
