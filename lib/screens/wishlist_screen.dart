import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/cart_provider.dart';
import '../services/wishlist_provider.dart';
import '../theme/app_theme.dart';
import '../theme/stitch_assets.dart';
import '../widgets/auth_gate.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'main_shell.dart';
import 'product_detail_screen.dart';

/// Lookbook — the customer's saved pieces (Stitch screen 10).
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {

  @override
  void initState() {
    super.initState();
    shellTab.addListener(_onTab);
  }

  @override
  void dispose() {
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() {
    if (shellTab.value == 2 && mounted) {
      context.read<WishlistProvider>().refresh();
    }
  }

  /// Adds straight to the bag when no choice is needed; otherwise opens the
  /// product so the person can pick a size/colour. Returns true if added.
  Future<bool> _moveToBag(ProductListItem p, {bool quiet = false}) async {
    if (!p.inStock) {
      if (!quiet) toast(context, 'This piece is sold out right now.');
      return false;
    }
    if (p.needsSize || p.colors.length > 1) {
      if (!quiet) {
        await Navigator.push(
            context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: p.slug)));
      }
      return false;
    }
    final variantId = p.colors.length == 1 ? p.colorVariantIds[p.colors.first] : null;
    try {
      await context.read<CartProvider>().addItem(p.id, variantId: variantId);
      ApiService.instance.track('cart_add', extra: {'product': p.id});
      if (!quiet && mounted) {
        toast(context, 'Moved to your bag', actionLabel: 'VIEW BAG', onAction: () => shellTab.value = 3);
      }
      return true;
    } catch (e) {
      if (!quiet && mounted) toast(context, e.toString());
      return false;
    }
  }

  Widget _tile(WishlistItem w) {
    final product = w.product;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: .75,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetImage(
                product.imageUrl,
                fit: BoxFit.cover,
                fallbackUrl: StitchAssets.productPlaceholder(product.name),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.white.withOpacity(.94),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Remove from wishlist',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                    icon: const Icon(Icons.close, size: 17, color: AppColors.ink),
                    onPressed: () async {
                      try {
                        await context.read<WishlistProvider>().toggle(product.id);
                      } catch (error) {
                        if (mounted) toast(context, error.toString());
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          product.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(formatKES(product.price), style: AppText.price(13.5)),
        const SizedBox(height: 10),
        Container(
          height: 36,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.line),
          ),
          child: Text(
            product.needsSize ? 'Choose size' : 'One Size',
            style: AppType.bodySm(AppColors.inkSoft),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: InkButton(
            product.inStock ? 'Move to Bag' : 'Sold Out',
            height: 40,
            onPressed: product.inStock ? () => _moveToBag(product) : null,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistProvider>();
    final signedIn = ApiService.instance.isLoggedIn;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          const AtelierTopBar(line: false),
          Expanded(
            child: !signedIn
                ? LarkEmptyState(
                    icon: Icons.favorite_border,
                    title: 'Your wishlist is empty',
                    message: 'Sign in to save pieces you love and find them on every device.',
                    actionLabel: 'Sign in',
                    onAction: () async {
                      if (await ensureSignedIn(context) && mounted) {
                        await refreshSessionData(context);
                      }
                    },
                  )
                : !wish.loaded
                    ? const LarkLoading()
                    : wish.items.isEmpty
                        ? LarkEmptyState(
                            icon: Icons.favorite_border,
                            title: 'Your wishlist is empty',
                            message: 'Tap the heart on any piece to save it here for later.',
                            actionLabel: 'Explore Collections',
                            onAction: () => shellTab.value = 1,
                          )
                        : RefreshIndicator(
                            color: AppColors.ink,
                            onRefresh: wish.refresh,
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Wishlist',
                                        style: AppType.headlineLg(AppColors.ink).copyWith(fontSize: 28),
                                      ),
                                    ),
                                    Text('(${wish.count})', style: AppType.bodySm(AppColors.inkSoft)),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    const spacing = 12.0;
                                    final width = (constraints.maxWidth - spacing) / 2;
                                    return GridView.builder(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      padding: EdgeInsets.zero,
                                      itemCount: wish.items.length,
                                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: spacing,
                                        mainAxisSpacing: 24,
                                        mainAxisExtent: width / .75 + 190,
                                      ),
                                      itemBuilder: (_, index) => _tile(wish.items[index]),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
