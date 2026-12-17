// Phone versions of the website's interactive shopping sections: stage
// carousels (spotlight, floating arc, try-on), swipe-to-shop and the hanging rail.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../screens/product_detail_screen.dart';
import '../services/api_service.dart';
import '../services/cart_provider.dart';
import '../theme/app_theme.dart';
import 'product_card.dart';

// ---------------------------------------------------------------------------
// Background removal
// ---------------------------------------------------------------------------

final Map<String, Future<ui.Image?>> _cutouts = <String, Future<ui.Image?>>{};

/// Floods the plain studio backdrop away from the edges and crops to the
/// garment. Returns null when the photo is not on a light, plain backdrop.
Future<ui.Image?> _cutOut(String url) async {
  final res = await http.get(Uri.parse(url));
  if (res.statusCode != 200) return null;
  final codec = await ui.instantiateImageCodec(res.bodyBytes, targetWidth: 500);
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (data == null) return null;
  final w = image.width;
  final h = image.height;
  final px = Uint8List.fromList(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));

  final corners = [0, w - 1, (h - 1) * w, h * w - 1].map((i) => i * 4).toList();
  final bg = [0, 1, 2].map((c) {
    final values = corners.map((i) => px[i + c]).toList()..sort();
    return values[2];
  }).toList();
  bool near(int i, int t) =>
      (px[i] - bg[0]).abs() <= t && (px[i + 1] - bg[1]).abs() <= t && (px[i + 2] - bg[2]).abs() <= t;
  if (bg.any((v) => v < 200) || corners.where((i) => near(i, 18)).length < 3) return null;

  final seen = Uint8List(w * h);
  final stack = <int>[];
  void push(int p) {
    if (seen[p] == 0 && near(p * 4, 14)) {
      seen[p] = 1;
      stack.add(p);
    }
  }

  for (var x = 0; x < w; x++) {
    push(x);
    push((h - 1) * w + x);
  }
  for (var y = 0; y < h; y++) {
    push(y * w);
    push(y * w + w - 1);
  }
  while (stack.isNotEmpty) {
    final p = stack.removeLast();
    final x = p % w;
    if (x > 0) push(p - 1);
    if (x < w - 1) push(p + 1);
    if (p >= w) push(p - w);
    if (p < w * (h - 1)) push(p + w);
  }
  // Cleared only after the flood, so cleared pixels never change what counts as backdrop.
  var x0 = w, y0 = h, x1 = 0, y1 = 0, solid = 0;
  for (var p = 0; p < w * h; p++) {
    if (seen[p] == 1) {
      px.fillRange(p * 4, p * 4 + 4, 0);
      continue;
    }
    solid++;
    final x = p % w;
    final y = p ~/ w;
    if (x < x0) x0 = x;
    if (x > x1) x1 = x;
    if (y < y0) y0 = y;
    if (y > y1) y1 = y;
  }
  if (solid < w * h * 0.04 || solid < (x1 - x0 + 1) * (y1 - y0 + 1) * 0.25) return null;

  final cw = x1 - x0 + 1;
  final ch = y1 - y0 + 1;
  final out = Uint8List(cw * ch * 4);
  for (var y = 0; y < ch; y++) {
    out.setRange(y * cw * 4, (y + 1) * cw * 4, px, ((y + y0) * w + x0) * 4);
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(out, cw, ch, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

/// A product photo with its backdrop removed; the plain photo until then.
class CutoutImage extends StatelessWidget {
  final String? url;
  final Alignment alignment;

  const CutoutImage(this.url, {super.key, this.alignment = Alignment.center});

  @override
  Widget build(BuildContext context) {
    final src = mediaUrl(url);
    if (src.isEmpty) return const SizedBox.shrink();
    final job = _cutouts.putIfAbsent(src, () => _cutOut(src).catchError((Object _) => null));
    return FutureBuilder<ui.Image?>(
      future: job,
      builder: (context, snap) {
        final image = snap.data;
        if (image == null) return NetImage(url, fit: BoxFit.contain);
        return SizedBox.expand(
          child: RawImage(image: image, fit: BoxFit.contain, alignment: alignment),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Buying
// ---------------------------------------------------------------------------

/// Colour and size picker with "Add to bag", used under every section.
class _BuyPanel extends StatefulWidget {
  final ProductListItem product;

  const _BuyPanel({super.key, required this.product});

  @override
  State<_BuyPanel> createState() => _BuyPanelState();
}

class _BuyPanelState extends State<_BuyPanel> {
  ProductDetail? _detail;
  String? _color;
  String? _size;
  String? _error;
  bool _busy = false;
  bool _added = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = await ApiService.instance.product(widget.product.slug);
      if (!mounted) return;
      final stocked = detail.variants.where((v) => v.inStock).toList();
      setState(() {
        _detail = detail;
        _error = null;
        _color = stocked.isNotEmpty ? stocked.first.color : null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load sizes. Tap to retry.");
    }
  }

  Future<void> _add() async {
    final detail = _detail;
    if (detail == null) {
      await _load();
      return;
    }
    final matches = detail.variants.where((v) => _color == null || v.color == _color).toList();
    final needsSize = matches.any((v) => v.size.isNotEmpty);
    if (needsSize && _size == null) {
      setState(() => _error = 'Pick a size first.');
      return;
    }
    final variant = matches.where((v) => v.inStock && (!needsSize || v.size == _size)).toList();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<CartProvider>().addItem(widget.product.id, variantId: variant.isEmpty ? null : variant.first.id);
      if (mounted) setState(() => _added = true);
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't add this to your bag. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _chip(String label, bool selected, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : Colors.white,
            border: Border.all(color: Colors.black26),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppType.labelBadge(selected ? Colors.white : (onTap == null ? Colors.black26 : AppColors.ink)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final variants = _detail?.variants ?? const <ProductVariant>[];
    final colors = variants.map((v) => v.color).where((c) => c.isNotEmpty).toSet().toList();
    final sizes = variants.where((v) => (_color == null || v.color == _color) && v.size.isNotEmpty).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (colors.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
              for (final c in colors)
                _chip(c, c == _color, () => setState(() {
                      _color = c;
                      _size = null;
                      _added = false;
                    })),
            ]),
          ),
        if (sizes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
              for (final v in sizes)
                _chip(
                  v.size,
                  v.size == _size,
                  v.inStock
                      ? () => setState(() {
                            _size = v.size;
                            _error = null;
                            _added = false;
                          })
                      : null,
                ),
            ]),
          ),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _busy ? null : _add,
            style: ElevatedButton.styleFrom(
              backgroundColor: _added ? const Color(0xFF2F6B4A) : AppColors.ink,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              elevation: 0,
            ),
            child: Text(_busy ? 'ADDING…' : (_added ? 'ADDED TO BAG ✓' : 'ADD TO BAG')),
          ),
        ),
        if (_error != null)
          TextButton(
            onPressed: _detail == null ? _load : null,
            child: Text(_error!, style: AppType.bodySm(const Color(0xFF8C1D2C))),
          ),
      ],
    );
  }
}

