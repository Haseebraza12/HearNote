import 'package:flutter/material.dart';
import '../application/caption_controller.dart';
import '../domain/speech_engine.dart';
import '../../../theme/palette.dart';
import '../../../widgets/brand_mark.dart';
import '../../../widgets/design_components.dart';
import '../../../widgets/microphone_control.dart';

class _ReviewEditor extends TextEditingController {
  _ReviewEditor(this.c) : super(text: c.transcript);
  final CaptionController c;
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (c.review.isEmpty || value.composing.isValid || text != c.transcript) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final spans = <TextSpan>[];
    var index = 0;
    for (final item in c.review) {
      if (item.start < index ||
          item.start > text.length ||
          !text.startsWith(item.word, item.start)) {
        continue;
      }
      spans.add(TextSpan(text: text.substring(index, item.start)));
      spans.add(
        TextSpan(
          text: item.word,
          style: const TextStyle(
            backgroundColor: Color(0xffffe8ac),
            decoration: TextDecoration.underline,
            decorationColor: Color(0xff824900),
          ),
        ),
      );
      index = item.start + item.word.length;
    }
    spans.add(TextSpan(text: text.substring(index)));
    return TextSpan(style: style, children: spans);
  }
}

enum NoteAction { save, copy, newNote }

class LiveCaptionPanel extends StatefulWidget {
  const LiveCaptionPanel({
    super.key,
    required this.controller,
    required this.onNotes,
    required this.onSettings,
    required this.onSave,
    required this.onClear,
    required this.onCopy,
  });
  final CaptionController controller;
  final VoidCallback onNotes;
  final VoidCallback onSettings;
  final Future<void> Function() onSave;
  final Future<void> Function() onClear;
  final Future<void> Function(String) onCopy;
  @override
  State<LiveCaptionPanel> createState() => _LiveCaptionPanelState();
}

class _LiveCaptionPanelState extends State<LiveCaptionPanel> {
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final TextEditingController _editor;
  CaptionController get c => widget.controller;
  @override
  void initState() {
    super.initState();
    _editor = _ReviewEditor(c);
  }

