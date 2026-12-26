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
import 'videos.dart';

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
// الصفحة الرئيسية — تصميم «وصل»
//
// الترتيب: الرأس (العنوان، الإشعارات) ← «شتشتهي اليوم؟» ← البحث ← [طلبك الشغّال]
//   ← كوبون العروض ← أصناف الأكل (دوائر) ← مطاعم قريبة منك (بطاقات أفقية) ← عروض خاصة.
// حالياً للمطاعم فقط ([kRestaurantsOnly])؛ أقسام الخدمات الأخرى تظهر فقط إذا انطفى المفتاح.
// الألوان ثابتة (الصفحة مصممة للوضع الفاتح).
// =====================================================================

class _R {
  static const page = Color(0xFFF5F3EF);
  static const ink = Color(0xFF111014);
  static const sub = Color(0xFF6B6875);
  static const muted = Color(0xFF9A96A0);
  static const line = Color(0xFFE6E2DA);
  static const field = Color(0xFFFFFFFF);
  static const red = Color(0xFF5B2EFF); // بنفسجي «نبض»: لون التفاعل
  static const lime = Color(0xFFFFB21E);
  static const peachFood = Color(0xFFEDE9E2);
  static const peachTaxi = Color(0xFFEDE9E2);
  static const tile = Color(0xFFEDE9E2);
  static const shadow = [BoxShadow(color: Color(0x14111014), blurRadius: 14, offset: Offset(0, 4))];
}

/// عناوين «نبض» بخط العناوين
TextStyle _d(double size, {FontWeight w = FontWeight.w800, Color color = _R.ink, double? height}) =>
    WText.display.copyWith(fontSize: size, fontWeight: w, color: color, height: height ?? 1.2, letterSpacing: 0);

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
      // الفيديوهات تحتاج ترحيل 0022؛ إذا ما مطبّق القسم ما يظهر
      catalogApi.videoFeed(limit: 12).catchError((_) => <MerchantVideo>[]),
    ]);
    return _HomeData(r[0] as List<Promotion>, r[1] as List<(Product, Merchant)>, r[2] as List<Order>, r[3] as List<Merchant>, r[4] as List<MerchantVideo>);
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
                        if (active != null) _LiveOrderStrip(order: active, onClosed: () => setState(() => _data = _load())),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(DateTime.now().hour < 12 ? 'صباح الخير' : 'مساء الخير', style: _t(15, w: FontWeight.w500, color: _R.sub, height: 1.3)),
                            Text(DateTime.now().hour >= 17 || DateTime.now().hour < 4 ? 'شنو بخاطرك الليلة؟' : 'شنو بخاطرك اليوم؟', style: _d(30, height: 1.25)),
                          ]),
                        ),
                        const SizedBox(height: 14),
                        _KSearch(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen()))),
                        const SizedBox(height: 14),
                        _KFoodRow(onAll: _openRestaurants),
                        const SizedBox(height: 16),
                        _Bento(
                          banner: _KBanner(offers: d?.offers ?? const [], promos: d?.promotions ?? const [], onRestaurants: _openRestaurants),
                          restaurants: d?.restaurants,
                          onRestaurants: _openRestaurants,
                        ),
                        if (d != null && d.videos.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          _VideosRow(videos: d.videos),
                        ],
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
  _HomeData(this.promotions, this.offers, this.recent, this.restaurants, this.videos);
  final List<MerchantVideo> videos;
  final List<Promotion> promotions;
  final List<(Product, Merchant)> offers;
  final List<Order> recent;
  final List<Merchant> restaurants;
}

// ---------------------------------------------------------------------
// «وصل»: الرأس — حبّة العنوان (يمين) · الإشعارات (يسار)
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
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            child: Semantics(
              button: true,
              label: 'التوصيل إلى: $place',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onPlace,
                child: Container(
                  height: 44,
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 10, 0),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _R.line, width: 1.5)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.location_on_outlined, size: 19, color: _R.red),
                    const SizedBox(width: 6),
                    Flexible(child: Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(14, w: FontWeight.w700, height: 1.2))),
                    const SizedBox(width: 2),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: _R.sub),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: unread > 0 ? 'الإشعارات، $unread غير مقروءة' : 'الإشعارات',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onBell,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: _R.line, width: 1.5)),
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
                        decoration: BoxDecoration(color: WColors.coral, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1.5)),
                        alignment: Alignment.center,
                        child: Text(unread > 99 ? '99+' : '$unread', style: _t(10, color: Colors.white, height: 1)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// البحث: حقل أبيض + زر داكن (الاثنين يفتحون شاشة البحث)
class _KSearch extends StatelessWidget {
  const _KSearch({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'ابحث عن مطعم أو أكلة',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: _R.field, borderRadius: BorderRadius.circular(18), border: Border.all(color: _R.line, width: 1.5)),
                  child: Row(children: [
                    const Icon(Icons.search_rounded, size: 21, color: _R.sub),
                    const SizedBox(width: 10),
                    Flexible(child: Text('كباب، بيتزا، اسم مطعم…', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, w: FontWeight.w400, color: _R.sub))),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'بحث متقدم',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: _R.ink, borderRadius: BorderRadius.circular(18)),
                child: const Icon(Icons.tune_rounded, color: _R.lime, size: 22),
              ),
            ),
          ),
        ]),
      );
}

