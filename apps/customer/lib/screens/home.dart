import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import '../features.dart';
import '../main.dart';
import '../widgets.dart';
import 'account.dart';
import 'errand.dart';
import 'home_services.dart';
import 'merchant_list.dart';
import 'merchant_page.dart';
import 'notifications.dart';
import 'order_tracking.dart';
import 'rides.dart';
import 'search.dart';

/// يفتح القسم بالشاشة المناسبة لطبيعة الخدمة
void openCategory(BuildContext context, MerchantCategory c) {
  final Widget page = switch (c.kind) {
    CategoryKind.store => MerchantListScreen(category: c),
    CategoryKind.homeService => const HomeServicesScreen(),
    CategoryKind.ride => RideRequestScreen(vehicle: c.id == 'tuktuk' ? VehicleType.tuktuk : VehicleType.taxi),
    CategoryKind.courier => const ErrandRequestScreen(kind: TaskKind.courier),
    CategoryKind.parcel => const ErrandRequestScreen(kind: TaskKind.parcel),
  };
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

void openMerchant(BuildContext context, Merchant m) => Navigator.push(context, MaterialPageRoute(builder: (_) => MerchantPage(merchant: m)));

// =====================================================================
// الصفحة الرئيسية — تصميم «كاشي» المعتمد
//
// الترتيب: الرأس (العنوان، الإشعارات) ← «واصل يوصلك وين ما جنت» ← البحث ← [طلبك الشغّال]
//   ← بانر العروض (أزرق بنقش الكاشي) ← أصناف الأكل ← مطاعم قريبة منك ← عروض خاصة.
// حالياً للمطاعم فقط ([kRestaurantsOnly])؛ أقسام الخدمات الأخرى تظهر فقط إذا انطفى المفتاح.
// الألوان ثابتة (الصفحة مصممة للوضع الفاتح).
// =====================================================================

class _R {
  static const page = Color(0xFFFFFFFF);
  static const ink = Color(0xFF0E1838);
  static const sub = Color(0xFF5A6482);
  static const muted = Color(0xFF8A93AE);
  static const line = Color(0xFFE3E8F4);
  static const field = Color(0xFFF2F5FC);
  static const red = Color(0xFF1B3FA0); // الأزرق: لون التمييز بتصميم «كاشي»
  static const teal = Color(0xFF12A5A0);
  static const peachFood = Color(0xFFF2F5FC);
  static const peachTaxi = Color(0xFFF2F5FC);
  static const tile = Color(0xFFF2F5FC);
  static const shadow = [BoxShadow(color: Color(0x0F0E1838), blurRadius: 14, offset: Offset(0, 4))];
}

TextStyle _t(double size, {FontWeight w = FontWeight.w700, Color color = _R.ink, double? height}) =>
    WText.body.copyWith(fontSize: size, fontWeight: w, color: color, height: height);

/// سهم ">" ثابت الاتجاه كما في المرجع
Widget _chevron(IconData icon, double size, Color color) =>
    Directionality(textDirection: TextDirection.ltr, child: Icon(icon, size: size, color: color));

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.unread});
  final int unread;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _data = _load();

  Future<_HomeData> _load() async {
    final r = await Future.wait<Object>([
      catalogApi.activePromotions().catchError((_) => <Promotion>[]),
      // العروض تحتاج ترحيل 0018؛ إذا ما مطبّق يرجع فارغاً بدل ما يكسر الصفحة
      catalogApi.offers(areaId: app.selectedAreaId).catchError((_) => <(Product, Merchant)>[]),
      customerApi.myOrders(limit: 3).catchError((_) => <Order>[]),
      catalogApi.merchants(categoryId: 'restaurants', areaId: app.selectedAreaId, limit: 8).catchError((_) => <Merchant>[]),
    ]);
    return _HomeData(r[0] as List<Promotion>, r[1] as List<(Product, Merchant)>, r[2] as List<Order>, r[3] as List<Merchant>);
  }

  Future<void> _refresh() async {
    await app.load();
    final f = _load();
    setState(() => _data = f);
    await f.then((_) {}, onError: (_) {});
  }

  void _openRestaurants() {
    final c = _cat('restaurants');
    if (c == null) return showInfo(context, 'المطاعم غير متاحة حالياً.');
    openCategory(context, c);
  }

  void _openSection(String id, String name) {
    if (id == 'bakery_sweets') {
      final cats = [_cat('bakery'), _cat('sweets')].whereType<MerchantCategory>().toList();
      if (cats.isEmpty) return showInfo(context, 'قسم $name غير متاح حالياً.');
      final first = cats.first;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MerchantListScreen(
            category: MerchantCategory(id: 'bakery', name: name, kind: CategoryKind.store, icon: first.icon, sort: first.sort, isActive: true),
            categoryIds: [for (final c in cats) c.id],
          ),
        ),
      );
      return;
    }
    final c = _cat(id);
    if (c == null) return showInfo(context, 'قسم $name غير متاح حالياً.');
    openCategory(context, c);
  }

  /// اسم العنوان المختار (أو المنطقة) لسطر «التوصيل إلى»
  String _placeLabel() {
    final a = app.addresses.where((x) => x.isDefault).firstOrNull ?? app.addresses.firstOrNull;
    final area = app.selectedArea?.name ?? '';
    if (a != null && a.label.isNotEmpty) return area.isEmpty ? a.label : '${a.label}، $area';
    return area.isEmpty ? 'اختار عنوانك' : area;
  }

  void _openTaxi() {
    final c = _cat('taxi');
    if (c == null) return showInfo(context, 'خدمة التكسي غير متاحة حالياً.');
    openCategory(context, c);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _R.page,
        bottomNavigationBar: const CartBar(),
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
          child: ListenableBuilder(
            listenable: app,
            builder: (context, _) {
              if (app.loadError != null && !app.loaded) return SafeArea(child: ErrorView(error: app.loadError!, onRetry: _refresh));
              return SafeArea(
                bottom: false,
                child: RefreshIndicator(
                  color: _R.red,
                  onRefresh: _refresh,
                  child: FutureBuilder<_HomeData>(
                    future: _data,
                    builder: (context, s) {
                      final d = s.data;
                      final active = d?.recent.where((o) => o.status.isActive).firstOrNull;
                      return ListView(padding: const EdgeInsets.only(bottom: 16), children: [
                        _KHeader(
                          unread: widget.unread,
                          place: _placeLabel(),
                          onPlace: () => pickAddressSheet(context, onAddNew: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressFormScreen()))),
                          onBell: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'واصل يوصلك'),
                              TextSpan(text: ' وين ما جنت.', style: _t(22, w: FontWeight.w800, color: _R.red, height: 1.25)),
                            ]),
                            style: _t(22, w: FontWeight.w800, height: 1.25),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _KSearch(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen()))),
                        if (active != null) _LiveOrderStrip(order: active, onClosed: () => setState(() => _data = _load())),
                        const SizedBox(height: 16),
                        _KBanner(offers: d?.offers ?? const [], promos: d?.promotions ?? const [], onRestaurants: _openRestaurants),
                        const SizedBox(height: 16),
                        const _KFoodRow(),
                        if (!kRestaurantsOnly) ...[
                          const SizedBox(height: 16),
                          _Services(onRestaurants: _openRestaurants, onTaxi: _openTaxi),
                          const SizedBox(height: 12),
                          _MoreSections(onOpen: _openSection),
                        ],
                        const SizedBox(height: 20),
                        _Nearby(list: d?.restaurants, onAll: _openRestaurants),
                        const SizedBox(height: 22),
                        _OffersSection(offers: d?.offers, error: s.hasError),
                      ]);
                    },
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class _HomeData {
  _HomeData(this.promotions, this.offers, this.recent, this.restaurants);
  final List<Promotion> promotions;
  final List<(Product, Merchant)> offers;
  final List<Order> recent;
  final List<Merchant> restaurants;
}

