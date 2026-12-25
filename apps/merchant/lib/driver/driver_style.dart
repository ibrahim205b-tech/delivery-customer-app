import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wasel_core/wasel_core.dart';

/// هوية واجهة السائق: ليلية رقمية، أرقام كبيرة مضيئة، ولكل فعل لون ثابت:
/// أخضر = قبول/تسليم/متصل · كهرماني = السعر والمطعم · سماوي = الزبون والتوصيل
/// بنفسجي = الملاحة · أزرق = الاتصال · وردي = رفض/إلغاء.
abstract final class DS {
  static const bg = Color(0xFF060A13);
  static const panel = Color(0xFF0D1422);
  static const panel2 = Color(0xFF131C2E);
  static const line = Color(0xFF1F2B42);
  static const text = Color(0xFFEAF1FF);
  static const muted = Color(0xFF8494B2);
  static const faint = Color(0xFF4A5874);
  static const onNeon = Color(0xFF05101C);

  static const green = Color(0xFF22E39A);
  static const amber = Color(0xFFFFC23D);
  static const cyan = Color(0xFF2BD9FE);
  static const violet = Color(0xFF8C7BFF);
  static const blue = Color(0xFF3D8BFF);
  static const pink = Color(0xFFFF4F8B);

  static TextStyle t(double size, {FontWeight w = FontWeight.w500, Color c = text, double h = 1.4}) => TextStyle(
        fontFamily: WColors.palette.bodyFont,
        fontFamilyFallback: kWaselFallback,
        fontSize: size,
        fontWeight: w,
        color: c,
        height: h,
        letterSpacing: 0,
      );

  /// رقم رقمي: أرقام بعرض ثابت + توهّج خفيف بلونه
  static TextStyle n(double size, {Color c = text, FontWeight w = FontWeight.w700, bool glow = true}) => TextStyle(
        fontFamily: WColors.palette.displayFont,
        fontFamilyFallback: kWaselFallback,
        fontSize: size,
        fontWeight: w,
        color: c,
        height: 1.1,
        letterSpacing: 0.5,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: glow ? [Shadow(color: c.withValues(alpha: 0.55), blurRadius: size * 0.6)] : null,
      );

  static List<BoxShadow> glow(Color c, [double s = 1]) => [BoxShadow(color: c.withValues(alpha: 0.35 * s), blurRadius: 22 * s, spreadRadius: -2)];

  /// تنسيق الأرقام بفواصل الآلاف
  static String num(int v) {
    final s = v.abs().toString();
    final b = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  static String mins(double m) => '${math.max(1, m.round())}';

  /// ثيم داكن للعناصر القياسية (أزرار النظام، القوائم، الحوارات) داخل واجهة السائق
  static ThemeData theme(ThemeData base) => base.copyWith(
        scaffoldBackgroundColor: bg,
        colorScheme: base.colorScheme.copyWith(brightness: Brightness.dark, surface: panel, onSurface: text, primary: green, onPrimary: onNeon),
        dialogTheme: DialogThemeData(
          backgroundColor: panel2,
          titleTextStyle: t(18, w: FontWeight.w700),
          contentTextStyle: t(14.5, c: muted),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: line)),
        ),
        popupMenuTheme: PopupMenuThemeData(color: panel2, textStyle: t(14.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: line))),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: cyan)),
        progressIndicatorTheme: const ProgressIndicatorThemeData(color: green),
        snackBarTheme: base.snackBarTheme,
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: panel,
          surfaceTintColor: Colors.transparent,
          indicatorColor: green.withValues(alpha: 0.16),
          height: 68,
          labelTextStyle: WidgetStateProperty.resolveWith((s) => t(12.5, w: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, c: s.contains(WidgetState.selected) ? green : muted)),
          iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? green : muted, size: 24)),
        ),
        iconTheme: const IconThemeData(color: text),
        dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
      );
}

/// لوحة داكنة بحافة خفيفة (وتوهّج اختياري بلون معيّن)
class DPanel extends StatelessWidget {
  const DPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.accent, this.color = DS.panel, this.radius = 20});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final Color color;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: accent?.withValues(alpha: 0.55) ?? DS.line, width: accent == null ? 1 : 1.4),
          boxShadow: accent == null ? null : DS.glow(accent!, 0.7),
        ),
        child: child,
      );
}

/// زر واجهة السائق: لون كامل مضيء، أو حافة ملوّنة فقط ([outline])
class DBtn extends StatefulWidget {
  const DBtn(this.label, {super.key, required this.color, required this.onPressed, this.icon, this.outline = false, this.height = 58, this.loading = false, this.trailing});
  final String label;
  final Color color;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final bool outline;
  final double height;
  final bool loading;
  final String? trailing;
  @override
  State<DBtn> createState() => _DBtnState();
}

class _DBtnState extends State<DBtn> {
  bool _down = false;
  bool _busy = false;

