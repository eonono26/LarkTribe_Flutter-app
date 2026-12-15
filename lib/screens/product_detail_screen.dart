import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/cart_provider.dart';
import '../theme/app_theme.dart';
import '../theme/stitch_assets.dart';
import '../widgets/color_swatch.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/product_row.dart';
import '../widgets/review_form.dart';
import '../widgets/wishlist_button.dart';
import 'main_shell.dart';
import 'info/returns_screen.dart';
import 'try_on_screen.dart';
import '../widgets/size_advisor_sheet.dart';

const List<ProductImage> _stitchProductGallery = [
  ProductImage(url: 'https://lh3.googleusercontent.com/aida/ALJJyrAvdsF5DFOC-H4KBxDT1SL2CIHSoj8TsKv2rzycf43Q25EQOg6F633_llyaL9r0sDemo2ZaTNw-LwjJAwOf2qN4BQm1oCTBPNPU_oUXkHJYFc8e-scyGBCklvj9DDpFZiwR6ZqmcZ9D2i8e-YzO4d00t0T7reS0XyIdx0nDhvRFLAzNvQjG_NJDc27sLeE7x95qqo7hYP2DHpguOozwHVg-meUoqacz4ZnOFynBk9KkYvYjfX8QlDP3', alt: 'Camel Double-Faced Wool Coat front view', view: 'front'),
  ProductImage(url: 'https://lh3.googleusercontent.com/aida/ALJJyrClFeNkHxYQuU8U_M_g7mF5LsZY_D28CMiTA1eYirWIldmNSAxwXwTW0rR6xvAvCbGHAmLAEUdkrclB_kJfCSREjDCODthaY2sYA3wFWxCdlgDBURQBfWtBj3PTe0wtZ1O210KnPp0M0Mf8TLSm0-loUetp-49qnor593nMMML57tXYASm7B676CtwIxJrDMX8OYiihB0FwQ-1yH00pVm7MkejskbEUxL0Ac4Dq7AodLog-6NaN', alt: 'Camel Double-Faced Wool Coat back view', view: 'back'),
  ProductImage(url: 'https://lh3.googleusercontent.com/aida/ALJJyrCRVYqlSl1mC_MHi-Ol9beqsinXI2I72TZZBteLF35AtEOMsU0hPNRiIWJFS2rCirqPAzrT2QRyMPNprQFP3Tih6PTSfNuIJlprfepJX9a-sV18H_aiFA04V0E3EV3JbNQao9Rx0dvNsR6CSfXhimgAzQrGlt12SvR0pAgK4SvkcPjWU3jTlwY04gii2eOYAq4RRphvIM0c-JsPV3kGDOXieuYyLmcKdMosYf1zB8yx7HBx2orHqw', alt: 'Camel Double-Faced Wool Coat side view', view: 'side'),
  ProductImage(url: 'https://lh3.googleusercontent.com/aida/ALJJyrAQvAPuy5NYyP0E3FbVLGEDaaKMpTCN2dUnd3OMC1RJPldDMQC6Aaz-WTuvXZOPYrvM5Z26hKxtbSW2KA-_Mb-fp2wOfeK-8MD7vyJFUgNdoMel0y4zps5jE5nwB2Ya4PzMj3ZcciskelS292e7b8HDxEndeLCP8yJXs-p6gdYto8QKzjHWkmHIgb7_S9xaHiltQfi5NM1cPflIjCvkyI6pXLberZhJvR8Vh4k6cn0HZA7s4ny9Swc-', alt: 'Camel Double-Faced Wool Coat lapel and button detail', view: 'detail'),
];
/// Garment details (Stitch screen 03).
class ProductDetailScreen extends StatefulWidget {
  final String slug;
  const ProductDetailScreen({super.key, required this.slug});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  ProductDetail? _product;
  bool _loading = true;
  bool _error = false;

  List<Review> _reviews = [];
  List<ProductListItem> _pairings = [];
  List<ProductListItem> _similar = [];

