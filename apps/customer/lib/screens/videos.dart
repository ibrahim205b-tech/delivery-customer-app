import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wasel_core/wasel_core.dart';

import 'home.dart';

/// فيديوهات المطاعم: الزبون يقلّب لفوق ولتحت، والفيديو يشتغل وحده.
/// كتبويب بالشريط ([visible] يوقف الفيديو لما يطلع من التبويب)، أو كصفحة تنفتح من الرئيسية.
class VideosScreen extends StatefulWidget {
  const VideosScreen({super.key, this.visible = true, this.initial, this.initialIndex = 0});
  final bool visible;

  /// قائمة جاهزة (من الرئيسية). إذا null تنحمّل.
  final List<MerchantVideo>? initial;
  final int initialIndex;

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> with WidgetsBindingObserver {
  List<MerchantVideo>? _list;
  Object? _error;
  late final PageController _page = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _foreground = true;
  bool _muted = false;
  final _seen = <String>{};

  bool get _standalone => widget.initial != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _list = widget.initial;
    if (_list == null) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _page.dispose();
    super.dispose();
  }

  // التطبيق بالخلفية = نوقف الفيديو
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => setState(() => _foreground = s == AppLifecycleState.resumed);

  Future<void> _load() async {
    try {
      final l = await catalogApi.videoFeed();
      if (!mounted) return;
      setState(() {
        _list = l;
        _error = null;
        _index = 0;
      });
      if (_page.hasClients) _page.jumpToPage(0);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _viewed(MerchantVideo v) {
    if (_seen.add(v.id)) catalogApi.recordVideoView(v.id);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final playing = widget.visible && _foreground;
    Widget body;
    if (_error != null && list == null) {
      body = ErrorView(error: _error!, onRetry: _load);
    } else if (list == null) {
      body = const Center(child: CircularProgressIndicator(color: Colors.white54));
    } else if (list.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          SizedBox(height: MediaQuery.sizeOf(context).height * 0.25),
          const Icon(Icons.smart_display_outlined, size: 56, color: Colors.white54),
          const SizedBox(height: 12),
          Text('لسه ماكو فيديوهات', textAlign: TextAlign.center, style: WText.h2.copyWith(color: Colors.white)),
          const SizedBox(height: 6),
          Text('المطاعم راح تنشر فيديوهات أكلها هنا قريباً.', textAlign: TextAlign.center, style: WText.body.copyWith(color: Colors.white70)),
        ]),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        // السحب بالماوس هم (ويب/حاسبة)، مو بس باللمس
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus}),
          child: PageView.builder(
            controller: _page,
            scrollDirection: Axis.vertical,
            itemCount: list.length,
            onPageChanged: (i) {
              HapticFeedback.selectionClick();
              setState(() => _index = i);
            },
            itemBuilder: (context, i) {
              final v = list[i];
              // نحمّل الفيديو الحالي واللي بعده فقط
              final near = (i - _index).abs() <= 1;
              return _Reel(
                video: v,
                active: i == _index && playing,
                load: near,
                muted: _muted,
                onStarted: () => _viewed(v),
                onMute: () => setState(() => _muted = !_muted),
              );
            },
          ),
        ),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(child: body),
          // العنوان فوق
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            child: IgnorePointer(
              ignoring: !_standalone,
              child: Container(
                padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 8, 16, 18),
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80000000), Color(0x00000000)])),
                child: Row(children: [
                  if (_standalone)
                    IconButton(
                      tooltip: 'رجوع',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    )
                  else
                    const SizedBox(width: 8),
                  Text('من مطابخهم', style: WText.h2.copyWith(color: Colors.white)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Reel extends StatelessWidget {
  const _Reel({required this.video, required this.active, required this.load, required this.muted, required this.onStarted, required this.onMute});
  final MerchantVideo video;
  final bool active;
  final bool load;
  final bool muted;
  final VoidCallback onStarted;
  final VoidCallback onMute;

  @override
  Widget build(BuildContext context) {
    final m = video.merchant;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Stack(fit: StackFit.expand, children: [
      if (load) ReelPlayer(url: mediaApi.publicUrl(video.videoPath), active: active, muted: muted, onStarted: onStarted) else const ColoredBox(color: Colors.black),
      // تدرّج تحت حتى يبين النص
      const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.55, 1], colors: [Color(0x00000000), Color(0xCC000000)]),
          ),
        ),
      ),
      // كتم الصوت
      PositionedDirectional(
        end: 12,
        bottom: bottom + 150,
        child: Material(
          color: const Color(0x55000000),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: muted ? 'شغّل الصوت' : 'اكتم الصوت',
            onPressed: onMute,
            icon: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white),
          ),
        ),
      ),
      PositionedDirectional(
        start: 16,
        end: 72,
        bottom: bottom + 18,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (m != null)
            GestureDetector(
              onTap: () => openMerchant(context, m),
              child: Row(children: [
                MerchantLogo(name: m.name, url: m.logoUrl, size: 40),
                const SizedBox(width: 10),
                Flexible(child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.h3.copyWith(color: Colors.white))),
              ]),
            ),
          if (video.caption.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(video.caption, maxLines: 3, overflow: TextOverflow.ellipsis, style: WText.body.copyWith(color: Colors.white, height: 1.45)),
          ],
          if (m != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: WColors.lime, foregroundColor: WColors.ink, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 20)),
                onPressed: () => openMerchant(context, m),
                icon: const Icon(Icons.shopping_bag_outlined, size: 20),
                label: Text(m.isOpenNow ? 'اطلب من ${m.name}' : 'شوف المنيو', maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.bodyStrong.copyWith(color: WColors.ink)),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}
