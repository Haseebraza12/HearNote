enum CaptionLanguage {
  english('English', 'en', 'en-US'),
  urdu('اردو', 'ur', 'ur-PK'),
  hindi('हिन्दी', 'hi', 'hi-IN'),
  marathi('मराठी', 'mr', 'mr-IN'),
  russian('Русский', 'ru', 'ru-RU'),
  ukrainian('Українська', 'uk', 'uk-UA'),
  arabic('العربية', 'ar', 'ar-SA'),
  spanish('Español', 'es', 'es-ES'),
  italian('Italiano', 'it', 'it-IT'),
  portuguese('Português', 'pt', 'pt-PT');

  bool get rtl => this == urdu || this == arabic;
  bool get extra => const {arabic, spanish, italian, portuguese}.contains(this);

  const CaptionLanguage(this.label, this.code, this.preferredLocale);
  final String label;
  final String code;
  final String preferredLocale;
}

enum RecognitionMode {
  tiny('TinyASR · Offline'),
  whisper('Whisper Tiny · Offline'),
  vosk('Vosk Small · Offline'),
  device('Device service'),
  offline('Offline only');

  bool get bundled => this == tiny || this == whisper || this == vosk;
  const RecognitionMode(this.label);
  final String label;
}

class SpeechUpdate {
  const SpeechUpdate(
    this.words, {
    this.isFinal = false,
    this.review = const [],
    this.detected,
  });
  final String words;
  final bool isFinal;
  final List<ReviewWord> review;
  final String? detected;
}

/// A replaceable platform boundary. Results are cumulative snapshots for ONE
/// listening session, never text to append per callback.
abstract interface class SpeechEngine {
  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  });
  Future<List<String>> locales();
  Future<void> listen({
    required String locale,
    required bool offline,
    required void Function(SpeechUpdate) onResult,
  });
  Future<void> stop();
  Future<void> cancel();
}

abstract interface class SpeechSettings {
  Future<void> openSettings();
}

typedef ReviewWord = ({int start, String word});

abstract interface class OfflineConfigurable {
  void configure(RecognitionMode mode, SpeechOptions options);
}

class SpeechOptions {
  const SpeechOptions([this.values = const {}]);
  final Map<String, dynamic> values;
  String get hint => values['hint'] ?? '';
  String get detection => values['detection'] ?? 'manual';
  bool get lines => values['lines'] ?? true;
  bool get highlight => values['highlight'] ?? true;
  bool get suggest => values['suggest'] ?? false;
  SpeechOptions withValue(String key, Object value) =>
      SpeechOptions({...values, key: value});

  String? suggestion(String word) {
    if (!suggest) return null;
    final clean = word.replaceAll(RegExp(r'[.,!?،۔؟]+$'), '');
    final a = clean.toLowerCase();
    if (a.length < 3 || a.length > 48) return null;
    String? best;
    var limit = a.length > 5 ? 3 : 2;
    for (final term in hint.split(RegExp(r'[,،\n]')).map((e) => e.trim())) {
      final b = term.toLowerCase();
      if ((a.length - b.length).abs() >= limit) continue;
      if (a == b) return null;
      var row = List.generate(b.length + 1, (i) => i);
      for (var i = 1; i <= a.length; i++) {
        final next = [i];
        for (var j = 1; j <= b.length; j++) {
          final insert = next.last + 1;
          final delete = row[j] + 1;
          final replace = row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
          final edit = insert < delete ? insert : delete;
          next.add(replace < edit ? replace : edit);
        }
        row = next;
      }
      if (row.last < limit) {
        limit = row.last;
        best = term + word.substring(clean.length);
      }
    }
    return best;
  }
}

abstract interface class VoiceActivity {
  set onVoice(void Function(double)? callback);
}
