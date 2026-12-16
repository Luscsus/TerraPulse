import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Semantic glyph identifiers for TerraPulse's bespoke vector iconography.
///
/// Rendered via [BotanicalIcon] on a 24×24 geometric canvas with zero external
/// font/icon-package dependencies (100% compatible with Flutter 3.50+ `final`
/// `IconData`) and smooth continuous `fillProgress` duotone morphing.
enum BotanicalGlyph {
  garden,
  plants,
  settings,
  add,
  brandLeaf,
  notifications,
  notificationsAlert,
  profile,
  search,
  close,
  filter,
  chevronRight,
  waterDrop,
  sparkle,
}

/// Crisp, thin-stroke geometric botanical vector icon with optional continuous
/// duotone fill (`fillProgress` in `0.0 .. 1.0`) for active navigation states.
class BotanicalIcon extends StatelessWidget {
  const BotanicalIcon(
    this.glyph, {
    super.key,
    this.size = 22,
    this.color,
    this.fillProgress = 0.0,
    this.strokeWidth = 1.8,
  });

  final BotanicalGlyph glyph;
  final double size;
  final Color? color;

  /// Continuous fill intensity (`0.0` = clean outline, `1.0` = rich duotone
  /// active state). Supports real-time interpolation during swipe transitions.
  final double fillProgress;

  /// Base stroke width in 24×24 logical vector units.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolvedColor =
        color ?? IconTheme.of(context).color ?? const Color(0xFF111C2D);
    final clampedFill = fillProgress.clamp(0.0, 1.0).toDouble();

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BotanicalGlyphPainter(
          glyph: glyph,
          color: resolvedColor,
          fillProgress: clampedFill,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _BotanicalGlyphPainter extends CustomPainter {
  const _BotanicalGlyphPainter({
    required this.glyph,
    required this.color,
    required this.fillProgress,
    required this.strokeWidth,
  });

  final BotanicalGlyph glyph;
  final Color color;
  final double fillProgress;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + (fillProgress * 0.2)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final duotoneFill = Paint()
      ..color = color.withValues(alpha: 0.24 * fillProgress)
      ..style = PaintingStyle.fill;

    final solidFill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (glyph) {
      case BotanicalGlyph.garden:
        _paintGarden(canvas, stroke, duotoneFill);
      case BotanicalGlyph.plants:
        _paintPlants(canvas, stroke, duotoneFill);
      case BotanicalGlyph.settings:
        _paintSettings(canvas, stroke, duotoneFill);
      case BotanicalGlyph.add:
        _paintAdd(canvas, stroke);
      case BotanicalGlyph.brandLeaf:
        _paintBrandLeaf(canvas, stroke, duotoneFill, solidFill);
      case BotanicalGlyph.notifications:
        _paintNotifications(canvas, stroke, duotoneFill, alert: false);
      case BotanicalGlyph.notificationsAlert:
        _paintNotifications(canvas, stroke, duotoneFill, alert: true);
      case BotanicalGlyph.profile:
        _paintProfile(canvas, stroke, duotoneFill);
      case BotanicalGlyph.search:
        _paintSearch(canvas, stroke);
      case BotanicalGlyph.close:
        _paintClose(canvas, stroke);
      case BotanicalGlyph.filter:
        _paintFilter(canvas, stroke, duotoneFill);
      case BotanicalGlyph.chevronRight:
        _paintChevronRight(canvas, stroke);
      case BotanicalGlyph.waterDrop:
        _paintWaterDrop(canvas, stroke, solidFill);
      case BotanicalGlyph.sparkle:
        _paintSparkle(canvas, solidFill);
    }

    canvas.restore();
  }

  void _paintGarden(Canvas canvas, Paint stroke, Paint fill) {
    final leftLeaf = Path()
      ..moveTo(12.0, 14.0)
      ..cubicTo(7.4, 14.0, 5.0, 10.8, 5.4, 7.2)
      ..cubicTo(9.0, 7.2, 11.8, 9.6, 12.0, 14.0)
      ..close();

    final rightLeaf = Path()
      ..moveTo(12.0, 11.6)
      ..cubicTo(16.6, 11.6, 19.0, 8.4, 18.6, 4.8)
      ..cubicTo(15.0, 4.8, 12.2, 7.2, 12.0, 11.6)
      ..close();

    if (fillProgress > 0.01) {
      canvas.drawPath(leftLeaf, fill);
      canvas.drawPath(rightLeaf, fill);
    }

    canvas.drawPath(leftLeaf, stroke);
    canvas.drawPath(rightLeaf, stroke);

    // Stem
    canvas.drawLine(const Offset(12.0, 11.4), const Offset(12.0, 17.8), stroke);

    // Gentle garden mound horizon
    final mound = Path()
      ..moveTo(3.8, 19.6)
      ..quadraticBezierTo(12.0, 16.0, 20.2, 19.6);
    canvas.drawPath(mound, stroke);
  }

  void _paintPlants(Canvas canvas, Paint stroke, Paint fill) {
    final potBody = Path()
      ..moveTo(7.4, 14.8)
      ..lineTo(8.5, 19.8)
      ..quadraticBezierTo(8.7, 20.8, 9.7, 20.8)
      ..lineTo(14.3, 20.8)
      ..quadraticBezierTo(15.3, 20.8, 15.5, 19.8)
      ..lineTo(16.6, 14.8)
      ..close();

    final potRim = RRect.fromLTRBR(
      6.2,
      12.4,
      17.8,
      14.8,
      const Radius.circular(1.1),
    );

    final leftLeaf = Path()
      ..moveTo(12.0, 10.6)
      ..cubicTo(8.2, 10.4, 6.2, 7.8, 6.6, 4.6)
      ..cubicTo(9.8, 4.8, 11.8, 7.0, 12.0, 10.6)
      ..close();

    final rightLeaf = Path()
      ..moveTo(12.0, 9.6)
      ..cubicTo(15.8, 9.4, 17.8, 6.8, 17.4, 3.6)
      ..cubicTo(14.2, 3.8, 12.2, 6.0, 12.0, 9.6)
      ..close();

    if (fillProgress > 0.01) {
      canvas.drawPath(potBody, fill);
      canvas.drawPath(leftLeaf, fill);
      canvas.drawPath(rightLeaf, fill);
    }

    canvas.drawPath(potBody, stroke);
    canvas.drawRRect(potRim, stroke);
    canvas.drawLine(const Offset(12.0, 9.4), const Offset(12.0, 12.4), stroke);
    canvas.drawPath(leftLeaf, stroke);
    canvas.drawPath(rightLeaf, stroke);
  }

  void _paintSettings(Canvas canvas, Paint stroke, Paint fill) {
    const cx = 12.0;
    const cy = 12.0;
    const teeth = 6;
    const outerR = 9.2;
    const innerR = 7.1;

    final gearPath = Path();
    const step = (2 * math.pi) / (teeth * 2);
    for (var i = 0; i < teeth * 2; i++) {
      final a1 = i * step - math.pi / 2;
      final aMid = a1 + step * 0.5;
      final a2 = (i + 1) * step - math.pi / 2;
      final rStart = i.isEven ? outerR : innerR;
      final rEnd = i.isEven ? innerR : outerR;
      final p1 = Offset(cx + math.cos(a1) * rStart, cy + math.sin(a1) * rStart);
      final pCtrl = Offset(
        cx + math.cos(aMid) * ((rStart + rEnd) * 0.52),
        cy + math.sin(aMid) * ((rStart + rEnd) * 0.52),
      );
      final p2 = Offset(cx + math.cos(a2) * rEnd, cy + math.sin(a2) * rEnd);
      if (i == 0) {
        gearPath.moveTo(p1.dx, p1.dy);
      }
      gearPath.quadraticBezierTo(pCtrl.dx, pCtrl.dy, p2.dx, p2.dy);
    }
    gearPath.close();

    if (fillProgress > 0.01) {
      final ringFill = Path.combine(
        PathOperation.difference,
        gearPath,
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(cx, cy), radius: 3.1)),
      );
      canvas.drawPath(ringFill, fill);
    }

