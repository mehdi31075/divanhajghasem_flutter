import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:video_player/video_player.dart';
import 'theme.dart';
import 'web_image_view.dart';

/// Shared `customWidgetBuilder` for `HtmlWidget` across readers (announcements,
/// library articles, content pages, and HTML notes).
Widget? buildHtmlMediaWidget(BuildContext context, dom.Element element) {
  if (element.localName == 'video') {
    final src =
        element.attributes['src'] ??
        element.querySelector('source')?.attributes['src'];
    final uri = src == null ? null : Uri.tryParse(src);
    if (uri == null || !const ['http', 'https'].contains(uri.scheme)) {
      return null;
    }
    return InlineMediaVideo(key: ValueKey('video:$src'), url: uri);
  }
  if (element.localName == 'img') {
    final src = element.attributes['src'];
    final uri = src == null ? null : Uri.tryParse(src);
    if (uri == null || !const ['http', 'https'].contains(uri.scheme)) {
      return null;
    }
    return InlineMediaImage(
      key: ValueKey('img:$src'),
      url: uri,
      alt: element.attributes['alt'] ?? '',
    );
  }
  return null;
}

/// Formats a [Duration] into Persian-digit `mm:ss` or `hh:mm:ss`.
String formatMediaDuration(Duration duration) {
  final totalSeconds = duration.inSeconds.clamp(0, 359999);
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  final formatted = hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  return faDigits(formatted);
}

class InlineMediaImage extends StatefulWidget {
  const InlineMediaImage({
    super.key,
    required this.url,
    this.alt = '',
  });

  final Uri url;
  final String alt;

  @override
  State<InlineMediaImage> createState() => _InlineMediaImageState();
}

class _InlineMediaImageState extends State<InlineMediaImage> {
  int _retryKey = 0;

