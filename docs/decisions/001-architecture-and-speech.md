# ADR 001 — Feature boundaries and lightweight speech

Accepted: 2026-10-12

## Context
The 2024 UI owned a speech recognizer and appended cumulative interim results. A second unused static service closed a broadcast stream permanently on stop. Settings were placeholders. Unused 76 MB model archives included Indian English mislabeled as Urdu. The README contained screenshots, not requirements.

## Decision
Use a small feature-based architecture with Flutter's built-in ChangeNotifier/ListenableBuilder, constructor injection, a pure transcript buffer, an application controller, platform speech adapter, and local-store interface. No extra state-management package or heavyweight architecture framework is needed for this app.

Dependency direction: presentation → application → domain. Data adapters implement injected interfaces. A single app-owned recognizer handles speech. Versioned specs define observable requirements; regression tests verify the important failure cases. Changes to behavior update the spec and tests in the same change.

Android uses [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) exclusively. TinyLID and Silero provide language detection and voice activity. No online speech fallback is allowed. On upgrade, retired recognizer settings resolve to TinyASR and the app clears the retired caches. Other platforms use [speech_to_text](https://pub.dev/packages/speech_to_text) where available.
