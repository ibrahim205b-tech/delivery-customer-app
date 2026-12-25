import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import 'driver_style.dart';

/// تبويب "الحساب" للكابتن: المستحق لواصل، الأرباح حسب الفترة، الأداء، آخر 7 أيام، وكشف الحركات.
/// كل الأرقام من الخادم (driver_account). لا توجد أرقام تقديرية.
class CaptainAccountTab extends StatefulWidget {
  const CaptainAccountTab({super.key, required this.future, required this.onRefresh, this.courier = false});
  final Future<CaptainStatement>? future;
  /// مندوب توصيل (دراجة): نسمّي الشغل "توصيلات" بدل "رحلات"
  final bool courier;
  final VoidCallback onRefresh;

  @override
  State<CaptainAccountTab> createState() => _CaptainAccountTabState();
}

class _CaptainAccountTabState extends State<CaptainAccountTab> {
  int _period = 0; // 0 اليوم · 1 الأسبوع · 2 الشهر
  String _filter = 'all'; // all · commission · payment · adjustment

  Future<void> _copyStatement(CaptainStatement st) async {
    final s = st.summary;
    final b = StringBuffer()
      ..writeln('كشف حساب كابتن واصل')
      ..writeln('المستحق لواصل: ${iqd(s.owed)}')
      ..writeln('────────────')
      ..writeln('إجمالي العمولات: ${iqd(s.commissionTotal)}')
      ..writeln('إجمالي المسدَّد: ${iqd(s.paidTotal)}')
      ..writeln('التصحيحات: ${iqd(s.adjustTotal)}')
      ..writeln('────────────');
    for (final r in st.ledger) {
      final label = switch (r.kind) {
        LedgerKind.commission => 'عمولة ${r.fare == null ? '' : 'على ${iqd(r.fare!)}'}',
        LedgerKind.payment => 'تسديد',
        LedgerKind.adjustment => 'تصحيح${r.note.isEmpty ? '' : ' · ${r.note}'}',
      };
      final v = r.kind == LedgerKind.payment ? -r.amount : r.amount;
      b.writeln('${dateTimeAr(r.at)} · $label · ${v >= 0 ? '+' : ''}${iqd(v)}');
    }
    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (mounted) showSuccess(context, 'تم نسخ كشف الحساب');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.future == null) return const Center(child: CircularProgressIndicator());
    return FutureBuilder<CaptainStatement>(
      future: widget.future,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error!, onRetry: widget.onRefresh);
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final st = snap.data!;
        final s = st.summary;
        final c = widget.courier;
        final one = c ? 'توصيلة' : 'رحلة', many = c ? 'التوصيلات' : 'الرحلات';
        final fares = switch (_period) { 0 => s.faresToday, 1 => s.faresWeek, _ => s.faresMonth };
        final comm = switch (_period) { 0 => s.commissionToday, 1 => s.commissionWeek, _ => s.commissionMonth };
        final rows = st.ledger.where((r) => switch (_filter) {
              'commission' => r.kind == LedgerKind.commission,
              'payment' => r.kind == LedgerKind.payment,
              'adjustment' => r.kind == LedgerKind.adjustment,
              _ => true,
            }).toList();
        final owedColor = s.owed > 0 ? DS.pink : DS.green;

        return RefreshIndicator(
          color: DS.green,
          backgroundColor: DS.panel2,
          onRefresh: () async => widget.onRefresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              // صافي الأرباح حسب الفترة: أهم رقم للمندوب
              DPanel(
                accent: DS.green,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('صافي أرباحك', style: DS.t(13.5, c: DS.muted))),
                    for (final p in const [(0, 'اليوم'), (1, 'أسبوع'), (2, 'شهر')]) ...[
                      const SizedBox(width: 6),
                      DChip(p.$2, selected: _period == p.$1, color: DS.green, onTap: () => setState(() => _period = p.$1)),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text(DS.num(fares - comm), style: DS.n(40, c: DS.green)),
                    const SizedBox(width: 6),
                    Text('د.ع', style: DS.t(16, c: DS.green, w: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _Mini(label: c ? 'أجور التوصيل' : 'أجور الرحلات', value: DS.num(fares), color: DS.amber)),
                    Container(width: 1, height: 34, color: DS.line),
                    const SizedBox(width: 14),
                    Expanded(child: _Mini(label: 'عمولة واصل', value: '-${DS.num(comm)}', color: DS.pink)),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: DMetric(icon: Icons.today_rounded, value: '${s.tripsDoneToday}', unit: '', label: c ? 'توصيلات اليوم' : 'رحلات اليوم', color: DS.cyan)),
                const SizedBox(width: 8),
                Expanded(child: DMetric(icon: Icons.all_inclusive_rounded, value: '${s.tripsDone}', unit: '', label: 'الإجمالي', color: DS.violet)),
                const SizedBox(width: 8),
                Expanded(child: DMetric(icon: Icons.star_rounded, value: s.ratingAvg > 0 ? s.ratingAvg.toStringAsFixed(1) : '—', unit: '/ 5', label: 'التقييم', color: DS.amber)),
              ]),
              const SizedBox(height: 10),

