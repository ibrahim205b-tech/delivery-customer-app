import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// عناصر هوية «وصل»: حافة مسنّنة مثل الوصل المقطوع، وخط متقطع مثل خطوط الفاتورة.

/// حافة مسنّنة بعرض الحاوية. [up] = الأسنان تؤشر لفوك (حافة أعلى ورقة تركب على صورة)،
/// وإلا تؤشر لجوّة (أسفل وصل معلّق).
class WZigzag extends StatelessWidget {
  const WZigzag({super.key, required this.color, this.height = 10, this.tooth = 14, this.up = true});
  final Color color;
  final double height;
  final double tooth;
  final bool up;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _ZigzagPainter(color, tooth, up)),
      );
}

class _ZigzagPainter extends CustomPainter {
  _ZigzagPainter(this.color, this.tooth, this.up);
  final Color color;
  final double tooth;
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path();
    final h = size.height;
    if (up) {
      p.moveTo(0, h);
      for (var x = 0.0; x < size.width; x += tooth) {
        p.lineTo(x + tooth / 2, 0);
        p.lineTo(x + tooth, h);
      }
      p.lineTo(size.width, h);
    } else {
      p.moveTo(0, 0);
      for (var x = 0.0; x < size.width; x += tooth) {
        p.lineTo(x + tooth / 2, h);
        p.lineTo(x + tooth, 0);
      }
      p.lineTo(size.width, 0);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ZigzagPainter old) => old.color != color || old.up != up || old.tooth != tooth;
}

/// خط متقطع أفقي (أو عمودي) مثل خطوط الوصل
class WDashedLine extends StatelessWidget {
  const WDashedLine({super.key, this.color, this.thickness = 2, this.dash = 6, this.gap = 5, this.vertical = false});
  final Color? color;
  final double thickness;
  final double dash;
  final double gap;
  final bool vertical;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: vertical ? thickness : double.infinity,
        height: vertical ? double.infinity : thickness,
        child: CustomPaint(painter: _DashPainter(color ?? WColors.line, thickness, dash, gap, vertical)),
      );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.t, this.dash, this.gap, this.vertical);
  final Color color;
  final double t, dash, gap;
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = t
      ..strokeCap = StrokeCap.round;
    final len = vertical ? size.height : size.width;
    for (var s = 0.0; s < len; s += dash + gap) {
      final e = (s + dash).clamp(0.0, len);
      if (vertical) {
        canvas.drawLine(Offset(t / 2, s), Offset(t / 2, e), paint);
      } else {
        canvas.drawLine(Offset(s, t / 2), Offset(e, t / 2), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) => old.color != color;
}

/// صندوق بإطار متقطع (مثل جدول الوصل)
class WDashedBox extends StatelessWidget {
  const WDashedBox({super.key, required this.child, this.color, this.radius = 16, this.thickness = 2, this.padding = EdgeInsets.zero});
  final Widget child;
  final Color? color;
  final double radius;
  final double thickness;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashedRRectPainter(color ?? WColors.line, radius, thickness),
        child: Padding(padding: padding, child: child),
      );
}

class _DashedRRectPainter extends CustomPainter {
  _DashedRRectPainter(this.color, this.radius, this.t);
  final Color color;
  final double radius, t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(t / 2, t / 2, size.width - t, size.height - t);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = t;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 11) {
        canvas.drawPath(metric.extractPath(d, (d + 6).clamp(0, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) => old.color != color;
}

/// هل الهوية الحالية «وصل»؟
bool get isWasl => WColors.palette.name == 'wasl';
