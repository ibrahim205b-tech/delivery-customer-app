import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

/// محافظ المندوبين: النقد اللي استلموه من الزبائن ولسا ما سلّموه للشركة.
/// من توصل المحفظة للحد يتوقف المندوب عن استقبال الطلبات، ويرجع بعد «تصفير» من هنا.
/// التصفير يسجَّل بالمبلغ الكامل فقط (الخادم يرفض أي مبلغ غير الرصيد).
class DriverWalletsScreen extends StatefulWidget {
  const DriverWalletsScreen({super.key});
  @override
  State<DriverWalletsScreen> createState() => _DriverWalletsScreenState();
}

class _DriverWalletsScreenState extends State<DriverWalletsScreen> {
  late Future<List<DriverWalletRow>> _list = adminApi.driverWallets();
  void _reload() => setState(() => _list = adminApi.driverWallets());

  Future<void> _settingsDialog() async {
    final current = await adminApi.driverWalletSetting();
    if (!mounted) return;
    var enabled = current['enabled'] != false;
    final limit = TextEditingController(text: '${(current['limit'] as num?)?.toInt() ?? 200000}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('حد المحفظة'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('إيقاف المندوب عند الحد'), value: enabled, onChanged: (v) => set(() => enabled = v)),
            TextField(
              controller: limit,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'الحد', suffixText: 'د.ع', helperText: 'من يوصل مجموع الطلبات لهذا المبلغ يتوقف عن الاستقبال.'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final v = int.tryParse(limit.text) ?? 0;
    if (await runAction(context, () => adminApi.setDriverWallet(enabled: enabled, limit: v), success: 'تم حفظ حد المحفظة')) _reload();
  }

  Future<void> _settle(DriverWalletRow r) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تصفير المحفظة'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${r.name.isEmpty ? 'المندوب' : r.name} يسلّم المبلغ كاملاً:', style: WText.body),
          const SizedBox(height: 8),
          Text(iqd(r.balance), style: WText.number.copyWith(fontSize: 26)),
          const SizedBox(height: 8),
          Text('أكّد بس إذا استلمت المبلغ كله بيدك. بعد التصفير المحفظة ترجع صفر ويرجع يستقبل الطلبات.', style: WText.caption),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text('استلمت ${iqd(r.balance)}')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final requestId = newClientRef();
    if (await runAction(context, () => adminApi.settleDriverWallet(r.driverId, r.balance, note: note.text, requestId: requestId), success: 'تم تصفير المحفظة')) _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('محافظ المندوبين'),
          actions: [IconButton(tooltip: 'حد المحفظة', icon: const Icon(Icons.tune_rounded), onPressed: _settingsDialog)],
        ),
        body: FutureBuilder<List<DriverWalletRow>>(
          future: _list,
          builder: (context, s) {
            if (s.hasError) return ErrorView(error: s.error!, onRetry: _reload);
            if (!s.hasData) return const SkeletonList(count: 4);
            final rows = s.data!;
            final total = rows.fold<int>(0, (a, r) => a + r.balance);
            final locked = rows.where((r) => r.locked).length;
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(padding: const EdgeInsets.fromLTRB(WSpace.page, 4, WSpace.page, 32), children: [
                WCard(
                  color: WColors.night,
                  borderColor: WColors.night,
                  padding: const EdgeInsets.all(18),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('نقد بذمة المندوبين', style: WText.small.copyWith(color: const Color(0xFF98A0A8))),
                        if (locked > 0) Text('$locked موقوف لحد التصفير', style: WText.caption.copyWith(color: WColors.coral)),
                      ]),
                    ),
                    Text(iqd(total), style: WText.number.copyWith(fontSize: 22, color: WColors.lime)),
                  ]),
                ),
                const SizedBox(height: 14),
                if (rows.isEmpty) const EmptyView(icon: Icons.account_balance_wallet_outlined, title: 'ما اكو مندوبين بعد'),
                for (final r in rows) ...[
                  WCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.name.isEmpty ? 'مندوب بدون اسم' : r.name, style: WText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 2),
                            Text(
                              [r.phone, '${r.ordersCount} طلب', if (r.lastSettledAt != null) 'آخر تصفير ${dateAr(r.lastSettledAt!)}'].join(' · '),
                              style: WText.caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ]),
                        ),
                        if (r.locked)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: WColors.coral, borderRadius: BorderRadius.circular(99)),
                            child: Text('موقوف', style: WText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                          ),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        Text(iqd(r.balance), style: WText.price.copyWith(color: r.locked ? WColors.coral : WColors.fg)),
                        Text('  من ${iqd(r.limit)}', style: WText.caption),
                        const Spacer(),
                        if (r.balance > 0) FilledButton.tonal(onPressed: () => _settle(r), child: const Text('تصفير')),
                      ]),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: r.limit <= 0 ? 0 : (r.balance / r.limit).clamp(0.0, 1.0),
                          minHeight: 6,
                          color: r.locked ? WColors.coral : WColors.mint,
                          backgroundColor: WColors.line,
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                ],
              ]),
            );
          },
        ),
      );
}