  Future<void> _tap() async {
    if (_busy || widget.onPressed == null) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final fg = widget.outline ? c : DS.onNeon;
    final busy = _busy || widget.loading;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: _tap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 110),
        child: Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            gradient: widget.outline ? null : LinearGradient(colors: [c, Color.lerp(c, Colors.white, 0.18)!], begin: Alignment.centerRight, end: Alignment.centerLeft),
            color: widget.outline ? c.withValues(alpha: 0.08) : null,
            borderRadius: BorderRadius.circular(widget.height / 2.6),
            border: widget.outline ? Border.all(color: c.withValues(alpha: 0.8), width: 1.5) : null,
            boxShadow: widget.outline ? null : DS.glow(c),
          ),
          child: busy
              ? Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: fg)))
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (widget.icon != null) ...[Icon(widget.icon, color: fg, size: 22), const SizedBox(width: 8)],
                  Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(16.5, w: FontWeight.w800, c: fg))),
                  if (widget.trailing != null) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: fg.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                      child: Text(widget.trailing!, style: DS.n(15, c: fg, glow: false)),
                    ),
                  ],
                ]),
        ),
      ),
    );
  }
}

/// زر دائري صغير ملوّن (اتصال، ملاحة...)
class DRound extends StatelessWidget {
  const DRound(this.icon, {super.key, required this.color, required this.onTap, this.tooltip, this.size = 46});
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip ?? '',
        child: InkResponse(
          onTap: onTap,
          radius: size / 1.6,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle, border: Border.all(color: color.withValues(alpha: 0.7), width: 1.3)),
            child: Icon(icon, color: color, size: size * 0.46),
          ),
        ),
      );
}

/// مؤشر رقمي: أيقونة + قيمة كبيرة + وصف
class DMetric extends StatelessWidget {
  const DMetric({super.key, required this.icon, required this.value, required this.unit, required this.label, required this.color});
  final IconData icon;
  final String value;
  final String unit;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, style: DS.n(24, c: color)))),
            const SizedBox(width: 4),
            Text(unit, style: DS.t(12, c: color.withValues(alpha: 0.85), w: FontWeight.w600)),
          ]),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(11.5, c: DS.muted)),
        ]),
      );
}

/// شريحة اختيار داكنة
class DChip extends StatelessWidget {
  const DChip(this.label, {super.key, required this.selected, required this.onTap, this.color = DS.green});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.16) : DS.panel,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? color : DS.line, width: selected ? 1.4 : 1),
          ),
          child: Text(label, style: DS.t(13, w: selected ? FontWeight.w700 : FontWeight.w500, c: selected ? color : DS.muted)),
        ),
      );
}

/// حالة فارغة داكنة. [scan] يرسم رادار متحرك (بانتظار طلبات)
class DEmpty extends StatelessWidget {
  const DEmpty({super.key, required this.icon, required this.title, this.message, this.color = DS.cyan, this.scan = false, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Color color;
  final bool scan;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            scan
                ? DRadar(color: color, child: Icon(icon, color: color, size: 34))
                : Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.1), border: Border.all(color: color.withValues(alpha: 0.5))),
                    child: Icon(icon, color: color, size: 36),
                  ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: DS.t(18, w: FontWeight.w700)),
            if (message != null) ...[const SizedBox(height: 6), Text(message!, textAlign: TextAlign.center, style: DS.t(13.5, c: DS.muted))],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ]),
        ),
      );
}

/// رادار: حلقات تتسع من المركز
class DRadar extends StatefulWidget {
  const DRadar({super.key, required this.color, required this.child, this.size = 170});
  final Color color;
  final Widget child;
  final double size;
  @override
  State<DRadar> createState() => _DRadarState();
}

class _DRadarState extends State<DRadar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => CustomPaint(painter: _RadarPainter(_c.value, widget.color), child: child),
          child: Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(shape: BoxShape.circle, color: DS.panel2, border: Border.all(color: widget.color, width: 1.6), boxShadow: DS.glow(widget.color)),
              child: Center(child: widget.child),
            ),
          ),
        ),
      );
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.12);
    canvas.drawCircle(c, r * 0.62, grid);
    canvas.drawCircle(c, r * 0.95, grid);
    for (var i = 0; i < 3; i++) {
      final v = (t + i / 3) % 1;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: 0.5 * (1 - v));
      canvas.drawCircle(c, r * (0.45 + 0.55 * v), p);
    }
    // شعاع المسح
    final sweep = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi / 2,
        colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.28)],
        transform: GradientRotation(t * 2 * math.pi),
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r * 0.95, sweep);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.t != t;
}

/// عدّاد قبول دائري: الثواني بالوسط وحلقة تنقص
class DCountdown extends StatefulWidget {
  const DCountdown({super.key, required this.startedAt, required this.total, required this.onExpire, this.size = 62});
  final DateTime startedAt;
  final Duration total;
  final VoidCallback onExpire;
  final double size;
  @override
  State<DCountdown> createState() => _DCountdownState();
}

