import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import 'main.dart';
import 'screens/account.dart';
import 'screens/favorites.dart';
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
          const FavoritesScreen(),
          const AccountScreen(),
        ]),
        // تصميم «كاشي»: شريط عائم كحلي، والتبويب المختار حبّة بيضاء فيها الأيقونة والاسم.
        // المحفظة صارت من «حسابي».
        bottomNavigationBar: _WaselNav(
          index: _tab,
          onSelect: (i) => setState(() => _tab = i),
          items: const [
            (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
            (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'طلباتي'),
            (Icons.favorite_outline_rounded, Icons.favorite_rounded, 'المفضلة'),
            (Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'),
          ],
        ),
      );
}

/// شريط التنقل العائم: حبّة كحلية مدوّرة، المختار يتمدد ويظهر اسمه.
class _WaselNav extends StatelessWidget {
  const _WaselNav({required this.index, required this.onSelect, required this.items});
  final int index;
  final ValueChanged<int> onSelect;
  final List<(IconData, IconData, String)> items;

  static const _bar = Color(0xFF0E1838);
  static const _idle = Color(0xFFA9B3D3);

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: WColors.paper,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: _bar,
                borderRadius: BorderRadius.circular(32),
                boxShadow: const [BoxShadow(color: Color(0x290E1838), blurRadius: 18, offset: Offset(0, 6))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (var i = 0; i < items.length; i++)
                    Semantics(
                      selected: i == index,
                      button: true,
                      label: items[i].$3,
                      excludeSemantics: true,
                      onTap: () => onSelect(i),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != index) HapticFeedback.selectionClick();
                          onSelect(i);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          height: 44,
                          constraints: const BoxConstraints(minWidth: 44),
                          padding: EdgeInsets.symmetric(horizontal: i == index ? 16 : 10),
                          decoration: BoxDecoration(color: i == index ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(22)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(i == index ? items[i].$2 : items[i].$1, size: i == index ? 20 : 23, color: i == index ? _bar : _idle),
                            if (i == index) ...[
                              const SizedBox(width: 6),
                              Text(items[i].$3, maxLines: 1, style: WText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: _bar)),
                            ],
                          ]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}
