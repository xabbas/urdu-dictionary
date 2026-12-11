# Lafz

Lafz is a Flutter English–Urdu dictionary app. Search supports English headwords, Urdu meanings, and Roman Urdu. A word detail puts swipeable Urdu meanings above a separate English definition section.

The bundled `assets/lexicon.db` is a small, original demo dataset; it does not contain content extracted from the reference APKs. Replace it only with dictionary content you are licensed to use, keeping the `entries` and `meanings` table shape used by `DictionaryRepository`.

## Run

Use Flutter 3.50 or newer. From this directory:

```bash
flutter pub get
flutter run
```

To rebuild the demo database:

```bash
python3 tools/build_demo_lexicon.py
```

To validate the database generator:

```bash
python3 -m unittest discover -s tools -p 'test_*.py'
```

The demo contains four words to exercise English search, Urdu and Roman Urdu lookup, alternate-meaning paging, and definition rendering.