  void _openFullscreen() {
    Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (context, animation, _) => FadeTransition(
          opacity: animation,
          child: FullscreenImageViewer(
            url: widget.url,
            alt: widget.alt,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    Widget content;

    if (kIsWeb) {
      final webView = platformWebImage(
        url: widget.url,
        alt: widget.alt,
        fit: BoxFit.contain,
        borderRadius: radius,
      );
      if (webView != null) {
        content = ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 520, minHeight: 180),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: radius,
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.04),
                child: webView,
              ),
            ),
          ),
        );
      } else {
        content = _buildNetworkImage(radius);
      }
    } else {
      content = _buildNetworkImage(radius);
    }

    return SelectionContainer.disabled(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Semantics(
            button: true,
            label: widget.alt.isNotEmpty
                ? 'بزرگ‌نمایی تصویر: ${widget.alt}'
                : 'بزرگ‌نمایی تصویر',
            child: GestureDetector(
              key: ValueKey('inline-image-tap:${widget.url}'),
              behavior: HitTestBehavior.opaque,
              onTap: _openFullscreen,
              child: Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  content,
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.zoom_in_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'بزرگ‌نمایی',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNetworkImage(BorderRadius radius) {
    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        key: ValueKey('${widget.url}:$_retryKey'),
        widget.url.toString(),
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            height: 200,
            color: Colors.black12,
            alignment: Alignment.center,
            child: const CircularProgressIndicator(),
          );
        },
        errorBuilder: (context, error, stackTrace) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black12,
            borderRadius: radius,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تصویر در دسترس نیست.'),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(() => _retryKey++),
                icon: const Icon(Icons.refresh),
                label: const Text('تلاش دوباره'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FullscreenImageViewer extends StatefulWidget {
  const FullscreenImageViewer({
    super.key,
    required this.url,
    this.alt = '',
  });

  final Uri url;
  final String alt;

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _animController;
  Animation<Matrix4>? _matrixAnimation;
  bool _showOverlay = true;
  TapDownDetails? _doubleTapDetails;
  int _retryKey = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_matrixAnimation != null) {
          _transformController.value = _matrixAnimation!.value;
        }
      });
  }

  @override
  void dispose() {
    _animController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  double get _currentScale => _transformController.value.getMaxScaleOnAxis();

  void _animateToMatrix(Matrix4 target) {
    _matrixAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0);
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.2) {
      _animateToMatrix(Matrix4.identity());
      return;
    }
    final tapPos = _doubleTapDetails?.localPosition;
    const targetScale = 2.5;
    if (tapPos != null) {
      final dx = -tapPos.dx * (targetScale - 1);
      final dy = -tapPos.dy * (targetScale - 1);
      final target = Matrix4.identity()
        ..translateByDouble(dx, dy, 0, 1)
        ..scaleByDouble(targetScale, targetScale, 1, 1);
      _animateToMatrix(target);
    } else {
      _setZoomScale(targetScale);
    }
  }

  void _setZoomScale(double nextScale) {
    final clamped = nextScale.clamp(1.0, 5.0);
    if ((clamped - 1.0).abs() < 0.05) {
      _animateToMatrix(Matrix4.identity());
      return;
    }
    final size = MediaQuery.sizeOf(context);
    final center = Offset(size.width / 2, size.height / 2);
    final dx = -center.dx * (clamped - 1);
    final dy = -center.dy * (clamped - 1);
    final target = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(clamped, clamped, 1, 1);
    _animateToMatrix(target);
  }

  @override
  Widget build(BuildContext context) {
    Widget imageChild;
    if (kIsWeb) {
      final webView = platformWebImage(
        url: widget.url,
        alt: widget.alt,
        fit: BoxFit.contain,
      );
      imageChild = webView != null
          ? SizedBox.expand(child: webView)
          : _buildMobileImage();
    } else {
      imageChild = _buildMobileImage();
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => setState(() => _showOverlay = !_showOverlay),
            onDoubleTapDown: (details) => _doubleTapDetails = details,
            onDoubleTap: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _transformController,
              minScale: 1.0,
              maxScale: 5.0,
              clipBehavior: Clip.none,
              child: Center(child: imageChild),
            ),
          ),
          if (_showOverlay) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.72),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          key: const Key('fullscreen-image-close'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                          tooltip: 'بستن',
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.alt.isNotEmpty ? widget.alt : 'نمایش تصویر',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.72),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _OverlayIconButton(
                          icon: Icons.zoom_out_rounded,
                          tooltip: 'کوچک‌نمایی',
                          onPressed: () => _setZoomScale(_currentScale - 0.75),
                        ),
                        const SizedBox(width: 12),
                        _OverlayIconButton(
                          icon: Icons.fit_screen_rounded,
                          tooltip: 'اندازه اصلی',
                          onPressed: () => _setZoomScale(1.0),
                        ),
                        const SizedBox(width: 12),
                        _OverlayIconButton(
                          icon: Icons.zoom_in_rounded,
                          tooltip: 'بزرگ‌نمایی',
                          onPressed: () => _setZoomScale(_currentScale + 0.75),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileImage() {
    return Image.network(
      key: ValueKey('full:${widget.url}:$_retryKey'),
      widget.url.toString(),
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      },
      errorBuilder: (context, error, stackTrace) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, color: Colors.white70, size: 48),
          const SizedBox(height: 12),
          const Text(
            'تصویر در دسترس نیست.',
            style: TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
            ),
            onPressed: () => setState(() => _retryKey++),
            icon: const Icon(Icons.refresh),
            label: const Text('تلاش دوباره'),
          ),
        ],
      ),
    );
  }
}

class InlineMediaVideo extends StatefulWidget {
  const InlineMediaVideo({super.key, required this.url});

  final Uri url;

  @override
  State<InlineMediaVideo> createState() => _InlineMediaVideoState();
}

