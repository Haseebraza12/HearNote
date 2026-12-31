<p align="center">
  <img src="assets/brand/hearnote.png" alt="Two speech bubbles containing a sound wave and text" width="108">
</p>

<h1 align="center">HearNote</h1>

<p align="center">Type or speak in one note. Show it in large, easy-to-read text.</p>

<p align="center">
  <a href="https://github.com/Haseebraza12/HearNote/actions/workflows/flutter.yml"><img src="https://github.com/Haseebraza12/HearNote/actions/workflows/flutter.yml/badge.svg" alt="Flutter checks"></a>
  <a href="#getting-started">Getting started</a> ·
  <a href="#offline-speech-on-android">Offline speech</a> ·
  <a href="docs/speech-checks.md">Test results</a>
</p>

HearNote helps deaf and hard-of-hearing people follow face-to-face conversations. Speak a sentence, pause to correct a name or type a reply, then turn the screen toward the person reading. Everything stays in the same note.

<p align="center">
  <img src="docs/screenshots/home.png" width="30%" alt="HearNote home with typing and microphone controls">
  <img src="docs/screenshots/speaking.png" width="30%" alt="Urdu dictation in a note with a blue glow under the text">
  <img src="docs/screenshots/contrast.png" width="30%" alt="Large Urdu text on a black background in Reading view">
</p>

*Screenshots use sample notes and simulated speech activity.*

## Using HearNote

1. **Type or dictate.** Tap the note to type or the microphone to speak. The listening label stays visible during silence. A blue glow follows detected speech.
2. **Change languages.** Tap the language above the note. For an Urdu and English conversation, choose **Urdu + English** and pause for about two seconds between languages.
3. **Check the words.** Tap **X** to stop and keep the text. Tap **Review** to check highlighted words. You can always edit the note yourself.
4. **Show the note.** Open **Reading view** to enlarge text or invert colors. The voice shortcut starts listening directly in this view.
5. **Save a conversation.** Use the note menu to save. Open **Saved notes** to search, reopen or delete a conversation. The current draft also saves automatically.

Settings include font previews, adjustable text size and a microphone animation switch. HearNote respects the system reduced-motion preference. Urdu and Arabic support right-to-left reading.

## Offline speech on Android

All three recognizers are included in the Android APK. Only the selected engine loads at a time. Choose one under **Settings → Dictation**.

| Engine | Languages included | When words appear |
| --- | --- | --- |
| [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) INT4, default | English, Urdu, Hindi, Marathi, Russian and Ukrainian | Live, with revisions as you speak |
| [Whisper Tiny](https://huggingface.co/ggerganov/whisper.cpp) Q5_1 | The same six plus Arabic, Spanish, Italian and Portuguese | After a pause or up to ten seconds of speech |
| [Vosk Small](https://alphacephei.com/vosk/models) US 0.15 | English | Live, with word-level confidence estimates |

TinyASR can detect a language for each spoken turn. It can miss short phrases and switches within a sentence. For a conversation in one language, select it directly. Optional Arabic and Spanish/Italian/Portuguese packs are available for TinyASR.

Under **Settings → Offline speech**, choose a microphone, adjust gain, enable supported noise suppression, set a silence timeout or turn on battery saver. Enter names and common words to guide TinyASR and Whisper. Optional suggestions use the vocabulary you enter. You decide which edits to accept.

**Accuracy varies.** Check names, numbers and important details even when nothing is highlighted. Early synthetic tests produced Urdu errors, incomplete Hindi and Marathi text, and no words on the Russian and Ukrainian samples. See [speech checks and limitations](docs/speech-checks.md) for results and physical-device tests still needed.

## Privacy and storage

- Typing works without microphone permission. The built-in Android engines process audio locally. HearNote does not save recordings.
- **Device service** is optional. Its provider may process speech online. **Offline only** requires a compatible system recognizer and installed language pack.
- Notes, searches, drafts, vocabulary and settings live in app storage. Android backup is disabled. Copy important notes before clearing app storage, uninstalling or changing the application ID.
- The ARM64 APK is about 175 MB. Using all engines can add about 191 MB of cached models. HearNote verifies model files with SHA-256 and restores damaged built-in files from the APK. Clearing the model cache leaves notes intact.
- Optional packs download from [the pinned TinyASR model directory](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84/models) on request. GitHub receives the file request and network metadata. No audio or notes accompany the request.

## Getting started

Use Flutter 3.44 or later with Dart 3.12 or later. Android builds also require JDK 17 and the Android SDK. The primary target is Android 7.0 or later on ARM64. Debug builds also support x86-64 emulators.

```sh
git clone https://github.com/Haseebraza12/HearNote.git
cd HearNote
flutter pub get
flutter devices
flutter run
```

The repository includes Android native libraries and model assets. A normal Flutter build does not require Rust or a manual model download. Other platforms use available system speech services. Browser dictation requires a supported browser and a secure context.

### Build an Android preview

```sh
ORG_GRADLE_PROJECT_hearNotePreview=true flutter build apk --release --target-platform android-arm64
```

This produces a development-signed preview at `build/app/outputs/flutter-apk/app-release.apk` with ID `app.hearnote.notes.preview`. The store package uses `app.hearnote.notes`. See [Android signing and Palm Store preparation](docs/palm-store.md) before distributing a build.

### Verify changes

```sh
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
flutter build web --release
flutter test --dart-define=CAPTURE_PREVIEWS=true test/widget_test.dart
```

The last command renders previews under `artifacts/previews/`. For native recognition tests, benchmarks and hardware checks, follow [the speech test guide](docs/speech-checks.md).

### Rebuild the native engines

On Linux, install Android NDK 28.2.13676358, CMake, Ninja and Rust with the Android targets. Run these commands from the project root.

```sh
rustup target add aarch64-linux-android x86_64-linux-android
tool/build_tinyasr.sh
tool/build_whisper.sh
tool/build_vosk.sh
```

The scripts pin upstream versions. TinyASR patches expose token scores and Silero speech activity. The [Whisper model](https://huggingface.co/ggerganov/whisper.cpp/blob/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-tiny-q5_1.bin) runs through [whisper.cpp](https://github.com/ggml-org/whisper.cpp). Third-party notices are in [assets/licenses](assets/licenses) and **Settings → Open-source licenses**.

## Contributing

Include the device, Android version, language, engine and steps to reproduce a problem. Use fictional names and sample notes in screenshots. Keep private conversations and recordings out of public issues.
