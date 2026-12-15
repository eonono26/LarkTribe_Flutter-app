import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/cart_provider.dart';
import '../screens/product_detail_screen.dart';
import 'color_swatch.dart';
import 'common.dart';
import 'wishlist_button.dart';

String formatKES(String amount) {
  final n = double.tryParse(amount) ?? 0;
  return 'KSh ${formatNumber(n)}';
}

String formatNumber(num n) {
  final whole = n == n.roundToDouble();
  final s = whole ? n.toStringAsFixed(0) : n.toStringAsFixed(2);

  final parts = s.split('.');

  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );

  return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
}

String mediaUrl(String? path) =>
    ApiService.instance.absoluteMediaUrl(path);

const String _stitchDefaultProductPlaceholder = 'https://lh3.googleusercontent.com/aida/ALJJyrAvdsF5DFOC-H4KBxDT1SL2CIHSoj8TsKv2rzycf43Q25EQOg6F633_llyaL9r0sDemo2Za';

/// Cover image with the shared placeholder + fade.
class NetImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final String? fallbackUrl;

  const NetImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.fallbackUrl,
  });

  @override
  Widget build(BuildContext context) {
    final u = mediaUrl((url == null || url.isEmpty) ? fallbackUrl : url);

    if (u.isEmpty) {
      return const ImageFallback();
    }

    return CachedNetworkImage(
      imageUrl: u,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (_, __) => Container(
        color: AppColors.surfaceLow,
      ),
      errorWidget: (_, __, ___) => fallbackUrl == null || fallbackUrl!.isEmpty
          ? const ImageFallback()
          : Image.network(
              mediaUrl(fallbackUrl),
              width: double.infinity,
              height: double.infinity,
              fit: fit,
              errorBuilder: (_, __, ___) => const ImageFallback(),
            ),
    );
  }
}

/// Editorial product card.
///
/// Designed to work in narrow 2-column grids without horizontal
/// RenderFlex overflow.
class ProductCard extends StatelessWidget {
  final ProductListItem product;

  /// Narrower typography for horizontal carousels.
  final bool compact;

  /// Optional bottom-left image label.
  final String? imageBadge;
  final String? placeholderImage;

  const ProductCard({
    super.key,
    required this.product,
    this.compact = false,
    this.imageBadge,
    this.placeholderImage,
  });


  String get _fallbackImage => placeholderImage ?? _stitchDefaultProductPlaceholder;

  void _openQuickView(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 260,
                width: double.infinity,
                child: NetImage(product.imageUrl, fit: BoxFit.contain, fallbackUrl: _fallbackImage),
              ),
              const SizedBox(height: 16),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.headlineSm(AppColors.ink).copyWith(fontSize: 20),
              ),
              const SizedBox(height: 6),
              Text(formatKES(product.price), style: AppText.price(16)),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(slug: product.slug),
                      ),
                    );
                  },
                  child: const Text('View product details'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addToBag(BuildContext context) async {
    if (!product.inStock) return;
    // The shopper must choose a colour/size before the item can be added.
    if (product.needsSize || product.colors.isNotEmpty) {
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => ProductDetailScreen(slug: product.slug),
      ));
      return;
    }
    try {
      await context.read<CartProvider>().addItem(product.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to your bag'), duration: Duration(seconds: 2)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString()), duration: const Duration(seconds: 3)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              slug: product.slug,
            ),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// PRODUCT IMAGE
          AspectRatio(
            aspectRatio: .75,
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetImage(product.imageUrl, fit: BoxFit.cover, fallbackUrl: _fallbackImage),

                Positioned(
                  top: 8,
                  right: 8,
                  child: WishlistButton(
                    productId: product.id,
                  ),
                ),

                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Material(
                        color: Colors.white,
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                          tooltip: 'Quick view',
                          icon: const Icon(Icons.visibility_outlined, size: 18, color: AppColors.ink),
                          onPressed: () => _openQuickView(context),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Material(
                        color: Colors.white,
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                          tooltip: 'Add to bag',
                          icon: const Icon(Icons.shopping_bag_outlined, size: 18, color: AppColors.ink),
                          onPressed: () => _addToBag(context),
                        ),
                      ),
                    ],
                  ),
                ),

                if (imageBadge != null &&
                    imageBadge!.isNotEmpty)
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      color: Colors.white.withOpacity(.88),
                      child: Text(
                        imageBadge!.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType
                            .labelBadge(AppColors.ink)
                            .copyWith(
                              fontSize: 9,
                              letterSpacing: 1.2,
                            ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          /// PRODUCT NAME
          Text(
            product.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.bodyMd(AppColors.ink).copyWith(fontSize: compact ? 12 : 13),
          ),

          const SizedBox(height: 4),

          /// PRICE + META
          _ProductMetaRow(
            product: product,
            compact: compact,
          ),
        ],
      ),
    );
  }
}

/// Responsive price/meta row.
///
/// The important change here is that the price section gets an
/// Expanded constraint and the colour/category section is also
/// constrained. This prevents narrow 2-column cards from overflowing.
class _ProductMetaRow extends StatelessWidget {
  final ProductListItem product;
  final bool compact;

  const _ProductMetaRow({required this.product, required this.compact});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(formatKES(product.price), style: AppText.price(compact ? 12 : 13)),
        if (product.onSale && product.compareAtPrice != null) ...[
          const SizedBox(width: 7),
          Text(
            formatKES(product.compareAtPrice!),
            style: AppText.price(11, color: AppColors.subtext).copyWith(
              decoration: TextDecoration.lineThrough,
            ),
          ),
        ],
      ],
    );
  }
}

/// Compact colour-dot group.
///
/// Keeps the dots from becoming wider than the card.
class _ColorDots extends StatelessWidget {
  final List<dynamic> colors;

  const _ColorDots({
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final visibleColors = colors.take(3).toList();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < visibleColors.length; i++)
          Padding(
            padding: EdgeInsets.only(
              left: i == 0 ? 0 : 3,
            ),
            child: ColorDot(
              visibleColors[i],
              size: 10,
            ),
          ),
      ],
    );
  }
}

/// Two-column product grid.
///
/// Products are laid out in rows of two so the left and right cards share
/// the same top and bottom edges. Cards use the same image ratio and a
/// single-line name/price block, so every card is the same height.
///
/// Non-scrolling — place inside a ListView/SingleChildScrollView.
class MasonryProducts extends StatelessWidget {
  final List<ProductListItem> products;
  final EdgeInsetsGeometry padding;
  final bool showCategoryBadge;

  const MasonryProducts({
    super.key,
    required this.products,
    this.padding = const EdgeInsets.symmetric(
      horizontal: 16,
    ),
    this.showCategoryBadge = false,
  });

  static const double _gap = 12;
  static const double _rowSpacing = 26;

  Widget _cell(ProductListItem p) => ProductCard(
        product: p,
        imageBadge: showCategoryBadge ? p.categoryName : null,
      );

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];

    for (var i = 0; i < products.length; i += 2) {
      final hasRight = i + 1 < products.length;

      rows.add(
        Padding(
          padding: EdgeInsets.only(
            bottom: i + 2 < products.length ? _rowSpacing : 0,
          ),
          // IntrinsicHeight + stretch keeps both cards on the exact same
          // top and bottom line even if one card's text wraps differently.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _cell(products[i])),
                const SizedBox(width: _gap),
                // Empty slot keeps a lone last card the same width.
                Expanded(
                  child: hasRight
                      ? _cell(products[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: padding,
      child: Column(children: rows),
    );
  }
}