class _InlineMediaVideoState extends State<InlineMediaVideo> {
  VideoPlayerController? _controller;
  bool _initializing = true;
  bool _failed = false;
  bool _inFullscreen = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initController());
  }

  Future<void> _initController() async {
    final previous = _controller;
    _controller = null;
    if (previous != null) {
      unawaited(previous.dispose());
    }
    if (mounted) {
      setState(() {
        _initializing = true;
        _failed = false;
      });
    }
    try {
      final controller = VideoPlayerController.networkUrl(widget.url);
      _controller = controller;
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _initializing = false;
        _failed = controller.value.hasError;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _failed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _openFullscreen() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _inFullscreen) {
      return;
    }
    setState(() => _inFullscreen = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => FullscreenVideoViewer(controller: controller),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _inFullscreen = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return SelectionContainer.disabled(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fallbackWidth =
              (MediaQuery.sizeOf(context).width - 40).clamp(240.0, 720.0);
          final targetWidth =
              constraints.hasBoundedWidth && constraints.maxWidth > 200
                  ? constraints.maxWidth
                  : fallbackWidth;
          return SizedBox(
            width: targetWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ColoredBox(
                  color: Colors.black,
                  child: _initializing
                      ? const AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(color: Colors.white),
                                SizedBox(height: 12),
                                Text(
                                  'در حال بارگذاری ویدیو…',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : (_failed ||
                              controller == null ||
                              !controller.value.isInitialized)
                          ? AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.videocam_off_outlined,
                                      color: Colors.white70,
                                      size: 36,
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'این ویدیو در دسترس نیست.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: _initController,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('تلاش دوباره'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _inFullscreen
                              ? const AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: ColoredBox(color: Colors.black),
                                )
                              : _VideoPlayerSurface(
                                  controller: controller,
                                  isFullscreen: false,
                                  onToggleFullscreen: _openFullscreen,
                                ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class FullscreenVideoViewer extends StatelessWidget {
  const FullscreenVideoViewer({
    super.key,
    required this.controller,
  });

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: _VideoPlayerSurface(
                controller: controller,
                isFullscreen: true,
                onToggleFullscreen: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                key: const Key('fullscreen-video-close'),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                tooltip: 'بستن',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoPlayerSurface extends StatefulWidget {
  const _VideoPlayerSurface({
    required this.controller,
    required this.isFullscreen,
    required this.onToggleFullscreen,
  });

  final VideoPlayerController controller;
  final bool isFullscreen;
  final VoidCallback onToggleFullscreen;

  @override
  State<_VideoPlayerSurface> createState() => _VideoPlayerSurfaceState();
}

class _VideoPlayerSurfaceState extends State<_VideoPlayerSurface> {
  bool _showControls = true;
  bool _dragging = false;
  double _dragPositionMs = 0;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _scheduleHideIfPlaying();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleHideIfPlaying() {
    _hideTimer?.cancel();
    if (widget.controller.value.isPlaying && !_dragging) {
      _hideTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && widget.controller.value.isPlaying && !_dragging) {
          setState(() => _showControls = false);
        }
      });
    }
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _scheduleHideIfPlaying();
    } else {
      _hideTimer?.cancel();
    }
  }

  Future<void> _togglePlayPause() async {
    final value = widget.controller.value;
    if (value.isPlaying) {
      await widget.controller.pause();
      _hideTimer?.cancel();
      if (mounted) setState(() => _showControls = true);
    } else {
      if (value.duration > Duration.zero &&
          value.position >= value.duration - const Duration(milliseconds: 300)) {
        await widget.controller.seekTo(Duration.zero);
      }
      await widget.controller.play();
      _scheduleHideIfPlaying();
    }
  }

  Future<void> _seekRelative(Duration delta) async {
    final value = widget.controller.value;
    final duration = value.duration;
    if (duration <= Duration.zero) return;
    final targetMs = (value.position.inMilliseconds + delta.inMilliseconds)
        .clamp(0, duration.inMilliseconds);
    await widget.controller.seekTo(Duration(milliseconds: targetMs));
    _scheduleHideIfPlaying();
  }

  Future<void> _toggleMute() async {
    final muted = widget.controller.value.volume == 0;
    await widget.controller.setVolume(muted ? 1.0 : 0.0);
    _scheduleHideIfPlaying();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        final rawAspect = value.aspectRatio;
        final aspectRatio =
            (rawAspect.isFinite && rawAspect > 0) ? rawAspect.clamp(0.5, 2.5) : 16 / 9;
        final durationMs = value.duration.inMilliseconds.toDouble();
        final positionMs = _dragging
            ? _dragPositionMs
            : value.position.inMilliseconds
                .toDouble()
                .clamp(0.0, durationMs > 0 ? durationMs : 1.0);
        final sliderMax = durationMs > 0 ? durationMs : 1.0;
        final isMuted = value.volume == 0;

        return AspectRatio(
          aspectRatio: aspectRatio,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleControls,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio:
                        (rawAspect.isFinite && rawAspect > 0) ? rawAspect : 16 / 9,
                    child: VideoPlayer(widget.controller),
                  ),
                ),
                if (value.isBuffering)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                AnimatedOpacity(
                  opacity: _showControls || !value.isPlaying ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: IgnorePointer(
                    ignoring: !_showControls && value.isPlaying,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.35),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.78),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _OverlayIconButton(
                                  icon: Icons.replay_10_rounded,
                                  tooltip: '۱۰ ثانیه عقب',
                                  size: 28,
                                  onPressed: () => _seekRelative(
                                    const Duration(seconds: -10),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Material(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  shape: const CircleBorder(),
                                  child: IconButton(
                                    key: const Key('video-play-pause'),
                                    tooltip: value.isPlaying
                                        ? 'مکث ویدیو'
                                        : 'پخش ویدیو',
                                    iconSize: 40,
                                    padding: const EdgeInsets.all(14),
                                    color: Colors.white,
                                    onPressed: _togglePlayPause,
                                    icon: Icon(
                                      value.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                _OverlayIconButton(
                                  icon: Icons.forward_10_rounded,
                                  tooltip: '۱۰ ثانیه جلو',
                                  size: 28,
                                  onPressed: () => _seekRelative(
                                    const Duration(seconds: 10),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 4,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 4,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 7,
                                      ),
                                      overlayShape:
                                          const RoundSliderOverlayShape(
                                        overlayRadius: 16,
                                      ),
                                      activeTrackColor: Colors.white,
                                      inactiveTrackColor: Colors.white30,
                                      thumbColor: Colors.white,
                                    ),
                                    child: Slider(
                                      value: positionMs.clamp(0.0, sliderMax),
                                      min: 0.0,
                                      max: sliderMax,
                                      onChangeStart: (v) {
                                        _hideTimer?.cancel();
                                        setState(() {
                                          _dragging = true;
                                          _dragPositionMs = v;
                                        });
                                      },
                                      onChanged: (v) {
                                        setState(() => _dragPositionMs = v);
                                      },
                                      onChangeEnd: (v) async {
                                        await widget.controller.seekTo(
                                          Duration(milliseconds: v.round()),
                                        );
                                        if (mounted) {
                                          setState(() => _dragging = false);
                                          _scheduleHideIfPlaying();
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        '${formatMediaDuration(Duration(milliseconds: positionMs.round()))} / ${formatMediaDuration(value.duration)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: isMuted ? 'وصل صدا' : 'بی‌صدا',
                                        onPressed: _toggleMute,
                                        icon: Icon(
                                          isMuted
                                              ? Icons.volume_off_rounded
                                              : Icons.volume_up_rounded,
                                          color: Colors.white,
                                          size: 22,
                                        ),
                                      ),
                                      IconButton(
                                        key: const Key('video-fullscreen-toggle'),
                                        visualDensity: VisualDensity.compact,
                                        tooltip: widget.isFullscreen
                                            ? 'خروج از تمام‌صفحه'
                                            : 'تمام‌صفحه',
                                        onPressed: widget.onToggleFullscreen,
                                        icon: Icon(
                                          widget.isFullscreen
                                              ? Icons.fullscreen_exit_rounded
                                              : Icons.fullscreen_rounded,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 24,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        iconSize: size,
        color: Colors.white,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}
