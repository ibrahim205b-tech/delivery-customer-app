import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:wasel_core/wasel_core.dart';

/// فيديوهات المحل: صاحب المطعم ينشر فيديوهات قصيرة لأكله، وتظهر للزبائن بتبويب «فيديوهات».
class VideosTab extends StatefulWidget {
  const VideosTab({super.key, required this.merchant});
  final Merchant merchant;
  @override
  State<VideosTab> createState() => _VideosTabState();
}

class _VideosTabState extends State<VideosTab> {
  late Future<(List<MerchantVideo>, List<Product>)> _data = _load();

  Future<(List<MerchantVideo>, List<Product>)> _load() async {
    final r = await Future.wait([merchantApi.myVideos(widget.merchant.id), catalogApi.products(widget.merchant.id)]);
    return (r[0] as List<MerchantVideo>, r[1] as List<Product>);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f.then((_) {}, onError: (_) {});
  }

  Future<void> _new(List<Product> products) async {
    final v = await pickVideo(context);
    if (v == null || !mounted) return;
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => _PublishScreen(merchant: widget.merchant, products: products, bytes: v.bytes, ext: v.ext)));
    if (ok == true) _reload();
  }

  Future<void> _edit(MerchantVideo v, List<Product> products) async {
    final res = await showModalBottomSheet<(String, String?)>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _EditSheet(video: v, products: products),
    );
    if (res == null || !mounted) return;
    if (await runAction(context, () => merchantApi.updateVideo(v.id, caption: res.$1, productId: res.$2), success: 'تم الحفظ')) _reload();
  }

  Future<void> _delete(MerchantVideo v) async {
    if (!await confirmDialog(context, title: 'تحذف الفيديو؟', message: 'راح ينحذف من التطبيق ومن الزبائن.', confirm: 'حذف', danger: true)) return;
    if (!mounted) return;
    if (await runAction(context, () => merchantApi.deleteVideo(v.id), success: 'انحذف الفيديو')) _reload();
  }

  void _preview(MerchantVideo v) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('معاينة')),
            body: ReelPlayer(url: mediaApi.publicUrl(v.videoPath), active: true, fit: BoxFit.contain),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _data,
        builder: (context, s) {
          if (s.hasError) return ErrorView(error: s.error!, onRetry: _reload);
          if (!s.hasData) return const SkeletonList();
          final (videos, products) = s.data!;
          final pending = widget.merchant.status != MerchantStatus.approved;
          return Scaffold(
            floatingActionButton: FloatingActionButton.extended(
              backgroundColor: WColors.blue,
              foregroundColor: WColors.white,
              onPressed: () => _new(products),
              icon: const Icon(Icons.video_call_outlined),
              label: const Text('انشر فيديو'),
            ),
            body: RefreshIndicator(
              onRefresh: _reload,
              child: ListView(padding: const EdgeInsets.fromLTRB(WSpace.page, 8, WSpace.page, 100), children: [
                WCard(
                  child: Row(children: [
                    Icon(Icons.smart_display_outlined, color: WColors.link, size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        pending
                            ? 'فيديوهاتك راح تظهر للزبائن بعد ما الإدارة تعتمد محلك.'
                            : 'صوّر أكلك وانشره هنا. يظهر للزبائن بتبويب «فيديوهات»، ومنه يدخلون لمحلك ويطلبون. أقصى طول دقيقة.',
                        style: WText.small,
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (videos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: EmptyView(icon: Icons.video_library_outlined, title: 'ما نشرت فيديوهات بعد', message: 'اضغط «انشر فيديو» واختار فيديو من معرض تلفونك أو صوّر هسه.'),
                  )
                else
                  for (final v in videos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: WCard(
                        onTap: () => _preview(v),
                        child: Row(children: [
                          Container(
                            width: 56,
                            height: 76,
                            decoration: BoxDecoration(color: WColors.ink, borderRadius: BorderRadius.circular(12)),
                            child: Icon(Icons.play_arrow_rounded, color: WColors.lime, size: 32),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(v.caption.isEmpty ? 'بدون وصف' : v.caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: WText.bodyStrong),
                              const SizedBox(height: 4),
                              Text('${v.viewCount} مشاهدة · ${relativeAr(v.createdAt)}', style: WText.caption),
                              if (v.productId != null) ...[
                                const SizedBox(height: 2),
                                Text('مرتبط بـ ${products.where((p) => p.id == v.productId).firstOrNull?.name ?? 'منتج'}', style: WText.caption.copyWith(color: WColors.link)),
                              ],
                              if (v.isHidden) ...[
                                const SizedBox(height: 6),
                                const StatusPill('مخفي من الإدارة', tone: PillTone.danger),
                              ],
                            ]),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'خيارات',
                            onSelected: (a) => a == 'edit' ? _edit(v, products) : _delete(v),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('تعديل الوصف')),
                              PopupMenuItem(value: 'delete', child: Text('حذف')),
                            ],
                          ),
                        ]),
                      ),
                    ),
              ]),
            ),
          );
        },
      );
}

