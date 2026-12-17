import 'package:flutter/material.dart';
import 'package:wasel_core/wasel_core.dart';

import '../features.dart';
import 'errand.dart';
import 'home_services.dart';
import 'order_tracking.dart';
import 'rides.dart';

/// "طلباتي": كل أنواع الطلبات بتبويبات
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) => kRestaurantsOnly
      ? Scaffold(appBar: AppBar(title: const Text('وصولاتي')), body: const _StoreOrders())
      : DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('طلباتي'),
            bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
              Tab(text: 'المحلات'),
              Tab(text: 'الرحلات'),
              Tab(text: 'التوصيل'),
              Tab(text: 'خدمات البيت'),
            ]),
          ),
          body: const TabBarView(children: [_StoreOrders(), _Rides(), _Errands(), _Bookings()]),
        ),
      );
}

PillTone _tone(bool active, bool cancelled) => cancelled ? PillTone.danger : (active ? PillTone.accent : PillTone.success);

/// طلبات المطاعم بتصميم «وصل»: تبديل بين الحالية والسابقة، وكل طلب كوبون مقصوص.
class _StoreOrders extends StatefulWidget {
  const _StoreOrders();
  @override
  State<_StoreOrders> createState() => _StoreOrdersState();
}

class _StoreOrdersState extends State<_StoreOrders> {
  bool _current = true;

  Widget _seg(String label, bool sel, VoidCallback f) => Expanded(
        child: Semantics(
          selected: sel,
          button: true,
          child: GestureDetector(
            onTap: f,
            child: AnimatedContainer(
              duration: WDurations.base,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: sel ? WColors.ink : Colors.transparent, borderRadius: BorderRadius.circular(12)),
              child: Text(label, style: WText.body.copyWith(fontSize: 15, fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: sel ? Colors.white : WColors.inkMuted)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => AsyncView<List<Order>>(
        load: () => customerApi.myOrders(),
        loading: const SkeletonList(),
        builder: (context, all, reload) {
          final list = all.where((o) => o.status.isActive == _current).toList();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: WColors.surfaceAlt, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  _seg('الحالية', _current, () => setState(() => _current = true)),
                  _seg('السابقة', !_current, () => setState(() => _current = false)),
                ]),
              ),
              const SizedBox(height: 16),
              if (list.isEmpty)
                EmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: _current ? 'ما عندك طلب شغّال' : 'ما عندك طلبات سابقة',
                  message: _current ? 'أول ما تطلب من أي مطعم يطلع وصلك هنا.' : 'طلباتك اللي وصلت تنحفظ هنا.',
                )
              else
                for (final o in list) ...[
                  _OrderTicket(
                    order: o,
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderTrackingScreen(orderId: o.id)));
                      reload();
                    },
                  ),
                  const SizedBox(height: 14),
                ],
            ]),
          );
        },
      );
}

class _OrderTicket extends StatelessWidget {
  const _OrderTicket({required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final cancelled = o.status == OrderStatus.cancelled;
    final (bg, fg) = cancelled
        ? (WColors.dangerSoft, WColors.coral)
        : o.status.isActive
            ? (WColors.lime, WColors.ink)
            : (WColors.ink, Colors.white);
    return Stack(clipBehavior: Clip.none, children: [
      Material(
        color: WColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: WColors.line, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 78,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  MerchantLogo(name: o.merchantName ?? '', url: o.merchantLogo, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.merchantName ?? '', style: WText.h3.copyWith(fontFamily: WColors.palette.displayFont, fontSize: 17, fontWeight: FontWeight.w700, height: 1.25), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('${o.code} · ${dateTimeAr(o.createdAt)}', style: WText.caption, maxLines: 1),
                    ]),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                    child: Text(o.status.label, style: WText.label.copyWith(color: fg, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: WDashedLine()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Row(children: [
                Expanded(child: Text(o.itemsSummary, style: WText.small, maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 10),
                Text(iqd(o.total), style: WText.price.copyWith(color: WColors.link, fontSize: 16, fontWeight: FontWeight.w800)),
              ]),
            ),
          ]),
        ),
      ),
      // ثقبين على خط القص مثل الكوبون
      for (final side in [true, false])
        Positioned(
          top: 68,
          left: side ? -10 : null,
          right: side ? null : -10,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(color: WColors.paper, shape: BoxShape.circle, border: Border.all(color: WColors.line, width: 1.5)),
          ),
        ),
    ]);
  }
}