class _DCountdownState extends State<DCountdown> {
  Timer? _timer;
  Duration _left = Duration.zero;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _recalc();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) setState(_recalc);
    });
  }

  @override
  void didUpdateWidget(covariant DCountdown old) {
    super.didUpdateWidget(old);
    if (old.startedAt != widget.startedAt) _fired = false;
  }

  void _recalc() {
    _left = widget.total - DateTime.now().difference(widget.startedAt);
    if (_left <= Duration.zero) {
      _left = Duration.zero;
      if (!_fired) {
        _fired = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onExpire();
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frac = widget.total.inMilliseconds == 0 ? 0.0 : (_left.inMilliseconds / widget.total.inMilliseconds).clamp(0.0, 1.0);
    final c = frac > 0.5 ? DS.green : (frac > 0.25 ? DS.amber : DS.pink);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(alignment: Alignment.center, children: [
        Container(decoration: BoxDecoration(shape: BoxShape.circle, color: DS.bg.withValues(alpha: 0.85), boxShadow: DS.glow(c, 0.8))),
        SizedBox.expand(child: CircularProgressIndicator(value: frac, strokeWidth: 4, color: c, backgroundColor: DS.line, strokeCap: StrokeCap.round)),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${(_left.inMilliseconds / 1000).ceil()}', style: DS.n(widget.size * 0.34, c: c)),
          Text('ثانية', style: DS.t(9.5, c: DS.muted, h: 1)),
        ]),
      ]),
    );
  }
}

/// نقطة متوهجة تنبض (حالة الاتصال)
class DDot extends StatefulWidget {
  const DDot({super.key, required this.color, this.size = 9, this.pulse = true});
  final Color color;
  final double size;
  final bool pulse;
  @override
  State<DDot> createState() => _DDotState();
}

class _DDotState extends State<DDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  @override
  void initState() {
    super.initState();
    if (widget.pulse) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size * 2.4,
        height: widget.size * 2.4,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Stack(alignment: Alignment.center, children: [
            if (widget.pulse)
              Container(
                width: widget.size * (1 + 1.4 * _c.value),
                height: widget.size * (1 + 1.4 * _c.value),
                decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.45 * (1 - _c.value))),
              ),
            Container(width: widget.size, height: widget.size, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color, boxShadow: DS.glow(widget.color))),
          ]),
        ),
      );
}

/// علامات الخريطة بهوية السائق
Widget? dPin(WMarker m) => switch (m.kind) {
      WMarkerKind.courier || WMarkerKind.taxi || WMarkerKind.tuktuk => _MePin(kind: m.kind),
      WMarkerKind.pickup || WMarkerKind.store => _SquarePin(color: DS.amber, icon: Icons.storefront_rounded),
      WMarkerKind.dropoff || WMarkerKind.home => _SquarePin(color: DS.cyan, icon: Icons.home_rounded, round: true),
      _ => null,
    };

class _SquarePin extends StatelessWidget {
  const _SquarePin({required this.color, required this.icon, this.round = false});
  final Color color;
  final IconData icon;
  final bool round;
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            shape: round ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: round ? null : BorderRadius.circular(11),
            border: Border.all(color: DS.bg, width: 2.5),
            boxShadow: DS.glow(color, 1.2),
          ),
          child: Icon(icon, color: DS.onNeon, size: 19),
        ),
      );
}

class _MePin extends StatelessWidget {
  const _MePin({required this.kind});
  final WMarkerKind kind;
  @override
  Widget build(BuildContext context) => DDotWrap(
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: DS.green, shape: BoxShape.circle, border: Border.all(color: DS.bg, width: 2.5), boxShadow: DS.glow(DS.green, 1.3)),
          child: Icon(switch (kind) { WMarkerKind.taxi => Icons.local_taxi_rounded, WMarkerKind.tuktuk => Icons.electric_rickshaw_rounded, _ => Icons.two_wheeler_rounded }, color: DS.onNeon, size: 20),
        ),
      );
}

/// حلقة نبض خضراء حول علامة السائق
class DDotWrap extends StatefulWidget {
  const DDotWrap({super.key, required this.child});
  final Widget child;
  @override
  State<DDotWrap> createState() => _DDotWrapState();
}

class _DDotWrapState extends State<DDotWrap> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Stack(alignment: Alignment.center, children: [
            Container(
              width: 38 + 14 * _c.value,
              height: 38 + 14 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: DS.green.withValues(alpha: 0.4 * (1 - _c.value))),
            ),
            child!,
          ]),
          child: widget.child,
        ),
      );
}

/// حوار تأكيد داكن بزرّين ملوّنين
Future<bool> dConfirm(BuildContext context, {required String title, String? message, required String confirm, Color color = DS.green, String cancel = 'تراجع'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: DS.panel2,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: color.withValues(alpha: 0.5))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: DS.t(19, w: FontWeight.w800)),
          if (message != null) ...[const SizedBox(height: 8), Text(message, style: DS.t(14, c: DS.muted))],
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: DBtn(cancel, color: DS.muted, outline: true, height: 50, onPressed: () async => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(child: DBtn(confirm, color: color, height: 50, onPressed: () async => Navigator.pop(ctx, true))),
          ]),
        ]),
      ),
    ),
  );
  return r ?? false;
}
