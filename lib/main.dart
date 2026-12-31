import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'features/captions/data/tiny_asr_engine.dart';
import 'features/captions/domain/speech_engine.dart';
import 'package:flutter/material.dart';
import 'app.dart';
import 'features/captions/application/caption_controller.dart';
import 'features/captions/data/device_speech_engine.dart';
import 'features/library/data/local_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (android) {
    LicenseRegistry.addLicense(() async* {
      for (final entry in {
        'TinyASR': 'LICENSE',
        'Silero VAD': 'Silero-LICENSE',
      }.entries) {
        yield LicenseEntryWithLineBreaks([
          entry.key,
        ], await rootBundle.loadString('assets/licenses/${entry.value}'));
      }
    });
  }
  final controller = CaptionController(
    engine: DeviceSpeechEngine(),
    tinyEngine: android ? TinyAsrEngine() : null,
    store: PreferencesStore(
      defaultMode: android ? RecognitionMode.tiny : RecognitionMode.device,
    ),
  );
  await controller.load();
  runApp(ListenCareApp(controller: controller));
}
