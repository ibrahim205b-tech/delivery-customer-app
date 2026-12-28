import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import '../main.dart';
import 'captain_account.dart';
import 'driver_style.dart';

/// لوحة السائق/المندوب: متاح أو لا، المهام المتاحة، المهمة الحالية، والسجل.
/// يرى فقط ما تسمح به سياسات الخادم لنوع مركبته (RLS).
class DriverHome extends StatefulWidget {
  const DriverHome({super.key});
  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  Driver? _me;
  Object? _error;
  LatLng? _pos;
  final DriverTracker _tracker = DriverTracker();
  bool _toggling = false;
  int _tab = 0;
  final Set<String> _hidden = {}; // مهام أخذها غيري
  List<UserRestriction> _restrictions = []; // إيقاف استقبال الطلبات (إن وُجد)
  Stream<List<DeliveryTask>>? _tasks;
  Stream<List<Ride>>? _rides;
  // آخر قيمة من كل ستريم: الستريم عام (broadcast) فالتبويب اللي يفتح بعد ما يوصل له الحدث الأخير
  List<DeliveryTask>? _tasksNow;
  List<Ride>? _ridesNow;
  StreamSubscription<List<DeliveryTask>>? _subT;
  StreamSubscription<List<Ride>>? _subR;
  int _lastAvailableCount = -1;
  final Set<String> _expired = {};          // طلبات انتهى وقت قبولها على شاشتي فقط
  final Map<String, DateTime> _seenAt = {}; // أول ظهور لكل طلب (لعدّاد القبول)
  static const _offerWindow = Duration(seconds: 30);
  Future<CaptainStatement>? _account;
  DriverWallet? _wallet; // المحفظة: النقد المحصّل لحد التصفير (null = الخادم ما يدعمها بعد)
  int _myDelivered = -1;
  Timer? _walletPoll; // وهو مقفول: نفحص كل 30 ثانية حتى يرجع يشتغل أول ما الإدارة تصفّر
  String _histStatus = 'all'; // all · completed · cancelled
  int _histPeriod = 3;        // 0 اليوم · 1 الأسبوع · 2 الشهر · 3 الكل

  bool get _doesTasks => _me != null && _me!.vehicleType != VehicleType.taxi;
  bool get _doesRides => _me != null && _me!.vehicleType != VehicleType.courier;