/// كوبون العروض: أكبر خصم حقيقي + عروض الإدارة، وإذا ما اكو شي كوبون واصل.
/// مقصوص مثل الكوبون: نص يمين، خط متقطع، وكعب يسار بيه الخصم.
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

  Widget _slide({required Widget stub, required String tag, required String title, String? sub, required VoidCallback onTap, required String label}) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            color: _R.red,
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 26),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(tag, maxLines: 1, style: _t(12, w: FontWeight.w700, color: _R.lime, height: 1.3))),
                stub,
              ]),
              const Spacer(),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _d(18, color: Colors.white, height: 1.25)),
              if (sub != null) ...[
                const SizedBox(height: 3),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, w: FontWeight.w500, color: Colors.white.withValues(alpha: 0.8))),
              ],
            ]),
          ),
        ),
      );

  Widget _percent(int p) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text('−$p%', textDirection: TextDirection.ltr, style: _d(30, color: _R.lime, height: 1)),
        const SizedBox(height: 2),
        Text('خصم', style: _t(12, w: FontWeight.w700, color: Colors.white, height: 1.2)),
      ]);

  Widget get _markStub => Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(color: _R.lime, shape: BoxShape.circle),
        child: CustomPaint(painter: _ChevronPainter(color: _R.ink, stroke: 6)),
      );

  Widget _first(BuildContext context) {
    final best = _best;
    if (best == null) {
      return _slide(
        stub: _markStub,
        tag: 'واصل',
        title: 'أطيب مطاعم منطقتك لباب البيت',
        sub: 'اطلب هسه ويوصلك',
        onTap: widget.onRestaurants,
        label: 'أطيب مطاعم منطقتك، اطلب الآن',
      );
    }
    final (p, m) = best;
    return _slide(
      stub: _percent(p.discountPercent),
      tag: 'كوبون اليوم',
      title: p.name,
      sub: m.name,
      onTap: () => showProductSheet(context, m, p),
      label: '${p.name} بخصم ${p.discountPercent}٪ من ${m.name}',
    );
  }

  Widget _promo(BuildContext context, Promotion promo) => _slide(
        stub: (promo.imageUrl ?? '').isNotEmpty
            ? Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _R.lime, width: 3)),
                child: ClipOval(child: WImage(promo.imageUrl, radius: 0, fallbackColor: const Color(0xFF1C1A22))),
              )
            : _markStub,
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
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: PageView(
              controller: _ctrl,
              onPageChanged: (i) => setState(() => _page = i),
              children: [_first(context), for (final p in widget.promos) _promo(context, p)],
            ),
          ),
        ),
        if (_count > 1)
          PositionedDirectional(
            start: 16,
            bottom: 12,
            child: Row(children: [
              for (var i = 0; i < _count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsetsDirectional.only(end: 5),
                  width: i == _page ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: i == _page ? _R.lime : Colors.white38, borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ),
      ]);
}

/// شيفرون ">" واحد بوسط المساحة (علامة واصل)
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
    canvas.drawPath(Path()..moveTo(w * 0.42, h * 0.3)..lineTo(w * 0.62, h * 0.5)..lineTo(w * 0.42, h * 0.7), p);
  }

  @override
  bool shouldRepaint(covariant _ChevronPainter old) => old.color != color || old.stroke != stroke;
}

/// أصناف الأكل: حبّات بصور، كل صنف يفتح البحث الحقيقي بكلمته، و«الكل» يفتح المطاعم
class _KFoodRow extends StatelessWidget {
  const _KFoodRow({required this.onAll});
  final VoidCallback onAll;
  static const _items = [
    ('مشاوي', 'assets/home/cat_grills.jpg'),
    ('برغر', 'assets/home/cat_burger.jpg'),
    ('بيتزا', 'assets/home/cat_pizza.jpg'),
    ('شاورما', 'assets/home/cat_shawarma.jpg'),
  ];

