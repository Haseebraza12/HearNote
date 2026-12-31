import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/conversation.dart';
import '../domain/local_store.dart';
import '../../captions/domain/speech_engine.dart';
import '../../captions/domain/note_preferences.dart';

/// A single versioned document avoids partial settings/library writes.
class PreferencesStore implements LocalStore {
  PreferencesStore({this.defaultMode = RecognitionMode.device});
  final RecognitionMode defaultMode;
  static const _legacyKey = 'listencare.state.v2';
  static const key = 'hearnote.state.v2';
  @override
  Future<SavedState> read() async {
    final preferences = await SharedPreferences.getInstance();
    // Existing installs can still read their original drafts and saved notes.
    final raw = preferences.getString(key) ?? preferences.getString(_legacyKey);
    if (raw == null) return SavedState(mode: defaultMode);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['schemaVersion'] != 2) {
      throw const FormatException('Unsupported saved-data version.');
    }
    return SavedState(
      conversations: (json['conversations'] as List)
          .map((item) => Conversation.fromJson(item as Map<String, dynamic>))
          .toList(),
      recentSearches: (json['recentSearches'] as List).cast<String>(),
      language: CaptionLanguage.values.byName(json['language'] as String),
      mode: RecognitionMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => RecognitionMode.tiny,
      ),
      captionSize: (json['captionSize'] as num).toDouble().clamp(18, 48),
      draftText: json['draftText'] as String? ?? '',
      draftId: json['draftId'] as String?,
      draftSeconds: json['draftSeconds'] as int? ?? 0,
      noteFont: NoteFont.values.firstWhere(
        (font) => font.name == json['noteFont'],
        orElse: () => NoteFont.inter,
      ),
      speech: SpeechOptions(
        json['speech'] as Map<String, dynamic>? ?? const {},
      ),
      animationsEnabled: json['animationsEnabled'] as bool? ?? true,
    );
  }

  @override
  Future<void> write(SavedState state) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      key,
      jsonEncode({
        'schemaVersion': 2,
        'conversations': state.conversations
            .map((item) => item.toJson())
            .toList(),
        'recentSearches': state.recentSearches,
        'language': state.language.name,
        'mode': state.mode.name,
        'captionSize': state.captionSize,
        'draftText': state.draftText,
        'draftId': state.draftId,
        'draftSeconds': state.draftSeconds,
        'noteFont': state.noteFont.name,
        'speech': state.speech.values,
        'animationsEnabled': state.animationsEnabled,
      }),
    );
    if (!saved) throw StateError('The device could not save your changes.');
    if (preferences.containsKey(_legacyKey)) {
      await preferences.remove(_legacyKey);
    }
  }
}