  @override
  void initState() {
    super.initState();
    _load();
    notifier.requestPermission();
    _walletPoll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_walletLocked) _loadWallet();
    });
  }

  @override
  void dispose() {
    _walletPoll?.cancel();
    unawaited(_tracker.stop());
    _subT?.cancel();
    _subR?.cancel();
    super.dispose();
  }

  Future<void> _loadRestrictions() async {
    try {
      final list = await catalogApi.myRestrictions();
      if (mounted) setState(() => _restrictions = list.where((r) => !r.isCustomer).toList());
    } catch (_) {
      // الخادم يرفض قبول الرحلة أثناء الإيقاف أصلاً، فلا نعطّل الشاشة
    }
  }

  Future<void> _load() async {
    try {
      final me = await driverApi.me();
      setState(() {
        _me = me;
        _error = null;
        _tasks = driverApi.watchTasks().asBroadcastStream();
        _rides = driverApi.watchRides().asBroadcastStream();
      });
      _loadRestrictions();
      _subT?.cancel();
      _subR?.cancel();
      _subT = _tasks!.listen((v) {
        if (mounted) setState(() => _tasksNow = v);
        // بعد كل تسليم نحدّث المحفظة حتى يبيّن الرصيد الجديد مباشرة
        final delivered = v.where((t) => t.driverId == auth.userId && t.status == TaskStatus.delivered).length;
        if (delivered != _myDelivered) {
          _myDelivered = delivered;
          _loadWallet();
        }
        _syncTracking();
      }, onError: (_) {});
      _subR = _rides!.listen((v) {
        if (mounted) setState(() => _ridesNow = v);
        _syncTracking();
      }, onError: (_) {});
      _reloadAccount();
      _loadWallet();
      _syncTracking();
    } catch (e) {
      setState(() => _error = e);
    }
  }

  void _reloadAccount() => setState(() => _account = driverApi.account());

  Future<void> _loadWallet() async {
    try {
      final w = await driverApi.wallet();
      if (mounted) setState(() => _wallet = w);
    } catch (_) {
      // الخادم القديم بدون المحفظة: الشاشة تشتغل بدونها، والخادم الجديد يرفض القبول أصلاً عند الحد
    }
  }

  bool get _walletLocked => _wallet != null && _wallet!.enabled && _wallet!.locked;

  /// شريط المحفظة: الرصيد من الحد، ولونه يتغيّر كلما قرّب للحد. الضغط يفتح التفاصيل.
  Widget _walletBar() {
    final w = _wallet;
    if (w == null || !w.enabled) return const SizedBox.shrink();
    final c = w.locked ? DS.pink : (w.fill >= 0.75 ? DS.amber : DS.green);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Semantics(
        button: true,
        label: 'المحفظة ${DS.num(w.balance)} من ${DS.num(w.limit)} دينار',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => _walletSheet(w),
          child: DPanel(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            accent: c,
            child: Column(children: [
              Row(children: [
                Icon(Icons.account_balance_wallet_rounded, color: c, size: 20),
                const SizedBox(width: 8),
                Text('المحفظة', style: DS.t(13, w: FontWeight.w700, c: DS.muted)),
                const Spacer(),
                Text(DS.num(w.balance), style: DS.n(17, c: c)),
                Text('  / ${DS.num(w.limit)} د.ع', style: DS.t(12, c: DS.muted)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: w.fill, minHeight: 6, color: c, backgroundColor: DS.line),
              ),
              if (!w.locked) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('باقي ${DS.num(w.remaining)} د.ع وتتوقف عن استقبال الطلبات', style: DS.t(11.5, c: DS.faint)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  /// تفاصيل المحفظة: الطلبات اللي فلوسها بذمتك من آخر تصفير
  void _walletSheet(DriverWallet w) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: DS.panel,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (context) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text('محفظتي', style: DS.t(18, w: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('هذا مجموع أسعار الطلبات اللي استلمت فلوسها من الزبائن، بدون أجرة التوصيل (الأجرة إلك). هذي الفلوس مال الشركة، '
                    'ومن يوصل المجموع ${DS.num(w.limit)} د.ع يتوقف استقبال الطلبات لحد ما تسلّمها للشركة ويتصفّر حسابك.',
                    style: DS.t(13, c: DS.muted)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: DMetric(icon: Icons.account_balance_wallet_rounded, value: DS.num(w.balance), unit: 'د.ع', label: 'بذمتك للشركة', color: w.locked ? DS.pink : DS.amber)),
                  const SizedBox(width: 8),
                  Expanded(child: DMetric(icon: Icons.inventory_2_rounded, value: '${w.orders.length}', unit: 'طلب', label: 'من آخر تصفير', color: DS.cyan)),
                ]),
                if (w.lastSettledAt != null) ...[
                  const SizedBox(height: 8),
                  Text('آخر تصفير: ${dateTimeAr(w.lastSettledAt!)}', style: DS.t(12, c: DS.faint)),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: w.orders.isEmpty
                      ? Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text('ماكو طلبات بالمحفظة.', textAlign: TextAlign.center, style: DS.t(13, c: DS.muted)))
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: w.orders.length,
                          separatorBuilder: (_, __) => const Divider(color: DS.line, height: 1),
                          itemBuilder: (context, i) {
                            final o = w.orders[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(o.merchant.isEmpty ? o.code : o.merchant, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(14, w: FontWeight.w700)),
                                    Text([o.code, if (o.at != null) dateTimeAr(o.at!)].join(' · '), style: DS.t(12, c: DS.faint)),
                                  ]),
                                ),
                                Text('${DS.num(o.total)} د.ع', style: DS.n(14, glow: false)),
                              ]),
                            );
                          },
                        ),
                ),
              ]),
            ),
          ),
        ),
      );

  void _expire(String id) {
    if (mounted) setState(() => _expired.add(id));
  }

  /// السائق عنده رحلة أو مهمة جارية الآن؟
  bool get _hasJob {
    final uid = auth.userId;
    return (_tasksNow ?? const <DeliveryTask>[]).any((t) => t.driverId == uid && t.status.isActive) ||
        (_ridesNow ?? const <Ride>[]).any((r) => r.driverId == uid && r.status.isActive);
  }

  /// التتبع يشتغل فقط عندما يكون السائق متاحاً أو عنده مهمة جارية. خارج ذلك يتوقف.
  Future<void> _syncTracking() async {
    final want = shouldTrack(available: _me?.isAvailable ?? false, hasJob: _hasJob);
    if (want && !_tracker.running) {
      final err = await _tracker.start(
        onSend: (p) => driverApi.updateLocation(p.latitude, p.longitude),
        onPosition: (p) {
          if (mounted) setState(() => _pos = p);
        },
      );
      if (err != null && mounted) showInfo(context, err);
    } else if (!want && _tracker.running) {
      await _tracker.stop();
    }
  }

  /// قبل تفعيل "متاح": نشرح سبب صلاحية الموقع بالخلفية، ثم نطلبها.
  Future<void> _explainBackgroundLocation() async {
    if (await hasAlwaysLocation() || !mounted) return;
    final ok = await dConfirm(
      context,
      title: 'موقعك أثناء العمل',
      message: 'نرسل موقعك للزبون وللمنظومة فقط أثناء ما تكون متصل أو عندك طلب جاري. خارج ذلك ما نتتبعك. '
          'اختر "السماح طوال الوقت" حتى يستمر التتبع والتطبيق بالخلفية.',
      confirm: 'فهمت',
      color: DS.cyan,
    );
    if (ok) await requestAlwaysLocation();
  }

  Future<void> _toggle(bool v) async {
    setState(() => _toggling = true);
    LatLng? p;
    if (v) {
      await _explainBackgroundLocation();
      final r = await currentLocation();
      if (r.position == null) {
        if (mounted) showError(context, r.error!);
        setState(() => _toggling = false);
        return;
      }
      p = r.position;
      _pos = p;
    }
    try {
      final me = await driverApi.setAvailable(v, lat: p?.latitude, lng: p?.longitude);
      setState(() => _me = Driver(
            id: me.id, vehicleType: me.vehicleType, areaId: me.areaId, isActive: me.isActive, isAvailable: me.isAvailable,
            lastLat: me.lastLat, lastLng: me.lastLng, fullName: _me?.fullName, plate: _me?.plate, model: _me?.model, color: _me?.color,
          ));
      await _syncTracking();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(data: DS.theme(Theme.of(context)), child: Builder(builder: _body));
  }

  Widget _body(BuildContext context) {
    if (_error != null) return Scaffold(backgroundColor: DS.bg, body: ErrorView(error: _error!, onRetry: _load));
    if (_tasks == null) return const Scaffold(backgroundColor: DS.bg, body: Center(child: CircularProgressIndicator()));
    final me = _me;
    if (me == null || !me.isActive) {
      return Scaffold(
        backgroundColor: DS.bg,
        body: DEmpty(
          icon: Icons.no_transfer_outlined,
          color: DS.pink,
          title: me == null ? 'حساب السائق غير مكتمل' : 'حساب السائق موقوف',
          message: 'تواصل مع دعم واصل.',
          action: Column(mainAxisSize: MainAxisSize.min, children: [
            const SupportContactButtons(),
            const SizedBox(height: 10),
            DBtn('تسجيل الخروج', color: DS.pink, outline: true, height: 48, onPressed: auth.signOut),
          ]),
        ),
      );
    }
    return Scaffold(
      backgroundColor: DS.bg,
      body: SafeArea(
        child: Column(children: [
          _header(me),
          for (final r in _restrictions) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: RestrictionNotice(restriction: r)),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  0 => _jobs(),
                  1 => CaptainAccountTab(future: _account, onRefresh: _reloadAccount, courier: me.vehicleType == VehicleType.courier),
                  _ => _history(),
                },
              ),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: DS.line))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            setState(() => _tab = i);
            if (i == 1) _reloadAccount();
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.radar_rounded), label: 'الطلبات'),
            NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'الحساب'),
            NavigationDestination(icon: Icon(Icons.history_rounded), label: 'السجل'),
          ],
        ),
      ),
    );
  }

  Widget _header(Driver me) {
    final on = me.isAvailable;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
      decoration: BoxDecoration(
        color: DS.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: on ? DS.green.withValues(alpha: 0.45) : DS.line),
        boxShadow: on ? DS.glow(DS.green, 0.5) : null,
      ),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(shape: BoxShape.circle, color: (on ? DS.green : DS.faint).withValues(alpha: 0.14), border: Border.all(color: on ? DS.green : DS.faint, width: 1.5)),
          child: Icon(switch (me.vehicleType) { VehicleType.taxi => Icons.local_taxi_rounded, VehicleType.tuktuk => Icons.electric_rickshaw_rounded, VehicleType.courier => Icons.two_wheeler_rounded },
              color: on ? DS.green : DS.muted),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(auth.profile?.fullName ?? 'السائق', maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(16, w: FontWeight.w800)),
            Row(children: [
              DDot(color: on ? DS.green : DS.faint, size: 7, pulse: on),
              Flexible(child: Text(on ? 'متصل الآن' : 'غير متصل', maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(12, c: on ? DS.green : DS.muted, w: FontWeight.w600))),
            ]),
          ]),
        ),
        _onlineButton(on),
        SupportIconButton(app: SupportApp.driver, color: DS.muted),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: DS.muted),
          onSelected: (v) async {
            if (v == 'out' && await dConfirm(context, title: 'تسجيل الخروج؟', confirm: 'خروج', color: DS.pink)) {
              if (me.isAvailable) await driverApi.setAvailable(false).catchError((_) => me);
              await auth.signOut();
            }
          },
          itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('تسجيل الخروج'))],
        ),
      ]),
    );
  }

  Widget _onlineButton(bool on) => GestureDetector(
        onTap: _toggling ? null : () => _toggle(!on),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? DS.green : DS.panel2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? DS.green : DS.green.withValues(alpha: 0.6), width: 1.4),
            boxShadow: on ? DS.glow(DS.green) : null,
          ),
          child: _toggling
              ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.power_settings_new_rounded, size: 18, color: on ? DS.onNeon : DS.green),
                  const SizedBox(width: 5),
                  Text(on ? 'متصل' : 'اتصال', style: DS.t(13.5, w: FontWeight.w800, c: on ? DS.onNeon : DS.green)),
                ]),
        ),
      );

  /// شريط أرقام اليوم: نفس حساب "السجل" (المنجز اليوم وأجوره)، والتقييم من كشف الحساب
  Widget _todayStrip() {
    final uid = auth.userId;
    final now = DateTime.now();
    bool today(DateTime d) => d.year == now.year && d.month == now.month && d.day == now.day;
    final done = <int>[
      for (final t in _tasksNow ?? const <DeliveryTask>[])
        if (t.driverId == uid && t.status == TaskStatus.delivered && today(t.createdAt)) t.fee,
      for (final r in _ridesNow ?? const <Ride>[])
        if (r.driverId == uid && r.status == RideStatus.completed && today(r.createdAt)) r.fare,
    ];
    final courier = _me?.vehicleType == VehicleType.courier;
    return FutureBuilder<CaptainStatement>(
      future: _account,
      builder: (context, snap) {
        final rating = snap.data?.summary.ratingAvg ?? 0;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(children: [
            Expanded(child: DMetric(icon: Icons.payments_rounded, value: DS.num(done.fold(0, (a, b) => a + b)), unit: 'د.ع', label: 'حصيلة اليوم', color: DS.amber)),
            const SizedBox(width: 8),
            Expanded(child: DMetric(icon: Icons.inventory_2_rounded, value: '${done.length}', unit: courier ? 'توصيلة' : 'رحلة', label: 'منجزة اليوم', color: DS.cyan)),
            const SizedBox(width: 8),
            Expanded(child: DMetric(icon: Icons.star_rounded, value: rating <= 0 ? '—' : rating.toStringAsFixed(1), unit: '/ 5', label: 'تقييمك', color: DS.violet)),
          ]),
        );
      },
    );
  }

  // ---------------- الطلبات ----------------
  Widget _jobs() => StreamBuilder<List<DeliveryTask>>(
        stream: _doesTasks ? _tasks : Stream.value(const []),
        initialData: _doesTasks ? _tasksNow : const <DeliveryTask>[],
        builder: (context, ts) => StreamBuilder<List<Ride>>(
          stream: _doesRides ? _rides : Stream.value(const []),
          initialData: _doesRides ? _ridesNow : const <Ride>[],
          builder: (context, rs) {
            if (ts.hasError) return ErrorView(error: ts.error!, onRetry: _load);
            if (rs.hasError) return ErrorView(error: rs.error!, onRetry: _load);
            if (!ts.hasData || !rs.hasData) return const Center(child: CircularProgressIndicator());
            final uid = auth.userId;
            final myTask = ts.data!.where((t) => t.driverId == uid && t.status.isActive).firstOrNull;
            final myRide = rs.data!.where((r) => r.driverId == uid && r.status.isActive).firstOrNull;
            final availTasks = ts.data!.where((t) => t.status == TaskStatus.requested && t.driverId == null && !_hidden.contains(t.id) && !_expired.contains(t.id)).toList();
            final availRides = rs.data!.where((r) => r.status == RideStatus.requested && r.driverId == null && !_hidden.contains(r.id) && !_expired.contains(r.id)).toList();
            for (final id in [...availTasks.map((t) => t.id), ...availRides.map((r) => r.id)]) {
              _seenAt.putIfAbsent(id, DateTime.now);
            }
            // الأقرب أولاً: المسافة من موقعي الحالي إلى نقطة الاستلام
            double distTo(double lat, double lng) => _pos == null ? double.maxFinite : distanceKm(_pos!.latitude, _pos!.longitude, lat, lng);
            availRides.sort((a, b) => distTo(a.pickupLat, a.pickupLng).compareTo(distTo(b.pickupLat, b.pickupLng)));
            availTasks.sort((a, b) => distTo(a.pickupLat, a.pickupLng).compareTo(distTo(b.pickupLat, b.pickupLng)));
            final count = availTasks.length + availRides.length;
            if (_lastAvailableCount >= 0 && count > _lastAvailableCount && _me!.isAvailable && !_walletLocked && myTask == null && myRide == null) {
              notifier.show('طلب جديد', 'افتح واصل شريك واقبله قبل غيرك', channel: WChannel.orders);
              HapticFeedback.heavyImpact();
            }
            _lastAvailableCount = count;

            if (myTask != null) return _ActiveTask(task: myTask, me: _pos, vehicle: _me!.vehicleType);
            if (myRide != null) return _ActiveRide(ride: myRide, me: _pos, vehicle: _me!.vehicleType);

            final Widget body;
            if (_walletLocked) {
              body = DEmpty(
                icon: Icons.lock_rounded,
                color: DS.pink,
                title: 'محفظتك وصلت الحد',
                message: 'بذمتك ${DS.num(_wallet!.balance)} د.ع للشركة.\nراجع الشركة وسلّم المبلغ بالكامل، وبعد التصفير ترجع تستقبل الطلبات طبيعي.',
                action: SizedBox(width: 220, child: DBtn('تحديث', color: DS.cyan, icon: Icons.refresh_rounded, outline: true, onPressed: _loadWallet)),
              );
            } else if (!_me!.isAvailable) {
              body = DEmpty(
                icon: Icons.power_settings_new_rounded,
                color: DS.faint,
                title: 'أنت غير متصل',
                message: 'اضغط "اتصال" حتى تبدي تستلم طلبات التوصيل.\nموقعك يتحدّث كل 15 ثانية وأنت متصل فقط.',
                action: SizedBox(width: 220, child: DBtn('ابدأ الاستقبال', color: DS.green, icon: Icons.power_settings_new_rounded, onPressed: () => _toggle(true))),
              );
            } else if (_me!.areaId == null) {
              body = const DEmpty(icon: Icons.map_outlined, color: DS.amber, title: 'حسابك غير مرتبط بمنطقة خدمة', message: 'ما تشوف الطلبات إلا بعد ما تنربط بمنطقة. تواصل مع الإدارة.');
            } else if (count == 0) {
              body = const DEmpty(icon: Icons.two_wheeler_rounded, color: DS.green, scan: true, title: 'ندوّر لك على طلبات...', message: 'أول ما يجي طلب بمنطقتك يظهر هنا مع تنبيه.');
            } else {
              final offers = <_Offer>[
                for (final r in availRides)
                  _Offer(
                    id: r.id,
                    label: 'رحلة ${r.vehicle.label}',
                    price: r.fare,
                    pickupText: r.pickupText,
                    pickup: LatLng(r.pickupLat, r.pickupLng),
                    dropoffText: r.dropoffText,
                    dropoff: LatLng(r.dropoffLat, r.dropoffLng),
                    details: r.customerName,
                    isRide: true,
                    accept: () => driverApi.acceptRide(r.id),
                  ),
                for (final t in availTasks)
                  _Offer(
                    id: t.id,
                    label: t.kind.label,
                    price: t.fee,
                    pickupText: t.pickupText,
                    pickup: LatLng(t.pickupLat, t.pickupLng),
                    dropoffText: t.dropoffText,
                    dropoff: LatLng(t.dropoffLat, t.dropoffLng),
                    details: t.description,
                    isRide: false,
                    accept: () => driverApi.acceptTask(t.id),
                  ),
              ];
              return _OfferBoard(
                offers: offers,
                me: _pos ?? (_me!.lastLat == null ? null : LatLng(_me!.lastLat!, _me!.lastLng!)),
                seenAt: _seenAt,
                window: _offerWindow,
                onExpire: _expire,
                onReject: (id) => setState(() => _hidden.add(id)),
                onAccept: (o) => _accept(o.id, o.accept),
              );
            }
            return Column(children: [_todayStrip(), _walletBar(), Expanded(child: body)]);
          },
        ),
      );

  Future<void> _accept(String id, Future<void> Function() action) async {
    try {
      await action();
      HapticFeedback.mediumImpact();
    } catch (e) {
      _loadRestrictions();
      _loadWallet();
      final msg = friendlyError(e);
      if (msg.contains('سبقك')) setState(() => _hidden.add(id));
      if (mounted) showError(context, msg);
    }
  }

  // ---------------- السجل ----------------
  Widget _history() => StreamBuilder<List<DeliveryTask>>(
        stream: _doesTasks ? _tasks : Stream.value(const []),
        initialData: _doesTasks ? _tasksNow : const <DeliveryTask>[],
        builder: (context, ts) => StreamBuilder<List<Ride>>(
          stream: _doesRides ? _rides : Stream.value(const []),
          initialData: _doesRides ? _ridesNow : const <Ride>[],
          builder: (context, rs) {
            if (!ts.hasData || !rs.hasData) return const Center(child: CircularProgressIndicator());
            final uid = auth.userId;
            final now = DateTime.now();
            // (وقت، عنوان، وجهة، المبلغ، مكتملة، ملغاة)
            final all = <(DateTime, String, String, int, bool, bool)>[
              for (final t in ts.data!.where((t) => t.driverId == uid && !t.status.isActive))
                (t.createdAt, t.kind.label, t.dropoffText, t.fee, t.status == TaskStatus.delivered, t.status == TaskStatus.cancelled),
              for (final r in rs.data!.where((r) => r.driverId == uid && !r.status.isActive))
                (r.createdAt, 'رحلة ${r.vehicle.label}', r.dropoffText, r.fare, r.status == RideStatus.completed, r.status == RideStatus.cancelled),
            ]..sort((a, b) => b.$1.compareTo(a.$1));
            if (all.isEmpty) return const DEmpty(icon: Icons.history_rounded, title: 'ما عندك طلبات سابقة بعد');

            final since = switch (_histPeriod) {
              0 => DateTime(now.year, now.month, now.day),
              1 => now.subtract(const Duration(days: 7)),
              2 => now.subtract(const Duration(days: 30)),
              _ => null,
            };
            final items = [
              for (final e in all)
                if ((since == null || !e.$1.isBefore(since)) && (_histStatus == 'all' || (_histStatus == 'completed' ? e.$5 : e.$6))) e,
            ];
            bool today(DateTime d) => d.year == now.year && d.month == now.month && d.day == now.day;
            final todayDone = all.where((e) => e.$5 && today(e.$1));
            final todayTotal = todayDone.fold<int>(0, (a, e) => a + e.$4);
            return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              DPanel(
                accent: DS.green,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('حصيلة اليوم (نقداً)', style: DS.t(13, c: DS.muted)),
                      const SizedBox(height: 6),
                      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                        Text(DS.num(todayTotal), style: DS.n(32, c: DS.green)),
                        const SizedBox(width: 6),
                        Text('د.ع', style: DS.t(14, c: DS.green, w: FontWeight.w700)),
                      ]),
                    ]),
                  ),
                  Column(children: [
                    Text('${todayDone.length}', style: DS.n(26, c: DS.cyan)),
                    Text('طلب منجز', style: DS.t(11.5, c: DS.muted)),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in const [(3, 'الكل'), (0, 'اليوم'), (1, 'أسبوع'), (2, 'شهر')])
                  DChip(p.$2, selected: _histPeriod == p.$1, color: DS.cyan, onTap: () => setState(() => _histPeriod = p.$1)),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in const [('all', 'كل الحالات', DS.violet), ('completed', 'مكتملة', DS.green), ('cancelled', 'ملغاة', DS.pink)])
                  DChip(f.$2, selected: _histStatus == f.$1, color: f.$3, onTap: () => setState(() => _histStatus = f.$1)),
              ]),
              const SizedBox(height: 14),
              if (items.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 30), child: DEmpty(icon: Icons.filter_alt_off_outlined, title: 'ما في طلبات بهذا الفلتر', color: DS.faint))
              else
                for (final e in items) ...[
                  DPanel(
                    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                    radius: 16,
                    child: Row(children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: (e.$5 ? DS.green : DS.pink).withValues(alpha: 0.12)),
                        child: Icon(e.$5 ? Icons.check_rounded : Icons.close_rounded, color: e.$5 ? DS.green : DS.pink, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.$3.isEmpty ? e.$2 : e.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(14, w: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('${e.$2} · ${dateTimeAr(e.$1)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(12, c: DS.muted)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(DS.num(e.$4), style: DS.n(17, c: e.$5 ? DS.amber : DS.faint, glow: e.$5)),
                        Text('د.ع', style: DS.t(10.5, c: DS.muted)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
            ]);
          },
        ),
      );
}

