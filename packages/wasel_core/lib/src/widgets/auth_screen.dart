import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth.dart';
import '../theme/tokens.dart';
import 'basics.dart';
import 'otp_screen.dart';
import 'receipt.dart';

/// شاشة الدخول/التسجيل برقم الهاتف وكلمة المرور (مشتركة بين التطبيقات).
/// كل عملية (دخول، حساب جديد، نسيت كلمة المرور) تنتهي برمز تحقق على الواتساب.
class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key, required this.auth, required this.headline, required this.subline, this.allowSignUp = true, this.badge});
  final AuthController auth;
  final String headline;
  final String subline;
  final bool allowSignUp;
  final String? badge;

  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  _Mode _mode = _Mode.login;
  bool _busy = false;
  bool _showPass = false;

  bool get _signUp => _mode == _Mode.signup;
  bool get _reset => _mode == _Mode.reset;

  void _setMode(_Mode m) => setState(() {
        _mode = m;
        _pass.clear();
      });

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = widget.auth;
    // نثبّت القيم: المستخدم قد يعدّل الحقول بعد فتح شاشة الرمز
    final name = _name.text, phone = _phone.text, pass = _pass.text;
    try {
      final Future<int> Function() start;
      final Future<void> Function(String) verify;
      switch (_mode) {
        case _Mode.login:
          start = () => auth.startLogin(phone: phone, password: pass);
          verify = (c) => auth.verifyLogin(phone: phone, code: c);
        case _Mode.signup:
          start = () => auth.startSignUp(fullName: name, phone: phone, password: pass);
          verify = (c) => auth.verifySignUp(phone: phone, code: c);
        case _Mode.reset:
          start = () => auth.startReset(phone: phone);
          verify = (c) => auth.verifyReset(phone: phone, code: c, newPassword: pass);
      }
      final wait = await start();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => OtpScreen(
          phone: normalizeIraqiPhone(phone) ?? phone,
          title: _reset ? 'استعادة كلمة المرور' : 'رمز التحقق',
          resendIn: wait,
          onVerify: verify,
          onResend: start,
        ),
      ));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: WColors.night,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              child: Center(
                // على التابلت والشاشات العريضة: عمود بعرض مريح بدل ما يتمدد على كل الشاشة
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight, maxWidth: 520),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const WaselWordmark(height: 40, onDark: true),
                          const Spacer(),
                          if (widget.badge != null) StatusPill(widget.badge!, tone: PillTone.accent),
                        ]),
                        SizedBox(height: isWasl ? 28 : 48),
                        if (isWasl)
                          // الوصل يصغر حسب طول الشاشة وحجم الخط، ويختفي لما ينفتح الكيبورد،
                          // حتى يبقى زر الدخول ظاهر بدون ما نحتاج نسحب الصفحة.
                          Builder(builder: (context) {
                            final rest = 640 * MediaQuery.textScalerOf(context).scale(1);
                            final h = (c.maxHeight - rest).clamp(0.0, 220.0);
                            final show = h >= 110 && MediaQuery.viewInsetsOf(context).bottom == 0;
                            return AnimatedSize(
                              duration: WDurations.base,
                              curve: WDurations.curve,
                              child: show
                                  ? Padding(
                                      padding: const EdgeInsets.only(bottom: 26),
                                      child: Center(child: SizedBox(height: h, child: const FittedBox(fit: BoxFit.scaleDown, child: _WaslReceipt()))),
                                    )
                                  : const SizedBox(width: double.infinity, height: 8),
                            );
                          })
                        else ...[
                          // خط المسار: لمسة من العلامة بدل صورة زخرفية
                          SizedBox(
                            height: 46,
                            width: double.infinity,
                            child: CustomPaint(painter: WColors.palette.name == 'kashi' ? _KashiFriezePainter() : _RouteLinePainter()),
                          ),
                          const SizedBox(height: 22),
                        ],
                        Text(widget.headline, style: WText.display.copyWith(color: WColors.white)),
                        const SizedBox(height: 10),
                        Text(widget.subline, style: WText.body.copyWith(color: isWasl ? const Color(0xD9FFFFFF) : WColors.inkFaint)),
                      ]),
                    ),
                    // الحافة المسننة والنموذج قطعة وحدة، حتى ما تنفصل الحافة لما تطول الشاشة
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      if (isWasl) WZigzag(color: WColors.paper, height: 12),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(color: WColors.paper, borderRadius: isWasl ? null : BorderRadius.vertical(top: Radius.circular(WRadius.xl))),
                        padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + MediaQuery.paddingOf(context).bottom),
                        child: Form(
                          key: _form,
                          // بدون AutofillGroup ولا تلميح رقم الهاتف: على بعض أجهزة شاومي/أندرويد كانت
                          // خدمة الملء التلقائي تسكّر الكيبورد أول ما تنفتح بحقل الرقم.
                          child: FocusTraversalGroup(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              AnimatedSwitcher(
                                duration: WDurations.base,
                                child: Text(switch (_mode) { _Mode.signup => 'حساب جديد', _Mode.reset => 'نسيت كلمة المرور', _Mode.login => 'أهلاً بيك' }, key: ValueKey(_mode), style: WText.h1),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                switch (_mode) {
                                  _Mode.signup => 'رقمك هو اسم المستخدم، ونرسل لك رمز تحقق على الواتساب',
                                  _Mode.reset => 'اكتب رقمك وكلمة مرور جديدة، ونرسل لك رمز تحقق على الواتساب',
                                  _Mode.login => 'سجّل دخولك برقم هاتفك',
                                },
                                style: WText.small,
                              ),
                              const SizedBox(height: 20),
                              AnimatedSize(
                                duration: WDurations.base,
                                curve: WDurations.curve,
                                child: _signUp
                                    ? Padding(
                                        padding: const EdgeInsets.only(bottom: 12),
                                        child: TextFormField(
                                          controller: _name,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [AutofillHints.name],
                                          decoration: const InputDecoration(labelText: 'الاسم الكامل', prefixIcon: Icon(Icons.person_outline_rounded)),
                                          validator: (v) => (v ?? '').trim().length < 3 ? 'اكتب اسمك' : null,
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                              TextFormField(
                                controller: _phone,
                                keyboardType: TextInputType.phone,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.right,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enableSuggestions: false,
                                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ٠-٩]'))],
                                style: WText.number.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
                                decoration: const InputDecoration(labelText: 'رقم الهاتف', hintText: '07XX XXX XXXX', prefixIcon: Icon(Icons.phone_iphone_rounded)),
                                validator: (v) => normalizeIraqiPhone(v ?? '') == null ? 'رقم عراقي غير صحيح (مثال 07701234567)' : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _pass,
                                obscureText: !_showPass,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.right,
                                autofillHints: [_mode == _Mode.login ? AutofillHints.password : AutofillHints.newPassword],
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: _reset ? 'كلمة المرور الجديدة' : 'كلمة المرور',
                                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _showPass ? 'إخفاء' : 'إظهار',
                                    icon: Icon(_showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                    onPressed: () => setState(() => _showPass = !_showPass),
                                  ),
                                ),
                                validator: (v) => (v ?? '').length < 6
                                    ? '6 أحرف على الأقل'
                                    : (v ?? '').length > 72
                                        ? '72 حرفاً كحد أقصى'
                                        : null,
                              ),
                              if (_mode == _Mode.login)
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton(
                                    onPressed: _busy ? null : () => _setMode(_Mode.reset),
                                    child: Text('نسيت كلمة المرور؟', style: WText.label.copyWith(color: WColors.link)),
                                  ),
                                )
                              else
                                const SizedBox(height: 22),
                              WButton(
                                switch (_mode) { _Mode.signup => 'إنشاء الحساب', _Mode.reset => 'إرسال الرمز', _Mode.login => 'دخول' },
                                onPressed: _submit,
                                loading: _busy,
                                icon: Icons.arrow_back_rounded,
                              ),
                              if (_reset) ...[
                                const SizedBox(height: 8),
                                WButton('رجوع لتسجيل الدخول', kind: WButtonKind.ghost, onPressed: _busy ? null : () => _setMode(_Mode.login)),
                              ] else if (widget.allowSignUp) ...[
                                const SizedBox(height: 8),
                                WButton(
                                  _signUp ? 'عندي حساب، سجّل دخول' : 'ما عندي حساب، سجّل هسه',
                                  kind: WButtonKind.ghost,
                                  onPressed: _busy ? null : () => _setMode(_signUp ? _Mode.login : _Mode.signup),
                                ),
                              ],
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

enum _Mode { login, signup, reset }

/// وصل مايل بأعلى شاشة الدخول (هوية «وصل»): طلب صغير بطريقه إلك.
class _WaslReceipt extends StatelessWidget {
  const _WaslReceipt();

  Widget _row(String a, String b, {bool strong = true}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(a, style: (strong ? WText.bodyStrong : WText.small).copyWith(color: strong ? WColors.ink : WColors.inkMuted, fontWeight: strong ? FontWeight.w700 : null))),
          Text(b,
              textDirection: TextDirection.ltr, style: (strong ? WText.bodyStrong : WText.small).copyWith(color: strong ? WColors.ink : WColors.inkMuted, fontWeight: strong ? FontWeight.w700 : null)),
        ]),
      );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Transform.rotate(
          angle: -0.07,
          child: SizedBox(
            width: 240,
            child: DecoratedBox(
              decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x59140820), blurRadius: 40, offset: Offset(0, 18))]),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text('وصل طلب', style: WText.caption.copyWith(color: const Color(0xFF6E6178)))),
                      Text('#4821', textDirection: TextDirection.ltr, style: WText.caption.copyWith(color: const Color(0xFF6E6178))),
                    ]),
                    const Padding(padding: EdgeInsets.symmetric(vertical: 9), child: WDashedLine(color: Color(0xFFE3D8C8))),
                    _row('كباب عراقي ×2', '16,000'),
                    _row('شوربة عدس', '3,000'),
                    _row('التوصيل', '1,500', strong: false),
                    const Padding(padding: EdgeInsets.only(top: 3, bottom: 9), child: WDashedLine(color: Color(0xFFE3D8C8))),
                    Row(children: [
                      Expanded(child: Text('بالطريق إلك', style: WText.h2.copyWith(color: WColors.ink, fontSize: 18, fontWeight: FontWeight.w800, height: 1.2))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: WColors.lime, borderRadius: BorderRadius.circular(99)),
                        child: Text('12 دقيقة', style: WText.label.copyWith(color: WColors.ink, fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ]),
                ),
                const WZigzag(color: Colors.white, height: 9, tooth: 12, up: false),
              ]),
            ),
          ),
        ),
      );
}

