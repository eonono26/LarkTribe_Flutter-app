import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../screens/cart_screen.dart';
import '../screens/product_detail_screen.dart';
import '../services/api_service.dart';
import '../services/cart_provider.dart';
import '../theme/app_theme.dart';
import 'color_swatch.dart';
import 'common.dart';
import 'product_card.dart';

/// Warm the first few rail images so the rail is never blank on first paint.
void precacheRailImages(BuildContext context, List<ProductListItem> products,
    {int count = 4}) {
  for (final p in products.take(count)) {
    final u = mediaUrl(p.imageUrl);
    if (u.isEmpty) continue;
    precacheImage(CachedNetworkImageProvider(u, maxWidth: 600), context)
        .catchError((_) {});
  }
}

/// "The Rail" — a hanging-clothes rail from the store videos.
///
/// Swipe to slide pieces along the bar; the centred piece is large and its
/// neighbours recede (scale, tilt, fade). Tap a neighbour to bring it to the
/// centre, tap the centred piece to take it off the rail.
/// With [ring] = true the pieces sit on a circle that spins with a drag
/// (the kids' store variant).
class RailCarousel extends StatelessWidget {
  final List<ProductListItem> products;
  final double height;
  final bool ring;

  const RailCarousel({
    super.key,
    required this.products,
    this.height = 380,
    this.ring = false,
  });

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        child: ring
            ? _RingStage(products: products)
            : _RailStage(products: products),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Straight rail
// ---------------------------------------------------------------------------

class _RailStage extends StatefulWidget {
  final List<ProductListItem> products;
  const _RailStage({required this.products});

  @override
  State<_RailStage> createState() => _RailStageState();
}

class _RailStageState extends State<_RailStage> {
  late final PageController _controller =
      PageController(viewportFraction: .5, initialPage: 0);
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTap(int i) {
    if (i == _index) {
      showRackItemSheet(context, widget.products[i]);
    } else {
      _controller.animateToPage(i,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products;
    final current = products[_index.clamp(0, products.length - 1)];
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              // The rail bar itself.
              const Positioned(
                left: 0,
                right: 0,
                top: 22,
                child: SizedBox(
                  height: 6,
                  child: CustomPaint(painter: _BarPainter()),
                ),
              ),
              PageView.builder(
                controller: _controller,
                itemCount: products.length,
                physics: const BouncingScrollPhysics(),
                clipBehavior: Clip.none,
                onPageChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _index = i);
                },
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    double page = _index.toDouble();
                    if (_controller.hasClients &&
                        _controller.position.haveDimensions) {
                      page = _controller.page ?? page;
                    }
                    final d = (i - page).clamp(-2.0, 2.0);
                    final a = d.abs();
                    final scale = 1 - .26 * math.min(a, 1.4);
                    final m = Matrix4.identity()
                      ..setEntry(3, 2, .0014)
                      ..rotateY(-d * .42)
                      ..scale(scale, scale, 1);
                    return Opacity(
                      opacity: (1 - .38 * math.min(a, 1.6)).clamp(.25, 1.0),
                      child: Transform(
                        alignment: Alignment.topCenter,
                        transform: m,
                        child: child,
                      ),
                    );
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _onTap(i),
                    child: _Hanging(product: products[i]),
                  ),
                ),
              ),
            ],
          ),
        ),
        _RailCaption(product: current, count: products.length, index: _index),
      ],
    );
  }
}

class _RailCaption extends StatelessWidget {
  final ProductListItem product;
  final int count;
  final int index;
  const _RailCaption(
      {required this.product, required this.count, required this.index});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.headlineSm(AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(formatKES(product.price),
                      style: AppType.bodySm(AppColors.subtext)),
                ],
              ),
            ),
            Text('${(index + 1).toString().padLeft(2, '0')} / ${count.toString().padLeft(2, '0')}',
                style: AppType.labelBadge(AppColors.subtext)
                    .copyWith(letterSpacing: 1.4)),
          ],
        ),
      );
}