// =====================================================================
// عرض الطلب الجديد: خريطة (موقعي + الاستلام + التسليم) + السعر + المسافات + الوقت
// =====================================================================

class _Offer {
  const _Offer({
    required this.id,
    required this.label,
    required this.price,
    required this.pickupText,
    required this.pickup,
    required this.dropoffText,
    required this.dropoff,
    required this.details,
    required this.isRide,
    required this.accept,
  });
  final String id;
  final String label;
  final int price;
  final String pickupText;
  final LatLng pickup;
  final String dropoffText;
  final LatLng dropoff;
  final String details;
  final bool isRide;
  final Future<void> Function() accept;
}

class _OfferBoard extends StatefulWidget {
  const _OfferBoard({required this.offers, required this.me, required this.seenAt, required this.window, required this.onExpire, required this.onReject, required this.onAccept});
  final List<_Offer> offers;
  final LatLng? me;
  final Map<String, DateTime> seenAt;
  final Duration window;
  final void Function(String id) onExpire;
  final void Function(String id) onReject;
  final Future<void> Function(_Offer o) onAccept;
  @override
  State<_OfferBoard> createState() => _OfferBoardState();
}

class _OfferBoardState extends State<_OfferBoard> {
  String? _focus;

  @override
  Widget build(BuildContext context) {
    final offers = widget.offers;
    final o = offers.firstWhere((x) => x.id == _focus, orElse: () => offers.first);
    final others = offers.where((x) => x.id != o.id).toList();
    return _Legs(
      key: ValueKey('legs-${o.id}'),
      me: widget.me,
      pickup: o.pickup,
      dropoff: o.dropoff,
      toPickup: true,
      builder: (context, a, b) {
        final kmA = a?.distanceKm ?? (widget.me == null ? null : distanceKm(widget.me!.latitude, widget.me!.longitude, o.pickup.latitude, o.pickup.longitude));
        final kmB = b?.distanceKm ?? distanceKm(o.pickup.latitude, o.pickup.longitude, o.dropoff.latitude, o.dropoff.longitude);
        // وقت تقريبي للدراجة: من خدمة المسارات، أو 22 كم/س إذا ما توفرت
        final minA = a?.minutes ?? (kmA == null ? null : kmA / 22 * 60);
        final minB = b?.minutes ?? kmB / 22 * 60;
        final total = (minA ?? 0) + minB + (o.isRide ? 0 : 3); // +3 د للاستلام من المطعم
        final eta = DateTime.now().add(Duration(minutes: total.round()));
        final h = eta.hour % 12 == 0 ? 12 : eta.hour % 12;
        final etaText = '$h:${eta.minute.toString().padLeft(2, '0')}';
        return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          // الخريطة
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 268,
              child: Stack(children: [
                Positioned.fill(child: _NightMap(me: widget.me, pickup: o.pickup, dropoff: o.dropoff, a: a, b: b, toPickup: true)),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: DS.green, borderRadius: BorderRadius.circular(12), boxShadow: DS.glow(DS.green)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.notifications_active_rounded, color: DS.onNeon, size: 16),
                      const SizedBox(width: 5),
                      Text(offers.length > 1 ? 'طلب جديد · ${offers.length}' : 'طلب جديد', style: DS.t(13, w: FontWeight.w800, c: DS.onNeon)),
                    ]),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: DCountdown(
                    key: ValueKey('cd-${o.id}'),
                    startedAt: widget.seenAt[o.id] ?? DateTime.now(),
                    total: widget.window,
                    onExpire: () => widget.onExpire(o.id),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: _Legend(items: [
                    if (widget.me != null) ('موقعك', DS.green),
                    (o.isRide ? 'الزبون' : 'المطعم', DS.amber),
                    (o.isRide ? 'الوجهة' : 'الزبون', DS.cyan),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),

          // السعر
          DPanel(
            accent: DS.amber,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.isRide ? 'أجرة الرحلة' : 'سعر التوصيل', style: DS.t(13, c: DS.muted)),
                  const SizedBox(height: 4),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text(DS.num(o.price), style: DS.n(40, c: DS.amber)),
                    const SizedBox(width: 6),
                    Text('د.ع', style: DS.t(16, c: DS.amber, w: FontWeight.w700)),
                  ]),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                _Tag(o.label, DS.cyan),
                const SizedBox(height: 8),
                const _Tag('نقداً', DS.green),
              ]),
            ]),
          ),
          const SizedBox(height: 10),

          // المسافات والوقت
          Row(children: [
            Expanded(child: DMetric(icon: Icons.near_me_rounded, value: kmA == null ? '—' : _kmNum(kmA), unit: kmA == null ? '' : _kmUnit(kmA), label: o.isRide ? 'إلى الزبون' : 'إلى المطعم', color: DS.amber)),
            const SizedBox(width: 8),
            Expanded(child: DMetric(icon: Icons.route_rounded, value: _kmNum(kmB), unit: _kmUnit(kmB), label: o.isRide ? 'طول الرحلة' : 'مسافة التوصيل', color: DS.cyan)),
            const SizedBox(width: 8),
            Expanded(child: DMetric(icon: Icons.timer_outlined, value: DS.mins(total), unit: 'دقيقة', label: 'الوقت الكلي', color: DS.violet)),
          ]),
          const SizedBox(height: 10),

          // النقاط
          DPanel(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(children: [
              _StopLine(
                color: DS.amber,
                icon: o.isRide ? Icons.person_pin_circle_rounded : Icons.storefront_rounded,
                title: o.isRide ? 'الانطلاق' : 'الاستلام',
                text: o.pickupText,
                meta: minA == null ? null : '${DS.mins(minA)} د · ${kmAr(kmA!)}',
                last: false,
              ),
              _StopLine(
                color: DS.cyan,
                icon: Icons.home_rounded,
                title: o.isRide ? 'الوجهة' : 'التسليم للزبون',
                text: o.dropoffText,
                meta: '${DS.mins(minB)} د · ${kmAr(kmB)}',
                last: true,
              ),
              const Divider(height: 22),
              Row(children: [
                const Icon(Icons.schedule_rounded, color: DS.violet, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(o.isRide ? 'الوصول المتوقع للوجهة' : 'الوصول المتوقع للزبون', style: DS.t(13, c: DS.muted))),
                Text(etaText, style: DS.n(18, c: DS.violet)),
                const SizedBox(width: 4),
                Text(eta.hour < 12 ? 'ص' : 'م', style: DS.t(12, c: DS.violet, w: FontWeight.w700)),
              ]),
              if (o.details.isNotEmpty) ...[
                const Divider(height: 22),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(o.isRide ? Icons.person_rounded : Icons.shopping_bag_outlined, color: DS.muted, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(o.details, maxLines: 2, overflow: TextOverflow.ellipsis, style: DS.t(13.5, c: DS.text))),
                ]),
              ],
            ]),
          ),
          if (a?.isEstimate == true || b?.isEstimate == true) ...[
            const SizedBox(height: 6),
            Text('المسافة والوقت تقريبية (خط مستقيم)', style: DS.t(11.5, c: DS.faint)),
          ],
          const SizedBox(height: 14),

          // الأزرار
          Row(children: [
            Expanded(
              flex: 3,
              child: DBtn('رفض', color: DS.pink, outline: true, icon: Icons.close_rounded, onPressed: () async {
                HapticFeedback.selectionClick();
                widget.onReject(o.id);
              }),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 6,
              child: DBtn(o.isRide ? 'قبول الرحلة' : 'قبول الطلب', color: DS.green, icon: Icons.check_rounded, trailing: DS.num(o.price), onPressed: () => widget.onAccept(o)),
            ),
          ]),

          if (others.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('طلبات أخرى بالانتظار (${others.length})', style: DS.t(14, w: FontWeight.w700, c: DS.muted)),
            const SizedBox(height: 8),
            for (final x in others) ...[
              GestureDetector(
                onTap: () => setState(() => _focus = x.id),
                child: DPanel(
                  radius: 16,
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    const Icon(Icons.storefront_rounded, color: DS.amber, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.pickupText.isEmpty ? x.label : x.pickupText.split(' - ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(13.5, w: FontWeight.w700)),
                        Text(x.dropoffText, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(12, c: DS.muted)),
                      ]),
                    ),
                    Text(DS.num(x.price), style: DS.n(17, c: DS.amber)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_left_rounded, color: DS.muted),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ]);
      },
    );
  }
}