/// شريط شيفرونات (تطبيق الزبون): ">" شعار واصل مكرّر بعرض الشاشة.
/// الأول (جهة البداية) فيروزي وعريض، والباقي أبيض يخفت تدريجياً — حركة «بالطريق إليك».
class _KashiFriezePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final ch = h * 0.7; // ارتفاع الشيفرون
    final cw = ch * 0.5;
    const gap = 18.0;
    final step = cw + gap;
    final n = (size.width / step).floor().clamp(1, 16);
    final cy = h / 2;
    for (var i = 0; i < n; i++) {
      // يبدأ من اليمين (بداية السطر بالعربي)
      final x = size.width - cw - 4 - i * step;
      final first = i == 0;
      final p = Paint()
        ..color = first ? WColors.lime : WColors.white.withValues(alpha: (0.6 - i * 0.05).clamp(0.1, 0.6))
        ..style = PaintingStyle.stroke
        ..strokeWidth = first ? 7 : 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(
          Path()
            ..moveTo(x, cy - ch / 2)
            ..lineTo(x + cw, cy)
            ..lineTo(x, cy + ch / 2),
          p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// خط مسار متموّج ينتهي بحلقة — نفس روح العلامة، بعرض الشاشة
class _RouteLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()
      ..color = WColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    // معكوس أفقياً: يبدأ من اليسار وينتهي يمين بشيفرون ">" مثل الشعار
    canvas.save();
    canvas.translate(w, 0);
    canvas.scale(-1, 1);
    final path = Path()..moveTo(w - 4, h * 0.3);
    final seg = (w - 40) / 4;
    var x = w - 4;
    for (var i = 0; i < 4; i++) {
      final nx = x - seg;
      final up = i.isEven;
      path.cubicTo(x - seg * 0.35, up ? h * 0.95 : h * 0.15, nx + seg * 0.35, up ? h * 0.95 : h * 0.15, nx, up ? h * 0.6 : h * 0.3);
      x = nx;
    }
    canvas.drawPath(path, p);
    // النهاية: شيفرون العلامة (بعد العكس يصير ">")
    final y = h * 0.3, r = h * 0.32;
    canvas.drawPath(
        Path()
          ..moveTo(x - 6 + r, y - r)
          ..lineTo(x - 6, y)
          ..lineTo(x - 6 + r, y + r),
        p
          ..strokeWidth = 6
          ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(Offset(w - 4, h * 0.3), 4, Paint()..color = WColors.lime);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// أيقونة القسم حسب المفتاح المخزن بقاعدة البيانات
IconData categoryIcon(String key) => switch (key) {
      'restaurant' || 'restaurants' => Icons.ramen_dining_rounded,
      'supermarket' => Icons.local_grocery_store_rounded,
      'home_repair' || 'home_services' => Icons.home_repair_service_rounded,
      'sweets' => Icons.cake_rounded,
      'mobile' || 'mobiles' => Icons.smartphone_rounded,
      'bakery' => Icons.bakery_dining_rounded,
      'produce' => Icons.spa_rounded,
      'taxi' => Icons.local_taxi_rounded,
      'tuktuk' => Icons.electric_rickshaw_rounded,
      'courier' => Icons.directions_bike_rounded,
      'parcel' => Icons.inventory_2_rounded,
      _ => Icons.storefront_rounded,
    };

IconData homeServiceIcon(String key) => switch (key) {
      'plumbing' => Icons.plumbing_rounded,
      'electric' => Icons.electrical_services_rounded,
      'cleaning' => Icons.cleaning_services_rounded,
      'handyman' => Icons.handyman_rounded,
      _ => Icons.home_repair_service_rounded,
    };

/// لون مميز لكل قسم (من لوحة الهوية فقط)
/// كل الأقسام بلونين فقط (حبر/أزرق) حتى تبقى الواجهة هادئة؛ الليموني للتمييز اللحظي.
Color categoryTint(String key) => switch (key) {
      'mobile' || 'mobiles' || 'home_repair' || 'home_services' || 'taxi' || 'tuktuk' => WColors.blue,
      _ => WColors.fg,
    };