void _open(BuildContext context, ProductListItem product) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(slug: product.slug)),
  );
}

Widget _title(ProductListItem product) => Column(children: [
      Text(
        product.name,
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: AppType.headlineLgMobile(AppColors.ink).copyWith(fontSize: 22),
      ),
      const SizedBox(height: 3),
      Text(formatKES(product.price), style: AppType.bodyMd(AppColors.ink)),
      const SizedBox(height: 10),
    ]);

// ---------------------------------------------------------------------------
// Stage carousels
// ---------------------------------------------------------------------------

enum StageStyle { spotlight, arc, tryOn }

class StageSection extends StatefulWidget {
  final List<ProductListItem> products;
  final StageStyle style;

  const StageSection({super.key, required this.products, required this.style});

  @override
  State<StageSection> createState() => _StageSectionState();
}

class _StageSectionState extends State<StageSection> {
  late final PageController _pages = PageController(
    viewportFraction: widget.style == StageStyle.spotlight ? .82 : .62,
  );
  int _active = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int d) => _pages.animateToPage(
        (_active + d).clamp(0, widget.products.length - 1).toInt(),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );

  @override
  Widget build(BuildContext context) {
    final items = widget.products;
    final active = _active.clamp(0, items.length - 1).toInt();
    final p = items[active];
    final colors = switch (widget.style) {
      StageStyle.spotlight => const [Color(0xFFF6EFE2), Color(0xFFD6C7AD)],
      StageStyle.arc => const [Colors.white, Colors.white],
      StageStyle.tryOn => const [Color(0xFFF0C48A), Color(0xFF8A5426)],
    };
    final height = (MediaQuery.sizeOf(context).width * .95).clamp(300.0, 420.0).toDouble();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
      ),
      padding: const EdgeInsets.only(top: 18),
      child: Column(children: [
        SizedBox(
          height: height,
          child: Stack(children: [
            if (widget.style == StageStyle.spotlight)
              Positioned(
                left: 60,
                right: 60,
                bottom: 6,
                height: 46,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.all(Radius.elliptical(180, 23)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(.18), blurRadius: 20, offset: const Offset(0, 12))],
                  ),
                ),
              ),
            PageView.builder(
              controller: _pages,
              itemCount: items.length,
              onPageChanged: (i) => setState(() => _active = i),
              itemBuilder: (context, i) => AnimatedBuilder(
                animation: _pages,
                child: GestureDetector(
                  onTap: () => _open(context, items[i]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 30),
                    child: CutoutImage(items[i].imageUrl),
                  ),
                ),
                builder: (context, child) {
                  final page = _pages.hasClients && _pages.position.haveDimensions
                      ? (_pages.page ?? active.toDouble())
                      : active.toDouble();
                  final delta = (i - page).clamp(-2.0, 2.0).toDouble();
                  final far = delta.abs();
                  final arc = widget.style == StageStyle.arc;
                  return Opacity(
                    opacity: (1 - far * .45).clamp(.2, 1.0).toDouble(),
                    child: Transform.translate(
                      offset: Offset(0, arc ? -delta * 70 : far * 18),
                      child: Transform.rotate(
                        angle: arc ? -.12 + delta * .1 : 0,
                        child: Transform.scale(scale: (1 - far * .28).clamp(.45, 1.0).toDouble(), child: child),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(left: 8, top: height / 2 - 24, child: _arrow(Icons.chevron_left, active > 0 ? () => _go(-1) : null)),
            Positioned(
              right: 8,
              top: height / 2 - 24,
              child: _arrow(Icons.chevron_right, active < items.length - 1 ? () => _go(1) : null),
            ),
          ]),
        ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(14),
          color: Colors.white.withOpacity(.88),
          child: Column(children: [_title(p), _BuyPanel(key: ValueKey(p.id), product: p)]),
        ),
      ]),
    );
  }

  Widget _arrow(IconData icon, VoidCallback? onTap) => IconButton(
        onPressed: onTap,
        style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(.85)),
        icon: Icon(icon),
      );
}

