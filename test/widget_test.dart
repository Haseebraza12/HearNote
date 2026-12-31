import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hearnote/app.dart';
import 'package:hearnote/features/captions/application/caption_controller.dart';
import 'package:hearnote/features/captions/domain/speech_engine.dart';
import 'package:hearnote/features/library/domain/conversation.dart';
import 'package:hearnote/features/library/domain/local_store.dart';
import 'package:hearnote/screens/settings_screen.dart';
import 'fakes.dart';

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_PREVIEWS')) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('preview')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(
      pixelRatio: tester.view.devicePixelRatio,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('artifacts/previews');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    for (final family in [
      'Inter',
      'DMSans',
      'NotoNaskhArabic',
      'NotoSansDevanagari',
    ]) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/$family.ttf'));
      await loader.load();
    }
  });
  testWidgets('CAP-01 mobile mic flow renders cumulative results only once', (
    tester,
  ) async {
    final engine = FakeSpeechEngine();
    final controller = CaptionController(engine: engine, store: MemoryStore());
    await tester.pumpWidget(HearNoteApp(controller: controller));
    await tester.tap(find.byTooltip('Start listening'));
    await tester.pump();
    engine.emit('hello');
    engine.emit('hello world');
    engine.emit('hello world', finalResult: true);
    await tester.pump();
    expect(find.text('hello world'), findsOneWidget);
    expect(find.text('hello hello world'), findsNothing);
    await tester.tap(find.byTooltip('Pause listening'));
    await tester.pump();
    expect(controller.state, CaptureState.idle);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in [
    const Size(390, 844),
    const Size(320, 568),
    const Size(768, 1024),
    const Size(1504, 1128),
  ]) {
    testWidgets('UI-01 no layout errors at ${size.width} × ${size.height}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = CaptionController(
        engine: FakeSpeechEngine(),
        store: MemoryStore(),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: HearNoteApp(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await capture(tester, 'home-${size.width.toInt()}');
      expect(find.byType(NavigationBar), findsNothing);
      await tester.tap(find.byTooltip('Saved notes'));
      await tester.pumpAndSettle();
      expect(find.text('Saved notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'notes-${size.width.toInt()}');
      expect(find.byKey(const ValueKey('notes-search')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('SET-01 Settings persists Urdu and offline selection', (
    tester,
  ) async {
    final store = MemoryStore();
    final controller = CaptionController(
      engine: FakeSpeechEngine(),
      store: store,
    );
    await tester.pumpWidget(HearNoteApp(controller: controller));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    final settingsScroll = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('اردو').last,
      200,
      scrollable: settingsScroll,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('اردو').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Offline only'),
      200,
      scrollable: settingsScroll,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offline only'));
    await tester.pumpAndSettle();
    expect(store.state.language, CaptionLanguage.urdu);
    expect(store.state.mode, RecognitionMode.offline);
    await tester.scrollUntilVisible(
      find.byType(Slider),
      -200,
      scrollable: settingsScroll,
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider), const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(store.state.captionSize, greaterThan(22));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('LIB-03 search filters saved text and opens complete captions', (
    tester,
  ) async {
    final store = MemoryStore()
      ..state = SavedState(
        conversations: [
          Conversation(
            id: '1',
            text: 'Discuss project plans',
            language: CaptionLanguage.english,
            createdAt: DateTime(2026, 10, 12),
            durationSeconds: 60,
          ),
          Conversation(
            id: '2',
            text: 'سلام آپ کیسے ہیں',
            language: CaptionLanguage.urdu,
            createdAt: DateTime(2026, 10, 12),
            durationSeconds: 40,
          ),
        ],
      );
    final controller = CaptionController(
      engine: FakeSpeechEngine(),
      store: store,
    );
    await controller.load();
    await tester.pumpWidget(HearNoteApp(controller: controller));
    await tester.tap(find.byTooltip('Saved notes'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('notes-search')),
      'project',
    );
    await tester.pumpAndSettle();
    expect(find.text('Discuss project plans'), findsOneWidget);
    expect(find.text('سلام آپ کیسے ہیں'), findsNothing);
    await tester.ensureVisible(find.text('Discuss project plans'));
    await tester.tap(find.text('Discuss project plans'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('note-editor')), findsOneWidget);
    expect(controller.transcript, 'Discuss project plans');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('LIB-05 Saved notes page does not show speech errors', (
    tester,
  ) async {
    final controller = CaptionController(
      engine: FakeSpeechEngine(),
      store: MemoryStore(),
    );
    controller.error =
        'No speech recognition service is installed or enabled on this Android device.';
    await tester.pumpWidget(HearNoteApp(controller: controller));
    await tester.tap(find.byTooltip('Saved notes'));
    await tester.pumpAndSettle();
    expect(find.text('Saved notes'), findsOneWidget);
    expect(find.textContaining('No speech recognition service'), findsNothing);
    expect(find.textContaining('No saved notes yet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('CAP-09 Urdu caption direction and large text remain readable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final engine = FakeSpeechEngine();
    final controller = CaptionController(engine: engine, store: MemoryStore());
    await controller.updateSettings(
      language: CaptionLanguage.urdu,
      captionSize: 36,
    );
    await tester.pumpWidget(HearNoteApp(controller: controller));
    await controller.start();
    engine.emit('سلام آپ کیسے ہیں');
    await controller.stop();
    await tester.pumpAndSettle();
    final text = tester.widget<TextField>(
      find.byKey(const ValueKey('note-editor')),
    );
    expect(text.textDirection, TextDirection.rtl);
    expect(text.style!.fontSize, 36);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('CAP-09 narrow screens support large OS text and Settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = CaptionController(
      engine: FakeSpeechEngine(),
      store: MemoryStore(),
    );
    await tester.pumpWidget(HearNoteApp(controller: controller));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Android note, text controls, live speech, reader, settings and library',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2220);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final engine = FakeSpeechEngine();
      final c = CaptionController(
        engine: FakeSpeechEngine(),
        tinyEngine: engine,
        store: MemoryStore()
          ..state = SavedState(
            mode: RecognitionMode.tiny,
            conversations: [
              for (final (index, words) in [
                'Dinner is ready. Come sit with us.',
                'آج موسم بہت اچھا ہے۔',
                'Would you like some tea?',
              ].indexed)
                Conversation(
                  id: '$index',
                  text: words,
                  language: index == 1
                      ? CaptionLanguage.urdu
                      : CaptionLanguage.english,
                  createdAt: DateTime(2026, 12, 19 - index),
                  durationSeconds: 0,
                ),
            ],
          ),
      );
      await c.load();
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('preview'),
          child: HearNoteApp(controller: c),
        ),
      );
      Future<void> tap(String tooltip) async {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
      }

      Future<void> shot(String name) async {
        await tester.pumpAndSettle();
        await capture(tester, 'android-$name');
      }

      await shot('home');
      await tester.tap(find.byTooltip('Start listening'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await capture(tester, 'android-silent');
      c.voiceLevel.value = .97;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 430));
      await capture(tester, 'android-listening');
      await tap('Stop listening');
      expect(c.isListening, isFalse);
      await tap('Text size');
      await shot('size');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      await tap('Settings');
      await shot('settings');
      await tester.tap(find.byKey(const ValueKey('note-font-setting')));
      await shot('fonts');
      await tap('Close');
      await tester.pumpAndSettle();
      const channel = MethodChannel('hearnote/tinyasr');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'inputs' ? {'noise': 'true'} : {'cache': 0},
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.scrollUntilVisible(
        find.text('Offline speech'),
        230,
        scrollable: find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.text('Offline speech'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Device service'), const Offset(0, 165));
      await shot('engines');
      await tester.ensureVisible(find.text('Offline speech'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offline speech'));
      await shot('offline');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Close settings');
      await tap('Saved notes');
      await shot('saved');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Speech language');
      await shot('languages');
      await tester.tap(find.text('Urdu + English'));
      await tester.pumpAndSettle();
      expect(c.speech.detection, 'pair');
      await tap('Speech language');
      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Start listening'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      c.voiceLevel.value = .94;
      engine.emit('ابو، چائے تیار ہے۔ کیا ہم باہر بیٹھیں؟');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
      await capture(tester, 'android-speaking');
      await tester.tap(find.byTooltip('Reading view'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));
      await capture(tester, 'android-live-reader');
      await tester.tap(find.text('Listening · Pause'));
      await tester.pumpAndSettle();
      await tap('Back to note');
      await tap('Reading view');
      await shot('urdu');
      await tap('Invert colors');
      await shot('contrast');
      await tap('Back to note');
      await c.updateSettings(language: CaptionLanguage.english);
      c.updateDraft('Dad, would you like to go for a walk after breakfast?');
      await c.flushDraft();
      await shot('note');
      await tap('Reading view');
      await shot('reading');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