  Widget _chip(String label, Widget child, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 46,
            padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 14, 5),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(23), border: Border.all(color: _R.line)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 36, height: 36, child: ClipOval(child: child)),
              const SizedBox(width: 8),
              Text(label, maxLines: 1, style: _t(14, w: FontWeight.w600, height: 1.2)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 46,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
          for (final it in _items) ...[
            _chip(it.$1, Image.asset(it.$2, fit: BoxFit.cover, filterQuality: FilterQuality.high),
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: it.$1)))),
            const SizedBox(width: 8),
          ],
          _chip('كل المطاعم', const ColoredBox(color: _R.ink, child: Icon(Icons.grid_view_rounded, color: _R.lime, size: 18)), onAll),
        ]),
      );
}

/// مطاعم قريبة منك: بطاقات أفقية بصورة، تقييم، وقت التوصيل
/// فيديوهات المطاعم: بطاقات طولية، الضغطة تفتح المقلّب من نفس الفيديو
class _VideosRow extends StatelessWidget {
  const _VideosRow({required this.videos});
  final List<MerchantVideo> videos;

  void _open(BuildContext context, int i) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => VideosScreen(initial: videos, initialIndex: i)));

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(child: Text('من مطابخهم', style: _d(20))),
            Semantics(
              button: true,
              child: GestureDetector(
                onTap: () => _open(context, 0),
                behavior: HitTestBehavior.opaque,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('قلّب', style: _t(14, w: FontWeight.w700, color: _R.red))),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 206,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: videos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final v = videos[i];
              final m = v.merchant;
              return Semantics(
                button: true,
                label: 'فيديو ${m?.name ?? ''} ${v.caption}',
                excludeSemantics: true,
                child: Pressable(
                  onTap: () => _open(context, i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      width: 128,
                      child: Stack(fit: StackFit.expand, children: [
                        WImage(m?.coverUrl ?? m?.logoUrl, radius: 0, fallbackIcon: Icons.restaurant_rounded),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), Color(0xD9111014)]),
                          ),
                        ),
                        Center(
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: _R.lime, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                            child: const Icon(Icons.play_arrow_rounded, color: _R.ink, size: 28),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          right: 10,
                          bottom: 10,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(m?.name ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, color: Colors.white, height: 1.2)),
                            if (v.caption.isNotEmpty)
                              Text(v.caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(11.5, w: FontWeight.w500, color: Colors.white70, height: 1.3)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ]);
}

class _Nearby extends StatelessWidget {
  const _Nearby({required this.list, required this.onAll});
  final List<Merchant>? list;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final l = list;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          Expanded(child: Text('مطاعم قريبة منك', style: _d(20))),
          Semantics(
            button: true,
            child: GestureDetector(
              onTap: onAll,
              behavior: HitTestBehavior.opaque,
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('الكل', style: _t(14, w: FontWeight.w700, color: _R.red))),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 4),
      if (l == null)
        SizedBox(
          height: 176,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), children: const [
            SkeletonBox(width: 236, height: 172, radius: 22),
            SizedBox(width: 12),
            SkeletonBox(width: 236, height: 172, radius: 22),
          ]),
        )
      else if (l.isEmpty)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _R.line, width: 1.5)),
          child: Text('ما اكو مطاعم بمنطقتك حالياً. جرّب تغيّر العنوان من فوك.', style: _t(13.5, w: FontWeight.w500, color: _R.sub)),
        )
      else
        SizedBox(
          height: 176,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: l.length.clamp(0, 8),
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _NearbyCard(merchant: l[i]),
          ),
        ),
    ]);
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({required this.merchant});
  final Merchant merchant;
  @override
  Widget build(BuildContext context) {
    final m = merchant;
    final meta = [
      if (m.description.isNotEmpty) m.description,
      m.deliveryFee == 0 ? 'توصيل مجاني' : 'توصيل ${iqd(m.deliveryFee).replaceAll(' د.ع', '')}',
    ].join(' · ');
    return Semantics(
      button: true,
      label: '${m.name}، $meta',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openMerchant(context, m),
        child: Container(
          width: 236,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _R.line, width: 1.5)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 108,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                WImage(m.coverUrl ?? m.logoUrl, radius: 0, fallbackIcon: Icons.restaurant_rounded),
                if (m.ratingCount > 0)
                  PositionedDirectional(
                    top: 10,
                    start: 10,
                    child: _pill('★ ${m.ratingAvg.toStringAsFixed(1)}', Colors.white, _R.ink),
                  ),
                PositionedDirectional(
                  bottom: 10,
                  end: 10,
                  child: m.isAcceptingOrders ? _pill('${m.prepMinutes} د', _R.lime, _R.ink) : _pill('مغلق حالياً', _R.ink, Colors.white),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 0),
              child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _d(16, w: FontWeight.w700, height: 1.3)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 1, 14, 0),
              child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, w: FontWeight.w400, color: _R.sub, height: 1.35)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: _t(12, w: FontWeight.w700, color: fg, height: 1.3)),
      );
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
// «نبض»: جزيرة الطلب الحي — بطاقة داكنة أعلى الرئيسية (فقط إذا عندك طلب جاري)
// بيها حالة الطلب واسم المطعم وشريط تقدّم حسب المرحلة.
// ---------------------------------------------------------------------
class _LiveOrderStrip extends StatelessWidget {
  const _LiveOrderStrip({required this.order, required this.onClosed});
  final Order order;
  final VoidCallback onClosed;

