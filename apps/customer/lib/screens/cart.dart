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

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
        padding: padding,
        decoration: BoxDecoration(color: WColors.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: WColors.line)),
        child: child,
      );

  Widget _tile(IconData icon, Color bg, Color fg) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: fg, size: 22),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: WColors.paper,
        appBar: AppBar(
          toolbarHeight: 72,
          backgroundColor: WColors.paper,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          titleSpacing: 16,
          title: Row(children: [
            Material(
              color: WColors.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: WColors.line)),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.pop(context),
                child: Tooltip(message: 'رجوع', child: SizedBox(width: 44, height: 44, child: Icon(Icons.arrow_back_rounded, color: WColors.fg))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ListenableBuilder(
                listenable: app,
                builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('السلة', style: WText.h2.copyWith(fontWeight: FontWeight.w800)),
                  if (app.cartMerchant != null && app.cart.isNotEmpty)
                    Text('من ${app.cartMerchant!.name}', style: WText.small.copyWith(color: WColors.inkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ),
          ]),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final m = app.cartMerchant;
            if (m == null || app.cart.isEmpty) {
              return EmptyView(
                icon: Icons.shopping_bag_outlined,
                title: 'سلتك فارغة',
                message: 'ضيف أكل من أي مطعم وترجع هنا.',
                action: WButton('رجوع للمطاعم', onPressed: () => Navigator.pop(context), kind: WButtonKind.secondary, expand: false),
              );
            }
            final a = app.selectedAddress;
            final minOrder = m.minOrder;
            final belowMin = app.cartSubtotal < minOrder;
            final total = app.cartSubtotal + m.deliveryFee;
            final saved = app.cart.fold<int>(0, (s, l) => s + (l.product.isOnOffer ? (l.product.compareAtPrice! - l.product.price) * l.qty : 0));
            return Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  _card(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var i = 0; i < app.cart.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: WColors.line),
                        _line(app.cart[i], m),
                      ],
                      Divider(height: 1, color: WColors.line),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.add_rounded, size: 20),
                          label: const Text('أضف أكل ثاني'),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _card(
                    padding: const EdgeInsets.all(14),
                    child: InkWell(
                      onTap: () => pickAddressSheet(context, onAddNew: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressFormScreen()))),
                      child: Row(children: [
                        _tile(Icons.location_on_rounded, WColors.blueSoft, WColors.link),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('التوصيل إلى', style: WText.caption),
                            Text(a?.oneLine ?? 'اختار أو أضف عنوان', style: WText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                            if (a != null && a.landmark.isNotEmpty) Text(landmarkAr(a.landmark), style: WText.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                        Text(a == null ? 'إضافة' : 'تغيير', style: WText.label.copyWith(color: WColors.link, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _card(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      _tile(Icons.payments_outlined, WColors.limeSoft, WColors.limeDeep),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('طريقة الدفع', style: WText.caption),
                          Text('نقداً عند الاستلام', style: WText.bodyStrong),
                        ]),
                      ),
                      Icon(Icons.check_circle_rounded, color: WColors.limeDeep),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _note,
                    maxLines: 2,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'ملاحظة للمطعم أو للمندوب (اختياري)',
                      filled: true,
                      fillColor: WColors.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: WColors.line)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: WColors.line)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _card(
                    child: Column(children: [
                      _sum('المنتجات', iqd(app.cartSubtotal)),
                      _sum('التوصيل', m.deliveryFee == 0 ? 'مجاني' : iqd(m.deliveryFee)),
                      if (saved > 0) _sum('وفّرت', iqd(saved), color: WColors.limeDeep),
                      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1, color: WColors.line)),
                      _sum('المجموع', iqd(total), strong: true),
                    ]),
                  ),
                  if (belowMin) ...[
                    const SizedBox(height: 10),
                    StatusPill('الحد الأدنى للطلب من هذا المطعم ${iqd(minOrder)}', tone: PillTone.warning, icon: Icons.info_outline_rounded),
                  ],
                  if (!m.isOpenNow) ...[
                    const SizedBox(height: 10),
                    const StatusPill('المطعم مغلق هسه، ما يستقبل طلبات', tone: PillTone.danger, icon: Icons.schedule_rounded),
                  ],
                ]),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: BoxDecoration(color: WColors.paper, border: Border(top: BorderSide(color: WColors.line))),
                  child: SizedBox(
                    height: 58,
                    child: WButton(
                      'تأكيد الطلب',
                      onPressed: belowMin || a == null || !m.isOpenNow ? null : _place,
                      loading: _placing,
                      trailing: Text(iqd(total), style: WText.price.copyWith(color: WColors.ink, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      );

  Widget _line(CartLine l, Merchant m) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          WImage(l.product.imageUrl, width: 56, height: 56, radius: 14, fallbackIcon: categoryIcon(m.categoryId)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.product.name, style: WText.bodyStrong.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(iqd(l.total), style: WText.price.copyWith(fontSize: 14, color: WColors.link, fontWeight: FontWeight.w800)),
              InkWell(
                onTap: () async {
                  final n = await promptText(context, title: 'ملاحظة على ${l.product.name}', initial: l.note, hint: 'مثلاً: حار، بدون مخللات');
                  if (n != null) app.setLineNote(l.product, n);
                },
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(l.note.isEmpty ? '+ ملاحظة' : '✎ ${l.note}', style: WText.caption.copyWith(color: WColors.inkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          QtyStepper(qty: l.qty, onAdd: () => app.add(m, l.product), onRemove: () => app.remove(l.product)),
        ]),
      );

  Widget _sum(String k, String v, {bool strong = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: strong ? WText.bodyStrong.copyWith(fontWeight: FontWeight.w800) : WText.body.copyWith(color: color ?? WColors.inkMuted))),
          Text(v, style: strong ? WText.price.copyWith(fontSize: 18, fontWeight: FontWeight.w800) : WText.bodyStrong.copyWith(color: color)),
        ]),
      );
}
