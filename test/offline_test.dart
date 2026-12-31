import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hearnote/features/captions/application/caption_controller.dart';
import 'package:hearnote/features/captions/data/tiny_asr_engine.dart';
import 'package:hearnote/features/captions/domain/speech_engine.dart';
import 'package:hearnote/features/library/data/local_store.dart';
import 'package:hearnote/screens/offline_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fakes.dart';

class MeterEngine extends FakeSpeechEngine implements VoiceActivity {
  @override
  void Function(double)? onVoice;
}

void main() {
  testWidgets(
    'Live level is independent of words and cleared on silence, pause and stale events',
    (tester) async {
      final local = MeterEngine();
      final c = CaptionController(engine: local, store: MemoryStore());
      addTearDown(c.dispose);
      await c.start();
      expect(c.voiceLevel.value, 0);
      final report = local.onVoice!;
      report(.8);
      expect(c.voiceLevel.value, .8);
      expect(c.transcript, isEmpty);
      report(0);
      local.emit('Late words');
      expect(c.voiceLevel.value, 0);
      report(.7);
      await tester.pump(const Duration(milliseconds: 500));
      expect(c.voiceLevel.value, 0);
      report(.75);
      await c.stop();
      expect(c.voiceLevel.value, 0);
      await c.start();
      report(.9);
      expect(c.voiceLevel.value, 0);
      await c.stop();
      await c.flushDraft();
    },
  );

  test('Three offline engines never invoke the device provider', () async {
    final local = FakeSpeechEngine();
    final platform = FakeSpeechEngine();
    final c = CaptionController(
      engine: platform,
      tinyEngine: local,
      store: MemoryStore(),
    );
    addTearDown(c.dispose);
    for (final mode in RecognitionMode.values.where((m) => m.bundled)) {
      await c.updateSettings(mode: mode);
      await c.start();
      expect(local.selectedOffline, isTrue);
      local.emit(mode.name);
      await c.stop();
    }
    expect(c.transcript, 'tiny whisper vosk');
    expect(platform.initializations, 0);
    await c.updateSettings(language: CaptionLanguage.urdu);
    expect(c.mode, RecognitionMode.tiny);
  });
  test('Automatic detection, punctuation and revisable words stay aligned', () {
    final t = TinyTranscript(lines: true);
    final s = t.update(
      '[{"type":"language","code":"ur"},{"type":"commit","words":[{"text":"سلام۔","score":0.2}]},{"type":"partial","open":[],"tail":[{"text":"Me"}]}]',
    );
    expect(s.detected, 'ur');
    expect(s.words, 'سلام۔\nMe');
    final u = t.update(
      '[{"type":"language","code":"en"},{"type":"commit","words":[{"text":"Meet"},{"text":"Aisha","score":0.2}]}]',
    );
    expect(u.words, 'سلام۔\nMeet Aisha');
    expect(u.review.last.start, u.words.indexOf('Aisha'));
    expect(u.detected, 'en');
    expect(
      t.update('[{"type":"replace","words":[{"text":"New"}]}]').review,
      isEmpty,
    );
  });
  test(
    'Corrections affect only the selected occurrence and suggestions require opt-in',
    () async {
      final engine = FakeSpeechEngine();
      final c = CaptionController(
        engine: engine,
        tinyEngine: engine,
        store: MemoryStore(),
      );
      addTearDown(c.dispose);
      c.updateDraft('Haseb');
      await c.updateSettings(mode: RecognitionMode.tiny);
      await c.start();
      engine.result!(
        const SpeechUpdate(
          'Haseb Haseb',
          review: [(word: 'Haseb', start: 0), (word: 'Haseb', start: 6)],
        ),
      );
      await c.stop();
      const opts = SpeechOptions({'hint': 'Ali, Haseeb, ابو'});
      expect(opts.suggestion('Haseb'), isNull);
      expect(opts.withValue('suggest', true).suggestion('Haseb?'), 'Haseeb?');
      c.correct(c.review.first, 'Haseeb');
      expect(c.transcript, 'Haseb Haseeb Haseb');
      c.correct(c.review.single, 'Dad');
      expect(c.transcript, 'Haseb Haseeb Dad');
      expect(c.review, isEmpty);
    },
  );
  test(
    'Offline options survive reload and manual language selection disables detection',
    () async {
      SharedPreferences.setMockInitialValues({});
      final local = FakeSpeechEngine();
      CaptionController create() => CaptionController(
        engine: local,
        tinyEngine: local,
        store: PreferencesStore(),
      );
      final c = create();
      addTearDown(c.dispose);
      await c.updateSettings(
        mode: RecognitionMode.tiny,
        speech: const SpeechOptions({
          'gain': 1.5,
          'detection': 'pair',
          'pause': 5,
          'hint': 'ابو',
        }),
      );
      final other = create();
      addTearDown(other.dispose);
      await other.load();
      expect(other.speech.values, c.speech.values);
      await other.updateSettings(language: CaptionLanguage.arabic);
      expect(other.language.rtl, isTrue);
      expect(other.speech.detection, 'manual');
    },
  );
  testWidgets('Continuous partial results cannot starve draft saves', (
    tester,
  ) async {
    final engine = FakeSpeechEngine();
    final store = MemoryStore();
    final c = CaptionController(engine: engine, store: store);
    addTearDown(c.dispose);
    await c.start();
    for (var i = 0; i < 50; i++) {
      engine.emit('Word $i');
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(store.state.draftText, isNotEmpty);
    await c.stop();
    await c.flushDraft();
    expect(store.state.draftText, 'Word 49');
  });

  testWidgets(
    'Offline settings handle large text and disconnected microphones',
    (tester) async {
      const channel = MethodChannel('hearnote/tinyasr');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'inputs'
            ? {'noise': 'true', '23': 'Bluetooth · Headset'}
            : {'cache': 123},
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = CaptionController(
        engine: FakeSpeechEngine(),
        store: MemoryStore(),
      );
      addTearDown(c.dispose);
      await c.updateSettings(speech: const SpeechOptions({'input': 22}));
      await tester.pumpWidget(MaterialApp(home: OfflineScreen(controller: c)));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Disconnected'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Disconnected'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Save speech settings'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
