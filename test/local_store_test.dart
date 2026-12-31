import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hearnote/features/library/data/local_store.dart';
import 'package:hearnote/features/library/domain/local_store.dart';
import 'package:hearnote/features/library/domain/conversation.dart';
import 'package:hearnote/features/captions/domain/speech_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final retired in ['whisper', 'vosk']) {
    test(
      'Former $retired users keep their draft and switch to TinyASR',
      () async {
        SharedPreferences.setMockInitialValues({
          PreferencesStore.key:
              '{"schemaVersion":2,"conversations":[],"recentSearches":[],"language":"urdu","mode":"$retired","captionSize":26,"draftText":"ابو"}',
        });
        final store = PreferencesStore(defaultMode: RecognitionMode.tiny);
        final state = await store.read();
        expect(state.mode, RecognitionMode.tiny);
        expect(state.draftText, 'ابو');
        await store.write(state);
        expect((await store.read()).draftText, 'ابو');
      },
    );
  }
  test('Upgrades migrate the draft only after a successful save', () async {
    const legacy = 'listencare.state.v2';
    SharedPreferences.setMockInitialValues({
      legacy:
          '{"schemaVersion":2,"conversations":[],"recentSearches":[],"language":"urdu","mode":"tiny","captionSize":26,"draftText":"ابو"}',
    });
    final store = PreferencesStore();
    final state = await store.read();
    final prefs = await SharedPreferences.getInstance();
    expect(state.draftText, 'ابو');
    expect(prefs.containsKey(legacy), isTrue);
    await store.write(state);
    expect(prefs.containsKey(legacy), isFalse);
    expect((await store.read()).draftText, 'ابو');
    expect(prefs.containsKey(PreferencesStore.key), isTrue);
  });
  test(
    'NOTE-02 existing v2 library without draft fields remains readable',
    () async {
      SharedPreferences.setMockInitialValues({
        PreferencesStore.key:
            '{"schemaVersion":2,"conversations":[{"id":"old","text":"Existing note","language":"english","createdAt":"2026-10-01T12:00:00.000","durationSeconds":10}],"recentSearches":[],"language":"english","mode":"device","captionSize":22}',
      });
      final state = await PreferencesStore().read();
      expect(state.conversations.single.text, 'Existing note');
      expect(state.draftText, isEmpty);
      expect(state.draftId, isNull);
    },
  );
  test(
    'SET-01/LIB-01 actual preference adapter round-trips Urdu and settings',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = PreferencesStore();
      await store.write(
        SavedState(
          language: CaptionLanguage.urdu,
          mode: RecognitionMode.offline,
          captionSize: 30,
          recentSearches: ['سلام'],
          draftText: 'مسودہ\n\nنوٹ',
          draftId: '1',
          draftSeconds: 12,
          conversations: [
            Conversation(
              id: '1',
              text: 'سلام',
              language: CaptionLanguage.urdu,
              createdAt: DateTime(2026, 10, 12),
              durationSeconds: 12,
            ),
          ],
        ),
      );
      final loaded = await store.read();
      expect(loaded.language, CaptionLanguage.urdu);
      expect(loaded.mode, RecognitionMode.offline);
      expect(loaded.captionSize, 30);
      expect(loaded.conversations.single.text, 'سلام');
      expect(loaded.recentSearches.single, 'سلام');
      expect(loaded.draftText, 'مسودہ\n\nنوٹ');
      expect(loaded.draftId, '1');
      expect(loaded.draftSeconds, 12);
    },
  );
  test('DATA-01 corrupt document throws and remains untouched', () async {
    SharedPreferences.setMockInitialValues({PreferencesStore.key: '{invalid'});
    await expectLater(
      PreferencesStore().read(),
      throwsA(isA<FormatException>()),
    );
    expect(
      (await SharedPreferences.getInstance()).getString(PreferencesStore.key),
      '{invalid',
    );
  });
  test(
    'DATA-01 an unknown schema version is preserved instead of guessed',
    () async {
      const raw = '{"schemaVersion":3,"conversations":[]}';
      SharedPreferences.setMockInitialValues({PreferencesStore.key: raw});
      await expectLater(
        PreferencesStore().read(),
        throwsA(isA<FormatException>()),
      );
      expect(
        (await SharedPreferences.getInstance()).getString(PreferencesStore.key),
        raw,
      );
    },
  );
}