// ---------------------------------------------------------------------
// «كاشي»: الرأس — علامة واصل + التوصيل إلى (يمين) · الإشعارات (يسار)
// ---------------------------------------------------------------------
class _KHeader extends StatelessWidget {
  const _KHeader({required this.unread, required this.place, required this.onPlace, required this.onBell});
  final int unread;
  final String place;
  final VoidCallback onPlace;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Row(children: [
          const _BrandMark(size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              button: true,
              label: 'التوصيل إلى: $place',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onPlace,
                behavior: HitTestBehavior.opaque,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('التوصيل إلى', style: _t(12, w: FontWeight.w500, color: _R.sub, height: 1.3)),
                  Row(children: [
                    Flexible(child: Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, w: FontWeight.w700, height: 1.3))),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: _R.ink),
                  ]),
                ]),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: unread > 0 ? 'الإشعارات، $unread غير مقروءة' : 'الإشعارات',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onBell,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: _R.line, width: 1.5)),
                child: Stack(clipBehavior: Clip.none, children: [
                  const Center(child: Icon(Icons.notifications_none_rounded, size: 22, color: _R.ink)),
                  if (unread > 0)
                    PositionedDirectional(
                      top: -5,
                      end: -5,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(color: _R.teal, borderRadius: BorderRadius.circular(9)),
                        alignment: Alignment.center,
                        child: Text(unread > 99 ? '99+' : '$unread', style: _t(10.5, color: Colors.white, height: 1)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// علامة واصل: مربع أزرق مدوّر فيه شيفرون الشعار ">"
class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: _R.red, borderRadius: BorderRadius.circular(size * 0.3)),
        child: CustomPaint(painter: _ChevronPainter(color: Colors.white, stroke: size * 0.11)),
      );
}

/// شيفرون ">" واحد بوسط المساحة
class _ChevronPainter extends CustomPainter {
  _ChevronPainter({required this.color, required this.stroke});
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..moveTo(w * 0.42, h * 0.28)..lineTo(w * 0.64, h * 0.5)..lineTo(w * 0.42, h * 0.72), p);
  }

  @override
  bool shouldRepaint(covariant _ChevronPainter old) => old.color != color || old.stroke != stroke;
}