String _kmNum(double km) => km < 1 ? '${(km * 1000).round()}' : km.toStringAsFixed(1);
String _kmUnit(double km) => km < 1 ? 'متر' : 'كم';

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: 0.6))),
        child: Text(text, style: DS.t(12, w: FontWeight.w700, c: color)),
      );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.items});
  final List<(String, Color)> items;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: DS.bg.withValues(alpha: 0.82), borderRadius: BorderRadius.circular(12), border: Border.all(color: DS.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, e) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Container(width: 8, height: 8, decoration: BoxDecoration(color: e.$2, shape: BoxShape.circle, boxShadow: DS.glow(e.$2))),
            const SizedBox(width: 5),
            Text(e.$1, style: DS.t(11.5, c: DS.text, w: FontWeight.w600)),
          ],
        ]),
      );
}

/// سطر نقطة على المسار (استلام/تسليم) مع خط عمودي يربط بينهما
class _StopLine extends StatelessWidget {
  const _StopLine({required this.color, required this.icon, required this.title, required this.text, required this.meta, required this.last, this.trailing});
  final Color color;
  final IconData icon;
  final String title;
  final String text;
  final String? meta;
  final bool last;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Column(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle, border: Border.all(color: color, width: 1.4)),
              child: Icon(icon, color: color, size: 17),
            ),
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 3), decoration: BoxDecoration(gradient: LinearGradient(colors: [color, DS.cyan], begin: Alignment.topCenter, end: Alignment.bottomCenter)))),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(title, style: DS.t(12, c: color, w: FontWeight.w700))),
                  if (meta != null) Text(meta!, style: DS.t(12, c: DS.muted, w: FontWeight.w600)),
                ]),
                const SizedBox(height: 2),
                Text(text.isEmpty ? 'نقطة على الخريطة' : text, maxLines: 2, overflow: TextOverflow.ellipsis, style: DS.t(14.5, w: FontWeight.w600)),
              ]),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      );
}