/// شاشة النشر: وصف + منتج مرتبط (اختياري) ثم رفع
class _PublishScreen extends StatefulWidget {
  const _PublishScreen({required this.merchant, required this.products, required this.bytes, required this.ext});
  final Merchant merchant;
  final List<Product> products;
  final Uint8List bytes;
  final String ext;
  @override
  State<_PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<_PublishScreen> {
  final _caption = TextEditingController();
  String? _product;
  bool _busy = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    setState(() => _busy = true);
    try {
      final path = await mediaApi.uploadVideo('merchants/${widget.merchant.id}/videos', widget.bytes, ext: widget.ext);
      await merchantApi.addVideo(widget.merchant.id, path, caption: _caption.text.trim(), productId: _product);
      if (!mounted) return;
      showSuccess(context, 'انتشر الفيديو');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(title: const Text('فيديو جديد')),
          body: ListView(padding: const EdgeInsets.all(WSpace.page), children: [
            WCard(
              child: Row(children: [
                Icon(Icons.movie_outlined, color: WColors.link),
                const SizedBox(width: 10),
                Expanded(child: Text('الفيديو جاهز · ${(widget.bytes.length / 1048576).toStringAsFixed(1)} ميغا', style: WText.bodyStrong)),
              ]),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _caption,
              maxLength: 300,
              maxLines: 3,
              minLines: 2,
              decoration: const InputDecoration(labelText: 'وصف قصير', hintText: 'مثلاً: تكة لحم على الفحم، طازة كل يوم'),
            ),
            if (widget.products.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: _product,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'المنتج اللي بالفيديو (اختياري)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('بدون')),
                  for (final p in widget.products) DropdownMenuItem<String?>(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _product = v),
              ),
            ],
            const SizedBox(height: 24),
            WButton(_busy ? 'جاري الرفع…' : 'انشر', icon: Icons.upload_rounded, loading: _busy, onPressed: _busy ? null : _publish),
            if (_busy) ...[
              const SizedBox(height: 12),
              Text('لا تسكّر الصفحة لحد ما يخلص الرفع.', textAlign: TextAlign.center, style: WText.caption),
            ],
          ]),
        ),
      );
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.video, required this.products});
  final MerchantVideo video;
  final List<Product> products;
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _caption = TextEditingController(text: widget.video.caption);
  late String? _product = widget.products.any((p) => p.id == widget.video.productId) ? widget.video.productId : null;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(WSpace.page, 20, WSpace.page, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('تعديل الفيديو', style: WText.h2),
          const SizedBox(height: 14),
          TextField(controller: _caption, maxLength: 300, maxLines: 3, minLines: 2, decoration: const InputDecoration(labelText: 'وصف قصير')),
          if (widget.products.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: _product,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'المنتج اللي بالفيديو (اختياري)'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('بدون')),
                for (final p in widget.products) DropdownMenuItem<String?>(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _product = v),
            ),
          ],
          const SizedBox(height: 16),
          WButton('حفظ', onPressed: () => Navigator.pop(context, (_caption.text.trim(), _product))),
        ]),
      );
}
