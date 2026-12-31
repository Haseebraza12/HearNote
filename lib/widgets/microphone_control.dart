import 'dart:math';
import 'package:flutter/material.dart';

/// The meter is independent of transcription latency and microphone state.
class SpeechSurface extends StatefulWidget {
  const SpeechSurface({
    super.key,
    required this.listening,
    required this.animationsEnabled,
    required this.child,
    this.level,
    this.reader = false,
    this.dark = false,
  });
  final bool listening;
  final bool animationsEnabled;
  final Widget child;
  final ValueNotifier<double>? level;
  final bool reader, dark;
  @override
  State<SpeechSurface> createState() => _SpeechSurfaceState();
}

class _SpeechSurfaceState extends State<SpeechSurface>
    with TickerProviderStateMixin {
  late final _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  late final _strength = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 240),
  );

  @override
  void initState() {
    super.initState();
    widget.level?.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SpeechSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.level != widget.level) {
      oldWidget.level?.removeListener(_sync);
      widget.level?.addListener(_sync);
    }
    _sync();
  }

  void _sync() {
    final level = widget.listening && widget.animationsEnabled
        ? widget.level?.value ?? 0.0
        : 0.0;
    if (MediaQuery.disableAnimationsOf(context) || !widget.animationsEnabled) {
      _phase.stop();
      _strength.value = level > 0 ? .78 : 0;
      return;
    }
    if (level > 0) {
      if (!_phase.isAnimating) _phase.repeat();
    } else {
      _phase.stop();
    }
    _strength.animateTo(
      level,
      curve: Curves.easeOut,
      duration: Duration(milliseconds: level > 0 ? 125 : 230),
    );
  }

  @override
  void dispose() {
    widget.level?.removeListener(_sync);
    _phase.dispose();
    _strength.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (!widget.reader)
        const DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.all(Radius.circular(41)),
            boxShadow: [
              BoxShadow(
                color: Color(0x26365583),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
        ),
      RepaintBoundary(
        child: CustomPaint(
          key: ValueKey(widget.reader ? 'reader-glow' : 'listening-glow'),
          painter: ListeningGlow(
            _phase,
            _strength,
            reader: widget.reader,
            dark: widget.dark,
          ),
        ),
      ),
      widget.child,
    ],
  );
}

class ListeningGlow extends CustomPainter {
  ListeningGlow(
    this.phase,
    this.strength, {
    this.reader = false,
    this.dark = false,
  }) : super(repaint: Listenable.merge([phase, strength]));
  final Animation<double> phase;
  final Animation<double> strength;
  final bool reader, dark;

  @override
  void paint(Canvas canvas, Size size) {
    final k = strength.value;
    if (k == 0 || size.isEmpty) return;
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(reader ? 0 : 41),
    );
    final height = min(size.height, max(82.0, size.height * .52));
    final band = Rect.fromLTWH(0, size.height - height, size.width, height);
    final angle = phase.value * 2 * pi;
    final brush = Paint();
    canvas.save();
    canvas.clipRRect(shape);
    final base = dark ? const Color(0xff16449c) : const Color(0xff599fff);
    brush.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        for (final alpha in [0.0, .09, .22, .45, .66])
          base.withValues(alpha: alpha * k),
      ],
      stops: const [0, .32, .65, .88, 1],
    ).createShader(band);
    canvas.drawRect(band, brush);
    // Translucent washes leave the upper reading area undisturbed.
    for (var i = 0; i < 3; i++) {
      final theta = angle + 2 * pi * i / 3;
      final color = dark
          ? const [Color(0xff006a91), Color(0xff41349c), Color(0xff1951b3)][i]
          : const [Color(0xff38d9ff), Color(0xff8274ff), Color(0xff3182ff)][i];
      final center = Offset(
        size.width * (.5 + .47 * sin(theta)),
        size.height - height * (.1 + .09 * cos(theta)),
      );
      final region = Rect.fromCenter(
        center: center,
        width: size.width * 1.45,
        height: height * 1.55,
      );
      canvas.save();
      canvas.translate(region.left, region.top);
      canvas.scale(region.width, region.height);
      const unit = Rect.fromLTWH(0, 0, 1, 1);
      brush.shader = RadialGradient(
        colors: [
          color.withValues(alpha: k * .43),
          color.withValues(alpha: 0),
        ],
      ).createShader(unit);
      canvas.drawRect(unit, brush);
      canvas.restore();
    }
    // Keep the more saturated moving edge below the transcript.
    final edge = Rect.fromLTWH(0, size.height - 54, size.width, 54);
    brush.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        base.withValues(alpha: 0),
        base.withValues(alpha: .38 * k),
      ],
    ).createShader(edge);
    canvas.drawRect(edge, brush);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ListeningGlow old) =>
      phase != old.phase ||
      strength != old.strength ||
      dark != old.dark ||
      reader != old.reader;
}

class MicrophoneControl extends StatelessWidget {
  const MicrophoneControl({
    super.key,
    required this.listening,
    required this.connecting,
    required this.animationsEnabled,
    required this.onPressed,
    required this.onLive,
  });
  final bool listening, connecting, animationsEnabled;
  final VoidCallback? onPressed;
  final VoidCallback onLive;

  @override
  Widget build(BuildContext context) {
    final active = listening || connecting;
    final motion =
        animationsEnabled && !MediaQuery.disableAnimationsOf(context);
    return Material(
      color: Colors.transparent,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: listening ? 'Pause listening' : 'Start listening',
            onPressed: connecting ? null : onPressed,
            icon: const CustomPaint(
              size: Size.square(26),
              painter: _VoiceIcon(false),
            ),
          ),
          IconButton(
            tooltip: connecting
                ? 'Cancel microphone startup'
                : listening
                ? 'Stop listening'
                : 'Start live reading',
            onPressed: active
                ? onPressed
                : onPressed == null
                ? null
                : onLive,
            padding: EdgeInsets.zero,
            icon: AnimatedSwitcher(
              duration: motion
                  ? const Duration(milliseconds: 180)
                  : Duration.zero,
              child: active
                  ? const Icon(
                      Icons.close_rounded,
                      size: 30,
                      color: Colors.black,
                    )
                  : const CircleAvatar(
                      radius: 22,
                      backgroundColor: Color(0xffddf2ff),
                      child: CustomPaint(
                        size: Size.square(26),
                        painter: _VoiceIcon(true),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoiceIcon extends CustomPainter {
  const _VoiceIcon(this.live);
  final bool live;
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..color = const Color(0xff12191f)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (live) {
      c.drawPath(
        Path()
          ..moveTo(-5, -10)
          ..lineTo(-1, -6)
          ..lineTo(-6, -1)
          ..lineTo(-3, 1)
          ..lineTo(-6, 3)
          ..quadraticBezierTo(-5, 11, -12, 9),
        p,
      );
      for (final d in [4.5, 9.0]) {
        c.drawArc(
          Rect.fromCircle(center: const Offset(1, 0), radius: d),
          -.87,
          1.74,
          false,
          p,
        );
      }
    } else {
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3.8, -11, 7.6, 14),
          const Radius.circular(4),
        ),
        p,
      );
      c.drawArc(const Rect.fromLTWH(-8, -9, 16, 16), 0, pi, false, p);
      c.drawLine(const Offset(0, 7), const Offset(0, 11), p);
    }
  }

  @override
  bool shouldRepaint(_VoiceIcon old) => live != old.live;
}