class _KSearch extends StatelessWidget {
  const _KSearch({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Semantics(
          button: true,
          label: 'ابحث عن مطعم أو أكلة',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: _R.field, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                const Icon(Icons.search_rounded, size: 21, color: _R.red),
                const SizedBox(width: 10),
                Text('ابحث عن مطعم أو أكلة', style: _t(15, w: FontWeight.w400, color: _R.sub)),
              ]),
            ),
          ),
        ),
      );
}

/// نقش البانر: شيفرونات صغيرة ">" متكررة بالأبيض الشفاف (من شعار واصل)
class _GirihPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const cell = 30.0;
    var row = 0;
    for (var y = 0.0; y < size.height + cell; y += cell, row++) {
      final shift = row.isEven ? 0.0 : cell / 2;
      for (var x = -cell; x < size.width + cell; x += cell) {
        final cx = x + shift, cy = y + cell / 2;
        canvas.drawPath(Path()..moveTo(cx - 4, cy - 7)..lineTo(cx + 4, cy)..lineTo(cx - 4, cy + 7), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// البانر الأزرق: أكبر خصم حقيقي + عروض الإدارة، وإذا ما اكو شي شريحة واصل.
class _KBanner extends StatefulWidget {
  const _KBanner({required this.offers, required this.promos, required this.onRestaurants});
  final List<(Product, Merchant)> offers;
  final List<Promotion> promos;
  final VoidCallback onRestaurants;
  @override
  State<_KBanner> createState() => _KBannerState();
}

class _KBannerState extends State<_KBanner> {
  final _ctrl = PageController();
  Timer? _auto;
  int _page = 0;

  (Product, Merchant)? get _best {
    if (widget.offers.isEmpty) return null;
    return widget.offers.reduce((a, b) => a.$1.discountPercent >= b.$1.discountPercent ? a : b);
  }

  int get _count => 1 + widget.promos.length;

  @override
  void initState() {
    super.initState();
    _auto = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _count < 2 || !_ctrl.hasClients) return;
      _ctrl.animateToPage((_page + 1) % _count, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Widget _slide({required Widget image, required String tag, required String title, String? sub, required VoidCallback onTap, required String label}) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            color: _R.red,
            child: Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: _GirihPainter()),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FractionallySizedBox(widthFactor: 0.46, heightFactor: 1, child: image),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: 0.54,
                  heightFactor: 1,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 10, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(color: _R.teal, borderRadius: BorderRadius.circular(99)),
                        child: Text(tag, style: _t(11, w: FontWeight.w600, color: Colors.white, height: 1.4)),
                      ),
                      const SizedBox(height: 8),
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(20, w: FontWeight.w800, color: Colors.white, height: 1.2)),
                      if (sub != null) ...[
                        const SizedBox(height: 6),
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, w: FontWeight.w500, color: Colors.white.withValues(alpha: 0.85))),
                      ],
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _first(BuildContext context) {
    final best = _best;
    if (best == null) {
      return _slide(
        image: Container(color: const Color(0xFF16224A), child: Image.asset('assets/home/banner_food.png', fit: BoxFit.cover, alignment: Alignment.centerLeft)),
        tag: 'واصل',
        title: 'أطيب مطاعم\nمنطقتك',
        sub: 'اطلب هسه ويوصلك لباب البيت',
        onTap: widget.onRestaurants,
        label: 'أطيب مطاعم منطقتك، اطلب الآن',
      );
    }
    final (p, m) = best;
    final asset = _offerAsset(p.name);
    final img = p.images.isNotEmpty
        ? WImage(p.images.first, radius: 0)
        : asset != null
            ? Image.asset(asset, fit: BoxFit.cover)
            : Image.asset('assets/home/banner_food.png', fit: BoxFit.cover);
    return _slide(
      image: img,
      tag: 'عرض اليوم',
      title: '${p.name}\nبخصم ${p.discountPercent}٪',
      sub: m.name,
      onTap: () => showProductSheet(context, m, p),
      label: '${p.name} بخصم ${p.discountPercent}٪ من ${m.name}',
    );
  }

  Widget _promo(BuildContext context, Promotion promo) => _slide(
        image: (promo.imageUrl ?? '').isNotEmpty ? WImage(promo.imageUrl, radius: 0, fallbackColor: const Color(0xFF16224A)) : Image.asset('assets/home/banner_food.png', fit: BoxFit.cover),
        tag: 'عرض',
        title: promo.title,
        sub: promo.description.isEmpty ? null : promo.description,
        label: promo.title,
        onTap: () async {
          final mid = promo.merchantId;
          if (mid == null) return widget.onRestaurants();
          final m = await catalogApi.merchant(mid).catchError((_) => null);
          if (m != null && context.mounted) openMerchant(context, m);
        },
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          height: 156,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(children: [
              PageView(
                controller: _ctrl,
                onPageChanged: (i) => setState(() => _page = i),
                children: [_first(context), for (final p in widget.promos) _promo(context, p)],
              ),
              if (_count > 1)
                PositionedDirectional(
                  start: 18,
                  bottom: 12,
                  child: Row(children: [
                    for (var i = 0; i < _count; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsetsDirectional.only(end: 5),
                        width: i == _page ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(color: i == _page ? Colors.white : Colors.white54, borderRadius: BorderRadius.circular(3)),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
      );
}

/// أصناف الأكل: كل صنف يفتح البحث الحقيقي بكلمته
class _KFoodRow extends StatelessWidget {
  const _KFoodRow();
  static const _items = [
    ('مشاوي', 'assets/home/cat_grills.jpg'),
    ('برغر', 'assets/home/cat_burger.jpg'),
    ('بيتزا', 'assets/home/cat_pizza.jpg'),
    ('شاورما', 'assets/home/cat_shawarma.jpg'),
  ];

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                button: true,
                label: _items[i].$1,
                excludeSemantics: true,
                child: Pressable(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: _items[i].$1))),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDCE2F2), width: 1.5)),
                    child: Column(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(height: 52, width: double.infinity, child: Image.asset(_items[i].$2, fit: BoxFit.cover, filterQuality: FilterQuality.high)),
                      ),
                      const SizedBox(height: 6),
                      Text(_items[i].$1, maxLines: 1, style: _t(13, w: FontWeight.w600, height: 1.2)),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
}

