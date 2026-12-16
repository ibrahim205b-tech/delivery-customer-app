import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import '../main.dart';
import '../widgets.dart';

/// صفحة المحل: غلاف، بطاقة معلومات، أقسام داخلية، بحث، منتجات، وتفاصيل المنتج.
class MerchantPage extends StatefulWidget {
  const MerchantPage({super.key, required this.merchant});
  final Merchant merchant;
  @override
  State<MerchantPage> createState() => _MerchantPageState();
}

class _MerchantPageState extends State<MerchantPage> {
  late Merchant m = widget.merchant;
  late Future<(List<ProductCategory>, List<Product>)> _data = _load();
  final _scroll = ScrollController();
  final _bar = ValueNotifier<double>(0); // ظهور خلفية الشريط العلوي عند التمرير (0..1)
  String _query = '';
  String? _section;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _bar.value = ((_scroll.offset - 120) / 60).clamp(0.0, 1.0));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _bar.dispose();
    super.dispose();
  }

  Future<(List<ProductCategory>, List<Product>)> _load() async {
    final r = await Future.wait([catalogApi.productCategories(m.id), catalogApi.products(m.id), catalogApi.merchant(m.id)]);
    final fresh = r[2] as Merchant?;
    if (fresh != null && mounted) setState(() => m = fresh);
    return (r[0] as List<ProductCategory>, r[1] as List<Product>);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.viewPaddingOf(context).top;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: WColors.paper,
      appBar: PreferredSize(preferredSize: const Size.fromHeight(64), child: ValueListenableBuilder(valueListenable: _bar, builder: (context, t, _) => _topBar(t))),
      bottomNavigationBar: const CartBar(),
      body: FutureBuilder(
        future: _data,
        builder: (context, s) => CustomScrollView(controller: _scroll, slivers: [
          SliverToBoxAdapter(child: _header(top)),
          if (s.hasError)
            SliverFillRemaining(hasScrollBody: false, child: ErrorView(error: s.error!, onRetry: () => setState(() => _data = _load())))
          else if (!s.hasData)
            const SliverToBoxAdapter(child: SizedBox(height: 320, child: SkeletonList(count: 3, itemHeight: 104)))
          else
            ..._products(s.data!.$1, s.data!.$2),
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ]),
      ),
    );
  }

  /// أزرار مربعة بيضاء فوق الغلاف، وتظهر خلفية واسم المحل عند التمرير
  Widget _topBar(double t) => Container(
        decoration: BoxDecoration(
          color: WColors.surface.withValues(alpha: t),
          border: t >= 1 ? Border(bottom: BorderSide(color: WColors.line)) : null,
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                _square(Icons.arrow_back_rounded, 'رجوع', () => Navigator.pop(context), t),
                const SizedBox(width: 12),
                Expanded(
                  child: Opacity(opacity: t, child: Text(m.name, style: WText.h3.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ),
                _square(Icons.search_rounded, 'ابحث داخل المطعم', () {
                  setState(() => _searching = !_searching);
                  if (_searching && _scroll.hasClients && _scroll.offset > 160) _scroll.animateTo(160, duration: WDurations.base, curve: Curves.easeOut);
                }, t),
                const SizedBox(width: 8),
                ListenableBuilder(
                  listenable: app,
                  builder: (context, _) {
                    final fav = app.favorites.contains(m.id);
                    return _square(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, fav ? 'شيل من المفضلة' : 'أضف للمفضلة',
                        () => runAction(context, () => app.toggleFavorite(m.id)), t,
                        color: fav ? WColors.coral : null);
                  },
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _square(IconData icon, String tip, VoidCallback onTap, double t, {Color? color}) => Tooltip(
        message: tip,
        child: Material(
          color: Color.lerp(WColors.surface, WColors.surfaceAlt, t),
          borderRadius: BorderRadius.circular(14),
          elevation: t < 1 ? 2 : 0,
          shadowColor: const Color(0x330E1838),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 22, color: color ?? WColors.fg)),
          ),
        ),
      );

  /// الغلاف + بطاقة المعلومات اللي تركب عليه
  Widget _header(double top) {
    final coverH = 210 + top;
    return Stack(children: [
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: coverH,
        child: Stack(fit: StackFit.expand, children: [
          if (m.coverUrl != null)
            WImage(m.coverUrl, radius: 0, height: coverH)
          else
            Container(
              color: WColors.night,
              alignment: AlignmentDirectional.centerEnd,
              padding: const EdgeInsets.all(24),
              child: Opacity(opacity: 0.14, child: Icon(categoryIcon(m.categoryId), size: 150, color: WColors.white)),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x550E1838), Colors.transparent, Color(0x220E1838)])),
          ),
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(16, coverH - 44, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _infoCard(),
          AnimatedSize(
            duration: WDurations.base,
            child: (_searching || _query.isNotEmpty)
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextField(
                      autofocus: _query.isEmpty,
                      onChanged: (v) => setState(() => _query = v.trim()),
                      decoration: InputDecoration(
                        hintText: 'ابحث داخل المطعم',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        filled: true,
                        fillColor: WColors.surface,
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    ]);
  }

  Widget _infoCard() {
    final open = m.isOpenNow;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      decoration: BoxDecoration(
        color: WColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: WColors.line),
        boxShadow: const [BoxShadow(color: Color(0x140E1838), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          MerchantLogo(name: m.name, url: m.logoUrl, size: 54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: WText.h2.copyWith(fontSize: 20, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (m.description.isNotEmpty) Text(m.description, style: WText.small.copyWith(color: WColors.inkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: open ? WColors.limeSoft : WColors.dangerSoft, borderRadius: BorderRadius.circular(99)),
            child: Text(open ? 'مفتوح' : 'مغلق', style: WText.label.copyWith(color: open ? WColors.limeDeep : WColors.coral, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _stat(m.ratingCount > 0 ? m.ratingAvg.toStringAsFixed(1) : '—', m.ratingCount > 0 ? '${m.ratingCount} تقييم' : 'بدون تقييم', star: true),
          const SizedBox(width: 8),
          _stat('${m.etaMinutes(distanceTo(m) ?? 2)} د', 'وقت التوصيل'),
          const SizedBox(width: 8),
          _stat(m.deliveryFee == 0 ? 'مجاني' : iqd(m.deliveryFee).replaceAll(' د.ع', ''), 'أجور التوصيل'),
        ]),
        Row(children: [
          if (m.minOrder > 0) Text('أقل طلب ${iqd(m.minOrder)}', style: WText.caption),
          const Spacer(),
          TextButton.icon(onPressed: _showInfo, icon: const Icon(Icons.info_outline_rounded, size: 18), label: const Text('المعلومات')),
        ]),
      ]),
    );
  }

  Widget _stat(String value, String label, {bool star = false}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(color: WColors.surfaceAlt, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (star) ...[const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF2A516)), const SizedBox(width: 3)],
              Flexible(child: Text(value, style: WText.number.copyWith(fontSize: 15, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 2),
            Text(label, style: WText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  void _showInfo() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(m.name, style: WText.h2),
              const SizedBox(height: 12),
              if (m.addressText.isNotEmpty) InfoRow(icon: Icons.place_outlined, text: m.addressText),
              if (m.phone.isNotEmpty) ...[const SizedBox(height: 6), InfoRow(icon: Icons.phone_outlined, text: m.phone)],
              const SizedBox(height: 14),
              SizedBox(
                height: 160,
                child: ClipRRect(
                  borderRadius: WRadius.all(WRadius.lg),
                  child: WMap(markers: [WMarker(LatLng(m.lat, m.lng), kind: WMarkerKind.store, icon: categoryIcon(m.categoryId))], zoom: 15.5, interactive: false),
                ),
              ),
              const SizedBox(height: 8),
              WButton('افتح الموقع بالخرائط', kind: WButtonKind.secondary, compact: true, icon: Icons.navigation_outlined, onPressed: () => openInMaps(m.lat, m.lng, label: m.name)),
              const SizedBox(height: 14),
              Text('أوقات العمل', style: WText.h3),
              const SizedBox(height: 6),
              if (m.workingHours.isEmpty) Text('مفتوح طول اليوم', style: WText.small),
              for (var d = 0; d < 7; d++)
                if (m.workingHours['$d'] != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      SizedBox(width: 90, child: Text(weekdaysAr[d], style: (DateTime.now().weekday % 7 == d) ? WText.bodyStrong : WText.body)),
                      Text(m.workingHours['$d']!.closed ? 'مسكّر' : '${m.workingHours['$d']!.open} - ${m.workingHours['$d']!.close}',
                          style: WText.body.copyWith(color: WColors.inkMuted), textDirection: TextDirection.ltr),
                    ]),
                  ),
            ]),
          ),
        ),
      );

  List<Widget> _products(List<ProductCategory> cats, List<Product> products) {
    if (products.isEmpty) {
      return const [SliverToBoxAdapter(child: EmptyView(icon: Icons.inventory_2_outlined, title: 'ما اكو منتجات بعد', message: 'المحل لسه ما ضاف منتجاته.'))];
    }
    final q = _query;
    var list = products.where((p) => q.isEmpty || p.name.contains(q) || p.description.contains(q)).toList();
    final usedCats = cats.where((c) => products.any((p) => p.categoryId == c.id)).toList();
    final hasUncategorized = products.any((p) => p.categoryId == null || !cats.any((c) => c.id == p.categoryId));
    if (_section != null) list = list.where((p) => _section == '_' ? !usedCats.any((c) => c.id == p.categoryId) : p.categoryId == _section).toList();

    final groups = <(String, List<Product>)>[
      for (final c in usedCats)
        if (list.any((p) => p.categoryId == c.id)) (c.name, list.where((p) => p.categoryId == c.id).toList()),
      if (list.any((p) => !usedCats.any((c) => c.id == p.categoryId)))
        (usedCats.isEmpty ? 'القائمة' : 'أخرى', list.where((p) => !usedCats.any((c) => c.id == p.categoryId)).toList()),
    ];

    Widget chip(String label, bool sel, VoidCallback f) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Material(
            color: sel ? WColors.blue : WColors.surface,
            shape: StadiumBorder(side: BorderSide(color: sel ? WColors.blue : WColors.line)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: f,
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                child: Text(label, style: WText.label.copyWith(color: sel ? WColors.white : WColors.fg, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        );

    return [
      if (usedCats.length > 1 || (usedCats.isNotEmpty && hasUncategorized))
        SliverToBoxAdapter(
          child: SizedBox(
            height: 60,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
              chip('الكل', _section == null, () => setState(() => _section = null)),
              for (final c in usedCats) chip(c.name, _section == c.id, () => setState(() => _section = c.id)),
              if (hasUncategorized) chip('أخرى', _section == '_', () => setState(() => _section = '_')),
            ]),
          ),
        ),
      if (list.isEmpty) SliverToBoxAdapter(child: EmptyView(icon: Icons.search_off_rounded, title: 'ما لگينا "$q"')),
      for (final g in groups) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
            child: Row(children: [
              Text(g.$1, style: WText.h2.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text('${g.$2.length}', style: WText.caption),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: g.$2.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _ProductTile(merchant: m, product: g.$2[i]),
          ),
        ),
      ],
    ];
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.merchant, required this.product});
  final Merchant merchant;
  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final available = p.isAvailable && (p.stock == null || p.stock! > 0);
    return Opacity(
      opacity: available ? 1 : 0.5,
      child: Material(
        color: WColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: WColors.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showProductSheet(context, merchant, p),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: SizedBox(
                  height: 98,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: WText.h3.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (p.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(p.description, style: WText.small.copyWith(color: WColors.inkMuted), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                    const Spacer(),
                    Row(children: [
                      Text(iqd(p.price), style: WText.price.copyWith(color: WColors.link, fontWeight: FontWeight.w800)),
                      if (p.isOnOffer) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(iqd(p.compareAtPrice!),
                              maxLines: 1, softWrap: false, overflow: TextOverflow.fade,
                              style: WText.caption.copyWith(decoration: TextDecoration.lineThrough, decorationColor: WColors.inkFaint, color: WColors.inkFaint)),
                        ),
                      ],
                      if (!available) ...[const SizedBox(width: 8), const StatusPill('غير متوفر')],
                      if (available && p.stock != null && p.stock! <= 5) ...[const SizedBox(width: 8), StatusPill('باقي ${p.stock}', tone: PillTone.warning)],
                    ]),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              // الصورة وزر الإضافة راكب على زاويتها
              SizedBox(
                width: 96,
                height: 98,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 86,
                    child: WImage(p.imageUrl, width: 96, height: 86, radius: 14, fallbackIcon: categoryIcon(merchant.categoryId)),
                  ),
                  if (p.isOnOffer)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: WColors.lime, borderRadius: BorderRadius.circular(8)),
                        child: Text('خصم ${p.discountPercent}٪', style: WText.caption.copyWith(color: WColors.white, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  if (available)
                    Positioned(
                      left: 4,
                      bottom: 0,
                      child: ListenableBuilder(
                        listenable: app,
                        builder: (context, _) => _AddButton(
                          qty: app.cartMerchant?.id == merchant.id ? app.qtyOf(p.id) : 0,
                          onAdd: () => addToCart(context, merchant, p),
                          onRemove: () => app.remove(p),
                        ),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// زر الإضافة على صورة المنتج: "+" فيروزي، ويصير عداد أزرق بعد الإضافة
class _AddButton extends StatelessWidget {
  const _AddButton({required this.qty, required this.onAdd, required this.onRemove});
  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  Widget _tap(IconData i, VoidCallback f, String label) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: f,
        child: InkResponse(
          onTap: () {
            HapticFeedback.selectionClick();
            f();
          },
          radius: 18,
          child: SizedBox(width: 30, height: 34, child: Icon(i, size: 18, color: WColors.white)),
        ),
      );

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: WDurations.base,
        transitionBuilder: (c, a) => ScaleTransition(scale: a, alignment: Alignment.centerLeft, child: c),
        child: Container(
          key: ValueKey(qty == 0),
          height: 34,
          decoration: BoxDecoration(
            color: qty == 0 ? WColors.lime : WColors.blue,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: WColors.surface, width: 2),
            boxShadow: const [BoxShadow(color: Color(0x260E1838), blurRadius: 8, offset: Offset(0, 3))],
          ),
          child: qty == 0
              ? _tap(Icons.add_rounded, onAdd, 'أضف للسلة')
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  _tap(qty == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, onRemove, 'نقّص'),
                  Text('$qty', style: WText.number.copyWith(fontSize: 14, color: WColors.white, fontWeight: FontWeight.w800)),
                  _tap(Icons.add_rounded, onAdd, 'زيد'),
                ]),
        ),
      );
}

/// تفاصيل الوجبة: صورة كبيرة، الوصف، ملاحظة للمطعم، الكمية، والإضافة
Future<void> showProductSheet(BuildContext context, Merchant m, Product p) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: WColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
      builder: (c) => _ProductSheet(merchant: m, product: p),
    );

class _ProductSheet extends StatefulWidget {
  const _ProductSheet({required this.merchant, required this.product});
  final Merchant merchant;
  final Product product;
  @override
  State<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<_ProductSheet> {
  int _qty = 1;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final available = p.isAvailable && (p.stock == null || p.stock! > 0);
    final maxQty = p.stock ?? 99;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Stack(children: [
                  SizedBox(height: 230, width: double.infinity, child: WImage(p.imageUrl, radius: 0, width: double.infinity, height: 230, fallbackIcon: categoryIcon(widget.merchant.categoryId))),
                  Positioned(
                    top: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(width: 40, height: 5, decoration: BoxDecoration(color: const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(3))),
                    ),
                  ),
                  PositionedDirectional(
                    top: 20,
                    end: 16,
                    child: Material(
                      color: WColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(context),
                        child: Tooltip(message: 'إغلاق', child: SizedBox(width: 44, height: 44, child: Icon(Icons.close_rounded, color: WColors.fg))),
                      ),
                    ),
                  ),
                  if (p.isOnOffer)
                    PositionedDirectional(
                      bottom: 14,
                      start: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: WColors.lime, borderRadius: BorderRadius.circular(99)),
                        child: Text('خصم ${p.discountPercent}٪', style: WText.label.copyWith(color: WColors.white, fontWeight: FontWeight.w800)),
                      ),
                    ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(p.name, style: WText.h1.copyWith(fontSize: 22, fontWeight: FontWeight.w800)),
                    if (p.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(p.description, style: WText.body.copyWith(color: WColors.inkMuted, height: 1.6)),
                    ],
                    const SizedBox(height: 12),
                    Row(children: [
                      Text(iqd(p.price), style: WText.price.copyWith(fontSize: 20, color: WColors.link, fontWeight: FontWeight.w800)),
                      if (p.isOnOffer) ...[
                        const SizedBox(width: 10),
                        Text(iqd(p.compareAtPrice!), style: WText.body.copyWith(decoration: TextDecoration.lineThrough, decorationColor: WColors.inkFaint, color: WColors.inkFaint)),
                      ],
                    ]),
                    const SizedBox(height: 18),
                    Text('ملاحظة للمطعم', style: WText.bodyStrong),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _note,
                      decoration: InputDecoration(
                        hintText: 'مثلاً: حار، بدون بصل',
                        filled: true,
                        fillColor: WColors.surfaceAlt,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                        prefixIcon: Icon(Icons.edit_note_rounded, color: WColors.inkFaint),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: WColors.blue, width: 1.5)),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            decoration: BoxDecoration(color: WColors.surface, border: Border(top: BorderSide(color: WColors.line))),
            child: available
                ? Row(children: [
                    Container(
                      height: 56,
                      decoration: BoxDecoration(color: WColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: WColors.line, width: 1.5)),
                      child: Row(children: [
                        IconButton(tooltip: 'نقّص', onPressed: _qty > 1 ? () => setState(() => _qty--) : null, icon: Icon(Icons.remove_rounded, color: _qty > 1 ? WColors.fg : WColors.inkFaint)),
                        SizedBox(width: 26, child: Text('$_qty', textAlign: TextAlign.center, style: WText.number.copyWith(fontSize: 18, fontWeight: FontWeight.w800))),
                        IconButton(tooltip: 'زيد', onPressed: _qty < maxQty ? () => setState(() => _qty++) : null, icon: Icon(Icons.add_rounded, color: WColors.link)),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: WButton(
                        'أضف للسلة',
                        trailing: Text(iqd(p.price * _qty), style: WText.price.copyWith(color: WColors.ink)),
                        onPressed: () async {
                          for (var i = 0; i < _qty; i++) {
                            await addToCart(context, widget.merchant, p);
                            if (app.cartMerchant?.id != widget.merchant.id) return; // المستخدم رفض تفريغ السلة
                          }
                          if (_note.text.trim().isNotEmpty) app.setLineNote(p, _note.text.trim());
                          if (context.mounted) Navigator.pop(context);
                        },
                      ),
                    ),
                  ])
                : const StatusPill('هذا المنتج غير متوفر هسه', tone: PillTone.warning),
          ),
        ]),
      ),
    );
  }
}