// =====================================================================
// المسارات: (أ) من موقعي للاستلام، (ب) من الاستلام للتسليم
// =====================================================================

class _Legs extends StatefulWidget {
  const _Legs({super.key, required this.me, required this.pickup, required this.dropoff, required this.toPickup, required this.builder});
  final LatLng? me;
  final LatLng pickup;
  final LatLng dropoff;
  final bool toPickup;
  final Widget Function(BuildContext context, RouteResult? a, RouteResult? b) builder;
  @override
  State<_Legs> createState() => _LegsState();
}

class _LegsState extends State<_Legs> {
  RouteResult? _a;
  RouteResult? _b;
  DateTime? _lastA;
  bool _busyA = false;
  // أقل فاصل بين طلبين للمسار: يحمي خدمة التوجيه من الكثرة
  static const _gap = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _fetchB();
    _fetchA(force: true);
  }

  @override
  void didUpdateWidget(covariant _Legs old) {
    super.didUpdateWidget(old);
    if (old.pickup != widget.pickup || old.dropoff != widget.dropoff) {
      _fetchB();
      _fetchA(force: true);
      return;
    }
    final me = widget.me;
    final a = _a;
    if (me != null && (a == null || a.isEstimate || isOffRoute(me, a.points))) _fetchA();
  }

  Future<void> _fetchB() async {
    final r = await geoApi.route(widget.pickup, widget.dropoff);
    if (mounted) setState(() => _b = r);
  }

  Future<void> _fetchA({bool force = false}) async {
    final me = widget.me;
    if (me == null || _busyA) return;
    final now = DateTime.now();
    if (!force && _lastA != null && now.difference(_lastA!) < _gap) return;
    _busyA = true;
    _lastA = now;
    try {
      final r = await geoApi.route(me, widget.pickup);
      if (mounted) setState(() => _a = r);
    } finally {
      _busyA = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _a, _b);
}

