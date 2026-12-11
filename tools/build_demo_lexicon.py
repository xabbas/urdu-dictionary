#!/usr/bin/env python3
import argparse
import sqlite3
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT = ROOT / "assets" / "lexicon.db"

ENTRIES = (
    {
        "id": 1,
        "word": "more",
        "definition": (
            "1. adj. A greater amount, number, or degree.\n"
            "2. adv. To a greater extent or level.\n"
            "3. adv. In addition to what is already present."
        ),
        "synonyms": "additional, extra, further",
        "antonyms": "less, fewer",
        "related_words": "many, plenty, enough",
        "meanings": (
            ("زیادہ", "zyada"),
            ("مزید", "mazeed"),
            ("اور", "aur"),
        ),
    },
    {
        "id": 2,
        "word": "book",
        "definition": (
            "1. n. A set of written or printed pages gathered inside a cover.\n"
            "2. v. To arrange a place or service for a future date."
        ),
        "synonyms": "volume, publication",
        "antonyms": "",
        "related_words": "author, page, library",
        "meanings": (("کتاب", "kitaab"),),
    },
    {
        "id": 3,
        "word": "light",
        "definition": (
            "1. n. Brightness that lets people see objects around them.\n"
            "2. adj. Not heavy or difficult to carry."
        ),
        "synonyms": "brightness, illumination",
        "antonyms": "darkness, heavy",
        "related_words": "glow, lamp, bright",
        "meanings": (
            ("روشنی", "roshni"),
            ("نور", "noor"),
            ("ہلکا", "halka"),
        ),
    },
    {
        "id": 4,
        "word": "hello",
        "definition": "1. interj. A friendly greeting when meeting someone.",
        "synonyms": "hi, greetings",
        "antonyms": "",
        "related_words": "welcome, goodbye",
        "meanings": (
            ("سلام", "salaam"),
            ("ہیلو", "hello"),
        ),
    },
)


def build_database(output_path):
    output_path.parent.mkdir(parents=True, exist_ok=True)
    if output_path.exists():
        output_path.unlink()

    database = sqlite3.connect(output_path)
    try:
        database.executescript(
            """
            CREATE TABLE entries (
                id INTEGER PRIMARY KEY,
                word TEXT NOT NULL,
                definition TEXT NOT NULL DEFAULT '',
                synonyms TEXT NOT NULL DEFAULT '',
                antonyms TEXT NOT NULL DEFAULT '',
                related_words TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE meanings (
                id INTEGER PRIMARY KEY,
                entry_id INTEGER NOT NULL,
                text TEXT NOT NULL,
                roman TEXT NOT NULL DEFAULT ''
            );
            """
        )

        meaning_id = 1
        for entry in ENTRIES:
            database.execute(
                """
                INSERT INTO entries (id, word, definition, synonyms, antonyms, related_words)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    entry["id"],
                    entry["word"],
                    entry["definition"],
                    entry["synonyms"],
                    entry["antonyms"],
                    entry["related_words"],
                ),
            )
            for text, roman in entry["meanings"]:
                database.execute(
                    """
                    INSERT INTO meanings (id, entry_id, text, roman)
                    VALUES (?, ?, ?, ?)
                    """,
                    (meaning_id, entry["id"], text, roman),
                )
                meaning_id += 1

        database.executescript(
            """
            CREATE INDEX entries_word_nocase ON entries(word COLLATE NOCASE);
            CREATE INDEX meanings_entry_id ON meanings(entry_id, id);
            CREATE INDEX meanings_text_nocase ON meanings(text COLLATE NOCASE);
            CREATE INDEX meanings_roman_nocase ON meanings(roman COLLATE NOCASE);
            PRAGMA user_version = 1;
            """
        )
        database.commit()
    finally:
        database.close()


def main():
    parser = argparse.ArgumentParser(description="Build the app's original demo lexicon.")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    build_database(args.output)
    print(f"Created {args.output}")


if __name__ == "__main__":
    main()
