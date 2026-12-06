import 'package:flutter/material.dart';

/// CornGuard shield mark, used wherever the app brand is shown.
class CornGuardLogo extends StatelessWidget {
  final double size;

  const CornGuardLogo({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Logo CornGuard',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _CornGuardLogoPainter()),
      ),
    );
  }
}

class _CornGuardLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & Size(s, s);
    final radius = Radius.circular(s * .23);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF38B987), Color(0xFF087451), Color(0xFF064B3A)],
        ).createShader(rect),
    );

    final shield = Path()
      ..moveTo(s * .5, s * .11)
      ..cubicTo(s * .63, s * .16, s * .76, s * .19, s * .85, s * .21)
      ..lineTo(s * .82, s * .55)
      ..cubicTo(s * .80, s * .72, s * .65, s * .85, s * .5, s * .91)
      ..cubicTo(s * .35, s * .85, s * .20, s * .72, s * .18, s * .55)
      ..lineTo(s * .15, s * .21)
      ..cubicTo(s * .25, s * .19, s * .38, s * .16, s * .5, s * .11)
      ..close();

    canvas.drawShadow(shield, const Color(0x99052F24), s * .045, true);
    canvas.drawPath(shield, Paint()..color = const Color(0xFFB9E5D2));
    canvas.drawPath(
      _insetShield(s),
      Paint()..color = const Color(0xFFF8FFF9),
    );
    canvas.drawPath(
      _innerShield(s),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .012
        ..color = const Color(0xFFA8D8BF),
    );

    canvas.save();
    canvas.clipPath(_insetShield(s));
    _paintCorn(canvas, s);
    _paintLeaves(canvas, s);
    canvas.restore();
  }

  Path _insetShield(double s) => Path()
    ..moveTo(s * .5, s * .15)
    ..cubicTo(s * .62, s * .19, s * .72, s * .21, s * .80, s * .23)
    ..lineTo(s * .77, s * .54)
    ..cubicTo(s * .75, s * .68, s * .63, s * .79, s * .5, s * .85)
    ..cubicTo(s * .37, s * .79, s * .25, s * .68, s * .23, s * .54)
    ..lineTo(s * .20, s * .23)
    ..cubicTo(s * .28, s * .21, s * .38, s * .19, s * .5, s * .15)
    ..close();

  Path _innerShield(double s) => Path()
    ..moveTo(s * .5, s * .19)
    ..cubicTo(s * .61, s * .22, s * .70, s * .24, s * .76, s * .26)
    ..lineTo(s * .74, s * .53)
    ..cubicTo(s * .72, s * .65, s * .61, s * .75, s * .5, s * .81)
    ..cubicTo(s * .39, s * .75, s * .28, s * .65, s * .26, s * .53)
    ..lineTo(s * .24, s * .26)
    ..cubicTo(s * .30, s * .24, s * .39, s * .22, s * .5, s * .19)
    ..close();

  void _paintCorn(Canvas canvas, double s) {
    final cob = Path()
      ..moveTo(s * .53, s * .25)
      ..cubicTo(s * .61, s * .28, s * .65, s * .39, s * .62, s * .52)
      ..cubicTo(s * .60, s * .61, s * .57, s * .66, s * .53, s * .69)
      ..cubicTo(s * .49, s * .67, s * .44, s * .62, s * .41, s * .54)
      ..cubicTo(s * .37, s * .42, s * .41, s * .30, s * .48, s * .26)
      ..cubicTo(s * .50, s * .25, s * .51, s * .25, s * .53, s * .25)
      ..close();
    canvas.drawPath(cob, Paint()..color = const Color(0xFFD78A12));
    canvas.save();
    canvas.clipPath(cob);
    canvas.drawRect(
      Rect.fromLTWH(s * .39, s * .25, s * .25, s * .46),
      Paint()..color = const Color(0xFFF2A900),
    );
    final kernelColors = [
      const Color(0xFFFFD34E),
      const Color(0xFFFFC52E),
      const Color(0xFFEFA313),
    ];
    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 4; col++) {
        final x = s * (.435 + col * .043 + (row.isEven ? 0 : .018));
        final y = s * (.30 + row * .047);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: s * .036, height: s * .043),
          Paint()..color = kernelColors[(row + col) % kernelColors.length],
        );
      }
    }
    canvas.restore();
  }

  void _paintLeaves(Canvas canvas, double s) {
    final leftLeaf = Path()
      ..moveTo(s * .50, s * .68)
      ..cubicTo(s * .39, s * .66, s * .29, s * .59, s * .29, s * .43)
      ..cubicTo(s * .40, s * .47, s * .47, s * .55, s * .51, s * .67)
      ..close();
    final rightLeaf = Path()
      ..moveTo(s * .49, s * .69)
      ..cubicTo(s * .57, s * .57, s * .69, s * .49, s * .79, s * .45)
      ..cubicTo(s * .77, s * .61, s * .64, s * .68, s * .49, s * .70)
      ..close();
    canvas.drawPath(leftLeaf, Paint()..color = const Color(0xFF36B77C));
    canvas.drawPath(rightLeaf, Paint()..color = const Color(0xFF178D60));
    canvas.drawLine(
      Offset(s * .49, s * .69),
      Offset(s * .47, s * .76),
      Paint()
        ..color = const Color(0xFF267A4B)
        ..strokeWidth = s * .025
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CornGuardLogoPainter oldDelegate) => false;
}