    canvas.drawPath(gearPath, stroke);
    canvas.drawCircle(const Offset(cx, cy), 3.1, stroke);
  }

  void _paintAdd(Canvas canvas, Paint stroke) {
    final boldStroke = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      const Offset(12.0, 5.2),
      const Offset(12.0, 18.8),
      boldStroke,
    );
    canvas.drawLine(
      const Offset(5.2, 12.0),
      const Offset(18.8, 12.0),
      boldStroke,
    );
  }

  void _paintBrandLeaf(
    Canvas canvas,
    Paint stroke,
    Paint duotoneFill,
    Paint solidFill,
  ) {
    final leaf = Path()
      ..moveTo(5.6, 18.4)
      ..cubicTo(5.2, 10.6, 10.4, 5.2, 18.8, 5.2)
      ..cubicTo(18.8, 13.6, 13.4, 18.8, 5.6, 18.4)
      ..close();

    if (fillProgress >= 0.99) {
      canvas.drawPath(leaf, solidFill);
      final veinPaint = Paint()
        ..color = const Color(0xFFD7F8E2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeCap = StrokeCap.round;
      final vein = Path()
        ..moveTo(5.6, 18.4)
        ..quadraticBezierTo(11.0, 13.0, 15.0, 9.0);
      canvas.drawPath(vein, veinPaint);
    } else {
      if (fillProgress > 0.01) {
        canvas.drawPath(leaf, duotoneFill);
      }
      canvas.drawPath(leaf, stroke);
      final vein = Path()
        ..moveTo(5.6, 18.4)
        ..quadraticBezierTo(11.0, 13.0, 15.0, 9.0);
      canvas.drawPath(vein, stroke);
    }
  }

  void _paintNotifications(
    Canvas canvas,
    Paint stroke,
    Paint fill, {
    required bool alert,
  }) {
    final bell = Path()
      ..moveTo(6.4, 15.6)
      ..lineTo(6.4, 11.2)
      ..cubicTo(6.4, 8.0, 8.8, 5.6, 12.0, 5.6)
      ..cubicTo(15.2, 5.6, 17.6, 8.0, 17.6, 11.2)
      ..lineTo(17.6, 15.6)
      ..lineTo(19.2, 17.4)
      ..lineTo(4.8, 17.4)
      ..close();

    if (fillProgress > 0.01) {
      canvas.drawPath(bell, fill);
    }
    canvas.drawPath(bell, stroke);

    final clapper = Path()
      ..moveTo(10.0, 19.6)
      ..quadraticBezierTo(12.0, 21.4, 14.0, 19.6);
    canvas.drawPath(clapper, stroke);

    if (alert) {
      final leftWave = Path()
        ..moveTo(4.4, 8.2)
        ..quadraticBezierTo(3.4, 10.0, 4.2, 11.8);
      final rightWave = Path()
        ..moveTo(19.6, 8.2)
        ..quadraticBezierTo(20.6, 10.0, 19.8, 11.8);
      canvas.drawPath(leftWave, stroke);
      canvas.drawPath(rightWave, stroke);
    }
  }

  void _paintProfile(Canvas canvas, Paint stroke, Paint fill) {
    if (fillProgress > 0.01) {
      canvas.drawCircle(const Offset(12.0, 8.2), 3.4, fill);
    }
    canvas.drawCircle(const Offset(12.0, 8.2), 3.4, stroke);

    final shoulders = Path()
      ..moveTo(5.4, 19.4)
      ..cubicTo(5.8, 15.6, 8.5, 14.0, 12.0, 14.0)
      ..cubicTo(15.5, 14.0, 18.2, 15.6, 18.6, 19.4);
    canvas.drawPath(shoulders, stroke);
  }

  void _paintSearch(Canvas canvas, Paint stroke) {
    canvas.drawCircle(const Offset(10.8, 10.8), 5.8, stroke);
    canvas.drawLine(const Offset(15.0, 15.0), const Offset(19.4, 19.4), stroke);
  }

  void _paintClose(Canvas canvas, Paint stroke) {
    canvas.drawLine(const Offset(6.8, 6.8), const Offset(17.2, 17.2), stroke);
    canvas.drawLine(const Offset(17.2, 6.8), const Offset(6.8, 17.2), stroke);
  }

  void _paintFilter(Canvas canvas, Paint stroke, Paint fill) {
    const rows = <(double y, double knobX)>[
      (6.5, 9.0),
      (12.0, 15.5),
      (17.5, 10.5),
    ];
    for (final (y, knobX) in rows) {
      canvas.drawLine(Offset(4.0, y), Offset(knobX - 2.2, y), stroke);
      canvas.drawLine(Offset(knobX + 2.2, y), Offset(20.0, y), stroke);
      if (fillProgress > 0.01) {
        canvas.drawCircle(Offset(knobX, y), 2.1, fill);
      }
      canvas.drawCircle(Offset(knobX, y), 2.1, stroke);
    }
  }

  void _paintChevronRight(Canvas canvas, Paint stroke) {
    final caret = Path()
      ..moveTo(9.2, 6.2)
      ..lineTo(15.0, 12.0)
      ..lineTo(9.2, 17.8);
    canvas.drawPath(caret, stroke);
  }

  void _paintWaterDrop(Canvas canvas, Paint stroke, Paint solidFill) {
    final drop = Path()
      ..moveTo(12.0, 4.2)
      ..cubicTo(12.0, 4.2, 6.4, 10.6, 6.4, 14.4)
      ..arcToPoint(
        const Offset(17.6, 14.4),
        radius: const Radius.circular(5.6),
        clockwise: false,
      )
      ..cubicTo(17.6, 10.6, 12.0, 4.2, 12.0, 4.2)
      ..close();
    canvas.drawPath(drop, solidFill);
  }

  void _paintSparkle(Canvas canvas, Paint solidFill) {
    final star = Path()
      ..moveTo(12.0, 4.0)
      ..quadraticBezierTo(12.0, 12.0, 20.0, 12.0)
      ..quadraticBezierTo(12.0, 12.0, 12.0, 20.0)
      ..quadraticBezierTo(12.0, 12.0, 4.0, 12.0)
      ..quadraticBezierTo(12.0, 12.0, 12.0, 4.0)
      ..close();
    canvas.drawPath(star, solidFill);
  }

  @override
  bool shouldRepaint(covariant _BotanicalGlyphPainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.color != color ||
        oldDelegate.fillProgress != fillProgress ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
