import 'package:flutter_tts/flutter_tts.dart';

/// Speaks a word with the phone's own text-to-speech voice.
///
/// The `pronunciation` column in the database is written text (for example
/// "/ˈfɔːr.teɪ/"), which a speech engine cannot read reliably, so the headword
/// itself is spoken. The written pronunciation is still shown on screen.
class PronunciationService {
  PronunciationService._();

  static final instance = PronunciationService._();

  final FlutterTts _tts = FlutterTts();
  Future<bool>? _ready;

  Future<bool> _prepare() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.4);
      await _tts.setPitch(1.0);
      return true;
    } on Object {
      return false;
    }
  }

  /// Returns false when the device has no usable speech engine.
  Future<bool> speak(String word) async {
    final text = word.trim();
    if (text.isEmpty) return false;
    try {
      final ready = await (_ready ??= _prepare());
      if (!ready) {
        _ready = null;
        return false;
      }
      await _tts.stop();
      final result = await _tts.speak(text);
      return result != 0;
    } on Object {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } on Object {
      // Nothing is speaking, or there is no engine.
    }
  }
}