/// مطاعم قريبة منك: مطاعم المنطقة الحقيقية
class _Nearby extends StatelessWidget {
  const _Nearby({required this.list, required this.onAll});
  final List<Merchant>? list;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final l = list;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('مطاعم قريبة منك', style: _t(18, w: FontWeight.w800))),
          Semantics(
            button: true,
            child: GestureDetector(
              onTap: onAll,
              behavior: HitTestBehavior.opaque,
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('عرض الكل', style: _t(13, w: FontWeight.w600, color: _R.red))),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        if (l == null)
          for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: SkeletonBox(height: 64, radius: 16))
        else if (l.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: _R.field, borderRadius: BorderRadius.circular(16)),
            child: Text('ما اكو مطاعم بمنطقتك حالياً. جرّب تغيّر العنوان من فوك.', style: _t(13.5, w: FontWeight.w500, color: _R.sub)),
          )
        else
          for (final m in l.take(6)) _NearbyRow(merchant: m),
      ]),
    );
  }
}

class _NearbyRow extends StatelessWidget {
  const _NearbyRow({required this.merchant});
  final Merchant merchant;
  @override
  Widget build(BuildContext context) {
    final m = merchant;
    final meta = [
      if (m.description.isNotEmpty) m.description,
      '${m.prepMinutes} دقيقة',
      if (m.ratingCount > 0) '★ ${m.ratingAvg.toStringAsFixed(1)}',
    ].join(' · ');
    return Semantics(
      button: true,
      label: '${m.name}، $meta',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openMerchant(context, m),
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(width: 64, height: 64, child: WImage(m.coverUrl ?? m.logoUrl, radius: 0, fallbackIcon: Icons.restaurant_rounded)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.only(bottom: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDF0F8)))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, w: FontWeight.w600, height: 1.35))),
                    if (!m.isAcceptingOrders) const StatusPill('مغلق حالياً'),
                  ]),
                  const SizedBox(height: 2),
                  Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, w: FontWeight.w400, color: _R.sub, height: 1.35)),
                  const SizedBox(height: 2),
                  Text(m.deliveryFee == 0 ? 'توصيل مجاني' : 'التوصيل ${iqd(m.deliveryFee)}', style: _t(12, w: FontWeight.w600, color: _R.teal, height: 1.35)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// الخدمتان: المطاعم وتكسي (فقط)
// ---------------------------------------------------------------------
class _Services extends StatelessWidget {
  const _Services({required this.onRestaurants, required this.onTaxi});
  final VoidCallback onRestaurants;
  final VoidCallback onTaxi;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: SizedBox(
          height: 138,
          child: Row(children: [
            Expanded(child: _ServiceTile(title: 'المطاعم', sub: 'اكتشف المطاعم', asset: 'assets/home/restaurant.png', bg: _R.peachFood, onTap: onRestaurants)),
            const SizedBox(width: 12),
            Expanded(child: _ServiceTile(title: 'تكسي', sub: 'أو تكتك', asset: 'assets/home/taxi.png', bg: _R.peachTaxi, onTap: onTaxi)),
          ]),
        ),
      );
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.title, required this.sub, required this.asset, required this.bg, required this.onTap});
  final String title;
  final String sub;
  final String asset;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$title، $sub',
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), boxShadow: _R.shadow),
            child: Column(children: [
              Expanded(child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.high)),
              const SizedBox(height: 2),
              Text(title, style: _t(16.5, w: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 25,
                  height: 25,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))]),
                  alignment: Alignment.center,
                  child: _chevron(Icons.chevron_right_rounded, 20, _R.ink),
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, w: FontWeight.w500, color: _R.sub))),
              ]),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------------
