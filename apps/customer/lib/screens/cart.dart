import 'package:flutter/material.dart';
import 'package:wasel_core/wasel_core.dart';

import '../main.dart';
import '../state.dart';
import '../widgets.dart';
import 'account.dart';
import 'order_tracking.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _placing = false;
  late final _note = TextEditingController(text: app.cartNote);

  Future<void> _place() async {
    final m = app.cartMerchant;
    final a = app.selectedAddress;
    if (m == null) return;
    if (a == null) {
      showError(context, 'أضف عنوان التوصيل أولاً.');
      return;
    }
    final d = distanceKm(m.lat, m.lng, a.lat, a.lng);
    if (d > m.deliveryRadiusKm) {
      // الخادم يتحقق نهائياً (وقد تسمح الإدارة بالطلب خارج النطاق)، هنا تنبيه مبكر فقط
      final go = await confirmDialog(context,
          title: 'العنوان بعيد عن المحل', message: 'المسافة ${kmAr(d)} ونطاق توصيل المحل ${m.deliveryRadiusKm} كم. نحاول نرسل الطلب؟', confirm: 'أرسل');
      if (!go) return;
    }
    setState(() => _placing = true);
    app.cartNote = _note.text.trim();
    try {
      final order = await app.placeOrder();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: order.id, justPlaced: true)));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  static const _plum = Color(0xFF4A2A6B);
  static const _ink = Color(0xFF241631);
  static const _paperLine = Color(0xFFE3D8C8);

  /// صف شفاف على الخلفية الباذنجانية (العنوان، الدفع)
  Widget _darkRow({required IconData icon, required String label, required String value, String? extra, String? action, VoidCallback? onTap}) => Material(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(icon, color: WColors.lime, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: WText.caption.copyWith(color: Colors.white70)),
                  Text(value, style: WText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (extra != null) Text(extra, style: WText.caption.copyWith(color: Colors.white70), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (action != null) Text(action, style: WText.label.copyWith(color: WColors.lime, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _plum,
        appBar: AppBar(
          toolbarHeight: 68,
          backgroundColor: _plum,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          titleSpacing: 16,
          title: Row(children: [
            Material(
              color: Colors.white.withValues(alpha: 0.14),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Tooltip(message: 'رجوع', child: SizedBox(width: 44, height: 44, child: Icon(Icons.arrow_back_rounded, color: Colors.white))),
              ),
            ),
            const SizedBox(width: 12),
            Text('وصلك', style: WText.display.copyWith(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
          ]),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final m = app.cartMerchant;
            if (m == null || app.cart.isEmpty) {
              return Container(
                color: WColors.paper,
                child: EmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: 'وصلك فارغ',
                  message: 'ضيف أكل من أي مطعم وترجع هنا.',
                  action: WButton('رجوع للمطاعم', onPressed: () => Navigator.pop(context), kind: WButtonKind.secondary, expand: false),
                ),
              );
            }
            final a = app.selectedAddress;
            final minOrder = m.minOrder;
            final belowMin = app.cartSubtotal < minOrder;
            final total = app.cartSubtotal + m.deliveryFee;
            final saved = app.cart.fold<int>(0, (s, l) => s + (l.product.isOnOffer ? (l.product.compareAtPrice! - l.product.price) * l.qty : 0));
            return Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 16), children: [
                  // الوصل نفسه: ورقة بيضاء وأسفلها مسنّن
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: Text(m.name, style: WText.h2.copyWith(color: _ink, fontSize: 18, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('+ ضيف أكل')),
                        ]),
                        const Padding(padding: EdgeInsets.only(top: 4, bottom: 8), child: WDashedLine(color: _paperLine)),
                        for (final l in app.cart) _line(l, m),
                        const Padding(padding: EdgeInsets.only(top: 8, bottom: 8), child: WDashedLine(color: _paperLine)),
                        _sum('المنتجات', iqd(app.cartSubtotal)),
                        _sum('التوصيل', m.deliveryFee == 0 ? 'مجاني' : iqd(m.deliveryFee)),
                        if (saved > 0) _sum('وفّرت', '−${iqd(saved)}', color: const Color(0xFF4C6A00), bold: true),
                        const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: WDashedLine(color: _paperLine)),
                        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Expanded(child: Text('المجموع', style: WText.h2.copyWith(color: _ink, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2))),
                          Text(iqd(total), textDirection: TextDirection.ltr, style: WText.price.copyWith(color: _ink, fontSize: 24, fontWeight: FontWeight.w800, height: 1.2)),
                        ]),
                      ]),
                    ),
                    const WZigzag(color: Colors.white, height: 10, tooth: 12, up: false),
                  ]),
                  const SizedBox(height: 18),
                  _darkRow(
                    icon: Icons.location_on_outlined,
                    label: 'يوصل إلى',
                    value: a?.oneLine ?? 'اختار أو أضف عنوان',
                    extra: a != null && a.landmark.isNotEmpty ? landmarkAr(a.landmark) : null,
                    action: a == null ? 'إضافة' : 'تغيير',
                    onTap: () => pickAddressSheet(context, onAddNew: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressFormScreen()))),
                  ),
                  const SizedBox(height: 10),
                  _darkRow(icon: Icons.payments_outlined, label: 'الدفع', value: 'نقداً عند الاستلام'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _note,
                    maxLines: 2,
                    maxLength: 500,
                    style: WText.body.copyWith(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'ملاحظة للمطعم أو للمندوب (اختياري)',
                      hintStyle: WText.body.copyWith(color: Colors.white60),
                      counterStyle: WText.caption.copyWith(color: Colors.white60),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.1),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: WColors.lime, width: 1.5)),
                    ),
                  ),
                  if (belowMin) ...[
                    const SizedBox(height: 6),
                    StatusPill('الحد الأدنى للطلب من هذا المطعم ${iqd(minOrder)}', tone: PillTone.warning, icon: Icons.info_outline_rounded),
                  ],
                  if (!m.isOpenNow) ...[
                    const SizedBox(height: 6),
                    const StatusPill('المطعم مغلق هسه، ما يستقبل طلبات', tone: PillTone.danger, icon: Icons.schedule_rounded),
                  ],
                ]),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: SizedBox(
                    height: 60,
                    child: WButton(
                      'ثبّت الطلب',
                      onPressed: belowMin || a == null || !m.isOpenNow ? null : _place,
                      loading: _placing,
                      trailing: Text(iqd(total), style: WText.price.copyWith(color: _ink, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      );

  /// سطر بالوصل: الكمية (يمين) · الاسم والملاحظة · السعر (يسار)
  Widget _line(CartLine l, Merchant m) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Container(
            height: 36,
            decoration: BoxDecoration(color: const Color(0xFFF6F0E4), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _qtyBtn(Icons.add_rounded, 'زيد', () => app.add(m, l.product), _plum),
              SizedBox(width: 18, child: Text('${l.qty}', textAlign: TextAlign.center, style: WText.number.copyWith(fontSize: 15, color: _ink))),
              _qtyBtn(l.qty == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, 'نقّص', () => app.remove(l.product), const Color(0xFF6E6178)),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.product.name, style: WText.bodyStrong.copyWith(color: _ink, fontWeight: FontWeight.w700, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
              InkWell(
                onTap: () async {
                  final n = await promptText(context, title: 'ملاحظة على ${l.product.name}', initial: l.note, hint: 'مثلاً: حار، بدون مخللات');
                  if (n != null) app.setLineNote(l.product, n);
                },
                child: Text(l.note.isEmpty ? '+ ملاحظة' : l.note, style: WText.caption.copyWith(color: const Color(0xFF6E6178)), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Text(iqd(l.total).replaceAll(' د.ع', ''), textDirection: TextDirection.ltr, style: WText.bodyStrong.copyWith(color: _ink, fontWeight: FontWeight.w700, fontSize: 15)),
        ]),
      );

  Widget _qtyBtn(IconData i, String label, VoidCallback f, Color c) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: f,
        child: InkResponse(onTap: f, radius: 18, child: SizedBox(width: 32, height: 36, child: Icon(i, size: 17, color: c))),
      );

  Widget _sum(String k, String v, {Color? color, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: WText.body.copyWith(fontSize: 14, color: color ?? const Color(0xFF6E6178), fontWeight: bold ? FontWeight.w700 : null))),
          Text(v, textDirection: TextDirection.ltr, style: WText.body.copyWith(fontSize: 14, color: color ?? const Color(0xFF6E6178), fontWeight: bold ? FontWeight.w700 : null)),
        ]),
      );
}