/// الخريطة الليلية: كهرماني = طريقي للاستلام، سماوي = طريق التوصيل
class _NightMap extends StatelessWidget {
  const _NightMap({required this.me, required this.pickup, required this.dropoff, required this.a, required this.b, required this.toPickup, this.vehicle = VehicleType.courier, this.bottomPad = 60});
  final LatLng? me;
  final LatLng pickup;
  final LatLng dropoff;
  final RouteResult? a;
  final RouteResult? b;
  final bool toPickup;
  final VehicleType vehicle;
  final double bottomPad;
  @override
  Widget build(BuildContext context) => WMap(
        night: true,
        showAttribution: false,
        pinBuilder: dPin,
        padding: EdgeInsets.fromLTRB(50, 80, 50, bottomPad),
        markers: [
          WMarker(pickup, kind: WMarkerKind.pickup),
          WMarker(dropoff, kind: WMarkerKind.dropoff),
          if (me != null) WMarker(me!, kind: switch (vehicle) { VehicleType.taxi => WMarkerKind.taxi, VehicleType.tuktuk => WMarkerKind.tuktuk, VehicleType.courier => WMarkerKind.courier }),
        ],
        routes: [
          if (b != null) WRoute(b!.points, color: DS.cyan, glow: !toPickup, dashed: toPickup && a != null, width: toPickup ? 4 : 5.5),
          if (toPickup && a != null) WRoute(a!.points, color: DS.amber, glow: true, dashed: a!.isEstimate, width: 5.5),
        ],
      );
}