// أقسام إضافية: سوبر ماركت، طبخ منزلي، محلات الهواتف (صور القسم المعتمدة)
// ---------------------------------------------------------------------
class _MoreSections extends StatelessWidget {
  const _MoreSections({required this.onOpen});
  final void Function(String id, String name) onOpen;

  // صفّان: ثلاثة فوق واثنان تحت
  static const _rows = [
    [
      ('supermarket', 'سوبر ماركت', 'assets/home/section_supermarket.jpg', Alignment(0, -0.1)),
      ('home_cooking', 'طبخ منزلي', 'assets/home/section_home_cooking.jpg', Alignment(0, -0.1)),
      ('mobiles', 'محلات الهواتف', 'assets/home/section_phones.jpg', Alignment(0, -0.1)),
    ],
    [
      ('bakery_sweets', 'المخابز والحلويات', 'assets/home/section_bakery.jpg', Alignment(0, 0.35)),
      ('cosmetics', 'كوزمتك', 'assets/home/section_cosmetics.jpg', Alignment(0, 0.05)),
    ],
  ];

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var r = 0; r < _rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 10),
          _row(_rows[r]),
        ],
      ]);

  Widget _row(List<(String, String, String, Alignment)> items) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: SizedBox(
          height: 128,
          child: Row(children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  button: true,
                  label: items[i].$2,
                  excludeSemantics: true,
                  child: Pressable(
                    onTap: () => onOpen(items[i].$1, items[i].$2),
                    child: Container(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: _R.shadow),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(fit: StackFit.expand, children: [
                        Image.asset(items[i].$3, fit: BoxFit.cover, alignment: items[i].$4, filterQuality: FilterQuality.high),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)], stops: [0, 0.45, 1]),
                          ),
                        ),
                        PositionedDirectional(
                          end: 8,
                          top: 8,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: _chevron(Icons.chevron_right_rounded, 17, _R.ink),
                          ),
                        ),
                        // العنوان بعرض البطاقة كاملاً، ويصغر إذا ما وسعه (ما يُقص)
                        PositionedDirectional(
                          start: 9,
                          end: 9,
                          bottom: 9,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(items[i].$2, maxLines: 1, style: _t(13.5, w: FontWeight.w800, color: Colors.white)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      );
}