  IconData get _icon => switch (order.status) {
        OrderStatus.pickedUp || OrderStatus.onTheWay => Icons.delivery_dining_rounded,
        OrderStatus.preparing || OrderStatus.ready => Icons.soup_kitchen_rounded,
        _ => Icons.receipt_long_rounded,
      };

  @override
  Widget build(BuildContext context) {
    // التقدّم: من «تم الإرسال» (0) إلى «في الطريق» (5)
    final progress = ((order.status.stepIndex + 1) / (OrderStatus.onTheWay.index + 1)).clamp(0.08, 1.0).toDouble();
    final merchant = order.merchantName ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Semantics(
        button: true,
        label: 'تتبّع طلبك: ${order.status.label}',
        excludeSemantics: true,
        child: Pressable(
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: order.id)));
            onClosed();
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            decoration: BoxDecoration(color: _R.ink, borderRadius: BorderRadius.circular(24)),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: _R.lime, borderRadius: BorderRadius.circular(14)),
                  child: Icon(_icon, color: _R.ink, size: 24),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(order.status.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(14.5, color: Colors.white, height: 1.3)),
                    Text(merchant.isEmpty ? 'طلب ${order.code}' : '$merchant · ${order.code}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, w: FontWeight.w500, color: Colors.white.withValues(alpha: 0.65), height: 1.3)),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
                  child: Text('تتبّع', style: _t(13, w: FontWeight.w700, height: 1.2)),
                ),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: progress, minHeight: 5, color: _R.lime, backgroundColor: Colors.white.withValues(alpha: 0.14)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// «نبض»: شبكة العروض — مربع كبير (العروض والكوبونات الحقيقية) ومربعين صغار:
// توصيل مجاني (إذا اكو مطاعم توصيلها مجاني) أو كل المطاعم، وأحدث مطعم بصورته.
// ---------------------------------------------------------------------
class _Bento extends StatelessWidget {
  const _Bento({required this.banner, required this.restaurants, required this.onRestaurants});
  final Widget banner;
  final List<Merchant>? restaurants;
  final VoidCallback onRestaurants;

  Widget _small({required String label, required Color bg, required Widget child, required VoidCallback onTap}) => Expanded(
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: Pressable(
            onTap: onTap,
            child: Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22)),
              child: child,
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = restaurants ?? const <Merchant>[];
    final free = l.where((m) => m.deliveryFee == 0).length;
    final fresh = l.where((m) => (m.coverUrl ?? m.logoUrl ?? '').isNotEmpty).firstOrNull;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 196,
        child: Row(children: [
          Expanded(flex: 11, child: banner),
          const SizedBox(width: 10),
          Expanded(
            flex: 9,
            child: Column(children: [
              _small(
                label: free > 0 ? 'توصيل مجاني من $free مطعم' : 'كل المطاعم',
                bg: _R.lime,
                onTap: onRestaurants,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Icon(free > 0 ? Icons.local_shipping_rounded : Icons.restaurant_rounded, color: _R.ink, size: 22),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(free > 0 ? 'توصيل مجاني' : 'كل المطاعم', maxLines: 1, overflow: TextOverflow.ellipsis, style: _d(15, height: 1.25)),
                      Text(free > 0 ? 'من $free مطعم' : 'اختار وتدلل', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, w: FontWeight.w500, height: 1.3)),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              _small(
                label: fresh == null ? 'اكتشف المطاعم' : 'جرّب ${fresh.name}',
                bg: _R.ink,
                onTap: fresh == null ? onRestaurants : () => openMerchant(context, fresh),
                child: Stack(fit: StackFit.expand, children: [
                  if (fresh != null) WImage(fresh.coverUrl ?? fresh.logoUrl, radius: 0, fallbackIcon: Icons.restaurant_rounded),
                  const DecoratedBox(
                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00111014), Color(0xCC111014)])),
                  ),
                  PositionedDirectional(
                    start: 12,
                    end: 12,
                    bottom: 10,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('جرّب', style: _t(11.5, w: FontWeight.w700, color: _R.lime, height: 1.2)),
                      Text(fresh?.name ?? 'مطاعم منطقتك', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(14, color: Colors.white, height: 1.3)),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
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

