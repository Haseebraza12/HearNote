import 'dart:math';
import 'package:flutter/material.dart';

/// The moving light indicates confirmed capture, not microphone volume.
class SpeechSurface extends StatefulWidget {
  const SpeechSurface({
    super.key,
    required this.listening,
    required this.animationsEnabled,
    required this.child,
  });
  final bool listening;
  final bool animationsEnabled;
  final Widget child;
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SpeechSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.listening != oldWidget.listening ||
        widget.animationsEnabled != oldWidget.animationsEnabled) {
      _sync();
    }
  }

  void _sync() {
    if (!widget.animationsEnabled || MediaQuery.disableAnimationsOf(context)) {
      _phase.stop();
      _strength.value = widget.listening ? 1 : 0;
    } else if (widget.listening) {
      _strength.forward();
      if (!_phase.isAnimating) _phase.repeat();
    } else {
      _phase.stop();
      _strength.reverse();
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    _strength.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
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
      Align(
        alignment: Alignment.bottomCenter,
        child: RepaintBoundary(
          child: SizedBox(
            height: 82,
            width: double.infinity,
            child: CustomPaint(
              key: const ValueKey('listening-glow'),
              painter: ListeningGlow(_phase, _strength),
            ),
          ),
        ),
      ),
      widget.child,
    ],
  );
}

class ListeningGlow extends CustomPainter {
  ListeningGlow(this.phase, this.strength)
    : super(repaint: Listenable.merge([phase, strength]));
  final Animation<double> phase;
  final Animation<double> strength;

  @override
  void paint(Canvas canvas, Size size) {
    final k = Curves.easeInOut.transform(strength.value);
    if (k == 0) return;
    final rect = Offset.zero & size;
    final radius = Radius.circular(size.height / 2);
    final shape = RRect.fromRectAndRadius(rect, radius);
    final brush = Paint();
    canvas.save();
    canvas.drawRRect(
      shape,
      brush
        ..color = const Color(0xff3785ff).withValues(alpha: .45 * k)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 17),
    );
    canvas.restore();
    canvas.save();
    canvas.clipRRect(shape);
    brush.maskFilter = null;
    brush.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0x00ffffff),
        const Color(0xffb8d3ff).withValues(alpha: k * .7),
        const Color(0xff4087ff).withValues(alpha: k * .9),
        const Color(0xff53caff).withValues(alpha: k * .86),
      ],
      stops: const [.22, .62, .86, 1],
    ).createShader(rect);
    canvas.drawRect(rect, brush);
    brush.shader = null;
    const colors = [
      Color(0xff443df5),
      Color(0xff1d6bff),
      Color(0xff49e0ff),
      Color(0xff3065ff),
      Color(0xff6ce6ff),
    ];
    final angle = phase.value * 2 * pi;
    for (int i = 0; i < colors.length; i++) {
      final x = size.width * (.5 + .5 * sin(angle + i * 1.3));
      final y = size.height - 4 + 9 * sin(i * 2.3 + angle * 2);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: size.width * .36,
          height: 30,
        ),
        brush
          ..color = colors[i].withValues(alpha: .72 * k)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ListeningGlow old) =>
      phase != old.phase || strength != old.strength;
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