/// Hook + hanger + garment, hanging from the bar.
class _Hanging extends StatelessWidget {
  final ProductListItem product;
  const _Hanging({required this.product});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
        child: Column(
          children: [
            const SizedBox(height: 14),
            const SizedBox(
                height: 24, width: 44, child: CustomPaint(painter: _HangerPainter())),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                          color: Color(0x1A000000),
                          blurRadius: 18,
                          offset: Offset(0, 14)),
                    ],
                  ),
                  child: _RailImage(url: product.imageUrl),
                ),
              ),
            ),
          ],
        ),
      );
}

class _RailImage extends StatelessWidget {
  final String? url;
  const _RailImage({this.url});

  @override
  Widget build(BuildContext context) {
    final u = mediaUrl(url);
    if (u.isEmpty) return const ImageFallback();
    return CachedNetworkImage(
      imageUrl: u,
      fit: BoxFit.contain,
      memCacheWidth: 600,
      maxWidthDiskCache: 800,
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) => const ColoredBox(color: AppColors.surfaceLow),
      errorWidget: (_, __, ___) => const ImageFallback(),
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, 4), const Radius.circular(2));
    canvas.drawRRect(
        r.shift(const Offset(0, 3)), Paint()..color = const Color(0x22000000));
    canvas.drawRRect(r, Paint()..color = AppColors.stone800);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _HangerPainter extends CustomPainter {
  const _HangerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.stone800
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    // hook
    final hook = Path()
      ..moveTo(cx, size.height * .55)
      ..lineTo(cx, size.height * .3)
      ..quadraticBezierTo(cx, 0, cx + 5, 1)
      ..quadraticBezierTo(cx + 10, 3, cx + 7, 8);
    canvas.drawPath(hook, p);
    // shoulders
    final arms = Path()
      ..moveTo(cx - size.width * .48, size.height)
      ..lineTo(cx, size.height * .55)
      ..lineTo(cx + size.width * .48, size.height);
    canvas.drawPath(arms, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ---------------------------------------------------------------------------
// Ring (kids): pieces on a circle, spin with a horizontal drag
// ---------------------------------------------------------------------------

class _RingStage extends StatefulWidget {
  final List<ProductListItem> products;
  const _RingStage({required this.products});

  @override
  State<_RingStage> createState() => _RingStageState();
}

class _RingStageState extends State<_RingStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snap = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));
  double _angle = 0; // radians; item i sits at i*step - _angle
  double _from = 0;
  double _to = 0;
  int _front = 0;

  double get _step => 2 * math.pi / widget.products.length;

  @override
  void initState() {
    super.initState();
    _snap.addListener(() {
      final t = Curves.easeOutCubic.transform(_snap.value);
      setState(() => _angle = _from + (_to - _from) * t);
    });
  }

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _settle({double velocity = 0}) {
    final n = widget.products.length;
    final target = ((_angle + velocity * .12) / _step).round();
    _from = _angle;
    _to = target * _step;
    _snap.forward(from: 0);
    final f = ((target % n) + n) % n;
    if (f != _front) {
      HapticFeedback.selectionClick();
      setState(() => _front = f);
    }
  }

  void _focus(int i) {
    final n = widget.products.length;
    var delta = i - _front;
    if (delta > n / 2) delta -= n;
    if (delta < -n / 2) delta += n;
    _from = _angle;
    _to = _angle + delta * _step;
    _snap.forward(from: 0);
    HapticFeedback.selectionClick();
    setState(() => _front = i);
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products;
    final n = products.length;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight - 56;
      final radius = w * .34;
      final itemW = w * .42;

      final slots = List.generate(n, (i) {
        final theta = i * _step - _angle;
        final z = math.cos(theta); // 1 = front, -1 = back
        return _Slot(i, math.sin(theta) * radius, z);
      })..sort((a, b) => a.z.compareTo(b.z));

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _snap.stop(),
        onHorizontalDragUpdate: (d) =>
            setState(() => _angle -= d.delta.dx / radius * .9),
        onHorizontalDragEnd: (d) =>
            _settle(velocity: -(d.primaryVelocity ?? 0) / radius),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  for (final s in slots)
                    Positioned(
                      left: w / 2 + s.x - itemW / 2,
                      top: (1 - s.z) * 18,
                      width: itemW,
                      height: h,
                      child: Opacity(
                        opacity: (.35 + .65 * ((s.z + 1) / 2)).clamp(.0, 1.0),
                        child: Transform.scale(
                          scale: .58 + .42 * ((s.z + 1) / 2),
                          alignment: Alignment.topCenter,
                          child: GestureDetector(
                            onTap: () => s.i == _front
                                ? showRackItemSheet(context, products[s.i])
                                : _focus(s.i),
                            child: _RailImage(url: products[s.i].imageUrl),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _RailCaption(
                product: products[_front], count: n, index: _front),
          ],
        ),
      );
    });
  }
}

