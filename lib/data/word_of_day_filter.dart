/// Words that must never appear as the Word of the Day.
///
/// Add anything you do not want on the home screen:
///  * [_blockedWords] matches the whole word, e.g. 'war'.
///  * [_blockedStems] matches the start of a word, e.g. 'murder' also blocks
///    'murderer' and 'murderous'.
/// Everything is compared in lower case.
///
/// Readers can also hide a word themselves from the Word of the Day card;
/// those are stored on the device and managed in Menu > Hidden words.
const _blockedWords = <String>{
  'war', 'death', 'dead', 'die', 'cancer', 'tumor', 'bomb', 'weapon', 'gun',
  'enemy', 'hell', 'damn', 'stupid', 'idiot', 'ugly', 'failure', 'sin',
  'shame', 'guilt', 'poison', 'toxic', 'plague', 'famine', 'disaster',
  'sex', 'sexual', 'nude', 'naked', 'drunk', 'drug', 'narcotic', 'slave',
  'slavery', 'corpse', 'bastard', 'slut', 'bitch', 'whore', 'bloody',
  'sorrow', 'trauma', 'misery', 'despair', 'evil', 'wicked', 'vile',
};

const _blockedStems = <String>[
  'murder', 'massacr', 'suicid', 'genocid', 'tortur', 'terror', 'rape',
  'racis', 'sexis', 'prostitut', 'pornogr', 'slaughter', 'abus', 'violen',
  'brutal', 'kill', 'hate', 'hatr', 'curse', 'profan', 'obscen', 'vulgar',
  'agon', 'cruel', 'cruelt', 'lynch', 'molest', 'assault', 'homicid',
];

bool isWordOfDayAllowed(String word) {
  final normalized = word.trim().toLowerCase();
  if (_blockedWords.contains(normalized)) return false;
  for (final stem in _blockedStems) {
    if (normalized.startsWith(stem)) return false;
  }
  return true;
}