  @override
  void didUpdateWidget(covariant LiveCaptionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_editor.text != c.transcript) {
      _editor.value = TextEditingValue(
        text: c.transcript,
        selection: TextSelection.collapsed(offset: c.transcript.length),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    _editor.dispose();
    super.dispose();
  }

  Future<void> _toggleMicrophone() async {
    FocusScope.of(context).unfocus();
    if (c.state == CaptureState.starting || c.isListening) {
      await c.stop();
    } else {
      await c.start();
    }
  }

  Future<void> _errorDetails() async {
    final message = c.error;
    if (message == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Dictation or saving needs attention'),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          if (c.canOpenSpeechSettings)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                c.openSpeechSettings();
              },
              child: const Text('Speech settings'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Keep typing'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (c.draftSaveFailed || message.contains('saved')) {
                c.flushDraft();
              } else {
                c.start();
              }
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  bool get _motion =>
      c.animationsEnabled && !MediaQuery.disableAnimationsOf(context);
  AnimationStyle get _menuMotion => _motion
      ? const AnimationStyle(
          duration: Duration(milliseconds: 100),
          reverseDuration: Duration(milliseconds: 100),
          curve: Curves.easeOut,
        )
      : AnimationStyle.noAnimation;
  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
    child: Row(
      children: [
        PopupMenuButton<NoteAction>(
          icon: const Icon(Icons.menu_rounded, size: 26),
          popUpAnimationStyle: _menuMotion,
          tooltip: 'Note actions',
          onSelected: (action) async {
            switch (action) {
              case NoteAction.save:
                await widget.onSave();
              case NoteAction.copy:
                await widget.onCopy(c.transcript);
              case NoteAction.newNote:
                await widget.onClear();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: NoteAction.save,
              enabled: c.hasDraft && !c.isSaving,
              child: Text(c.editingId == null ? 'Save note' : 'Save changes'),
            ),
            PopupMenuItem(
              value: NoteAction.copy,
              enabled: c.hasDraft,
              child: const Text('Copy text'),
            ),
            PopupMenuItem(
              value: NoteAction.newNote,
              enabled: !c.isSaving,
              child: const Text('New note'),
            ),
          ],
        ),

        const SizedBox(width: 6),
        const Expanded(
          child: Text(
            'HearNote',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 23,
              letterSpacing: -.8,
              fontWeight: FontWeight.w600,
              color: Palette.ink,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Saved notes',
          onPressed: widget.onNotes,
          icon: const Icon(Icons.history_rounded, size: 26),
        ),
        IconButton(
          tooltip: 'Settings',
          onPressed: widget.onSettings,
          icon: const Icon(Icons.tune_rounded, size: 26),
        ),
      ],
    ),
  );

  Future<void> _size() async {
    _focus.unfocus();
    var size = c.captionSize;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Text size',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Text('${size.round()} px'),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Palette.composer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    c.hasDraft
                        ? c.transcript
                        : c.language == CaptionLanguage.urdu
                        ? 'آپ کا نوٹ'
                        : 'Your note, your words.',
                    textDirection: _direction,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _style.copyWith(fontSize: size),
                  ),
                ),
                Slider(
                  value: size,
                  min: 18,
                  max: 48,
                  divisions: 15,
                  onChanged: (v) => refresh(() => size = v),
                ),
                FilledButton(
                  onPressed: () async {
                    await c.updateSettings(captionSize: size);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Apply'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextDirection get _direction => c.rtl ? TextDirection.rtl : TextDirection.ltr;
  TextStyle get _style => TextStyle(
    fontFamily: c.noteFont.family,
    fontFamilyFallback: const [
      'NotoNaskhArabic',
      'NotoSansDevanagari',
      'Inter',
    ],
    color: Palette.ink,
    fontSize: c.captionSize,
    height: 1.5,
  );
  Widget _pill(
    String title,
    IconData icon,
    VoidCallback? action,
    bool compact,
  ) => Tooltip(
    message: title,
    child: TextButton(
      style: TextButton.styleFrom(
        backgroundColor: const Color(0xcdffffff),
        foregroundColor: Palette.ink,
        minimumSize: const Size(50, 50),
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 19),
      ),
      onPressed: action,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21),
          if (!compact) ...[
            const SizedBox(width: 9),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> _review() async {
    _focus.unfocus();
    final item = await showModalBottomSheet<ReviewWord>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Check uncertain speech',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Tap a word or phrase to edit it. These are estimates for the latest dictation.',
          ),
          for (final w in c.review)
            ListTile(
              title: Text(w.word),
              subtitle: Text(
                c.transcript.substring(
                  (w.start - 18).clamp(0, w.start),
                  (w.start + w.word.length + 18).clamp(
                    w.start,
                    c.transcript.length,
                  ),
                ),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => Navigator.pop(context, w),
            ),
        ],
      ),
    );
    if (!mounted || item == null) return;
    var replacement = item.word;
    final suggestion = c.speech.suggestion(item.word);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check wording'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: item.word,
                onChanged: (v) => replacement = v,
                maxLines: null,
              ),
              if (suggestion != null)
                TextButton(
                  onPressed: () => Navigator.pop(context, suggestion),
                  child: Text('Use $suggestion'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, replacement.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (mounted && result != null) c.correct(item, result);
  }

  Widget _tools(bool compact) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _pill(
        'Text size',
        Icons.text_increase_rounded,
        c.state == CaptureState.idle && !c.isBusy ? _size : null,
        compact,
      ),
      const SizedBox(width: 10),
      _pill('Reading view', Icons.open_in_full_rounded, _read, compact),
      if (c.hasDraft) ...[const SizedBox(width: 10), _clear()],
    ],
  );