// ---------------------------------------------------------------------
// عروض خاصة: منتجات حقيقية سعرها أقل من سعرها قبل الخصم
// ---------------------------------------------------------------------
class _OffersSection extends StatelessWidget {
  const _OffersSection({required this.offers, required this.error});
  final List<(Product, Merchant)>? offers;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final list = offers;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          const Icon(Icons.star_rounded, size: 24, color: _R.red),
          const SizedBox(width: 6),
          Text('عروض خاصة', style: _t(17, w: FontWeight.w800)),
          const Spacer(),
          Semantics(
            button: true,
            label: 'عرض كل العروض',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OffersScreen())),
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _R.line)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('عرض الكل', style: _t(12.5, w: FontWeight.w600)),
                  const SizedBox(width: 4),
                  _chevron(Icons.chevron_left_rounded, 20, _R.red),
                ]),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, box) {
        final cardW = (box.maxWidth - 26 - 12) / 2;
        final cardH = cardW * 199 / 385 + 50;
        if (list == null && !error) {
          return SizedBox(
            height: cardH,
            child: Row(children: [
              const SizedBox(width: 13),
              SkeletonBox(height: cardH, width: cardW, radius: 16),
              const SizedBox(width: 12),
              SkeletonBox(height: cardH, width: cardW, radius: 16),
            ]),
          );
        }
        if (list == null || list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _R.line)),
              child: Row(children: [
                const Icon(Icons.local_offer_outlined, color: _R.red),
                const SizedBox(width: 10),
                Expanded(child: Text('ما اكو عروض حالياً. العروض تظهر هنا لما المطاعم تضيف خصم على وجباتها.', style: _t(13.5, w: FontWeight.w500, color: _R.sub))),
              ]),
            ),
          );
        }
        return SizedBox(
          height: cardH,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(width: cardW, child: OfferCard(product: list[i].$1, merchant: list[i].$2)),
          ),
        );
      }),
    ]);
  }
}

