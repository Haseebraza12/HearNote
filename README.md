# ListenCare

A Flutter notepad for face-to-face conversations. Tap the field to type, the microphone to dictate, or the voice icon to start live reading. Tap X to stop listening and keep the words. Pause to edit or switch languages without clearing your message. The two-bubble mark represents speech becoming readable text. Reading view supports live text, enlargement and color inversion. The home screen, history, language chooser and settings use DM Sans, script fallbacks and soft gradients.

## Android speech

New Android installs default to offline [Telegram TinyASR](https://huggingface.co/TelegramMessenger/TinyASR). English, Urdu, Hindi, Marathi, Russian and Ukrainian are selectable. Each session recognizes one language. The note's last selected language determines its editing direction and saved language filter. Speech recognition can make mistakes.

The Android app bundles the two compressed INT4 packs and Silero VAD from [upstream revision c2e03f26](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84). Android packages their uncompressed contents under assets/tinyasr. First use streams each required model to cache. Allow around 84 MB for cached models when both packs are used. A background worker converts 16 kHz mono PCM to float and feeds the streaming C API through JNI. Partial and committed words form one session snapshot. Stop flushes final events. No microphone audio is written to storage.

Prebuilt native libraries target Android ARM64 and x86-64 emulators. To refresh them on Linux, install the Android NDK 28.2.13676358 and a Rust toolchain with aarch64-linux-android and x86_64-linux-android targets. Run `tool/build_tinyasr.sh`. It verifies model blobs against the pinned revision. TinyASR uses Apache 2.0 and Silero VAD uses MIT. See assets/licenses.

The device recognizer remains available on supported platforms. TinyASR is Android-specific. See [Palm Store preparation and data handling](docs/palm-store.md).

## Run and verify

Validated with Flutter 3.47.7 / Dart 3.13.5; the resolved dependencies require Flutter 3.44+ / Dart 3.12+. Use JDK 17 for Android. Android requires API 24+; the optional Android system offline recognizer requires Android 12/API 31+ with an available on-device recognizer and the selected language pack. iOS/macOS require their normal Flutter/Xcode toolchains.

```sh
flutter pub get
flutter run
flutter analyze
flutter test
flutter build web --release
flutter build apk --debug --target-platform android-arm64
```

For browser speech, use HTTPS or localhost and a supported browser. Linux can display the UI but does not provide the speech engine. Windows speech support is supplied by the upstream package and requires device verification.

Render review previews at 320, 390, 768, and 1504 logical-pixel widths:

```sh
flutter test --dart-define=CAPTURE_PREVIEWS=true
```

Previews are written to `artifacts/previews/` (ignored by Git). To regenerate the brand PNG and native icons:

```sh
flutter test tool/generate_brand.dart
dart run flutter_launcher_icons
```

The icon generator currently changes `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` in the iOS project incorrectly; retain `YES` for that boolean Xcode setting after regeneration.

## Speech modes

**Device service** uses `speech_to_text` 7.5 and the OS/browser recognizer. It avoids downloading bundled inference models. The provider may process audio online, and Urdu availability varies by device.

**Offline only (system service)** requests local recognition and refuses to start if the platform cannot enforce it. Android has an additional native capability check to prevent the package's default-recognizer fallback. Apple platforms use the package's required-on-device recognition. Browser offline mode is disabled. A setting does not install an Urdu model: an unsupported/missing language pack produces an explanation instead of silently switching to English or online processing.

The OS can end listening after silence or a session limit. Your note is preserved and the microphone can be tapped to continue; this is not an always-on recognizer. Audio is not recorded or saved by ListenCare. Drafts and saved text use device-local app storage, not a server or backup service.

## Android microphone setup

Only platform-service dictation needs an installed and enabled Android `RecognitionService`. A plain AOSP emulator can have microphone permission but no speech provider. The app now checks for this before capture and explains the problem rather than showing a running timer.

Use a Google Play emulator image with an enabled speech provider, or a physical phone with speech recognition configured. Check microphone permission for both ListenCare and the provider (for example, the Google app), allow host microphone input in emulator Extended Controls, and verify recognition in the provider itself. Device-service mode may also need internet. These requirements come from the [speech plugin's Android troubleshooting guide](https://github.com/csdcorp/speech_to_text/blob/main/speech_to_text/README.md#not-working-on-an-android-emulator).

After native Android changes, stop the current Flutter run and launch again; hot reload does not replace the platform channel code.

## Architecture and specification workflow

```text
lib/
  app.dart, main.dart           composition and dependency injection
  screens/                     single notepad shell, notes library, settings sheet
  features/
    captions/
      domain/                  speech contract and pure transcript buffer
      application/             capture lifecycle and application actions
      data/                    platform speech adapter
      presentation/            live-caption panel
    library/
      domain/                  conversation, local-store contract, saved state
      data/                    versioned preferences adapter
      presentation/            activity, search, conversation tiles
  theme/, widgets/             visual tokens and reusable vector/UI components
```

Presentation talks to `CaptionController`; speech/storage implementations are injected through interfaces. There is one recognizer, no speech plugin inside screen state, and no permanently closed static stream.

The Android TinyCapture worker and android/tinyasr/bridge.c are separate from the platform speech adapter. The older architecture decisions and verification report describe the pre-3.0 implementation. Legacy files under assets/images/build and the old Vosk archives are excluded from the app.