// ---------------------------------------------------------------------------
// Swipe to shop
// ---------------------------------------------------------------------------

class SwipeToShop extends StatefulWidget {
  final List<ProductListItem> products;

  const SwipeToShop({super.key, required this.products});

  @override
  State<SwipeToShop> createState() => _SwipeToShopState();
}

class _SwipeToShopState extends State<SwipeToShop> {
  final PageController _pages = PageController(viewportFraction: .7);
  int _active = 0;
  bool _choosing = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.products;
    final active = _active.clamp(0, items.length - 1).toInt();
    final p = items[active];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(children: [
        SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () {
                if (_pages.hasClients) {
                  _pages.animateToPage(i, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
                }
                setState(() {
                  _active = i;
                  _choosing = false;
                });
              },
              child: Container(
                width: 54,
                height: 54,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFF1EFEA),
                  border: Border.all(color: i == active ? Colors.black : Colors.transparent, width: 2),
                ),
                child: CutoutImage(items[i].imageUrl),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, color: Colors.black26),
        SizedBox(
          height: 300,
          // The rail stays mounted while choosing, so "Back" returns to the same piece.
          child: IndexedStack(
            index: _choosing ? 1 : 0,
            children: [
              PageView.builder(
                  controller: _pages,
                  itemCount: items.length,
                  onPageChanged: (i) => setState(() => _active = i),
                  itemBuilder: (context, i) => AnimatedScale(
                    scale: i == active ? 1 : .86,
                    duration: const Duration(milliseconds: 250),
                    child: AnimatedOpacity(
                      opacity: i == active ? 1 : .45,
                      duration: const Duration(milliseconds: 250),
                      child: GestureDetector(
                        onTap: () => _open(context, items[i]),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                          child: CutoutImage(items[i].imageUrl, alignment: Alignment.topCenter),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(padding: const EdgeInsets.all(12), child: CutoutImage(p.imageUrl)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            _title(p),
            if (_choosing) ...[
              _BuyPanel(key: ValueKey(p.id), product: p),
              TextButton(
                onPressed: () => setState(() => _choosing = false),
                child: Text('← BACK', style: AppType.labelBadge(AppColors.ink)),
              ),
            ] else
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => setState(() => _choosing = true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('CHOOSE SIZE  →'),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// The hanging rail
// ---------------------------------------------------------------------------

class HangingRail extends StatefulWidget {
  final List<ProductListItem> products;

  const HangingRail({super.key, required this.products});

  @override
  State<HangingRail> createState() => _HangingRailState();
}

class _HangingRailState extends State<HangingRail> {
  String _tab = 'All';

  void _takeDown(ProductListItem product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: MediaQuery.sizeOf(sheet).height * .4, child: CutoutImage(product.imageUrl)),
            const SizedBox(height: 10),
            _title(product),
            _BuyPanel(product: product),
            TextButton(
              onPressed: () {
                Navigator.pop(sheet);
                _open(context, product);
              },
              child: Text('FULL DETAILS', style: AppType.labelBadge(AppColors.ink)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <String>{
      'All',
      for (final p in widget.products)
        if ((p.categoryName ?? '').isNotEmpty) p.categoryName!,
    }.toList();
    final tab = tabs.contains(_tab) ? _tab : 'All';
    final items = tab == 'All' ? widget.products : widget.products.where((p) => p.categoryName == tab).toList();

    return Container(
      color: const Color(0xFFF1F0F3),
      padding: const EdgeInsets.only(top: 22, bottom: 14),
      child: Column(children: [
        Text('Layers that hang right.', style: AppType.headlineLgMobile(AppColors.ink).copyWith(fontSize: 26)),
        const SizedBox(height: 14),
        SizedBox(
          height: 250,
          child: Stack(children: [
            const Positioned(left: 0, right: 0, top: 6, child: Divider(height: 2, thickness: 2, color: Colors.black54)),
            ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: items.length,
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => _takeDown(items[i]),
                child: SizedBox(
                  width: 144,
                  child: Column(children: [
                    const Icon(Icons.checkroom_rounded, size: 30, color: Color(0xFF8A5A2B)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: CutoutImage(items[i].imageUrl, alignment: Alignment.topCenter),
                      ),
                    ),
                    Text(formatKES(items[i].price), style: AppType.bodySm(AppColors.ink)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final t in tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(label: Text(t), selected: t == tab, onSelected: (_) => setState(() => _tab = t)),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Home feed block
// ---------------------------------------------------------------------------

class HomeShowcase extends StatelessWidget {
  final List<ProductListItem> products;

  const HomeShowcase({super.key, required this.products});

  @override
  Widget build(BuildContext context) {
    final seen = <int>{};
    final items = products.where((p) => (p.imageUrl ?? '').isNotEmpty && seen.add(p.id)).take(10).toList();
    if (items.length < 3) return const SizedBox.shrink();

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
          child: Text(text, style: AppType.headlineLgMobile(AppColors.ink).copyWith(fontSize: 24)),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Spotlight'),
      StageSection(products: items, style: StageStyle.spotlight),
      heading('Swipe to shop'),
      SwipeToShop(products: items),
      heading('The rail'),
      HangingRail(products: items),
      heading('Step into it'),
      StageSection(products: items, style: StageStyle.arc),
      heading('Try it on'),
      StageSection(products: items, style: StageStyle.tryOn),
      const SizedBox(height: 28),
    ]);
  }
}