/// صورة الوجبة: صورة المنتج الحقيقية، وإلا صورة من المرجع تناسب نوع الوجبة، وإلا أيقونة
String? _offerAsset(String name) {
  final n = name;
  if (n.contains('بيتزا')) return 'assets/home/offer_pizza.jpg';
  if (n.contains('دجاج') || n.contains('كرسبي') || n.contains('بروستد')) return 'assets/home/offer_chicken.jpg';
  if (n.contains('شاورما')) return 'assets/home/cat_shawarma.jpg';
  if (n.contains('برغر') || n.contains('بركر')) return 'assets/home/cat_burger.jpg';
  if (n.contains('مشويات') || n.contains('كباب') || n.contains('تكة')) return 'assets/home/cat_grills.jpg';
  return null;
}

/// بطاقة عرض (تُستخدم بالرئيسية وبشاشة كل العروض)
class OfferCard extends StatelessWidget {
  const OfferCard({super.key, required this.product, required this.merchant});
  final Product product;
  final Merchant merchant;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final asset = _offerAsset(p.name);
    final Widget img = p.images.isNotEmpty
        ? WImage(p.images.first, radius: 0)
        : asset != null
            ? Image.asset(asset, fit: BoxFit.cover, filterQuality: FilterQuality.high)
            : Container(color: _R.tile, alignment: Alignment.center, child: const Icon(Icons.restaurant_rounded, color: _R.red, size: 34));
    return Semantics(
      button: true,
      label: '${p.name}، خصم ${p.discountPercent}٪، ${iqd(p.price)} بدل ${iqd(p.compareAtPrice!)}، ${merchant.name}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => showProductSheet(context, merchant, p),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: _R.shadow),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(
              aspectRatio: 385 / 199,
              child: LayoutBuilder(builder: (context, b) {
                // الشارة بنفس مكان شارة المرجع وأكبر قليلاً منها (تغطيها بالكامل في صورتي المرجع)
                final d = b.maxWidth * 0.30;
                return Stack(fit: StackFit.expand, children: [
                  img,
                  Positioned(
                    left: b.maxWidth * 0.8416 - d / 2,
                    top: b.maxHeight * 0.3116 - d / 2,
                    width: d,
                    height: d,
                    child: Container(
                      decoration: const BoxDecoration(color: _R.red, shape: BoxShape.circle),
                      padding: EdgeInsets.all(d * 0.12),
                      child: FittedBox(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('خصم', style: _t(15, w: FontWeight.w800, color: Colors.white, height: 1.05)),
                          Directionality(textDirection: TextDirection.ltr, child: Text('${p.discountPercent}%', style: _t(19, w: FontWeight.w800, color: Colors.white, height: 1.05))),
                        ]),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13.5, w: FontWeight.w800, height: 1.25)),
                  // السعر القديم مشطوب (يمين) والسعر الحالي بالأحمر (يسار) كما في المرجع؛ يتقلص ولا يُقص
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(iqd(p.compareAtPrice!),
                          style: _t(12, w: FontWeight.w600, color: _R.muted, height: 1.2).copyWith(decoration: TextDecoration.lineThrough, decorationColor: _R.muted)),
                      const SizedBox(width: 14),
                      Text(iqd(p.price), style: _t(13, w: FontWeight.w800, color: _R.red, height: 1.2)),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// كل العروض الحقيقية
class OffersScreen extends StatelessWidget {
  const OffersScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('عروض خاصة')),
        bottomNavigationBar: const CartBar(),
        body: AsyncView<List<(Product, Merchant)>>(
          load: () => catalogApi.offers(areaId: app.selectedAreaId, limit: 100),
          builder: (context, list, reload) => list.isEmpty
              ? const EmptyView(icon: Icons.local_offer_outlined, title: 'ما اكو عروض حالياً', message: 'العروض تظهر هنا لما المطاعم تضيف خصم على وجباتها.')
              : RefreshIndicator(
                  onRefresh: reload,
                  child: LayoutBuilder(builder: (context, box) {
                    final w = (box.maxWidth - 26 - 12) / 2;
                    return GridView.builder(
                      padding: const EdgeInsets.all(13),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: w / (w * 199 / 385 + 50)),
                      itemCount: list.length,
                      itemBuilder: (context, i) => OfferCard(product: list[i].$1, merchant: list[i].$2),
                    );
                  }),
                ),
        ),
      );
}


// ---------------------------------------------------------------------
// طلبك الشغّال: شريط صغير (يظهر فقط إذا عندك طلب جاري) حتى لا يغيّر ترتيب الصفحة
// ---------------------------------------------------------------------
class _LiveOrderStrip extends StatelessWidget {
  const _LiveOrderStrip({required this.order, required this.onClosed});
  final Order order;
  final VoidCallback onClosed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 0),
        child: Semantics(
          button: true,
          label: 'تتبّع طلبك: ${order.status.label}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: order.id)));
              onClosed();
            },
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _R.line)),
              child: Row(children: [
                Container(width: 8, height: 8, decoration: const BoxDecoration(color: _R.red, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('طلبك الحالي: ${order.status.label}${(order.merchantName ?? '').isEmpty ? '' : ' · ${order.merchantName}'}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12.5, w: FontWeight.w600)),
                ),
                const SizedBox(width: 10),
                Text('تتبّع', style: _t(13, w: FontWeight.w800, color: _R.red)),
                _chevron(Icons.chevron_left_rounded, 20, _R.red),
              ]),
            ),
          ),
        ),
      );
}