// =====================================================================
// الطلب الجاري (توصيل طلب / مندوب / غرض)
// =====================================================================

class _ActiveTask extends StatelessWidget {
  const _ActiveTask({required this.task, required this.me, required this.vehicle});
  final DeliveryTask task;
  final LatLng? me;
  final VehicleType vehicle;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final goingToPickup = t.status == TaskStatus.assigned;
    final isOrder = t.kind == TaskKind.order;
    final (label, next, color, icon) = switch (t.status) {
      TaskStatus.assigned => (isOrder ? 'استلمت الطلب من المطعم' : 'استلمت الغرض', TaskStatus.pickedUp, DS.amber, Icons.inventory_2_rounded),
      TaskStatus.pickedUp => ('انطلقت للزبون', TaskStatus.onTheWay, DS.cyan, Icons.two_wheeler_rounded),
      _ => ('تم التسليم للزبون', TaskStatus.delivered, DS.green, Icons.verified_rounded),
    };
    final step = switch (t.status) { TaskStatus.assigned => 0, TaskStatus.pickedUp => 1, _ => 2 };
    final customerPhone = t.recipientPhone.isNotEmpty ? t.recipientPhone : t.customerPhone;
    return _Legs(
      me: me,
      pickup: LatLng(t.pickupLat, t.pickupLng),
      dropoff: LatLng(t.dropoffLat, t.dropoffLng),
      toPickup: goingToPickup,
      builder: (context, a, b) {
        final leg = goingToPickup ? a : b;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 300,
              child: Stack(children: [
                Positioned.fill(
                  child: _NightMap(me: me, pickup: LatLng(t.pickupLat, t.pickupLng), dropoff: LatLng(t.dropoffLat, t.dropoffLng), a: a, b: b, toPickup: goingToPickup, vehicle: vehicle, bottomPad: 120),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: DS.bg.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(12), border: Border.all(color: (goingToPickup ? DS.amber : DS.cyan).withValues(alpha: 0.7))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      DDot(color: goingToPickup ? DS.amber : DS.cyan, size: 7),
                      Text(goingToPickup ? (isOrder ? 'بالطريق للمطعم' : 'بالطريق للاستلام') : (t.status == TaskStatus.pickedUp ? 'تم الاستلام' : 'بالطريق للزبون'), style: DS.t(12.5, w: FontWeight.w700, c: goingToPickup ? DS.amber : DS.cyan)),
                    ]),
                  ),
                ),
                if (leg != null)
                  Positioned(
                    bottom: 12,
                    left: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: DS.bg.withValues(alpha: 0.88), borderRadius: BorderRadius.circular(16), border: Border.all(color: DS.line)),
                      child: Row(children: [
                        Text(DS.mins(leg.minutes), style: DS.n(26, c: DS.green)),
                        const SizedBox(width: 4),
                        Text('دقيقة', style: DS.t(12.5, c: DS.green, w: FontWeight.w700)),
                        const SizedBox(width: 14),
                        Container(width: 1, height: 26, color: DS.line),
                        const SizedBox(width: 14),
                        Text(_kmNum(leg.distanceKm), style: DS.n(22, c: DS.cyan)),
                        const SizedBox(width: 4),
                        Text(_kmUnit(leg.distanceKm), style: DS.t(12.5, c: DS.cyan, w: FontWeight.w700)),
                        const Spacer(),
                        DRound(Icons.navigation_rounded, color: DS.violet, size: 40, tooltip: 'افتح بالخرائط', onTap: () {
                          goingToPickup ? openInMaps(t.pickupLat, t.pickupLng, label: 'الاستلام') : openInMaps(t.dropoffLat, t.dropoffLng, label: 'الزبون');
                        }),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          _Steps(step: step, labels: [isOrder ? 'للمطعم' : 'للاستلام', 'استلام', 'للزبون', 'تسليم']),
          const SizedBox(height: 14),
          DPanel(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              _StopLine(
                color: DS.amber,
                icon: isOrder ? Icons.storefront_rounded : Icons.inventory_2_outlined,
                title: isOrder ? 'المطعم' : 'الاستلام',
                text: t.pickupText,
                meta: null,
                last: false,
                trailing: DRound(Icons.navigation_rounded, color: DS.violet, size: 40, tooltip: 'افتح بالخرائط', onTap: () => openInMaps(t.pickupLat, t.pickupLng, label: 'الاستلام')),
              ),
              _StopLine(
                color: DS.cyan,
                icon: Icons.home_rounded,
                title: 'الزبون · ${t.customerName}',
                text: t.dropoffText,
                meta: null,
                last: true,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (customerPhone.isNotEmpty) ...[DRound(Icons.call_rounded, color: DS.blue, size: 40, tooltip: 'اتصال', onTap: () => callPhone(customerPhone)), const SizedBox(width: 6)],
                  DRound(Icons.navigation_rounded, color: DS.violet, size: 40, tooltip: 'افتح بالخرائط', onTap: () => openInMaps(t.dropoffLat, t.dropoffLng, label: 'الزبون')),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          DPanel(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.receipt_long_rounded, color: DS.muted, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(t.itemType, style: DS.t(14.5, w: FontWeight.w700))),
                _Tag(t.kind.label, DS.cyan),
              ]),
              if (t.description.isNotEmpty) ...[const SizedBox(height: 8), Text(t.description, style: DS.t(13.5, c: DS.text))],
              if (t.notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.sticky_note_2_outlined, color: DS.amber, size: 17),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t.notes, style: DS.t(13, c: DS.amber))),
                ]),
              ],
              const Divider(height: 24),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Expanded(child: Text('أجرة التوصيل (تستلمها نقداً)', style: DS.t(13, c: DS.muted))),
                Text(DS.num(t.fee), style: DS.n(24, c: DS.amber)),
                const SizedBox(width: 4),
                Text('د.ع', style: DS.t(12.5, c: DS.amber, w: FontWeight.w700)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          DBtn(label, color: color, icon: icon, height: 62, onPressed: () async {
            if (next == TaskStatus.delivered &&
                !await dConfirm(context, title: 'تأكيد التسليم؟', message: 'تأكد إنك سلّمت الطلب واستلمت ${iqd(t.fee)} من الزبون.', confirm: 'تم التسليم', color: DS.green)) {
              return;
            }
            if (context.mounted) {
              HapticFeedback.mediumImpact();
              await runAction(context, () => driverApi.updateTask(t.id, next), success: next == TaskStatus.delivered ? 'أحسنت! انتهى الطلب' : null);
            }
          }),
          if (t.status == TaskStatus.assigned) ...[
            const SizedBox(height: 10),
            DBtn('التخلي عن الطلب', color: DS.pink, outline: true, height: 50, icon: Icons.undo_rounded, onPressed: () async {
              if (await dConfirm(context, title: 'تتخلى عن الطلب؟', message: 'يرجع متاح لباقي المندوبين.', confirm: 'نعم، أتخلى', color: DS.pink) && context.mounted) {
                await runAction(context, () => driverApi.releaseTask(t.id));
              }
            }),
          ],
        ]);
      },
    );
  }
}

