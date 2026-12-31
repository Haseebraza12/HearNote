import 'package:flutter/material.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 126});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'ListenCare',
    child: CustomPaint(
      size: Size(size, size * 102 / 132),
      painter: VoiceNote(),
    ),
  );
}

class VoiceNote extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 132, size.height / 102);
    final paint = Paint()..isAntiAlias = true;
    void bubble(Path path, List<Color> colors) {
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(path.getBounds());
      c.drawPath(path, paint);
    }

    final white = Paint()
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    final speech = Path()
      ..moveTo(32, 5)
      ..lineTo(57, 5)
      ..cubicTo(77, 5, 89, 17, 89, 36)
      ..cubicTo(89, 55, 75, 68, 56, 68)
      ..lineTo(36, 68)
      ..lineTo(16, 80)
      ..quadraticBezierTo(11, 83, 12, 77)
      ..lineTo(15, 61)
      ..cubicTo(-8, 45, 0, 5, 32, 5)
      ..close();
    bubble(speech, [
      const Color(0xff21cafa),
      const Color(0xff1674ff),
      const Color(0xff3446e3),
    ]);
    final note = Path()
      ..moveTo(84, 35)
      ..lineTo(103, 35)
      ..cubicTo(119, 35, 130, 46, 130, 62)
      ..quadraticBezierTo(130, 76, 118, 84)
      ..lineTo(120, 96)
      ..quadraticBezierTo(121, 101, 116, 98)
      ..lineTo(100, 89)
      ..lineTo(84, 89)
      ..cubicTo(48, 89, 48, 35, 84, 35)
      ..close();
    bubble(note, [
      const Color(0xff6752f6),
      const Color(0xff9354f5),
      const Color(0xffe574b7),
    ]);
    c.drawPath(
      Path.combine(PathOperation.intersect, speech, note),
      Paint()..color = const Color(0xff4633d7),
    );
    int i = 0;
    for (final h in [8, 22, 37, 16, 27, 9]) {
      final x = 16.5 + 7.2 * i++;
      c.drawLine(Offset(x, 36 - h / 2), Offset(x, 36 + h / 2), white);
    }
    for (final (y, x) in [(54.0, 111.0), (63.0, 111.0), (72.0, 98.0)]) {
      c.drawLine(Offset(76, y), Offset(x, y), white);
    }
  }

  @override
  bool shouldRepaint(VoiceNote old) => false;
}