class _Slot {
  final int i;
  final double x;
  final double z;
  const _Slot(this.i, this.x, this.z);
}

// ---------------------------------------------------------------------------
// "Take it off the rail" sheet
// ---------------------------------------------------------------------------

Future<void> showRackItemSheet(BuildContext context, ProductListItem product) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => ChangeNotifierProvider<CartProvider>.value(
      value: context.read<CartProvider>(),
      child: _RackItemSheet(product: product),
    ),
  );
}

class _RackItemSheet extends StatefulWidget {
  final ProductListItem product;
  const _RackItemSheet({required this.product});

  @override
  State<_RackItemSheet> createState() => _RackItemSheetState();
}

class _RackItemSheetState extends State<_RackItemSheet> {
  ProductDetail? _detail;
  String? _color;
  String? _size;
  bool _back = false;
  bool _adding = false;
  bool _added = false;

  ProductListItem get _p => _detail ?? widget.product;

  @override
  void initState() {
    super.initState();
    final colors = widget.product.colors;
    if (colors.isNotEmpty) _color = colors.first;
    ApiService.instance.product(widget.product.slug).then((d) {
      if (!mounted) return;
      setState(() {
        _detail = d;
        if (_color == null && d.colors.isNotEmpty) _color = d.colors.first;
      });
    }).catchError((_) {});
  }

  List<ProductImage> get _gallery => _detail?.gallery ?? const [];

  bool _forColor(ProductImage i) =>
      _color == null ||
      i.color.isEmpty ||
      i.color.toLowerCase() == _color!.toLowerCase();

  String? get _frontUrl {
    final g = _gallery.where(_forColor).toList();
    for (final i in g) {
      if (i.view == 'front') return i.url;
    }
    final byColor = _color == null ? null : _p.colorImages[_color!];
    if (byColor != null && byColor.isNotEmpty) return byColor;
    if (g.isNotEmpty) return g.first.url;
    return widget.product.imageUrl;
  }

  String? get _backUrl {
    for (final i in _gallery.where(_forColor)) {
      if (i.view == 'back') return i.url;
    }
    return null;
  }

  List<String> get _sizes {
    final d = _detail;
    if (d == null) return const [];
    final out = <String>[];
    for (final v in d.variants) {
      if (v.size.isEmpty || out.contains(v.size)) continue;
      if (_color != null && v.color.isNotEmpty && v.color != _color) continue;
      out.add(v.size);
    }
    return out;
  }

  bool _sizeInStock(String size) => (_detail?.variants ?? const []).any((v) =>
      v.size == size &&
      (_color == null || v.color.isEmpty || v.color == _color) &&
      v.stock > 0);

  int? get _variantId {
    final d = _detail;
    if (d == null) return null;
    for (final v in d.variants) {
      final colorOk = _color == null || v.color.isEmpty || v.color == _color;
      final sizeOk = _size == null ? v.size.isEmpty : v.size == _size;
      if (colorOk && sizeOk) return v.id;
    }
    return _color == null ? null : d.colorVariantIds[_color!];
  }

