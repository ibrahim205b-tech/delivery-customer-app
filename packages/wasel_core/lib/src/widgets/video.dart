import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../services/errors.dart';
import '../theme/tokens.dart';
import 'basics.dart';

/// أكبر حجم فيديو نقبله (حد التخزين بـ Supabase 50MB).
const kMaxVideoBytes = 45 * 1024 * 1024;

/// يختار فيديو من المعرض أو الكاميرا. يرجّع null إذا ألغى أو الملف كبير.
Future<({Uint8List bytes, String ext})?> pickVideo(BuildContext context, {int maxSeconds = 60}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.video_library_outlined), title: const Text('من المعرض'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('صوّر هسه'), onTap: () => Navigator.pop(c, ImageSource.camera)),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (source == null) return null;
  try {
    final f = await ImagePicker().pickVideo(source: source, maxDuration: Duration(seconds: maxSeconds));
    if (f == null) return null;
    final size = await f.length();
    if (size > kMaxVideoBytes) {
      if (context.mounted) showError(context, 'الفيديو كبير (${(size / 1048576).toStringAsFixed(0)} ميغا). اختار فيديو أقصر أو أقل جودة، الحد 45 ميغا.');
      return null;
    }
    final name = f.name.toLowerCase();
    final ext = name.contains('.') ? name.split('.').last : 'mp4';
    return (bytes: await f.readAsBytes(), ext: const {'mp4', 'mov', 'webm', '3gp', 'm4v'}.contains(ext) ? (ext == 'm4v' ? 'mp4' : ext) : 'mp4');
  } catch (e) {
    if (context.mounted) showError(context, 'تعذّر فتح الفيديو: ${friendlyError(e)}');
    return null;
  }
}

/// مشغّل فيديو بملء المساحة: يشتغل لما [active]، يعيد نفسه، والضغطة توقف/تشغّل.
class ReelPlayer extends StatefulWidget {
  const ReelPlayer({super.key, required this.url, required this.active, this.onStarted, this.muted = false, this.fit = BoxFit.cover});
  final String url;
  final bool active;
  final bool muted;
  final BoxFit fit;

  /// أول مرة يبدي التشغيل (لعدّاد المشاهدات)
  final VoidCallback? onStarted;

  @override
  State<ReelPlayer> createState() => _ReelPlayerState();
}

class _ReelPlayerState extends State<ReelPlayer> {
  VideoPlayerController? _c;
  bool _failed = false;
  bool _pausedByUser = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _init();
  }

  Future<void> _init() async {
    if (_c != null) return;
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _c = c;
    try {
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(widget.muted ? 0 : 1);
      if (!mounted) return;
      setState(() {});
      _sync();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _sync() {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (widget.active && !_pausedByUser) {
      c.play();
      if (!_started) {
        _started = true;
        widget.onStarted?.call();
      }
    } else {
      c.pause();
    }
  }

  @override
  void didUpdateWidget(ReelPlayer old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _c?.dispose();
      _c = null;
      _failed = false;
      _started = false;
    }
    if (widget.active && _c == null) _init();
    if (!widget.active) _pausedByUser = false;
    if (old.muted != widget.muted) _c?.setVolume(widget.muted ? 0 : 1);
    _sync();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  void _toggle() {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    setState(() => _pausedByUser = !_pausedByUser);
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_failed) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 40),
            SizedBox(height: 8),
            Text('تعذّر تشغيل الفيديو', style: TextStyle(color: Colors.white70)),
          ]),
        ),
      );
    }
    if (c == null || !c.value.isInitialized) {
      return const ColoredBox(color: Colors.black, child: Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2.5)));
    }
    return Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: Colors.black),
      ClipRect(
        child: FittedBox(
          fit: widget.fit,
          child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
        ),
      ),
      // طبقة شفافة فوق الفيديو تستلم الضغطة (على الويب الفيديو عنصر HTML يبلع الضغطات)
      Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _toggle)),
      if (_pausedByUser)
        IgnorePointer(
            child: Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 48),
          ),
        )),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: VideoProgressIndicator(c,
            allowScrubbing: false, padding: EdgeInsets.zero, colors: VideoProgressColors(playedColor: WColors.lime, bufferedColor: Colors.white24, backgroundColor: Colors.white10)),
      ),
    ]);
  }
}
