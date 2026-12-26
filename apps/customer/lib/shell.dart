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
        // تصميم «نبض»: كبسولة داكنة عائمة، التبويب المختار يتوسّع بأيقونته واسمه.
        bottomNavigationBar: _NabdNav(
          index: _tab,
          dark: _tab == 2,
          onSelect: (i) => setState(() => _tab = i),
          onCart: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen())),
          items: const [
            (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
            (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'طلباتي'),
            (Icons.smart_display_outlined, Icons.smart_display_rounded, 'شوف'),
            (Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'),
          ],
        ),
      );
}

/// شريط التنقل «نبض»: كبسولة داكنة بيها أربع تبويبات والسلة.
/// التبويب المختار يصير حبّة بيضاء بأيقونة واسم، والباقي أيقونات فقط.
class _NabdNav extends StatelessWidget {
  const _NabdNav({required this.index, required this.dark, required this.onSelect, required this.onCart, required this.items});
  final int index;
  final bool dark;
  final ValueChanged<int> onSelect;
  final VoidCallback onCart;
  final List<(IconData, IconData, String)> items;

  static const _ink = Color(0xFF111014);
  static const _pop = Color(0xFFFFB21E);

  Widget _tab(int i) {
    final sel = i == index;
    return Semantics(
      selected: sel,
      button: true,
      label: items[i].$3,
      excludeSemantics: true,
      onTap: () => onSelect(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!sel) HapticFeedback.selectionClick();
          onSelect(i);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 46,
          padding: EdgeInsets.symmetric(horizontal: sel ? 14 : 11),
          decoration: BoxDecoration(color: sel ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(23)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(sel ? items[i].$2 : items[i].$1, size: 22, color: sel ? _ink : Colors.white.withValues(alpha: 0.72)),
            if (sel) ...[
              const SizedBox(width: 6),
              Text(items[i].$3, maxLines: 1, style: WText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: _ink, height: 1.2)),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _cart() => ListenableBuilder(
        listenable: app,
        builder: (context, _) => Semantics(
          button: true,
          label: app.cartCount == 0 ? 'السلة' : 'السلة، ${app.cartCount}',
          excludeSemantics: true,
          onTap: onCart,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onCart();
            },
            child: SizedBox(
              width: 46,
              height: 46,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Icon(Icons.shopping_bag_outlined, size: 22, color: Colors.white.withValues(alpha: 0.72)),
                if (app.cartCount > 0)
                  PositionedDirectional(
                    top: 4,
                    end: 2,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: _pop, borderRadius: BorderRadius.circular(9)),
                      child: Text('${app.cartCount}', style: WText.label.copyWith(color: _ink, fontWeight: FontWeight.w700, fontSize: 11, height: 1)),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: dark ? Colors.black : WColors.paper,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(31),
                border: dark ? Border.all(color: Colors.white.withValues(alpha: 0.14)) : null,
                boxShadow: const [BoxShadow(color: Color(0x33111014), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _tab(0),
                _tab(2),
                _tab(1),
                _cart(),
                _tab(3),
              ]),
            ),
          ),
        ),
      );
}
