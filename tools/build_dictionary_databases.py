#!/usr/bin/env python3
import argparse
import re
import sqlite3
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT_DIR = ROOT / "assets" / "dictionary"
DEFAULT_SOURCE_DIR = ROOT.parent / "APKs" / "Extracted" / "DBs"
DATABASE_VERSION = 2

SCHEMAS = {
    "headwords.db": """
        CREATE TABLE entries (
            id INTEGER PRIMARY KEY,
            word TEXT NOT NULL,
            part_of_speech TEXT NOT NULL DEFAULT '',
            pronunciation TEXT NOT NULL DEFAULT '',
            definition TEXT NOT NULL DEFAULT ''
        );
    """,
    "translations.db": """
        CREATE TABLE meanings (
            id INTEGER PRIMARY KEY,
            entry_id INTEGER NOT NULL,
            text TEXT NOT NULL,
            roman TEXT NOT NULL DEFAULT ''
        );
    """,
    "relations.db": """
        CREATE TABLE relations (
            id INTEGER PRIMARY KEY,
            entry_id INTEGER NOT NULL,
            relation_type TEXT NOT NULL,
            word TEXT NOT NULL
        );
    """,
}

SOURCE_POS = {
    "a": "adjective",
    "adv": "adverb",
    "conj": "conjunction",
    "interj": "interjection",
    "n": "noun",
    "p": "pronoun",
    "prep": "preposition",
    "pron": "pronoun",
    "r": "adverb",
    "s": "adjective",
    "v": "verb",
}

THESAURUS_RELATIONS = (
    ("synonyms", "synonym"),
    ("antonyms", "antonym"),
    ("hyponyms", "related"),
    ("instanceHyponyms", "related"),
    ("hypernyms", "related"),
    ("instanceHypernyms", "related"),
    ("partHolonyms", "related"),
    ("memberHolonyms", "related"),
    ("substanceHolonyms", "related"),
    ("partMeronyms", "related"),
    ("memberMeronyms", "related"),
    ("substanceMeronyms", "related"),
    ("similar", "related"),
    ("also", "related"),
    ("members", "related"),
)


def _normalize_word(word):
    return word.strip().casefold()


def _decode_headword(encoded):
    if not isinstance(encoded, str) or not encoded:
        return None
    decoded = "".join(chr(ord(character) + 15) for character in encoded).strip()
    if not decoded or any(not character.isprintable() for character in decoded):
        return None
    return decoded


def _clean_definition(definition):
    if not isinstance(definition, str):
        return ""
    cleaned = definition.strip()
    return "" if cleaned.casefold() == "not defined" else cleaned


def _source_parts_of_speech(definition):
    abbreviations = re.findall(r"(?m)^\s*\d+\.\s*([a-z]{1,5})\.", definition)
    parts = []
    for abbreviation in abbreviations:
        part = SOURCE_POS.get(abbreviation.casefold())
        if part and part not in parts:
            parts.append(part)
    return " · ".join(parts)


def _split_relations(value):
    if not isinstance(value, str):
        return ()
    return tuple(
        word.strip()
        for word in re.split(r"[,;\n]+", value)
        if word.strip() and word.strip().casefold() != "not defined"
    )


def _format_merriam_senses(senses):
    definitions = []
    parts_of_speech = []
    pronunciations = []
    seen = set()

    for sense in senses:
        pos = (sense["pos"] or "").strip()
        pronunciation = (sense["pronunciation"] or "").strip()
        definition = _clean_definition(sense["definition"])
        example = (sense["example"] or "").strip().removeprefix("//").strip()
        if not definition:
            continue

        key = (pos.casefold(), definition.casefold(), example.casefold())
        if key in seen:
            continue
        seen.add(key)

        if pos and pos not in parts_of_speech:
            parts_of_speech.append(pos)
        if pronunciation and pronunciation not in pronunciations:
            pronunciations.append(pronunciation)

        line = f"{len(definitions) + 1}. {definition}"
        if example:
            line += f' — “{example}”'
        definitions.append(line)

    pronunciation = pronunciations[0] if pronunciations else ""
    if pronunciation and not pronunciation.startswith("/"):
        pronunciation = f"/{pronunciation}/"
    return (
        " · ".join(parts_of_speech),
        pronunciation,
        "\n".join(definitions),
    )


