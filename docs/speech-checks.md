# HearNote speech checks

## Android emulator

API 34, x86-64 debug build. The Android instrumentation test clears the model cache on a development install and sends 16 kHz synthetic PCM directly to the same Kotlin and JNI decoders used during capture. The final run used airplane mode with Wi-Fi disabled. No microphone audio was used in those accuracy checks. The clips live in androidTest and are excluded from release. A separate microphone startup check confirmed that the pill remained white in silence while the Android recording indicator and the app's listening label stayed visible.

The three recognizers initialized from bundled assets. A deliberately truncated English TinyASR cache file was restored. The Silero meter detected voice in 16 out of 40 frames in the English fixture with 2× gain and returned to zero by the end. A separate connected test installed, verified and removed both optional packs. The six-language detector picked English on one English sample. The paired detector picked Urdu followed by English across a pause.

| Test | Reference | Recognized | Word error rate |
| --- | --- | --- | --- |
| TinyASR | Hello how are you today | Hello, how are you today? | 0% |
| Vosk Small | Hello how are you today | hello how are you today | 0% |
| Whisper Tiny | Hello how are you today | Hello hell are you today? | 20% |
| TinyASR paired mode | السلام علیکم، آپ کیسے ہیں؟ | السلام علیکم، آپ کے دیے ہیں۔ | 40% |

These are single-phrase checks, with punctuation and case ignored. The English fixture used Flite SLT and the others used eSpeak NG. Short synthetic Hindi returned no words. A longer Hindi sample returned only the first word. Marathi produced an incomplete phrase. Russian and Ukrainian models loaded but returned no words on these synthetic clips. These results do not establish real-world accuracy. Do not advertise verified accuracy for any language. Check names, numbers and other important details manually. TinyASR uses a last-token estimate, Vosk uses its word score, and Whisper uses mean token confidence for each phrase. Errors may be unmarked.

## Host endurance results

| TinyASR host run | Audio | Returned phrases | Elapsed | Peak RSS |
|---|---|---|---|---|
| Standard beam | 60 minutes | 900 of 900 | 12:01.54 | 70.9 MiB |
| Greedy beam | 60 minutes | 900 of 900 | 7:38.03 | 71.2 MiB |

Each run repeats one four-second English clip 900 times and checks all committed text. Both completed without a crash or missing phrase. Timing includes other build activity on this workstation. These results do not measure phone battery life, continuous speech without pauses or general accuracy.

## Reproduce

Use a disposable test emulator. Install the debug APK and test APK built against the same sources. The test temporarily damages the emulator's cached TinyASR file to check restoration. Use the optional downloads flag only with connectivity.

```sh
flutter build apk --debug --target-platform android-x64
(cd android && ./gradlew :app:assembleDebugAndroidTest -Ptarget-platform=android-x64)
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb install -r build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb shell am instrument -w app.hearnote.notes.preview.test/com.example.hearnote.DecoderCheck
adb shell am instrument -e downloads yes -w app.hearnote.notes.preview.test/com.example.hearnote.DecoderCheck
```

To repeat the host endurance run, use the pinned and patched checkout from tool/build_tinyasr.sh with GCC, Python and FFmpeg. The C harness retains a model across turns, uses 100 ms frames, finishes sessions after 1.2 seconds of quiet and caps sessions at 20 seconds. It exercises the decoder independently of the audio device, app UI and storage. The host uses two worker threads in both runs. The Android battery saver also limits workers to one.

```sh
(cd build/tinyasr && cargo build --lib --release --features c-api)
gcc -Ibuild/tinyasr/include tool/bench.c build/tinyasr/target/release/libtinyasr.a -lm -lpthread -ldl -o build/bench
python3 tool/benchmark.py build/bench android/app/src/androidTest/assets/eng.pcm en "Hello how are you today" --repeat 900 --eco
python3 tool/benchmark.py build/bench android/app/src/androidTest/assets/eng.pcm en "Hello how are you today" --repeat 900
```

## Physical release checks still needed

- Run on a low-memory ARM64 phone for an hour with multiple speakers and ordinary pauses. Measure latency, peak memory, heat, battery consumption and draft restoration after backgrounding.
- Compare consented conversational Urdu, English and mixed phrases, including names, numbers and pauses. Test other languages with native speakers. Include noisy rooms and quiet voices.
- Check phone, wired, USB, Bluetooth SCO and BLE headset inputs on target Android versions. Verify each selected input by speaking near it while keeping the phone away. Disconnect during capture and confirm the app stops with a visible explanation. Android may reject a preferred input. The app checks the actual route and does not force a Bluetooth call connection.
- Confirm noise suppression on supported devices, disabled animations, system reduced motion, TalkBack and high-contrast reading. The system recognizer uses provider-dependent level reports. It may respond to ambient sound or provide no levels.
