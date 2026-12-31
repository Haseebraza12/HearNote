import '../widgets/choice_field.dart';
import 'package:flutter/material.dart';
import '../features/captions/application/caption_controller.dart';
import '../features/captions/data/tiny_asr_engine.dart';
import '../features/captions/domain/speech_engine.dart';
import '../widgets/backdrop.dart';

class OfflineScreen extends StatefulWidget {
  const OfflineScreen({super.key, required this.controller});
  final CaptionController controller;
  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  late SpeechOptions options = widget.controller.speech;
  late final hint = TextEditingController(text: options.hint);
  Map<String, int> sizes = {};
  Map<String, String> inputs = {};
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    manage('models');
  }

  @override
  void dispose() {
    hint.dispose();
    super.dispose();
  }

  Future<void> manage(String action, [String? pack]) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      inputs = await TinyAsrEngine.inputs();
      sizes = await TinyAsrEngine.models(action, pack);
    } catch (_) {
      error =
          'Could not update models. Check free space and your connection, then retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void change(String key, Object value) =>
      setState(() => options = options.withValue(key, value));

  Future<void> save() async {
    setState(() => busy = true);
    final saved = await widget.controller.updateSettings(
      speech: options.withValue('hint', hint.text.trim()),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      busy = false;
      error = 'Could not save speech settings.';
    });
  }

  Widget toggle(
    String key,
    String label,
    String description, {
    bool initial = false,
    bool enabled = true,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(description),
    value: options.values[key] ?? initial,
    onChanged: enabled ? (v) => change(key, v) : null,
  );
  Widget group(String title, List<Widget> children) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
  Widget choice<T extends Object>(
    String key,
    String title,
    Map<T, String> labels,
    T initial,
  ) => ChoiceField<T>(
    label: title,
    value: options.values[key] ?? initial,
    options: labels,
    onChanged: (v) => change(key, v),
  );
  String mb(int bytes) => '${(bytes / 1000000).toStringAsFixed(1)} MB';
  Widget pack(String name, String title, String size) {
    final bytes = sizes[name] ?? 0;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(
        bytes > 0
            ? '${mb(bytes)} installed'
            : bytes < 0
            ? 'Damaged · Download again'
            : 'Download · $size',
      ),
      trailing: IconButton(
        tooltip: bytes > 0 ? 'Remove $title' : 'Download $title',
        icon: Icon(bytes > 0 ? Icons.delete_outline : Icons.download_outlined),
        onPressed: busy
            ? null
            : () => manage(bytes > 0 ? 'remove' : 'download', name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final input = options.values['input'] ?? 0;
    final gain = (options.values['gain'] as num? ?? 1).toDouble();
    final noise = inputs['noise'] == 'true';
    return NoteBackdrop(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Offline speech'),
          actions: [
            TextButton(
              onPressed: busy ? null : save,
              child: const Text('Save'),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                group('Spoken language', [
                  choice('detection', 'TinyASR detection', {
                    'manual': 'Selected language',
                    'pair': 'Urdu + English',
                    'auto': 'All six built-in languages',
                  }, 'manual'),
                  const SizedBox(height: 12),
                  const Text(
                    'Pause between languages. Detection needs a few words and can miss short phrases. Picking a language on the note turns detection off.',
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: hint,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 400,
                    decoration: const InputDecoration(
                      labelText: 'Names and common words',
                      hintText: 'Haseeb, ابو, Ayesha',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const Text(
                    'Separate names with commas or new lines. TinyASR and Whisper use these as hints on this phone.',
                  ),
                ]),
                group('Microphone', [
                  choice<int>('input', 'Audio input', {
                    0: 'Automatic',
                    if (input != 0 && !inputs.containsKey('$input'))
                      input: 'Disconnected · choose another',
                    for (final e in inputs.entries)
                      if (e.key != 'noise') int.parse(e.key): e.value,
                  }, 0),
                  TextButton.icon(
                    onPressed: busy ? null : () => manage('models'),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh microphones'),
                  ),
                  Text('Sensitivity · ${(gain * 100).round()}%'),
                  Slider(
                    value: gain,
                    min: .5,
                    max: 3,
                    divisions: 10,
                    label: '${(gain * 100).round()}%',
                    onChanged: (v) => change('gain', v),
                  ),
                  toggle(
                    'noise',
                    'Reduce background noise',
                    noise
                        ? 'Use Android noise suppression where available.'
                        : 'Unavailable on this device.',
                    enabled: noise,
                  ),
                  choice<int>('pause', 'Pause after silence', {
                    0: 'Never',
                    3: '3 seconds',
                    5: '5 seconds',
                    10: '10 seconds',
                    30: '30 seconds',
                  }, 0),
                  toggle(
                    'eco',
                    'Battery saver',
                    'Use fewer threads for TinyASR and Whisper. TinyASR also uses a faster decoding method that may miss words.',
                  ),
                ]),
                group('Reading and review', [
                  toggle(
                    'lines',
                    'Separate sentences',
                    'Start a new line after sentence endings or completed phrases.',
                    initial: true,
                  ),
                  toggle(
                    'highlight',
                    'Highlight uncertain speech',
                    'Review underlined words after pausing. Scores are estimates. Whisper marks whole phrases.',
                    initial: true,
                  ),
                  toggle(
                    'suggest',
                    'Suggest corrections',
                    'Offer similar entries from your vocabulary during review. You choose each change.',
                    enabled: options.highlight,
                  ),
                ]),
                group('Model storage', [
                  const Text(
                    'All three engines are included. Clearing cached files keeps your notes and restores models offline on next use. Storage changes take effect immediately.',
                  ),
                  if (busy) const LinearProgressIndicator(),
                  if (error != null)
                    Semantics(liveRegion: true, child: Text(error!)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cached models'),
                    subtitle: Text(mb(sizes['cache'] ?? 0)),
                    trailing: TextButton(
                      onPressed: busy || (sizes['cache'] ?? 0) == 0
                          ? null
                          : () => manage('clearCache'),
                      child: const Text('Clear'),
                    ),
                  ),
                  const Divider(),
                  const Text(
                    'Optional TinyASR packs download from GitHub. Only model files are requested.',
                  ),
                  pack('ar.tzf', 'Arabic', '31 MB'),
                  pack(
                    'en-es-it-pt.tzf',
                    'Spanish, Italian, Portuguese',
                    '32 MB',
                  ),
                ]),
                FilledButton(
                  onPressed: busy ? null : save,
                  child: const Text('Save speech settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