MerchantCategory? _cat(String id) => app.categories.where((c) => c.id == id).firstOrNull;
List<MerchantCategory> get _shopCategories => app.categories.where((c) => c.kind == CategoryKind.store && c.id != 'restaurants').toList();

class ShopsHubScreen extends StatelessWidget {
  const ShopsHubScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cats = _shopCategories;
    final tints = [WColors.blueSoft, WColors.limeSoft, WColors.isDark ? const Color(0xFF0F2E27) : const Color(0xFFDDF4EC), WColors.isDark ? const Color(0xFF3A1F1A) : const Color(0xFFFFE8E2)];
    final accents = [WColors.blue, WColors.limeDeep, WColors.mint, WColors.coral];
    return Scaffold(
      appBar: AppBar(title: const Text('المحلات')),
      body: ListView(padding: const EdgeInsets.fromLTRB(WSpace.page, 4, WSpace.page, 32), children: [
        Text('شنو تحتاج؟', style: WText.h1),
        Text('اختار القسم وشوف محلات منطقتك', style: WText.small),
        const SizedBox(height: 16),
        if (cats.isEmpty) const EmptyView(icon: Icons.storefront_outlined, title: 'ما اكو أقسام محلات مفعّلة'),
        LayoutBuilder(builder: (context, box) {
          final side = (box.maxWidth - 12) / 2;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (var i = 0; i < cats.length; i++)
              SizedBox(
                width: side,
                height: side * 0.72,
                child: Semantics(
                  button: true,
                  label: cats[i].name,
                  child: Pressable(
                    onTap: () => openCategory(context, cats[i]),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: tints[i % 4], borderRadius: WRadius.all(22)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(color: accents[i % 4], borderRadius: WRadius.all(13)),
                          child: Icon(categoryIcon(cats[i].icon), color: WColors.white, size: 22),
                        ),
                        const Spacer(),
                        Text(cats[i].name, style: WText.h3.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                  ),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