  Future<void> _add() async {
    final needsSize = _sizes.isNotEmpty;
    if (needsSize && _size == null) {
      HapticFeedback.mediumImpact();
      toast(context, 'Choose a size');
      return;
    }
    setState(() => _adding = true);
    try {
      await context
          .read<CartProvider>()
          .addItem(widget.product.id, variantId: _variantId);
      HapticFeedback.lightImpact();
      if (mounted) setState(() => _added = true);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final front = _frontUrl;
    final back = _backUrl;
    final shown = _back ? (back ?? front) : front;
    final mirrored = _back && back == null;
    final sizes = _sizes;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .92,
      minChildSize: .5,
      maxChildSize: .96,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          // Garment with front/back turn-around
          AspectRatio(
            aspectRatio: 4 / 4.6,
            child: ColoredBox(
              color: AppColors.surfaceLow,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: _back ? math.pi : 0),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeInOutCubic,
                builder: (context, t, _) {
                  // Past 90° we are looking at the reverse side.
                  final showingBack = t > math.pi / 2;
                  final url = showingBack ? (back ?? front) : front;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, .001)
                      ..rotateY(t),
                    child: Transform(
                      alignment: Alignment.center,
                      // Un-mirror the reverse face; synthesise a back by
                      // flipping the front when no back photo exists.
                      transform: Matrix4.identity()
                        ..rotateY(showingBack ? math.pi : 0)
                        ..scale(showingBack && back == null ? -1.0 : 1.0, 1.0, 1.0),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: _RailImage(url: url ?? shown),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _pill('Front', !_back, () => setState(() => _back = false)),
              const SizedBox(width: 8),
              _pill('Back', _back, () => setState(() => _back = true)),
              if (mirrored) ...[
                const SizedBox(width: 8),
                Text('mirrored preview',
                    style: AppType.labelBadge(AppColors.subtext)),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Text(widget.product.name, style: AppType.headlineMd(AppColors.ink)),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(formatKES(widget.product.price),
                  style: AppType.bodyLg(AppColors.ink)
                      .copyWith(fontWeight: FontWeight.w600)),
              if (widget.product.compareAtPrice != null) ...[
                const SizedBox(width: 8),
                Text(formatKES(widget.product.compareAtPrice!),
                    style: AppType.bodySm(AppColors.subtext)
                        .copyWith(decoration: TextDecoration.lineThrough)),
              ],
            ],
          ),
          if (_p.colors.length > 1) ...[
            const SizedBox(height: 18),
            Text('COLOUR${_color == null ? '' : '  ·  ${_color!.toUpperCase()}'}',
                style: AppType.labelBadge(AppColors.subtext)
                    .copyWith(letterSpacing: 1.3)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                for (final c in _p.colors)
                  GestureDetector(
                    onTap: () => setState(() {
                      _color = c;
                      _size = null;
                      _added = false;
                    }),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: c == _color ? AppColors.ink : Colors.transparent,
                            width: 1.5),
                      ),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: colorFromName(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.line),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (_detail == null) ...[
            const SizedBox(height: 18),
            const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.ink,
                backgroundColor: AppColors.line),
          ],
          if (sizes.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('SELECT SIZE',
                style: AppType.labelBadge(AppColors.subtext)
                    .copyWith(letterSpacing: 1.3)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in sizes)
                  _sizeChip(s, selected: s == _size, enabled: _sizeInStock(s)),
              ],
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _adding ? null : (_added ? _viewBag : _add),
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: _added ? AppColors.success : AppColors.ink,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.stone400,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.xs)),
              ),
              child: _adding
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(
                      _added ? 'Added to bag ✓  ·  View bag' : 'Add to bag',
                      style: AppType.labelCaps(Colors.white)),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('← Back to the rail',
                    style: AppType.labelBadge(AppColors.ink)),
              ),
              TextButton(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(MaterialPageRoute(
                      builder: (_) =>
                          ProductDetailScreen(slug: widget.product.slug)));
                },
                child: Text('Full details',
                    style: AppType.labelBadge(AppColors.ink)
                        .copyWith(decoration: TextDecoration.underline)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _viewBag() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => const CartScreen()));
  }

  Widget _pill(String label, bool active, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: active ? AppColors.ink : Colors.white,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(color: active ? AppColors.ink : AppColors.line),
          ),
          child: Text(label,
              style: AppType.labelBadge(active ? Colors.white : AppColors.ink)),
        ),
      );

  Widget _sizeChip(String s, {required bool selected, required bool enabled}) =>
      GestureDetector(
        onTap: enabled
            ? () => setState(() {
                  _size = s;
                  _added = false;
                })
            : null,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : Colors.white,
            borderRadius: BorderRadius.circular(AppRadii.xs),
            border: Border.all(color: selected ? AppColors.ink : AppColors.line),
          ),
          child: Text(
            s,
            style: AppType.labelBadge(selected
                    ? Colors.white
                    : (enabled ? AppColors.ink : AppColors.stone400))
                .copyWith(
                    decoration:
                        enabled ? null : TextDecoration.lineThrough),
          ),
        ),
      );
}