  String _color = '';
  String? _size;
  int _imageIndex = 0;
  bool _show360 = false;
  bool _show3d = false;
  int _spinIndex = 0;
  double _spinDragAccumulator = 0;
  bool _adding = false;
  PageController _pager = PageController();
  Timer? _arPollTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _arPollTimer?.cancel();
    _pager.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final p = await ApiService.instance.product(widget.slug);
      if (!mounted) return;
      final colors = _colorsOf(p);
      setState(() {
        _product = p;
        _loading = false;
        _color = colors.isEmpty
            ? ''
            : colors.firstWhere((c) => p.variants.any((v) => v.color == c && v.inStock),
                orElse: () => colors.first);
        final sizes = _sizesOf(p);
        _size = sizes.length == 1 ? sizes.first : null;
      });
      _startArStatusPolling(p);
      ApiService.instance.track('product_view', extra: {'product': p.id});
      ApiService.instance.reviews(p.id).then((r) {
        if (mounted) setState(() => _reviews = r);
      }).catchError((_) {});
      ApiService.instance.frequentlyBoughtTogether(p.id).then((r) {
        if (mounted) setState(() => _pairings = r);
      });
      ApiService.instance.similarProducts(p.id).then((r) {
        if (mounted) setState(() => _similar = r);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  void _startArStatusPolling(ProductDetail product) {
    _arPollTimer?.cancel();
    if (!['queued', 'processing'].contains(product.arGenerationStatus)) {
      return;
    }
    _arPollTimer = Timer.periodic(const Duration(seconds: 15), (timer) async {
      try {
        await ApiService.instance.product3DStatus(product.slug);
        final refreshed = await ApiService.instance.product(product.slug);
        if (!mounted) return;
        setState(() => _product = refreshed);
        if (refreshed.model3dUrl?.isNotEmpty == true ||
            !['queued', 'processing'].contains(refreshed.arGenerationStatus)) {
          timer.cancel();
        }
      } catch (_) {
        // Keep the existing photo gallery usable if the provider is temporarily unavailable.
      }
    });
  }

  // ------------------------------------------------------------ variants

  List<String> _colorsOf(ProductDetail p) {
    final seen = <String>[];
    for (final v in p.variants) {
      if (v.color.isNotEmpty && !seen.contains(v.color)) seen.add(v.color);
    }
    return seen;
  }

  List<String> _sizesOf(ProductDetail p) {
    final seen = <String>[];
    for (final v in p.variants) {
      if (v.size.isNotEmpty && !seen.contains(v.size)) seen.add(v.size);
    }
    if (p.availableSizes.isNotEmpty) {
      seen.sort((a, b) {
        final ia = p.availableSizes.indexOf(a);
        final ib = p.availableSizes.indexOf(b);
        return (ia < 0 ? 999 : ia).compareTo(ib < 0 ? 999 : ib);
      });
    }
    return seen;
  }

  ProductVariant? _variantFor(ProductDetail p, String color, String? size) {
    for (final v in p.variants) {
      final colorOk = color.isEmpty || v.color == color;
      final sizeOk = size == null || v.size == size;
      if (colorOk && sizeOk) return v;
    }
    return null;
  }

  int _stockFor(ProductDetail p, String size) {
    final colorVariants = p.variants.where((v) => _color.isEmpty || v.color == _color);
    return colorVariants.where((v) => v.size == size).fold(0, (s, v) => s + v.stock);
  }

  List<ProductImage> _galleryFor(ProductDetail p) {
    if (p.gallery.isEmpty) {
      if (p.name.toLowerCase().contains('coat')) return _stitchProductGallery;
      return [ProductImage(url: StitchAssets.productPlaceholder(p.name), alt: p.name, view: 'front')];
    }
    if (_color.isEmpty) return p.gallery;
    final matching = p.gallery.where((g) => g.color.isEmpty || g.color == _color).toList();
    return matching.isEmpty ? p.gallery : matching;
  }

  void _selectColor(ProductDetail p, String color) {
    setState(() {
      _color = color;
      _imageIndex = 0;
      _show360 = false;
      _show3d = false;
      _spinIndex = 0;
      if (_size != null && _stockFor(p, _size!) <= 0) _size = null;
    });
    if (_pager.hasClients) _pager.jumpToPage(0);
  }

  int get _availableStock {
    final p = _product!;
    if (p.variants.isEmpty) return p.stock;
    final v = _variantFor(p, _color, _size);
    if (_size == null) {
      return p.variants.where((x) => _color.isEmpty || x.color == _color).fold(0, (s, x) => s + x.stock);
    }
    return v?.stock ?? 0;
  }

  // ----------------------------------------------------------------- bag

  Future<void> _addToBag() async {
    final p = _product!;
    final sizes = _sizesOf(p);
    final colors = _colorsOf(p);
    if (colors.length > 1 && _color.isEmpty) {
      toast(context, 'Choose a colour first');
      return;
    }
    if (sizes.isNotEmpty && _size == null) {
      toast(context, 'Select a size to add this to your bag');
      return;
    }
    int? variantId;
    if (p.variants.isNotEmpty) {
      final v = _variantFor(p, _color, _size);
      if (v == null || !v.inStock) {
        toast(context, 'That combination is sold out');
        return;
      }
      variantId = v.id;
    } else if (!p.inStock) {
      toast(context, 'This piece is sold out');
      return;
    }
    setState(() => _adding = true);
    try {
      await context.read<CartProvider>().addItem(p.id, variantId: variantId);
      ApiService.instance.track('cart_add', extra: {'product': p.id});
      if (!mounted) return;
      toast(context, 'Added to your bag', actionLabel: 'VIEW BAG', onAction: () {
        Navigator.popUntil(context, (r) => r.isFirst);
        shellTab.value = 3;
      });
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  // --------------------------------------------------------------- views

  void _openSizeAdvisor(ProductDetail p) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => SizeAdvisorSheet(productId: p.id),
    );
  }

  void _openSizeGuide(ProductDetail p) {
    final g = p.sizeGuide;
    if (g == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
          child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 16, AppSpacing.pageGutter, 16), children: [
            const Eyebrow('Size guide'),
            const SizedBox(height: 6),
            Text(g.name, style: AppType.headlineMd(AppColors.ink)),
            const SizedBox(height: 16),
            if (g.columns.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 40,
                  dataRowMinHeight: 38,
                  dataRowMaxHeight: 44,
                  columnSpacing: 24,
                  horizontalMargin: 0,
                  columns: [
                    for (final c in g.columns)
                      DataColumn(label: Text(c.toUpperCase(), style: AppType.labelBadge(AppColors.ink))),
                  ],
                  rows: [
                    for (final r in g.rows)
                      DataRow(cells: [
                        for (var i = 0; i < g.columns.length; i++)
                          DataCell(Text(i < r.length ? r[i] : '', style: AppType.bodyMd(AppColors.ink))),
                      ]),
                  ],
                ),
              ),
            if (g.notes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(g.notes, style: AppType.bodySm(AppColors.inkSoft)),
            ],
          ]),
        ),
      ),
    );
  }

  void _openZoom(List<ProductImage> gallery, int start) {
    showDialog(
      context: context,
      barrierColor: Colors.black,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(children: [
          PageView.builder(
            controller: PageController(initialPage: start),
            itemCount: gallery.length,
            itemBuilder: (_, i) => InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(child: NetImage(gallery[i].url, fit: BoxFit.contain, fallbackUrl: _stitchProductGallery[i % _stitchProductGallery.length].url)),
            ),
          ),
          Positioned(
            top: MediaQuery.of(ctx).padding.top + 8,
            right: 8,
            child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(ctx)),
          ),
        ]),
      ),
    );
  }

  Widget _gallery(ProductDetail p) {
    final images = _galleryFor(p);
    final spinFrames = p.spinFrames
        .where((frame) => frame.color.isEmpty || frame.color == _color)
        .toList();
    final has360 = spinFrames.length >= 4;
    final showing360 = _show360 && has360;
    ({String text, TagTone tone})? badge;
    if (!p.inStock) {
      badge = (text: 'Sold out', tone: TagTone.grey);
    } else if (p.onSale && p.discountPercent > 0) {
      badge = (text: '-${p.discountPercent}% off', tone: TagTone.gold);
    } else if (p.isNew) {
      badge = (text: 'New drop', tone: TagTone.ink);
    } else if (p.isFeatured) {
      badge = (text: 'Featured', tone: TagTone.white);
    }
    return AspectRatio(
      aspectRatio: .8,
      child: Stack(fit: StackFit.expand, children: [
        if (_show3d && p.modelGlbForColor(_color)?.isNotEmpty == true)
          ModelViewer(
            src: p.modelGlbForColor(_color)!,
            iosSrc: p.modelUsdzForColor(_color),
            alt: p.name,
            ar: true,
            arModes: const ['scene-viewer', 'quick-look', 'webxr'],
            cameraControls: true,
            autoRotate: true,
            backgroundColor: Colors.white,
          )
        else if (showing360)
          GestureDetector(
            onHorizontalDragStart: (_) => _spinDragAccumulator = 0,
            onHorizontalDragUpdate: (details) {
              _spinDragAccumulator += details.delta.dx;
              if (_spinDragAccumulator.abs() >= 8) {
                final steps = (_spinDragAccumulator / 8).truncate();
                setState(() {
                  _spinIndex = (_spinIndex - steps) % spinFrames.length;
                });
                _spinDragAccumulator -= steps * 8;
              }
            },
            child: Container(
              color: Colors.white,
              alignment: Alignment.center,
              child: NetImage(spinFrames[_spinIndex % spinFrames.length].url, fit: BoxFit.contain),
            ),
          )
        else if (images.isEmpty)
          const ImageFallback()
        else
          PageView.builder(
            controller: _pager,
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _imageIndex = i),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => _openZoom(images, i),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(images[i].url, fallbackUrl: _stitchProductGallery[i % _stitchProductGallery.length].url),
                  if (images[i].view == 'front' || images[i].view == 'back')
                    Positioned(
                      left: 14,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        color: Colors.white.withOpacity(.88),
                        child: Text(
                          images[i].view.toUpperCase(),
                          style: AppType.labelBadge(AppColors.ink).copyWith(fontSize: 9),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (badge != null) Positioned(top: 14, left: 14, child: TagBadge(badge.text, tone: badge.tone)),
        Positioned(top: 12, right: 12, child: WishlistButton(productId: p.id, size: 40)),
        if (!showing360)
          Positioned(
            top: 60,
            right: 12,
            child: GestureDetector(
              onTap: images.isEmpty ? null : () => _openZoom(images, _imageIndex),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: Colors.white.withOpacity(.92), shape: BoxShape.circle),
                child: const Icon(Icons.zoom_in, size: 22),
              ),
            ),
          ),
        if ((p.arGenerationStatus == 'queued' || p.arGenerationStatus == 'processing') && (p.model3dUrl == null || p.model3dUrl!.isEmpty))
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              color: Colors.black.withOpacity(.68),
              child: Text(
                'Your interactive 3D model is being prepared. Photos are available in the meantime.',
                textAlign: TextAlign.center,
                style: AppType.bodySm(Colors.white).copyWith(fontSize: 10),
              ),
            ),
          ),
        if (p.arGenerationStatus == 'failed' && (p.model3dUrl == null || p.model3dUrl!.isEmpty))
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              color: Colors.black.withOpacity(.68),
              child: Text(
                'A 3D preview is not available for this product yet. You can still explore all photos.',
                textAlign: TextAlign.center,
                style: AppType.bodySm(Colors.white).copyWith(fontSize: 10),
              ),
            ),
          ),
        if (p.modelGlbForColor(_color)?.isNotEmpty == true)
          Positioned(
            top: has360 ? 156 : 108,
            right: 12,
            child: Material(
              color: _show3d ? AppColors.ink : Colors.white.withOpacity(.94),
              borderRadius: BorderRadius.circular(99),
              elevation: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => setState(() {
                  _show3d = !_show3d;
                  if (_show3d) _show360 = false;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.view_in_ar, size: 15, color: _show3d ? Colors.white : AppColors.ink),
                    const SizedBox(width: 5),
                    Text(_show3d ? 'PHOTOS' : '3D · AR',
                        style: AppType.labelBadge(_show3d ? Colors.white : AppColors.ink)
                            .copyWith(fontSize: 9, letterSpacing: 1)),
                  ]),
                ),
              ),
            ),
          ),
        if (has360)
          Positioned(
            top: 108,
            right: 12,
            child: Material(
              color: showing360 ? AppColors.ink : Colors.white.withOpacity(.94),
              borderRadius: BorderRadius.circular(99),
              elevation: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => setState(() {
                  _show360 = !_show360;
                  _spinIndex = 0;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.rotate_right, size: 15, color: showing360 ? Colors.white : AppColors.ink),
                    const SizedBox(width: 5),
                    Text(showing360 ? 'PHOTOS' : '360° VIEW',
                        style: AppType.labelBadge(showing360 ? Colors.white : AppColors.ink)
                            .copyWith(fontSize: 9, letterSpacing: 1)),
                  ]),
                ),
              ),
            ),
          ),
        if (showing360)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: Colors.black.withOpacity(.62),
              child: Text(
                'DRAG TO ROTATE  ·  ${_spinIndex + 1} / ${spinFrames.length}',
                textAlign: TextAlign.center,
                style: AppType.labelBadge(Colors.white).copyWith(fontSize: 9),
              ),
            ),
          ),
        if (!showing360 && images.length > 1) ...[
          Positioned(
            left: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.85), borderRadius: BorderRadius.circular(AppRadii.pill)),
              child: Row(children: [
                for (var i = 0; i < images.length && i < 8; i++)
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _imageIndex ? AppColors.ink : AppColors.stone400),
                  ),
              ]),
            ),
          ),
          Positioned(
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                  color: Colors.black.withOpacity(.55), borderRadius: BorderRadius.circular(AppRadii.pill)),
              child: Text('${_imageIndex + 1} / ${images.length}',
                  style: AppType.bodySm(Colors.white).copyWith(fontSize: 11)),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _colorway(ProductDetail p, List<String> colors) {
    return Container(
      width: double.infinity,
      color: AppColors.surfaceLow,
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 16, AppSpacing.pageGutter, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'COLOURWAY: ', style: AppType.labelBadge(AppColors.inkSoft)),
              TextSpan(text: _color.toUpperCase(), style: AppType.labelBadge(AppColors.ink)),
            ])),
          ),
          Text('${colors.length} ${colors.length == 1 ? 'COLOUR' : 'COLOURS'}',
              style: AppType.labelBadge(AppColors.inkSoft)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 10, children: [
          for (final c in colors)
            ColorDot(c, size: 34, selected: c == _color, onTap: () => _selectColor(p, c)),
        ]),
      ]),
    );
  }

  Widget _sizes(ProductDetail p, List<String> sizes) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 22, AppSpacing.pageGutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('SELECT SIZE', style: AppType.labelBadge(AppColors.ink))),
          if (p.sizeGuide != null) ...[
            TextButton(
              onPressed: () => _openSizeGuide(p),
              child: Text('SIZE GUIDE', style: AppType.labelBadge(AppColors.goldDeep)),
            ),
            TextButton.icon(
              onPressed: () => _openSizeAdvisor(p),
              icon: const Icon(Icons.auto_awesome_outlined, size: 14),
              label: Text('FIND MY SIZE', style: AppType.labelBadge(AppColors.ink)),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in sizes) _sizeBox(p, s),
        ]),
        if (_size != null && _stockFor(p, _size!) > 0 && _stockFor(p, _size!) <= 5) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            color: AppColors.goldTint,
            child: Row(children: [
              const Icon(Icons.schedule, size: 18, color: AppColors.goldDeep),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Size $_size is in demand — only ${_stockFor(p, _size!)} left.',
                    style: AppType.bodySm(AppColors.goldDeep).copyWith(fontWeight: FontWeight.w500)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _sizeBox(ProductDetail p, String s) {
    final stock = _stockFor(p, s);
    final selected = _size == s;
    final out = stock <= 0;
    final sub = out ? 'Sold out' : (stock <= 5 ? '$stock left' : 'Avail');
    return GestureDetector(
      onTap: out ? null : () => setState(() => _size = s),
      child: Container(
        width: 62,
        height: 58,
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : AppColors.surfaceLow,
          borderRadius: BorderRadius.circular(AppRadii.xs),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(s,
              style: AppType.bodyMd(
                      selected ? Colors.white : (out ? AppColors.stone400 : AppColors.ink))
                  .copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: out ? TextDecoration.lineThrough : null)),
          const SizedBox(height: 2),
          Text(sub,
              style: AppType.bodySm(selected
                      ? AppColors.goldOnDark
                      : (out ? AppColors.stone400 : AppColors.inkSoft))
                  .copyWith(fontSize: 10)),
        ]),
      ),
    );
  }

  Widget _accordion(String title, Widget child, {bool open = false}) {
    return _Accordion(title: title, initiallyOpen: open, child: child);
  }

  Widget _specBox(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label.toUpperCase(), style: AppType.labelBadge(AppColors.inkSoft).copyWith(fontSize: 9)),
            const SizedBox(height: 4),
            Text(value, style: AppType.bodyMd(AppColors.ink).copyWith(fontSize: 13)),
          ]),
        ),
      );

  Widget _details(ProductDetail p) {
    final hasMaterial = p.materials.isNotEmpty || p.features.isNotEmpty || p.brand != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 24, AppSpacing.pageGutter, 0),
      child: Column(children: [
        if (hasMaterial)
          _accordion(
            'Material & craftsmanship',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final f in p.features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(
                        padding: EdgeInsets.only(top: 7, right: 10),
                        child: Icon(Icons.circle, size: 4, color: AppColors.ink)),
                    Expanded(child: Text(f, style: AppType.bodyMd(AppColors.inkSoft))),
                  ]),
                ),
              if (p.materials.isNotEmpty || p.brand != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  if (p.materials.isNotEmpty) _specBox('Composition', p.materials),
                  if (p.materials.isNotEmpty && p.brand != null) const SizedBox(width: 8),
                  if (p.brand != null) _specBox('Brand', p.brand!.name),
                ]),
              ],
            ]),
            open: true,
          ),
        if (p.careInstructions.isNotEmpty) ...[
          const SizedBox(height: 8),
          _accordion('Care instructions', Text(p.careInstructions, style: AppType.bodyMd(AppColors.inkSoft))),
        ],
        if (p.sizeGuide != null) ...[
          const SizedBox(height: 8),
          _accordion(
              'Silhouette & fit guide',
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.sizeGuide!.notes.isNotEmpty
                    ? p.sizeGuide!.notes
                    : 'See the full measurements for ${p.sizeGuide!.name}.',
                    style: AppType.bodyMd(AppColors.inkSoft)),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => _openSizeGuide(p),
                  child: Text('OPEN SIZE GUIDE',
                      style: AppType.labelBadge(AppColors.goldDeep)
                          .copyWith(decoration: TextDecoration.underline)),
                ),
              ])),
        ],
        const SizedBox(height: 8),
        _accordion(
          'Delivery & returns',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Delivery is KSh ${formatNumber(StoreRules.deliveryFee)} — free on orders from '
              'KSh ${formatNumber(StoreRules.freeDeliveryThreshold)}. Track your courier live from your orders.',
              style: AppType.bodyMd(AppColors.inkSoft),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const ReturnsScreen())),
              child: Text('READ RETURNS POLICY',
                  style: AppType.labelBadge(AppColors.goldDeep)
                      .copyWith(decoration: TextDecoration.underline)),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        _accordion(
          'Reviews (${_reviews.length})',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_reviews.isEmpty)
              Text('No reviews yet — be the first.', style: AppType.bodyMd(AppColors.inkSoft)),
            for (final r in _reviews)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(i <= r.rating ? Icons.star : Icons.star_border,
                          size: 14, color: AppColors.goldDeep),
                    const SizedBox(width: 8),
                    Text(r.user, style: AppType.bodySm(AppColors.inkSoft)),
                  ]),
                  if (r.comment.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(r.comment, style: AppType.bodyMd(AppColors.ink)),
                  ],
                ]),
              ),
            const Divider(),
            const SizedBox(height: 10),
            ReviewForm(
              productId: p.id,
              onSubmitted: () => ApiService.instance.reviews(p.id).then((r) {
                if (mounted) setState(() => _reviews = r);
              }),
            ),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
          backgroundColor: AppColors.paper, appBar: AtelierAppBar(title: 'Product details'), body: LarkLoading());
    }
    final p = _product;
    if (_error || p == null) {
      return Scaffold(
        backgroundColor: AppColors.paper,
        appBar: const AtelierAppBar(title: 'Product details'),
        body: LarkErrorState(onRetry: _load),
      );
    }

    final colors = _colorsOf(p);
    final sizes = _sizesOf(p);
    final soldOut = p.variants.isEmpty ? !p.inStock : p.variants.every((v) => !v.inStock);
    final rating = double.tryParse(p.ratingAvg) ?? 0;
    final collection = (p.brand?.name.isNotEmpty ?? false) ? p.brand!.name : p.vendorName;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'Product details'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          _gallery(p),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 22, AppSpacing.pageGutter, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text('${collection.toUpperCase()}${collection.isEmpty ? '' : ' COLLECTION'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.labelBadge(AppColors.ink).copyWith(letterSpacing: 1.4)),
                ),
                if (p.ratingCount > 0) ...[
                  const Icon(Icons.star_border, size: 16),
                  const SizedBox(width: 4),
                  Text('${rating.toStringAsFixed(1)} (${p.ratingCount})', style: AppType.bodySm(AppColors.ink)),
                ],
              ]),
              const SizedBox(height: 10),
              Text(p.name, style: AppType.headlineLg(AppColors.ink)),
              const SizedBox(height: 12),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
                Text(formatKES(p.price), style: AppType.headlineMd(AppColors.ink).copyWith(fontSize: 26)),
                if (p.onSale)
                  Text(formatKES(p.compareAtPrice!),
                      style: AppText.price(15, color: AppColors.subtext)
                          .copyWith(decoration: TextDecoration.lineThrough)),
                Text(
                    'FREE DELIVERY OVER KSH ${formatNumber(StoreRules.freeDeliveryThreshold)}',
                    style: AppType.labelBadge(AppColors.inkSoft).copyWith(fontSize: 9.5)),
              ]),
              if (p.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(p.description, style: AppType.bodyMd(AppColors.inkSoft)),
              ],
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => TryOnScreen(productId: p.id, productName: p.name, color: _color),
                )),
                icon: const Icon(Icons.auto_awesome_outlined, size: 17),
                label: const Text('TRY IT ON'),
              ),
            ]),
          ),
          if (colors.isNotEmpty) ...[const SizedBox(height: 22), _colorway(p, colors)],
          if (sizes.isNotEmpty) _sizes(p, sizes),
          _details(p),
          if (_pairings.isNotEmpty) ...[
            const SizedBox(height: 36),
            ProductRow(eyebrow: 'Editorial pairings', title: 'Complete The Look', products: _pairings, cardWidth: 150),
          ],
          if (_similar.isNotEmpty) ...[
            const SizedBox(height: 36),
            ProductRow(eyebrow: 'More to explore', title: 'You May Also Like', products: _similar, cardWidth: 150),
          ],
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 12, AppSpacing.pageGutter, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Material(
                color: soldOut ? AppColors.surface : AppColors.ink,
                borderRadius: BorderRadius.circular(AppRadii.xs),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                  onTap: (soldOut || _adding) ? null : _addToBag,
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _adding
                        ? const Center(
                            child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                        : Row(children: [
                            Expanded(
                              child: Text(soldOut ? 'SOLD OUT' : 'ADD TO BAG',
                                  style: AppType.labelCaps(soldOut ? AppColors.subtext : Colors.white)
                                      .copyWith(letterSpacing: 1.6)),
                            ),
                            if (!soldOut)
                              Text(formatKES(p.price), style: AppText.price(15, color: Colors.white)),
                          ]),
                  ),
                ),
              ),
              if (!soldOut && _availableStock > 0 && _availableStock <= 5 && _size == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Only $_availableStock left in this colour',
                      style: AppType.bodySm(AppColors.goldDeep)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Accordion extends StatefulWidget {
  final String title;
  final Widget child;
  final bool initiallyOpen;
  const _Accordion({required this.title, required this.child, this.initiallyOpen = false});

  @override
  State<_Accordion> createState() => _AccordionState();
}

class _AccordionState extends State<_Accordion> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceLow,
      child: Column(children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(child: Text(widget.title.toUpperCase(), style: AppType.labelCaps(AppColors.ink))),
              Icon(_open ? Icons.remove : Icons.add, size: 18),
            ]),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 0, AppSpacing.pageGutter, 18),
            child: Align(alignment: Alignment.centerLeft, child: widget.child),
          ),
      ]),
    );
  }
}