              // المستحق لواصل
              DPanel(
                accent: s.owed > 0 ? DS.pink : null,
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: owedColor.withValues(alpha: 0.12)),
                    child: Icon(s.owed > 0 ? Icons.account_balance_rounded : Icons.verified_rounded, color: owedColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('المستحق لواصل', style: DS.t(13, c: DS.muted)),
                      const SizedBox(height: 2),
                      Text(
                        s.owed > 0 ? 'يُسدَّد نقداً عند مكتب واصل. يتحدّث بعد كل $one مكتملة.' : 'ما عليك أي مستحقات حالياً.',
                        style: DS.t(11.5, c: DS.faint),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text(DS.num(s.owed), style: DS.n(24, c: owedColor)),
                  const SizedBox(width: 4),
                  Text('د.ع', style: DS.t(12, c: owedColor, w: FontWeight.w700)),
                ]),
              ),
              const SizedBox(height: 18),

              // أداء آخر 7 أيام
              Text('آخر 7 أيام', style: DS.t(16, w: FontWeight.w800)),
              const SizedBox(height: 10),
              DPanel(child: _WeekBars(days: s.last7Days, many: many)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: DMetric(
                        icon: Icons.trending_down_rounded,
                        value: s.cancelRate == null ? '—' : s.cancelRate!.toStringAsFixed(1),
                        unit: s.cancelRate == null ? '' : '٪',
                        label: 'نسبة الإلغاء',
                        color: DS.pink)),
                const SizedBox(width: 8),
                Expanded(child: DMetric(icon: Icons.cancel_outlined, value: '${s.tripsCancelled}', unit: '', label: '$many الملغاة', color: DS.pink)),
              ]),
              const SizedBox(height: 18),

              // كشف الحساب
              Row(children: [
                Expanded(child: Text('كشف الحساب', style: DS.t(16, w: FontWeight.w800))),
                DRound(Icons.copy_rounded, color: DS.cyan, size: 38, tooltip: 'نسخ', onTap: () => _copyStatement(st)),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in const [('all', 'الكل', DS.violet), ('commission', 'عمولات', DS.blue), ('payment', 'تسديدات', DS.green), ('adjustment', 'تصحيحات', DS.amber)])
                  DChip(f.$2, selected: _filter == f.$1, color: f.$3, onTap: () => setState(() => _filter = f.$1)),
              ]),
              const SizedBox(height: 10),
              if (rows.isEmpty)
                DEmpty(icon: Icons.receipt_long_outlined, color: DS.faint, title: 'ما في حركات بعد', message: 'العمولات تنسجل تلقائياً بعد كل $one مكتملة.')
              else
                for (final r in rows) ...[_LedgerTile(row: r), const SizedBox(height: 8)],
            ],
          ),
        );
      },
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: DS.t(12, c: DS.muted)),
        const SizedBox(height: 2),
        Text(value, style: DS.n(19, c: color, glow: false)),
      ]);
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.days, required this.many});
  final List<CaptainDay> days;
  final String many;
  @override
  Widget build(BuildContext context) {
    if (days.isEmpty || days.every((d) => d.fares == 0)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text('ما في $many مكتملة خلال هذا الأسبوع', style: DS.t(13, c: DS.muted), textAlign: TextAlign.center),
      );
    }
    final max = days.map((d) => d.fares).reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 150,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final d in days)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(d.trips > 0 ? '${d.trips}' : '', style: DS.n(13, c: DS.cyan, glow: false)),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                height: max == 0 ? 4 : 4 + 90 * (d.fares / max),
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  gradient: d.fares > 0 ? const LinearGradient(colors: [DS.cyan, DS.violet], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
                  color: d.fares > 0 ? null : DS.line,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: d.fares > 0 ? DS.glow(DS.cyan, 0.5) : null,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(child: Text(_weekdayAr(d.day), style: DS.t(11, c: DS.muted))),
            ]),
          ),
      ]),
    );
  }

  static String _weekdayAr(DateTime d) => const ['اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'][d.weekday - 1];
}

class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.row});
  final LedgerRow row;
  @override
  Widget build(BuildContext context) {
    final r = row;
    final (icon, color, title) = switch (r.kind) {
      LedgerKind.commission => (Icons.percent_rounded, DS.blue, 'عمولة ${r.percent == null ? '' : '${r.percent!.toStringAsFixed(0)}٪'}${r.fare == null ? '' : ' على ${DS.num(r.fare!)}'}'),
      LedgerKind.payment => (Icons.payments_outlined, DS.green, 'تسديد لواصل'),
      LedgerKind.adjustment => (Icons.tune_rounded, DS.amber, 'تصحيح من الإدارة'),
    };
    final v = r.kind == LedgerKind.payment ? -r.amount : r.amount;
    return DPanel(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.12)), child: Icon(icon, color: color, size: 19)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(13.5, w: FontWeight.w700)),
            Text(r.note.isNotEmpty ? '${dateTimeAr(r.at)} · ${r.note}' : dateTimeAr(r.at), maxLines: 1, overflow: TextOverflow.ellipsis, style: DS.t(11.5, c: DS.muted)),
          ]),
        ),
        const SizedBox(width: 8),
        Text('${v >= 0 ? '+' : ''}${DS.num(v)}', style: DS.n(16, c: color, glow: false)),
      ]),
    );
  }
}
