# ListenCare 3.0 Android handoff

## Listing draft

**ListenCare – Speech to Text**

Type or speak in one note. Show your words in large, high-contrast text.

ListenCare helps people share a conversation face to face. Tap the microphone to dictate or the voice icon to start live reading. Tap X to keep the words and return to typing. Open Reading view to enlarge the note and switch between light and dark backgrounds. Save conversations on your phone and find them again by searching.

Built-in offline dictation supports English, Urdu, Hindi, Marathi, Russian and Ukrainian. Select the spoken language before speaking. Pause to change languages in the same note. ListenCare transcribes speech and does not translate it. Review important details because recognition can make mistakes.

## Data and permissions for publisher review

The microphone is used for dictation after permission is granted. Typing does not require it. TinyASR runs locally with the included speech models. ListenCare does not retain recordings. The optional Device service may send audio to the user's selected provider and is subject to that provider's practices. Offline only uses a compatible platform recognizer and language pack.

The app stores drafts, saved notes, submitted searches and preferences locally in app storage. There is no ListenCare account, analytics service or advertising SDK. Copying text sends it to the system clipboard. Deleting a saved copy leaves any open draft in place. To remove that draft, start a new note and discard the draft. Clearing app storage removes all these local records. Android backup is disabled. The app provides no separate encryption or cloud recovery.

## Before publishing

- Confirm the proposed application ID `app.listencare.notes` against the publisher account. This is a new Android identity. It cannot upgrade the development package `com.example.listencare` or read its notes. Version 3.0.0 uses version code 4.
- Supply the publisher's support contact and public privacy notice. Verify current Palm Store submission requirements, accepted formats, images, territories and category in the publisher console. Public app-specific criteria were unavailable during preparation.
- Verify the ARM64 APK on target phones with airplane mode, normal conversational Urdu and English, accents, real microphone interruptions, low storage, TalkBack and very large text. The emulator test confirms microphone startup for both packs. Synthetic Urdu speech produced a recognition error.
- Keep the publisher's signing key outside the repository. Set storeFile (absolute path), storePassword, keyAlias and keyPassword in the ignored android/key.properties. Build with `flutter build apk --release --target-platform android-arm64` and verify the certificate with `apksigner verify --verbose --print-certs`. Without the file, release output is unsigned. Preview builds have a separate package and test signature.
- The screenshot task uses illustrative notes and simulated speech events. User installations start empty. Run `flutter test --dart-define=CAPTURE_PREVIEWS=true test/widget_test.dart` to refresh PNGs under artifacts/previews.