/// شريط مراحل الطلب
class _Steps extends StatelessWidget {
  const _Steps({required this.step, required this.labels});
  final int step; // 0: بالطريق للاستلام · 1: تم الاستلام · 2: بالطريق للزبون
  final List<String> labels;
  @override
  Widget build(BuildContext context) {
    const colors = [DS.amber, DS.amber, DS.cyan, DS.green];
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        Expanded(
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 6,
              decoration: BoxDecoration(
                color: i <= step ? colors[i] : DS.line,
                borderRadius: BorderRadius.circular(3),
                boxShadow: i <= step ? DS.glow(colors[i], 0.6) : null,
              ),
            ),
            const SizedBox(height: 6),
            Text(labels[i], style: DS.t(11.5, w: i == step ? FontWeight.w800 : FontWeight.w500, c: i <= step ? colors[i] : DS.faint)),
          ]),
        ),
        if (i < labels.length - 1) const SizedBox(width: 6),
      ],
    ]);
  }
}

// =====================================================================
// الرحلة الجارية (تكسي / تكتك)
// =====================================================================

class _ActiveRide extends StatelessWidget {
  const _ActiveRide({required this.ride, required this.me, required this.vehicle});
  final Ride ride;
  final LatLng? me;
  final VehicleType vehicle;

  @override
  Widget build(BuildContext context) {
    final r = ride;
    final toPickup = r.status != RideStatus.inProgress;
    final (label, next, color) = switch (r.status) {
      RideStatus.accepted => ('وصلت لمكان الزبون', RideStatus.arrived, DS.amber),
      RideStatus.arrived => ('بدء الرحلة', RideStatus.inProgress, DS.cyan),
      _ => ('إنهاء الرحلة', RideStatus.completed, DS.green),
    };
    return _Legs(
      me: me,
      pickup: LatLng(r.pickupLat, r.pickupLng),
      dropoff: LatLng(r.dropoffLat, r.dropoffLng),
      toPickup: toPickup,
      builder: (context, a, b) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: 280,
            child: _NightMap(me: me, pickup: LatLng(r.pickupLat, r.pickupLng), dropoff: LatLng(r.dropoffLat, r.dropoffLng), a: a, b: b, toPickup: toPickup, vehicle: vehicle),
          ),
        ),
        const SizedBox(height: 14),
        Text(r.status.label, style: DS.t(19, w: FontWeight.w800)),
        const SizedBox(height: 10),
        DPanel(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            _StopLine(
              color: DS.amber,
              icon: Icons.person_pin_circle_rounded,
              title: 'الانطلاق · ${r.customerName}',
              text: r.pickupText,
              meta: null,
              last: false,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (r.customerPhone.isNotEmpty) ...[DRound(Icons.call_rounded, color: DS.blue, size: 40, onTap: () => callPhone(r.customerPhone)), const SizedBox(width: 6)],
                DRound(Icons.navigation_rounded, color: DS.violet, size: 40, onTap: () => openInMaps(r.pickupLat, r.pickupLng, label: 'الانطلاق')),
              ]),
            ),
            _StopLine(
              color: DS.cyan,
              icon: Icons.flag_rounded,
              title: 'الوجهة',
              text: r.dropoffText,
              meta: kmAr(r.distanceKm),
              last: true,
              trailing: DRound(Icons.navigation_rounded, color: DS.violet, size: 40, onTap: () => openInMaps(r.dropoffLat, r.dropoffLng, label: 'الوجهة')),
            ),
            const Divider(height: 24),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: Text('الأجرة (نقداً)', style: DS.t(13, c: DS.muted))),
              Text(DS.num(r.fare), style: DS.n(24, c: DS.amber)),
              const SizedBox(width: 4),
              Text('د.ع', style: DS.t(12.5, c: DS.amber, w: FontWeight.w700)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        DBtn(label, color: color, height: 62, onPressed: () async {
          await runAction(context, () => driverApi.updateRide(r.id, next), success: next == RideStatus.completed ? 'انتهت الرحلة · استلم ${iqd(r.fare)}' : null);
        }),
        if (r.status != RideStatus.inProgress) ...[
          const SizedBox(height: 10),
          DBtn('إلغاء الرحلة', color: DS.pink, outline: true, height: 50, onPressed: () async {
            final choice = await pickCancelReason(context, party: 'driver');
            if (choice != null && context.mounted) {
              await runAction(context, () => driverApi.cancelRide(r.id, choice.reason, choice.note));
            }
          }),
        ],
      ]),
    );
  }
}