def _insert_relation(database, entry_id, relation_type, word, entry_word):
    cleaned = word.strip()
    if not cleaned or cleaned.casefold() == entry_word.casefold():
        return
    database.execute(
        """
        INSERT OR IGNORE INTO relation_terms (entry_id, relation_type, word)
        VALUES (?, ?, ?)
        """,
        (entry_id, relation_type, cleaned),
    )


def build_databases(output_dir, source_dir=DEFAULT_SOURCE_DIR):
    source_paths = {
        "dictionary": source_dir / "dictionary.db",
        "merriam": source_dir / "mw_extracted.db",
        "thesaurus": source_dir / "enten_dict.db",
    }
    missing_sources = [
        str(path) for path in source_paths.values() if not path.is_file()
    ]
    if missing_sources:
        raise FileNotFoundError(
            "Required source database(s) are missing: " + ", ".join(missing_sources)
        )

    output_dir.mkdir(parents=True, exist_ok=True)
    final_paths = {name: output_dir / name for name in SCHEMAS}
    temporary_paths = {
        name: output_dir / f"{name}.building" for name in SCHEMAS
    }
    databases = {}
    source_databases = {}
    try:
        for name, schema in SCHEMAS.items():
            temporary_paths[name].unlink(missing_ok=True)
            database = sqlite3.connect(temporary_paths[name])
            databases[name] = database
            database.execute("PRAGMA journal_mode = OFF")
            database.execute("PRAGMA synchronous = OFF")
            database.executescript(schema)

        relations = databases["relations.db"]
        relations.execute(
            """
            CREATE TABLE relation_terms (
                entry_id INTEGER NOT NULL,
                relation_type TEXT NOT NULL,
                word TEXT NOT NULL,
                UNIQUE(entry_id, relation_type, word COLLATE NOCASE)
            )
            """
        )

        for name, source_path in source_paths.items():
            source_databases[name] = sqlite3.connect(
                f"file:{source_path.resolve()}?mode=ro", uri=True
            )

        headwords = databases["headwords.db"]
        translations = databases["translations.db"]
        relations = databases["relations.db"]
        dictionary_source = source_databases["dictionary"]

        entry_ids = {}
        source_id_to_entry_id = {}
        invalid_headwords = 0
        merged_source_entries = 0
        maximum_source_id = 0
        for source_id, encoded_word, definition, synonyms, antonyms, nearby in (
            dictionary_source.execute(
                """
                SELECT id, word, definition, synonyms, antonyms, near_by_words
                FROM words
                ORDER BY id
                """
            )
        ):
            maximum_source_id = max(maximum_source_id, source_id or 0)
            word = _decode_headword(encoded_word)
            if not word:
                invalid_headwords += 1
                continue

            key = _normalize_word(word)
            entry_id = entry_ids.get(key)
            cleaned_definition = _clean_definition(definition)
            if entry_id is None:
                entry_id = source_id
                entry_ids[key] = entry_id
                headwords.execute(
                    """
                    INSERT INTO entries (id, word, part_of_speech, definition)
                    VALUES (?, ?, ?, ?)
                    """,
                    (
                        entry_id,
                        word,
                        _source_parts_of_speech(cleaned_definition),
                        cleaned_definition,
                    ),
                )
            elif cleaned_definition:
                existing = headwords.execute(
                    "SELECT definition FROM entries WHERE id = ?", (entry_id,)
                ).fetchone()[0]
                if cleaned_definition not in existing.split("\n\n"):
                    combined = (
                        f"{existing}\n\n{cleaned_definition}"
                        if existing
                        else cleaned_definition
                    )
                    headwords.execute(
                        "UPDATE entries SET definition = ? WHERE id = ?",
                        (combined, entry_id),
                    )
                    merged_source_entries += 1
            source_id_to_entry_id[source_id] = entry_id

            for relation_type, value in (
                ("synonym", synonyms),
                ("antonym", antonyms),
                ("related", nearby),
            ):
                for related_word in _split_relations(value):
                    _insert_relation(
                        relations, entry_id, relation_type, related_word, word
                    )

        translations_count = 0
        duplicate_meanings = 0
        seen_meanings = set()
        for meaning_id, source_entry_id, text, roman in dictionary_source.execute(
            """
            SELECT id, id_word, mean, roman
            FROM meaning
            ORDER BY id
            """
        ):
            entry_id = source_id_to_entry_id.get(source_entry_id)
            meaning = text.strip() if isinstance(text, str) else ""
            if entry_id is None or not meaning:
                continue
            romanized = roman.strip() if isinstance(roman, str) else ""
            key = (entry_id, meaning, romanized)
            if key in seen_meanings:
                duplicate_meanings += 1
                continue
            seen_meanings.add(key)
            translations.execute(
                """
                INSERT INTO meanings (id, entry_id, text, roman)
                VALUES (?, ?, ?, ?)
                """,
                (meaning_id, entry_id, meaning, romanized),
            )
            translations_count += 1

        next_entry_id = maximum_source_id + 1
        merriam = source_databases["merriam"]
        merriam_query = """
            SELECT headword, pos, pronunciation, definition, example
            FROM mw_senses
            WHERE edition = 'collegiate'
              AND instr(flags, 'dictionary') > 0
              AND headword IS NOT NULL
              AND trim(headword) != ''
              AND definition IS NOT NULL
              AND trim(definition) != ''
            ORDER BY lower(headword), headword, content_id
        """
        matched_merriam_entries = 0
        added_merriam_entries = 0
        current_key = None
        current_word = None
        current_senses = []

        def flush_merriam_group():
            nonlocal next_entry_id
            nonlocal matched_merriam_entries
            nonlocal added_merriam_entries
            if current_key is None:
                return

            entry_id = entry_ids.get(current_key)
            if entry_id is None:
                entry_id = next_entry_id
                next_entry_id += 1
                entry_ids[current_key] = entry_id
                headwords.execute(
                    """
                    INSERT INTO entries (id, word, part_of_speech, definition)
                    VALUES (?, ?, '', '')
                    """,
                    (entry_id, current_word),
                )
                added_merriam_entries += 1

            pos, pronunciation, definition = _format_merriam_senses(current_senses)
            if not definition:
                return
            headwords.execute(
                """
                UPDATE entries
                SET part_of_speech = ?, pronunciation = ?, definition = ?
                WHERE id = ?
                """,
                (pos, pronunciation, definition, entry_id),
            )
            matched_merriam_entries += 1

        for word, pos, pronunciation, definition, example in merriam.execute(
            merriam_query
        ):
            key = _normalize_word(word)
            if current_key != key:
                flush_merriam_group()
                current_key = key
                current_word = word.strip()
                current_senses = []
            current_senses.append(
                {
                    "pos": pos,
                    "pronunciation": pronunciation,
                    "definition": definition,
                    "example": example,
                }
            )
        flush_merriam_group()

        thesaurus = source_databases["thesaurus"]
        thesaurus_query = """
            SELECT w.word, t.category, t.definition,
                   t.synonyms, t.antonyms, t.hyponyms, t.instanceHyponyms,
                   t.hypernyms, t.instanceHypernyms, t.partHolonyms,
                   t.memberHolonyms, t.substanceHolonyms, t.partMeronyms,
                   t.memberMeronyms, t.substanceMeronyms, t.similar, t.also,
                   t.members
            FROM thesaurus AS t
            JOIN words AS w ON w._id = t._id
            ORDER BY lower(w.word), t._id
        """
        added_thesaurus_entries = 0
        for row in thesaurus.execute(thesaurus_query):
            (
                word,
                category,
                definition,
                *relation_values,
            ) = row
            if not isinstance(word, str) or not word.strip():
                continue
            word = word.strip()
            key = _normalize_word(word)
            entry_id = entry_ids.get(key)
            cleaned_definition = _clean_definition(definition)
            if entry_id is None:
                entry_id = next_entry_id
                next_entry_id += 1
                entry_ids[key] = entry_id
                headwords.execute(
                    """
                    INSERT INTO entries (id, word, part_of_speech, definition)
                    VALUES (?, ?, ?, ?)
                    """,
                    (
                        entry_id,
                        word,
                        SOURCE_POS.get((category or "").casefold(), ""),
                        cleaned_definition,
                    ),
                )
                added_thesaurus_entries += 1
            elif cleaned_definition:
                headwords.execute(
                    """
                    UPDATE entries
                    SET part_of_speech = CASE
                            WHEN part_of_speech = '' THEN ?
                            ELSE part_of_speech
                        END,
                        definition = CASE
                            WHEN definition = '' OR lower(definition) = 'not defined'
                            THEN ?
                            ELSE definition
                        END
                    WHERE id = ?
                    """,
                    (
                        SOURCE_POS.get((category or "").casefold(), ""),
                        cleaned_definition,
                        entry_id,
                    ),
                )

            for (column, relation_type), value in zip(
                THESAURUS_RELATIONS, relation_values, strict=True
            ):
                for related_word in _split_relations(value):
                    _insert_relation(
                        relations, entry_id, relation_type, related_word, word
                    )

        relations.execute(
            """
            INSERT INTO relations (entry_id, relation_type, word)
            SELECT entry_id, relation_type, group_concat(word, ', ')
            FROM (
                SELECT entry_id, relation_type, word
                FROM relation_terms
                ORDER BY entry_id, relation_type, word COLLATE NOCASE
            )
            GROUP BY entry_id, relation_type
            """
        )
        relations.execute("DROP TABLE relation_terms")
        relations_count = relations.execute(
            "SELECT COUNT(*) FROM relations"
        ).fetchone()[0]
        for name, database in databases.items():
            if name == "headwords.db":
                database.execute(
                    "CREATE INDEX entries_word_nocase ON entries(word COLLATE NOCASE)"
                )
                database.execute(
                    "CREATE INDEX entries_word_normalized ON entries(lower(word))"
                )
            elif name == "translations.db":
                database.execute(
                    "CREATE INDEX meanings_entry_id ON meanings(entry_id, id)"
                )
                database.execute(
                    "CREATE INDEX meanings_text_nocase ON meanings(text COLLATE NOCASE)"
                )
                database.execute(
                    "CREATE INDEX meanings_roman_nocase ON meanings(roman COLLATE NOCASE)"
                )
                database.execute(
                    "CREATE INDEX meanings_entry_text ON meanings(entry_id, text, roman)"
                )
            else:
                database.execute(
                    """
                    CREATE INDEX relations_entry_type
                    ON relations(entry_id, relation_type, id)
                    """
                )
            database.execute(f"PRAGMA user_version = {DATABASE_VERSION}")
            database.commit()
            database.execute("VACUUM")

        for database in source_databases.values():
            database.close()
        source_databases.clear()
        for database in databases.values():
            database.close()
        databases.clear()

        for name, temporary_path in temporary_paths.items():
            temporary_path.replace(final_paths[name])

        return {
            "paths": final_paths,
            "entries": len(entry_ids),
            "translations": translations_count,
            "relations": relations_count,
            "invalid_headwords": invalid_headwords,
            "merged_source_entries": merged_source_entries,
            "duplicate_meanings": duplicate_meanings,
            "matched_merriam_entries": matched_merriam_entries,
            "added_merriam_entries": added_merriam_entries,
            "added_thesaurus_entries": added_thesaurus_entries,
        }
    finally:
        for database in source_databases.values():
            database.close()
        for database in databases.values():
            database.close()
        for temporary_path in temporary_paths.values():
            temporary_path.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(
        description="Build optimized Lafz dictionary databases from local sources."
    )
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT_DIR)
    args = parser.parse_args()
    result = build_databases(args.output_dir, args.source_dir)
    print(f"Entries: {result['entries']:,}")
    print(f"Urdu/Roman Urdu meanings: {result['translations']:,}")
    print(f"Synonym and thesaurus relations: {result['relations']:,}")
    print(f"English-Urdu rows merged: {result['merged_source_entries']:,}")
    print(f"Merriam matches/additions: {result['matched_merriam_entries']:,}/"
          f"{result['added_merriam_entries']:,}")
    print(f"Thesaurus-only entries added: {result['added_thesaurus_entries']:,}")
    print(f"Invalid shifted headwords skipped: {result['invalid_headwords']:,}")
    print(f"Duplicate meanings skipped: {result['duplicate_meanings']:,}")
    for path in result["paths"].values():
        print(f"Created {path} ({path.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
