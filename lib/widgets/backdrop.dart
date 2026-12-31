import 'package:flutter/material.dart';

class NoteBackdrop extends StatelessWidget {
  const NoteBackdrop({super.key, required this.child, this.soft = false});
  final Widget child;
  final bool soft;
  Widget glow(Color color, double x, double y, double radius) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(x, y),
        radius: radius,
        colors: [color, color.withAlpha(0)],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xfffafaff)),
            glow(const Color(0xffacd4ff), -1.14, -.18, 1.16),
            glow(const Color(0xffd8c1ff), 1.02, .14, 1.06),
            glow(const Color(0xfffdcddc), .70, .55, .87),
            glow(const Color(0xffc0f1f8), -.93, .62, .9),
            glow(const Color(0xcfffffff), .0, -.26, .62),
            if (soft) const ColoredBox(color: Color(0x7affffff)),
          ],
        ),
      ),
      child,
    ],
  );
}
