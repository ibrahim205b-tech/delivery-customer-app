import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import 'main.dart';
import 'screens/account.dart';
import 'screens/cart.dart';
import 'screens/videos.dart';
import 'screens/home.dart';
import 'screens/orders.dart';

/// الهيكل الرئيسي: أربع تبويبات + تنبيهات داخل التطبيق لحظياً.
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});
  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _tab = 0;
  StreamSubscription<List<AppNotification>>? _notifSub;
  int? _lastSeenId;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    app.load();
    notifier.requestPermission();
    _notifSub = customerApi.watchNotifications().listen((list) {
      if (!mounted) return;
      setState(() => _unread = list.where((n) => !n.isRead).length);
      final newest = list.firstOrNull;
      if (newest == null) return;
      // أول تحميل: نسجل آخر إشعار بدون عرضه
      if (_lastSeenId != null && newest.id > _lastSeenId! && !newest.isRead) {
        // إشعار نظام بصوت (يظهر حتى لو التطبيق بالخلفية) + تنبيه داخل التطبيق
        notifier.show(newest.title, newest.body, channel: newest.data['type'] == 'support' ? WChannel.support : WChannel.updates);
        showInfo(context, '${newest.title}${newest.body.isEmpty ? '' : ' · ${newest.body}'}');
      }
      _lastSeenId = newest.id;
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: [
          HomeScreen(unread: _unread),
          const OrdersScreen(),
          VideosScreen(visible: _tab == 2),
          const AccountScreen(),
        ]),
        // تصميم «وصل»: شريط أبيض، وبالنص دائرة ليمونية للسلة بيها العدد.
        bottomNavigationBar: _WaselNav(
          index: _tab,
          onSelect: (i) => setState(() => _tab = i),
          onCart: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen())),
          items: const [
            (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
            (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'طلباتي'),
            (Icons.smart_display_outlined, Icons.smart_display_rounded, 'فيديوهات'),
            (Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'),
          ],
        ),
      );
}

/// شريط التنقل: أربع تبويبات بأيقونة واسم، وبالنص زر السلة مرفوع.
class _WaselNav extends StatelessWidget {
  const _WaselNav({required this.index, required this.onSelect, required this.onCart, required this.items});
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onCart;
  final List<(IconData, IconData, String)> items;

  Widget _tab(int i) {
    final sel = i == index;
    return Expanded(
      child: Semantics(
        selected: sel,
        button: true,
        label: items[i].$3,
        excludeSemantics: true,
        onTap: () => onSelect(i),
        child: InkResponse(
          onTap: () {
            if (!sel) HapticFeedback.selectionClick();
            onSelect(i);
          },
          radius: 32,
          child: SizedBox(
            height: 60,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(sel ? items[i].$2 : items[i].$1, size: 24, color: sel ? WColors.link : WColors.inkMuted),
              const SizedBox(height: 3),
              Text(items[i].$3,
                  maxLines: 1,
                  style: WText.label.copyWith(fontSize: 11.5, fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: sel ? WColors.link : WColors.inkMuted)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: WColors.surface, border: Border(top: BorderSide(color: WColors.line, width: 1.5))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _tab(0),
              _tab(1),
              // زر السلة: دائرة ليمونية مرفوعة فوق الشريط
              SizedBox(
                width: 76,
                child: OverflowBox(
                  maxHeight: 100,
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ListenableBuilder(
                      listenable: app,
                      builder: (context, _) => Semantics(
                        button: true,
                        label: app.cartCount == 0 ? 'السلة' : 'السلة، ${app.cartCount}',
                        excludeSemantics: true,
                        onTap: onCart,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onCart();
                          },
                          child: Stack(clipBehavior: Clip.none, children: [
                            Container(
                              width: 66,
                              height: 66,
                              decoration: BoxDecoration(
                                color: WColors.lime,
                                shape: BoxShape.circle,
                                border: Border.all(color: WColors.paper, width: 5),
                                boxShadow: const [BoxShadow(color: Color(0x33241631), blurRadius: 14, offset: Offset(0, 6))],
                              ),
                              child: Icon(Icons.shopping_bag_outlined, color: WColors.ink, size: 26),
                            ),
                            if (app.cartCount > 0)
                              PositionedDirectional(
                                top: 0,
                                end: 0,
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 22),
                                  height: 22,
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: WColors.ink, borderRadius: BorderRadius.circular(11), border: Border.all(color: WColors.paper, width: 2)),
                                  child: Text('${app.cartCount}', style: WText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
                                ),
                              ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _tab(2),
              _tab(3),
            ]),
          ),
        ),
      );
}
