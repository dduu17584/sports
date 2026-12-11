import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';

class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({
    super.key,
    required this.eventId,
    required this.animation,
    this.initialMatch,
    this.inSheet = false,
    this.embedded = false,
    this.fullscreen = false,
  });

  final int eventId;
  final bool animation;
  final SportMatch? initialMatch;
  final bool inSheet;
  final bool embedded;
  final bool fullscreen;

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  static const double _animationHeightScale = 2;

  late final WebViewController _controller;
  SportMatch? _match;
  int _progress = 0;
  String? _error;
  bool _playing = true;
  bool _muted = false;
  double _volume = 1;

  String get _title => widget.animation ? '动画直播' : '直播';

  @override
  void initState() {
    super.initState();
    _match = widget.initialMatch;
    if (widget.fullscreen) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(widget.embedded ? Colors.black : AppTheme.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _progress = 0;
                _error = null;
              });
            }
          },
          onPageFinished: (_) async {
            if (!mounted) return;
            setState(() => _progress = 100);
            await _fitAnimationViewport();
            await _initializeMediaPlayback();
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() {
              _error = error.description;
              _progress = 100;
            });
          },
          onNavigationRequest: (_) => NavigationDecision.navigate,
        ),
      );
    unawaited(_configureAndroidMediaPlayback());
    _resolveAndLoad();
  }

  @override
  void dispose() {
    if (widget.fullscreen) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    super.dispose();
  }

  Future<void> _fitAnimationViewport() async {
    if (!widget.animation) return;
    if (!widget.embedded) {
      try {
        await _controller.runJavaScript('''
          (() => {
            const fit = () => {
              const root = document.getElementById('ty-app') || document.body;
              if (!root) return;

              document.documentElement.style.overflow = 'hidden';
              document.body.style.margin = '0';
              document.body.style.overflow = 'visible';
              root.style.transformOrigin = 'top left';
              root.style.transform =
                'scaleY($_animationHeightScale)';
            };

            setTimeout(fit, 250);
            setTimeout(fit, 1200);
          })();
        ''');
      } catch (_) {
        // 上游页面脚本变化时保留原始高度，不影响动画继续播放。
      }
      return;
    }
    try {
      await _controller.runJavaScript(r'''
        (() => {
          const fit = () => {
            const doc = document.documentElement;
            const body = document.body;
            if (!body || !doc) return;
            body.style.margin = '0';
            body.style.padding = '0';
            body.style.overflow = 'hidden';
            body.style.background = '#000';
            doc.style.background = '#000';

            const width = Math.max(
              body.scrollWidth,
              body.offsetWidth,
              doc.scrollWidth,
              doc.offsetWidth,
              window.innerWidth
            );
            const height = Math.max(
              body.scrollHeight,
              body.offsetHeight,
              doc.scrollHeight,
              doc.offsetHeight,
              window.innerHeight
            );
            if (!width || !height) return;

            const scale = Math.max(
              window.innerWidth / width,
              window.innerHeight / height
            );
            if (!Number.isFinite(scale) || scale <= 0) return;
            body.style.transformOrigin = 'top left';
            body.style.transform = `scale(${scale})`;
          };

          setTimeout(fit, 250);
          setTimeout(fit, 1200);
        })();
      ''');
    } catch (_) {
      // 上游页面脚本变化时保持原始尺寸，不影响直播画面继续显示。
    }
  }

  Future<void> _configureAndroidMediaPlayback() async {
    final platform = _controller.platform;
    if (platform is! AndroidWebViewController) return;
    try {
      await platform.setMediaPlaybackRequiresUserGesture(false);
    } catch (_) {
      // 非 Android 或旧版 WebView 不支持该设置时仍由页面脚本控制播放。
    }
  }

  Future<void> _initializeMediaPlayback() async {
    for (final delay in const [
      Duration.zero,
      Duration(milliseconds: 600),
      Duration(milliseconds: 1800),
    ]) {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      if (!mounted) return;
      await _applyMediaState();
    }
  }

  Future<void> _applyMediaState() async {
    final shouldPlay = _playing ? 'true' : 'false';
    final isMuted = _muted ? 'true' : 'false';
    final volume = _volume.clamp(0.0, 1.0).toStringAsFixed(2);
    try {
      await _controller.runJavaScript('''
        (() => {
          const shouldPlay = $shouldPlay;
          const isMuted = $isMuted;
          const volume = $volume;

          const apply = (targetWindow) => {
            let videos = [];
            try {
              videos = Array.from(
                targetWindow.document.querySelectorAll('video')
              );
            } catch (_) {
              return;
            }

            videos.forEach((video) => {
              video.defaultMuted = isMuted;
              video.muted = isMuted || volume <= 0;
              video.volume = volume;
              video.setAttribute('playsinline', '');

              if (shouldPlay) {
                const pendingPlay = video.play();
                if (pendingPlay && pendingPlay.catch) {
                  pendingPlay.catch(() => {});
                }
              } else if (!video.paused) {
                video.pause();
              }
            });

            try {
              Array.from(targetWindow.document.querySelectorAll('iframe'))
                .forEach((frame) => {
                  if (frame.contentWindow && frame.contentDocument) {
                    apply(frame.contentWindow);
                  }
                });
            } catch (_) {
              // 跨域 iframe 不允许访问时，由其自身播放器保持当前状态。
            }
          };

          apply(window);
          return true;
        })();
      ''');
    } catch (_) {
      // 页面脚本尚未就绪时，下一次延迟初始化会继续尝试。
    }
  }

  Future<void> _togglePlayback() async {
    setState(() => _playing = !_playing);
    await _applyMediaState();
  }

  Future<void> _toggleMuted() async {
    setState(() => _muted = !_muted);
    await _applyMediaState();
  }

  Future<void> _changeVolume(double value) async {
    setState(() {
      _volume = value;
      _muted = value <= 0;
    });
    await _applyMediaState();
  }

  Future<void> _openFullscreen() async {
    if (widget.fullscreen) return;
    final wasPlaying = _playing;
    if (wasPlaying) {
      setState(() => _playing = false);
      await _applyMediaState();
    }
    if (!mounted) return;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => BroadcastScreen(
          eventId: widget.eventId,
          animation: widget.animation,
          initialMatch: _match ?? widget.initialMatch,
          fullscreen: true,
        ),
      ),
    );
    if (!mounted || !wasPlaying) return;
    setState(() => _playing = true);
    await _applyMediaState();
  }

  Future<void> _resolveAndLoad() async {
    var match = _match;
    if (match == null) {
      match = await ref
          .read(memberRepositoryProvider)
          .getMatchDetail(widget.eventId);
      if (!mounted) return;
      setState(() => _match = match);
    }
    final url = _urlOf(match);
    if (url.isEmpty) {
      setState(() => _error = '该赛事暂无${widget.animation ? '动画直播' : '直播'}地址');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) {
      setState(() => _error = '直播地址无效');
      return;
    }
    await _controller.loadRequest(uri);
  }

  String _urlOf(SportMatch? match) {
    if (match == null) return '';
    if (widget.animation) return match.animationUrl;
    return match.liveVideoUrl.isNotEmpty ? match.liveVideoUrl : match.referUrl;
  }

  Future<void> _reload() async {
    final currentUrl = await _controller.currentUrl();
    setState(() {
      _error = null;
      _progress = 0;
    });
    if (currentUrl != null && currentUrl.isNotEmpty) {
      await _controller.reload();
      return;
    }
    await _resolveAndLoad();
  }

  @override
  Widget build(BuildContext context) {
    final match = _match;
    final player = Column(
      children: [
        if (_progress < 100)
          LinearProgressIndicator(
            value: _progress <= 0 ? null : _progress / 100,
            minHeight: 2,
            color: AppTheme.brand,
            backgroundColor: AppTheme.surfaceHigh,
          ),
        if (!widget.embedded && !widget.fullscreen && match != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            color: AppTheme.surface,
            child: Text(
              '${match.leagueNameOrCompetition} · ${match.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: _error == null
              ? WebViewWidget(controller: _controller)
              : _BroadcastError(message: _error!, onRetry: _reload),
        ),
      ],
    );
    final playerWithControls = _withMediaControls(player);
    if (widget.embedded) {
      return ColoredBox(color: Colors.black, child: playerWithControls);
    }
    if (widget.fullscreen) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            playerWithControls,
            Positioned(
              top: 8,
              left: 8,
              child: SafeArea(
                child: Material(
                  color: Colors.black.withValues(alpha: 0.62),
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: const ValueKey('broadcast-fullscreen-close'),
                    tooltip: '退出全屏',
                    onPressed: () =>
                        Navigator.of(context, rootNavigator: true).pop(),
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (widget.inSheet) {
      return Material(
        color: AppTheme.background,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _title,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: '重新加载',
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(child: playerWithControls),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            tooltip: '重新加载',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: playerWithControls,
    );
  }

  Widget _withMediaControls(Widget player) {
    if (widget.animation) return player;
    return Stack(
      fit: StackFit.expand,
      children: [
        player,
        Positioned(
          left: 8,
          right: 8,
          bottom: 8,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Material(
              color: Colors.black.withValues(alpha: 0.7),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey('broadcast-play-pause'),
                      tooltip: _playing ? '暂停' : '继续播放',
                      onPressed: _togglePlayback,
                      color: Colors.white,
                      icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    ),
                    IconButton(
                      key: const ValueKey('broadcast-mute'),
                      tooltip: _muted ? '打开声音' : '静音',
                      onPressed: _toggleMuted,
                      color: Colors.white,
                      icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppTheme.brand,
                          inactiveTrackColor: Colors.white30,
                          thumbColor: Colors.white,
                          overlayColor: AppTheme.brand.withValues(alpha: 0.2),
                          trackHeight: 3,
                        ),
                        child: Slider(
                          key: const ValueKey('broadcast-volume'),
                          value: _muted ? 0 : _volume,
                          onChanged: _changeVolume,
                        ),
                      ),
                    ),
                    if (!widget.fullscreen)
                      IconButton(
                        key: const ValueKey('broadcast-fullscreen'),
                        tooltip: '全屏',
                        onPressed: _openFullscreen,
                        color: Colors.white,
                        icon: const Icon(Icons.fullscreen),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

extension on SportMatch {
  String get leagueNameOrCompetition =>
      competitionFullName.isEmpty ? competitionName : competitionFullName;
}

class _BroadcastError extends StatelessWidget {
  const _BroadcastError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.live_tv_outlined,
              size: 48,
              color: AppTheme.warning,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('重新加载'),
            ),
          ],
        ),
      ),
    );
  }
}
