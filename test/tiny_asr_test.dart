import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hearnote/app.dart';
import 'package:hearnote/features/captions/application/caption_controller.dart';
import 'package:hearnote/features/captions/data/tiny_asr_engine.dart';
import 'package:hearnote/features/captions/domain/speech_engine.dart';
import 'fakes.dart';

void main() {
  test('TinyASR open and tail words are revised, committed and joined', () {
    final t = TinyTranscript();
    expect(
      t.apply(
        '[{"type":"partial","open":[{"text":"Hello"}],"tail":[{"text":"how"}]}]',
      ),
      'Hello how',
    );
    expect(
      t.apply(
        '[{"type":"commit","words":[{"text":"Hello"},{"text":"!","join":true}]},{"type":"partial","open":[],"tail":[{"text":"سلام"}]}]',
      ),
      'Hello! سلام',
    );
    expect(
      t.apply(
        '[{"type":"eou"},{"type":"commit","words":[{"text":"سلام"}]},{"type":"partial","open":[],"tail":[]}]',
      ),
      'Hello! سلام',
    );
    expect(
      t.apply('[{"type":"replace","words":[{"text":"Hello."}]}]'),
      'Hello.',
    );
  });

  test('TinyASR bypasses system service and never retries online', () async {
    final tiny = FakeSpeechEngine();
    final device = FakeSpeechEngine();
    final c = CaptionController(
      engine: device,
      tinyEngine: tiny,
      store: MemoryStore(),
    );
    addTearDown(c.dispose);
    c.updateDraft('Lunch');
    await c.updateSettings(
      mode: RecognitionMode.tiny,
      language: CaptionLanguage.urdu,
    );
    await c.start();
    expect(tiny.selectedLocale, 'ur_PK');
    expect(tiny.selectedOffline, isTrue);
    tiny.emit('سلام');
    tiny.finalOnStop = 'سلام ابو';
    await c.stop();
    expect(c.transcript, 'Lunch سلام ابو');
    tiny.listenError = 'model';
    await c.start();
    expect(c.error, contains('TinyASR'));
    expect(device.initializations, 0);
    expect(c.transcript, 'Lunch سلام ابو');
    expect(await c.updateSettings(mode: RecognitionMode.device), isFalse);
    tiny.listenError = null;
    await c.start();
    expect(device.starts, 0);
    await c.stop();
  });
  testWidgets(
    'Switch language in place, read live captions and go back to edit',
    (tester) async {
      final engine = FakeSpeechEngine();
      final c = CaptionController(engine: engine, store: MemoryStore());
      c.updateDraft('Hello');
      await tester.pumpWidget(HearNoteApp(controller: c));
      await tester.tap(find.byTooltip('Speech language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();
      expect(c.language, CaptionLanguage.urdu);
      await tester.tap(find.byTooltip('Reading view'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Invert colors'));
      await tester.tap(find.byTooltip('Larger text'));
      await tester.pump();
      expect(tester.widget<Text>(find.text('Hello')).style!.fontSize, 44);
      await tester.tap(find.text('Tap to speak'));
      await tester.pump();
      engine.emit('سلام');
      await tester.pump();
      expect(find.text('Hello سلام'), findsOneWidget);
      await tester.tap(find.text('Listening · Pause'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to note'));
      await tester.pumpAndSettle();
      expect(c.transcript, 'Hello سلام');
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Twofold system text and keyboard transitions preserve focus and the note',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final c = CaptionController(
        engine: FakeSpeechEngine(),
        store: MemoryStore(),
      );
      await tester.pumpWidget(HearNoteApp(controller: c));
      await tester.pumpAndSettle();
      final editor = find.byKey(const ValueKey('note-editor'));
      await tester.tap(editor);
      await tester.pump();
      for (final inset in [100.0, 205.0, 288.0, 120.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
      }
      await tester.enterText(editor, 'Dad, how are you?');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reading view'));
      await tester.pumpAndSettle();
      expect(find.text('Dad, how are you?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
