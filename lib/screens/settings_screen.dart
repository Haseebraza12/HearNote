import '../widgets/choice_field.dart';
import 'offline_screen.dart';
import '../widgets/backdrop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../features/captions/application/caption_controller.dart';
import '../features/captions/domain/speech_engine.dart';
import '../features/captions/domain/note_preferences.dart';
import '../theme/palette.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});
  final CaptionController controller;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double? _previewSize;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = widget.controller;
      final enabled = c.state == CaptureState.idle && !c.isBusy;
      Widget group(List<Widget> children) => Container(
        padding: const EdgeInsets.all(18),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
      return NoteBackdrop(
        soft: true,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
            leading: IconButton(
              tooltip: 'Close settings',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          backgroundColor: Colors.transparent,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  group([
                    Text(
                      'Reading & text',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    ChoiceField<NoteFont>(
                      key: const ValueKey('note-font-setting'),
                      label: 'Font',
                      value: c.noteFont,
                      options: {for (final f in NoteFont.values) f: f.label},
                      preview: (font) => Text(
                        font == NoteFont.naskh
                            ? 'آپ کیسے ہیں؟'
                            : 'How are you today?',
                        style: TextStyle(
                          fontFamily: font.family,
                          fontSize: 20,
                          height: 1.6,
                          color: Palette.ink,
                        ),
                      ),
                      onChanged: enabled
                          ? (font) => c.updateSettings(noteFont: font)
                          : null,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(child: Text('Text size')),
                        Text('${(_previewSize ?? c.captionSize).round()} px'),
                      ],
                    ),
                    Slider(
                      value: _previewSize ?? c.captionSize,
                      min: 18,
                      max: 48,
                      divisions: 15,
                      label: '${(_previewSize ?? c.captionSize).round()} px',
                      onChanged: enabled
                          ? (value) => setState(() => _previewSize = value)
                          : null,
                      onChangeEnd: enabled
                          ? (value) async {
                              await c.updateSettings(captionSize: value);
                              if (mounted) setState(() => _previewSize = null);
                            }
                          : null,
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Palette.composer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        c.language == CaptionLanguage.urdu
                            ? 'آپ کا نوٹ، آپ کے الفاظ۔'
                            : 'Your note, your words.',
                        textDirection: c.language.rtl
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          inherit: false,
                          fontSize: _previewSize ?? c.captionSize,
                          fontFamily: c.noteFont.family,
                          fontFamilyFallback: const [
                            'NotoNaskhArabic',
                            'NotoSansDevanagari',
                            'Inter',
                          ],
                          height: 1.6,
                          color: Palette.ink,
                        ),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Microphone animation'),
                      subtitle: const Text(
                        'Show a blue glow when speech is detected. Reduced motion keeps the glow still.',
                      ),
                      value: c.animationsEnabled,
                      onChanged: enabled
                          ? (value) =>
                                c.updateSettings(animationsEnabled: value)
                          : null,
                    ),
                  ]),
                  group([
                    Text(
                      'Dictation',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final lang in CaptionLanguage.values)
                          ChoiceChip(
                            label: Text(lang.label),
                            selected:
                                lang == c.language &&
                                (c.mode != RecognitionMode.tiny ||
                                    c.speech.detection == 'manual'),
                            onSelected: enabled
                                ? (_) => c.updateSettings(language: lang)
                                : null,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.mode == RecognitionMode.tiny
                          ? '${c.languageLabel} · Arabic, Spanish, Italian and Portuguese need optional TinyASR packs. Pick a language to turn off auto detection.'
                          : c.mode == RecognitionMode.vosk
                          ? 'Choosing a different language switches to TinyASR.'
                          : 'Pause to change languages in the same note. Existing text stays as written.',
                    ),
                    const SizedBox(height: 16),
                    for (final mode in RecognitionMode.values)
                      if (!mode.bundled || c.tinyEngine != null)
                        ListTile(
                          selected: mode == c.mode,
                          contentPadding: EdgeInsets.zero,
                          title: Text(mode.label),
                          subtitle: Text(
                            mode == RecognitionMode.whisper
                                ? 'Built in. Multilingual captions appear after each pause.'
                                : mode == RecognitionMode.vosk
                                ? 'Built in. English streaming only. Select English first.'
                                : mode == RecognitionMode.tiny
                                ? 'Built in. Speech stays on this device, even without internet.'
                                : mode == RecognitionMode.device
                                ? 'Your provider may send audio online.'
                                : kIsWeb
                                ? 'Unavailable in browsers.'
                                : 'Requires an on-device recognizer and installed language pack.',
                          ),
                          leading: Icon(
                            c.mode == mode
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: Palette.action,
                          ),
                          onTap:
                              enabled &&
                                  (mode != RecognitionMode.vosk ||
                                      c.language == CaptionLanguage.english) &&
                                  (!kIsWeb || mode != RecognitionMode.offline)
                              ? () => c.updateSettings(mode: mode)
                              : null,
                        ),
                    if (c.tinyEngine != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.tune_rounded),
                        title: const Text('Offline speech'),
                        subtitle: const Text(
                          'Language detection, names, microphone, review and model storage',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: enabled
                            ? () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => OfflineScreen(controller: c),
                                ),
                              )
                            : null,
                      ),
                    if (c.canOpenSpeechSettings)
                      TextButton.icon(
                        onPressed: c.openSpeechSettings,
                        icon: const Icon(Icons.settings_voice_outlined),
                        label: const Text('Device speech settings'),
                      ),
                    if (c.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          c.error!,
                          style: const TextStyle(color: Palette.action),
                        ),
                      ),
                  ]),
                  group([
                    Text(
                      'Privacy & storage',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'HearNote keeps notes, drafts and searches on this device. All three built-in engines process speech locally. HearNote does not save recordings. The device speech service may process audio online.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: Palette.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'HearNote 3.0',
                      style: TextStyle(fontSize: 12, color: Palette.muted),
                    ),
                    TextButton(
                      onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'HearNote',
                        applicationVersion: '3.0',
                      ),
                      child: const Text('Open-source licenses'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