  Widget _clear() => IconButton(
    key: const ValueKey('clear-notepad'),
    tooltip: 'Clear notepad',
    onPressed: c.hasDraft && !c.isSaving ? widget.onClear : null,
    icon: const Icon(Icons.delete_outline_rounded),
  );

  Future<void> _pickLanguage() async {
    _focus.unfocus();
    final automatic =
        c.mode == RecognitionMode.tiny && c.speech.detection != 'manual';
    final language = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(
                  'Speech language',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (c.mode == RecognitionMode.tiny)
                for (final option in const {
                  'pair': 'Urdu + English',
                  'auto': 'Detect language',
                }.entries)
                  ListTile(
                    leading: const Icon(Icons.translate),
                    title: Text(option.value),
                    subtitle: Text(
                      option.key == 'pair'
                          ? 'Pause when switching languages.'
                          : 'Choose among six built-in languages.',
                    ),
                    selected: c.speech.detection == option.key,
                    trailing: c.speech.detection == option.key
                        ? const Icon(Icons.check_circle_rounded)
                        : null,
                    onTap: () => Navigator.pop(context, option.key),
                  ),
              for (final lang in CaptionLanguage.values)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  subtitle: c.mode == RecognitionMode.tiny && lang.extra
                      ? const Text('Optional pack · Offline speech settings')
                      : c.mode == RecognitionMode.vosk &&
                            lang != CaptionLanguage.english
                      ? const Text('Switch to TinyASR')
                      : null,
                  selected: !automatic && lang == c.language,
                  selectedTileColor: Palette.composer,
                  title: Text(lang.label, style: const TextStyle(fontSize: 19)),
                  trailing: !automatic && lang == c.language
                      ? const Icon(Icons.check_circle_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, lang),
                ),
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Changing languages keeps your note as written.',
                  style: TextStyle(color: Palette.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (language is CaptionLanguage) await c.updateSettings(language: language);
    if (language is String) {
      await c.updateSettings(speech: c.speech.withValue('detection', language));
    }
  }

  Widget _language() => Tooltip(
    message: 'Speech language',
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(32),
      child: InkWell(
        borderRadius: BorderRadius.circular(32),
        onTap: c.state == CaptureState.idle && !c.isBusy ? _pickLanguage : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),

          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.language_rounded, size: 21),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  c.languageLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 21),
            ],
          ),
        ),
      ),
    ),
  );

  void _read({bool start = false}) {
    _focus.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ReadingView(controller: c)),
    );
    if (start) c.start();
  }

  Widget _editorBox() => LayoutBuilder(
    builder: (context, box) {
      final inline = box.maxHeight < 150;
      return SpeechSurface(
        level: c.voiceLevel,
        listening: c.isListening,
        animationsEnabled: c.animationsEnabled,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.only(
                right: inline ? 112 : 0,
                bottom: inline ? 0 : 72,
              ),
              child: TextField(
                key: const ValueKey('note-editor'),
                focusNode: _focus,
                scrollController: _scroll,
                controller: _editor,
                onChanged: c.updateDraft,
                readOnly: c.state != CaptureState.idle || c.isSaving,
                expands: true,
                maxLines: null,
                textAlignVertical: inline
                    ? TextAlignVertical.center
                    : TextAlignVertical.top,
                textDirection: _direction,
                style: _style,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isCollapsed: true,
                  contentPadding: inline
                      ? const EdgeInsets.only(left: 26, right: 4)
                      : const EdgeInsets.fromLTRB(22, 18, 22, 0),
                  hintStyle: TextStyle(
                    fontSize: 21,
                    color: c.isListening
                        ? Palette.ink
                        : const Color(0xff626872),
                    fontWeight: FontWeight.w400,
                  ),
                  hintMaxLines: 1,
                  hintText: c.isListening
                      ? 'Listening…'
                      : c.language == CaptionLanguage.urdu
                      ? 'یہاں لکھیں…'
                      : 'Tap to type…',
                ),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 0,
              height: 82,
              child: MicrophoneControl(
                listening: c.isListening,
                connecting: c.state == CaptureState.starting,
                animationsEnabled: c.animationsEnabled,
                onPressed: c.state == CaptureState.stopping || c.isSaving
                    ? null
                    : _toggleMicrophone,
                onLive: () => _read(start: true),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _welcome() => FittedBox(
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ExcludeSemantics(child: BrandMark()),
        const SizedBox(height: 24),
        Text(
          c.language == CaptionLanguage.urdu
              ? 'آپ کیا کہنا چاہتے ہیں؟'
              : 'What would you\nlike to say?',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 39,
            height: 1.16,
            letterSpacing: -1.55,
            fontWeight: FontWeight.w500,
            color: Palette.ink,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          c.language == CaptionLanguage.urdu
              ? 'لکھیں یا بولیں، ایک ہی نوٹ میں'
              : 'Type or speak in the same note.',
          style: const TextStyle(
            fontSize: 17,
            letterSpacing: -.25,
            color: Palette.muted,
          ),
        ),
      ],
    ),
  );

  Widget _status() => Semantics(
    liveRegion: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          c.isListening
              ? Icons.graphic_eq_rounded
              : c.mode == RecognitionMode.device
              ? Icons.settings_voice_outlined
              : Icons.cloud_off_outlined,
          size: 18,
          color: Palette.muted,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            switch (c.state) {
              CaptureState.starting => 'Preparing… Tap to cancel',
              CaptureState.stopping => 'Finishing…',
              CaptureState.listening => 'Listening · Pause to type',
              CaptureState.idle =>
                c.hasDraft && !c.draftSaved ? 'Saving draft…' : c.mode.label,
            },
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Palette.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (c.isListening)
          ExcludeSemantics(
            child: Text('  ${formatDuration(c.elapsedSeconds)}'),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final welcome =
          !c.hasDraft &&
          c.error == null &&
          MediaQuery.viewInsetsOf(context).bottom == 0 &&
          box.maxHeight > 460;
      final compact =
          box.maxWidth < (c.hasDraft ? 430 : 360) * scale || box.maxWidth < 350;
      final tiny =
          box.maxHeight < 390 && MediaQuery.viewInsetsOf(context).bottom > 0;
      final height = box.maxHeight.clamp(tiny ? 270.0 : 410.0, double.infinity);
      final controls = tiny ? 0.0 : 116.0;
      final space = welcome
          ? (height - 60 - controls - 52 - 82).clamp(0.0, double.infinity)
          : 0.0;
      return SingleChildScrollView(
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              if (!tiny) _header(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: _motion
                        ? const Duration(milliseconds: 400)
                        : Duration.zero,
                    curve: Curves.easeOut,
                    builder: (_, v, child) => Opacity(
                      opacity: v,
                      child: Transform.translate(
                        offset: Offset(0, 8 * (1 - v)),
                        child: child,
                      ),
                    ),
                    child: Column(
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight:
                                (height -
                                        60 -
                                        controls -
                                        52 -
                                        82 -
                                        (c.error == null ? 0 : 60))
                                    .clamp(0.0, double.infinity),
                          ),
                          child: AnimatedContainer(
                            duration: _motion
                                ? const Duration(milliseconds: 200)
                                : Duration.zero,
                            curve: Curves.easeOut,
                            height: space,
                            child: welcome ? Center(child: _welcome()) : null,
                          ),
                        ),
                        if (!tiny)
                          Padding(
                            padding: EdgeInsets.only(bottom: welcome ? 18 : 6),
                            child: _tools(compact),
                          ),
                        if (!tiny)
                          SizedBox(
                            height: 48,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(child: _language()),
                                if (c.review.isNotEmpty &&
                                    c.state == CaptureState.idle)
                                  Flexible(
                                    child: TextButton.icon(
                                      icon: const Icon(
                                        Icons.spellcheck_rounded,
                                      ),
                                      label: Text(
                                        'Review (${c.review.length})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onPressed: c.isBusy ? null : _review,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        if (c.error != null)
                          Material(
                            color: const Color(0xffffebec),
                            borderRadius: BorderRadius.circular(22),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextButton(
                                    onPressed: _errorDetails,
                                    child: Text(
                                      c.draftSaveFailed
                                          ? 'Draft not saved · Help'
                                          : c.error!.startsWith('No speech')
                                          ? 'No speech detected · Help'
                                          : c.error!.contains('permission')
                                          ? 'Microphone access · Help'
                                          : c.error!.contains('saved')
                                          ? 'Saving failed · Help'
                                          : 'Dictation unavailable · Help',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xff982035),
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Dismiss message',
                                  onPressed: c.dismissError,
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: welcome ? 12 : 0,
                            ),
                            child: _editorBox(),
                          ),
                        ),
                        SizedBox(height: tiny ? 36 : 52, child: _status()),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class ReadingView extends StatefulWidget {
  const ReadingView({super.key, required this.controller});
  final CaptionController controller;
  @override
  State<ReadingView> createState() => _ReadingViewState();
}

class _ReadingViewState extends State<ReadingView> {
  late double size = widget.controller.captionSize.clamp(40, 72);
  bool dark = false;
  final scroll = ScrollController();
  String last = '';
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final ink = dark ? Colors.white : Colors.black;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (last != c.transcript) {
          last = c.transcript;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && scroll.hasClients && c.isListening) {
              scroll.jumpTo(scroll.position.maxScrollExtent);
            }
          });
        }
        return Scaffold(
          backgroundColor: dark ? Colors.black : Colors.white,
          body: SpeechSurface(
            reader: true,
            dark: dark,
            level: c.voiceLevel,
            listening: c.isListening,
            animationsEnabled: c.animationsEnabled,
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.all(14),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xff1b2234) : Palette.composer,
                      borderRadius: BorderRadius.circular(40),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          color: ink,
                          tooltip: 'Back to note',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back),
                        ),
                        IconButton(
                          color: ink,
                          tooltip: 'Smaller text',
                          onPressed: size <= 24
                              ? null
                              : () => setState(
                                  () => size = (size - 4).clamp(24, 80),
                                ),
                          icon: const Icon(Icons.text_decrease),
                        ),
                        IconButton(
                          color: ink,
                          tooltip: 'Larger text',
                          onPressed: size >= 80
                              ? null
                              : () => setState(
                                  () => size = (size + 4).clamp(24, 80),
                                ),
                          icon: const Icon(Icons.text_increase),
                        ),
                        IconButton(
                          color: ink,
                          tooltip: 'Invert colors',
                          onPressed: () => setState(() => dark = !dark),
                          icon: const Icon(Icons.contrast),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      controller: scroll,
                      child: ListView(
                        controller: scroll,
                        padding: const EdgeInsets.all(20),
                        children: [
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              c.hasDraft
                                  ? c.transcript
                                  : c.isListening
                                  ? 'Listening…'
                                  : 'Type or speak in your note to show it here.',
                              textDirection: c.rtl
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              style: TextStyle(
                                fontFamily: c.noteFont.family,
                                fontFamilyFallback: const [
                                  'NotoNaskhArabic',
                                  'NotoSansDevanagari',
                                  'Inter',
                                ],
                                color: ink,
                                fontWeight: FontWeight.w600,
                                fontSize: size,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (c.error != null)
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Return to note for help',
                        style: TextStyle(color: ink),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: c.isBusy
                        ? null
                        : c.isListening
                        ? c.stop
                        : c.start,
                    icon: Icon(c.isListening ? Icons.pause : Icons.mic),
                    label: Text(
                      c.isListening
                          ? 'Listening · Pause'
                          : c.isBusy
                          ? 'Please wait…'
                          : 'Tap to speak',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
