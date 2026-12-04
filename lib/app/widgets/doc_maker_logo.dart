import 'package:flutter/material.dart';

import '../theme.dart';

/// Vector brand emblem for DocMaker featuring scan brackets, a folded-corner
/// document sheet, and an optional animated laser scan beam.
class DocMakerLogo extends StatelessWidget {
  /// Creates a [DocMakerLogo] of square dimension [size].
  const DocMakerLogo({
    super.key,
    this.size = 72,
    this.scanProgress = 0.56,
    this.showBackground = true,
    this.borderRadius,
  });

  /// Width and height in logical pixels.
  final double size;

  /// Vertical position (`0.0`–`1.0`) of the teal scan line across the page.
  final double scanProgress;

  /// Whether to paint the rounded Midnight Ink container behind the emblem.
  final bool showBackground;

  /// Optional corner radius for the background container.
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'DocMaker logo',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DocMakerLogoPainter(
            scanProgress: scanProgress,
            showBackground: showBackground,
            borderRadius: borderRadius ?? size * 0.24,
          ),
        ),
      ),
    );
  }
}

class _DocMakerLogoPainter extends CustomPainter {
  const _DocMakerLogoPainter({
    required this.scanProgress,
    required this.showBackground,
    required this.borderRadius,
  });

  final double scanProgress;
  final bool showBackground;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final rect = Offset.zero & Size(side, side);

    if (showBackground) {
      final bgRRect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(borderRadius),
      );
      final bgPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            DocMakerColors.midnightInk,
            Color(0xFF13263E),
          ],
        ).createShader(rect);
      canvas.drawRRect(bgRRect, bgPaint);

      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            DocMakerColors.laserMint.withAlpha(64),
            DocMakerColors.laserMint.withAlpha(0),
          ],
        ).createShader(rect);
      canvas.drawRRect(bgRRect, glowPaint);
    }

    final eSize = side * 0.72;
    final ox = (side - eSize) / 2;
    final oy = (side - eSize) / 2;

    // Corner scanner brackets
    final bracketPaint = Paint()
      ..color = DocMakerColors.laserGlow
      ..style = PaintingStyle.stroke
      ..strokeWidth = (eSize * 0.068).clamp(1.6, 10.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final pad = eSize * 0.06;
    final len = eSize * 0.21;
    final left = ox + pad;
    final right = ox + eSize - pad;
    final top = oy + pad;
    final bottom = oy + eSize - pad;

    final brackets = Path()
      ..moveTo(left, top + len)
      ..lineTo(left, top)
      ..lineTo(left + len, top)
      ..moveTo(right - len, top)
      ..lineTo(right, top)
      ..lineTo(right, top + len)
      ..moveTo(left, bottom - len)
      ..lineTo(left, bottom)
      ..lineTo(left + len, bottom)
      ..moveTo(right - len, bottom)
      ..lineTo(right, bottom)
      ..lineTo(right, bottom - len);
    canvas.drawPath(brackets, bracketPaint);

    // Document sheet with folded top-right corner
    final docW = eSize * 0.56;
    final docH = eSize * 0.70;
    final docX = ox + (eSize - docW) / 2;
    final docY = oy + (eSize - docH) / 2;
    final fold = docW * 0.27;
    final cr = eSize * 0.05;

    final docPath = Path()
      ..moveTo(docX + cr, docY)
      ..lineTo(docX + docW - fold, docY)
      ..lineTo(docX + docW, docY + fold)
      ..lineTo(docX + docW, docY + docH - cr)
      ..quadraticBezierTo(
        docX + docW,
        docY + docH,
        docX + docW - cr,
        docY + docH,
      )
      ..lineTo(docX + cr, docY + docH)
      ..quadraticBezierTo(docX, docY + docH, docX, docY + docH - cr)
      ..lineTo(docX, docY + cr)
      ..quadraticBezierTo(docX, docY, docX + cr, docY)
      ..close();

    canvas.drawPath(
      docPath,
      Paint()..color = DocMakerColors.crispPaper,
    );

    final foldPath = Path()
      ..moveTo(docX + docW - fold, docY)
      ..lineTo(docX + docW, docY + fold)
      ..lineTo(docX + docW - fold, docY + fold)
      ..close();
    canvas.drawPath(
      foldPath,
      Paint()..color = const Color(0xFFCBD5E1),
    );

    // Subtle document lines
    final linePaint = Paint()
      ..color = const Color(0xC894A3B8)
      ..strokeWidth = (eSize * 0.042).clamp(1.0, 6.0)
      ..strokeCap = StrokeCap.round;
    final lx1 = docX + docW * 0.18;
    final lx2 = docX + docW * 0.80;
    canvas.drawLine(
      Offset(lx1, docY + docH * 0.34),
      Offset(docX + docW * 0.56, docY + docH * 0.34),
      linePaint,
    );
    canvas.drawLine(
      Offset(lx1, docY + docH * 0.49),
      Offset(lx2, docY + docH * 0.49),
      linePaint,
    );
    canvas.drawLine(
      Offset(lx1, docY + docH * 0.74),
      Offset(docX + docW * 0.68, docY + docH * 0.74),
      linePaint,
    );

    // Glowing teal laser scan line
    final clamped = scanProgress.clamp(0.18, 0.85);
    final beamY = docY + docH * clamped;
    canvas.drawLine(
      Offset(docX - eSize * 0.05, beamY),
      Offset(docX + docW + eSize * 0.05, beamY),
      Paint()
        ..color = DocMakerColors.laserGlow.withAlpha(115)
        ..strokeWidth = (eSize * 0.095).clamp(2.0, 12.0)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(docX - eSize * 0.04, beamY),
      Offset(docX + docW + eSize * 0.04, beamY),
      Paint()
        ..color = DocMakerColors.scanTeal
        ..strokeWidth = (eSize * 0.048).clamp(1.2, 6.0)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_DocMakerLogoPainter oldDelegate) {
    return oldDelegate.scanProgress != scanProgress ||
        oldDelegate.showBackground != showBackground ||
        oldDelegate.borderRadius != borderRadius;
  }
}
