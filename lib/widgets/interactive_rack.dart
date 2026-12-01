import 'package:flutter/material.dart';

import '../models/models.dart';
import '../screens/product_detail_screen.dart';
import '../theme/app_theme.dart';
import 'product_card.dart';
import 'product_3d_preview.dart';

/// Swipeable, editorial product rail for the mobile storefront.
/// The ring layout gives children's pieces a circular, carousel-like motion.
class InteractiveRack extends StatefulWidget {
  final List<ProductListItem> products;
  final String title;
  final String subtitle;
  final bool ring;

  const InteractiveRack({
    super.key,
    required this.products,
    required this.title,
    required this.subtitle,
    this.ring = false,
  });

  @override
  State<InteractiveRack> createState() => _InteractiveRackState();
}

class _InteractiveRackState extends State<InteractiveRack> {
  late final PageController _controller;
  int _active = 0;
  final Set<int> _flipped = <int>{};

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: .58);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(int direction) {
    if (!_controller.hasClients || widget.products.isEmpty) return;
    final next = (_active + direction).clamp(0, widget.products.length - 1).toInt();
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _open(ProductListItem product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(slug: product.slug),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final rackHeight = (viewportWidth * .82).clamp(286.0, 326.0).toDouble();
    if (products.length < 2) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          child: Column(
            children: [
              Text(
                widget.title.toUpperCase(),
                textAlign: TextAlign.center,
                style: AppType.labelBadge(AppColors.subtext).copyWith(
                  letterSpacing: 2.2,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.subtitle,
                textAlign: TextAlign.center,
                style: AppType.headlineLgMobile(AppColors.ink).copyWith(
                  fontSize: 23,
                  height: 1.12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: rackHeight,
          child: PageView.builder(
            controller: _controller,
            itemCount: products.length,
            onPageChanged: (index) => setState(() => _active = index),
            itemBuilder: (context, index) {
              final product = products[index];
              return AnimatedBuilder(
                animation: _controller,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _open(product),
                  child: Column(
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              color: const Color(0xFFF1EEE8),
                              child: Product3DPreview(
                                product: product,
                                toggleTop: 8,
                                backgroundColor: const Color(0xFFF1EEE8),
                                fallback: NetImage(
                                  _flipped.contains(index) && product.backImageUrl != null
                                      ? product.backImageUrl
                                      : product.imageUrl,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            if (product.backImageUrl != null)
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: Material(
                                  color: Colors.white.withOpacity(.94),
                                  shape: const CircleBorder(),
                                  child: IconButton(
                                    tooltip: _flipped.contains(index) ? 'Show front view' : 'Turn to back view',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => setState(() {
                                      if (_flipped.contains(index)) {
                                        _flipped.remove(index);
                                      } else {
                                        _flipped.add(index);
                                      }
                                    }),
                                    icon: const Icon(Icons.flip_camera_android_rounded, size: 18),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(formatKES(product.price), style: AppText.price(13)),
                    ],
                  ),
                ),
                builder: (context, child) {
                  final page = _controller.hasClients
                      ? (_controller.page ?? _active.toDouble())
                      : _active.toDouble();
                  final delta = index - page;
                  final distance = delta.abs();
                  final scale = (1 - distance * .16).clamp(.72, 1.0).toDouble();
                  final opacity = (1 - distance * .24).clamp(.35, 1.0).toDouble();
                  final angle = widget.ring ? delta * .34 : delta.sign * -.13;
                  final lift = widget.ring ? distance * 13 : distance * 7;
                  return Opacity(
                    opacity: opacity,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .0012)
                        ..translate(0.0, lift)
                        ..rotateY(angle)
                        ..scale(scale),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                        child: child,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Previous piece',
                onPressed: _active > 0 ? () => _move(-1) : null,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                '${_active + 1}'.padLeft(2, '0') + ' / ' + '${products.length}'.padLeft(2, '0'),
                style: AppType.labelBadge(AppColors.subtext).copyWith(fontSize: 9),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'Next piece',
                onPressed: _active < products.length - 1 ? () => _move(1) : null,
                icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