class _Rides extends StatelessWidget {
  const _Rides();
  @override
  Widget build(BuildContext context) => AsyncView<List<Ride>>(
        load: customerApi.myRides,
        loading: const SkeletonList(),
        builder: (context, list, reload) => RefreshIndicator(
          onRefresh: reload,
          child: list.isEmpty
              ? ListView(children: const [EmptyView(icon: Icons.local_taxi_outlined, title: 'ما عندك رحلات بعد')])
              : ListView.separated(
                  padding: const EdgeInsets.all(WSpace.page),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final r = list[i];
                    return WCard(
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => RideTrackingScreen(rideId: r.id)));
                        reload();
                      },
                      child: Row(children: [
                        CircleAvatar(
                          backgroundColor: WColors.surfaceAlt,
                          child: Icon(r.vehicle == VehicleType.tuktuk ? Icons.electric_rickshaw_rounded : Icons.local_taxi_rounded, color: WColors.fg),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r.pickupText} ← ${r.dropoffText}', style: WText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('${r.vehicle.label} · ${dateTimeAr(r.createdAt)} · ${iqd(r.fare)}', style: WText.caption),
                          ]),
                        ),
                        StatusPill(r.status.label, tone: _tone(r.status.isActive, r.status == RideStatus.cancelled)),
                      ]),
                    );
                  },
                ),
        ),
      );
}

class _Errands extends StatelessWidget {
  const _Errands();
  @override
  Widget build(BuildContext context) => AsyncView<List<DeliveryTask>>(
        load: customerApi.myErrands,
        loading: const SkeletonList(),
        builder: (context, list, reload) => RefreshIndicator(
          onRefresh: reload,
          child: list.isEmpty
              ? ListView(children: const [EmptyView(icon: Icons.inventory_2_outlined, title: 'ما عندك طلبات توصيل بعد')])
              : ListView.separated(
                  padding: const EdgeInsets.all(WSpace.page),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final t = list[i];
                    return WCard(
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => ErrandTrackingScreen(taskId: t.id)));
                        reload();
                      },
                      child: Row(children: [
                        CircleAvatar(
                          backgroundColor: WColors.surfaceAlt,
                          child: Icon(t.kind == TaskKind.courier ? Icons.delivery_dining_rounded : Icons.inventory_2_rounded, color: WColors.fg),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t.description, style: WText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('${t.kind.label} · ${dateTimeAr(t.createdAt)} · ${iqd(t.fee)}', style: WText.caption),
                          ]),
                        ),
                        StatusPill(t.status.label, tone: _tone(t.status.isActive, t.status == TaskStatus.cancelled)),
                      ]),
                    );
                  },
                ),
        ),
      );
}

class _Bookings extends StatelessWidget {
  const _Bookings();
  @override
  Widget build(BuildContext context) => AsyncView<List<ServiceBooking>>(
        load: customerApi.myBookings,
        loading: const SkeletonList(),
        builder: (context, list, reload) => RefreshIndicator(
          onRefresh: reload,
          child: list.isEmpty
              ? ListView(children: const [EmptyView(icon: Icons.home_repair_service_outlined, title: 'ما عندك حجوزات خدمات بعد')])
              : ListView.separated(
                  padding: const EdgeInsets.all(WSpace.page),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => BookingCard(booking: list[i], onChanged: reload),
                ),
        ),
      );
}
