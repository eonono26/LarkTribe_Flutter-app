import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'product_card.dart' show mediaUrl;

class StorySlide {
  final String image;
  final String title;
  final String subtitle;
  const StorySlide({required this.image, this.title = '', this.subtitle = ''});
}

class StoryData {
  final String title;
  final String cover;
  final List<StorySlide> slides;

  /// Called by the "Shop" button (the viewer is closed first).
  final VoidCallback onShop;

  const StoryData({
    required this.title,
    required this.cover,
    required this.slides,
    required this.onShop,
  });
}

/// Shopify-style row of circular story avatars. Tapping one opens a
/// full-screen viewer.
class StoryBar extends StatefulWidget {
  final List<StoryData> stories;
  const StoryBar({super.key, required this.stories});

  @override
  State<StoryBar> createState() => _StoryBarState();
}

class _StoryBarState extends State<StoryBar> {
  final Set<int> _seen = {};

  Future<void> _open(int index) async {
    HapticFeedback.selectionClick();
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, __, ___) => _StoryViewer(
        stories: widget.stories,
        start: index,
        onSeen: (i) => _seen.add(i),
      ),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: .96, end: 1.0).animate(a), child: child),
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final stories = widget.stories.where((s) => s.slides.isNotEmpty).toList();
    if (stories.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        itemCount: stories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final s = stories[i];
          final seen = _seen.contains(i);
          return GestureDetector(
            onTap: () => _open(i),
            child: SizedBox(
              width: 62,
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: seen ? AppColors.line : AppColors.gold,
                          width: 2),
                    ),
                    child: ClipOval(child: _cover(s.cover)),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.labelBadge(AppColors.ink)
                        .copyWith(fontSize: 10, letterSpacing: .4),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _cover(String url) {
    final u = mediaUrl(url);
    if (u.isEmpty) return const ColoredBox(color: AppColors.surfaceLow);
    return CachedNetworkImage(
      imageUrl: u,
      fit: BoxFit.cover,
      memCacheWidth: 160,
      fadeInDuration: const Duration(milliseconds: 100),
      placeholder: (_, __) => const ColoredBox(color: AppColors.surfaceLow),
      errorWidget: (_, __, ___) => const ColoredBox(color: AppColors.surfaceLow),
    );
  }
}

class _StoryViewer extends StatefulWidget {
  final List<StoryData> stories;
  final int start;
  final ValueChanged<int> onSeen;
  const _StoryViewer(
      {required this.stories, required this.start, required this.onSeen});

  @override
  State<_StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<_StoryViewer>
    with SingleTickerProviderStateMixin {
  static const _slideTime = Duration(seconds: 5);
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: _slideTime);
  late int _story = widget.start;
  int _slide = 0;
  double _dragY = 0;

  StoryData get _current => widget.stories[_story];

  @override
  void initState() {
    super.initState();
    _progress.addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });
    _play();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _play() {
    widget.onSeen(_story);
    _progress.forward(from: 0);
    _precacheNext();
  }

  void _precacheNext() {
    if (!mounted) return;
    final s = _current;
    if (_slide + 1 < s.slides.length) {
      final u = mediaUrl(s.slides[_slide + 1].image);
      if (u.isNotEmpty) {
        precacheImage(CachedNetworkImageProvider(u, maxWidth: 1080), context)
            .catchError((_) {});
      }
    }
  }

  void _next() {
    if (_slide + 1 < _current.slides.length) {
      setState(() => _slide++);
      _play();
    } else if (_story + 1 < widget.stories.length) {
      setState(() {
        _story++;
        _slide = 0;
      });
      _play();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _prev() {
    if (_slide > 0) {
      setState(() => _slide--);
      _play();
    } else if (_story > 0) {
      setState(() {
        _story--;
        _slide = 0;
      });
      _play();
    } else {
      _progress.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = _current;
    final slide = story.slides[_slide];
    final u = mediaUrl(slide.image);
    final dismiss = (_dragY / 300).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.black.withOpacity(1 - dismiss * .6),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) =>
            setState(() => _dragY = (_dragY + d.delta.dy).clamp(0.0, 600.0)),
        onVerticalDragEnd: (d) {
          if (_dragY > 120 || (d.primaryVelocity ?? 0) > 700) {
            Navigator.of(context).maybePop();
          } else {
            setState(() => _dragY = 0);
          }
        },
        onLongPressStart: (_) => _progress.stop(),
        onLongPressEnd: (_) => _progress.forward(),
        onTapUp: (d) {
          final w = MediaQuery.of(context).size.width;
          d.localPosition.dx < w * .33 ? _prev() : _next();
        },
        child: Transform.translate(
          offset: Offset(0, _dragY),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (u.isNotEmpty)
                CachedNetworkImage(
                  key: ValueKey(u),
                  imageUrl: u,
                  fit: BoxFit.cover,
                  memCacheWidth: 1080,
                  fadeInDuration: const Duration(milliseconds: 120),
                  placeholder: (_, __) => const ColoredBox(color: Colors.black),
                  errorWidget: (_, __, ___) =>
                      const ColoredBox(color: AppColors.stone900),
                )
              else
                const ColoredBox(color: AppColors.stone900),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, .22, .6, 1],
                    colors: [
                      Color(0x99000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0xCC000000),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < story.slides.length; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: i == _slide
                                      ? AnimatedBuilder(
                                          animation: _progress,
                                          builder: (_, __) => LinearProgressIndicator(
                                            value: _progress.value,
                                            minHeight: 2.5,
                                            color: Colors.white,
                                            backgroundColor: Colors.white30,
                                          ),
                                        )
                                      : LinearProgressIndicator(
                                          value: i < _slide ? 1 : 0,
                                          minHeight: 2.5,
                                          color: Colors.white,
                                          backgroundColor: Colors.white30,
                                        ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(story.title.toUpperCase(),
                              style: AppType.labelCaps(Colors.white)
                                  .copyWith(letterSpacing: 1.6)),
                          const Spacer(),
                          IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (slide.title.isNotEmpty)
                          Text(slide.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.headlineMd(Colors.white)),
                        if (slide.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(slide.subtitle,
                              style: AppType.bodyMd(Colors.white70)),
                        ],
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () {
                              final shop = story.onShop;
                              final nav = Navigator.of(context);
                              nav.pop();
                              shop();
                            },
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.ink,
                              shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.xs)),
                            ),
                            child: Text('SHOP ${story.title.toUpperCase()}',
                                style: AppType.labelCaps(AppColors.ink)),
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
      ),
    );
  }
}
