import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/interactive_rack.dart';
import 'product_detail_screen.dart';

/// Dedicated mobile-first native showroom. The rack is driven only by the
/// live catalogue; no demo or fallback products are injected.
class ShowroomScreen extends StatefulWidget {
  const ShowroomScreen({super.key});

  @override
  State<ShowroomScreen> createState() => _ShowroomScreenState();
}

class _ShowroomScreenState extends State<ShowroomScreen> {
  List<ProductListItem> _products = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products = await ApiService.instance.showroomProducts();
      if (!mounted) return;
      setState(() {
        _products = products;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'The showroom'),
      body: _loading
          ? const LarkLoading()
          : _error != null
              ? LarkErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: AppColors.ink,
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 36),
                    children: [
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF111111), Color(0xFF34302B)],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Eyebrow('A more personal way to explore', color: AppColors.goldOnDark, dot: true),
                            const SizedBox(height: 12),
                            Text('Come closer.\nTurn every detail.',
                                style: AppType.display(Colors.white).copyWith(fontSize: 34, height: 1.08)),
                            const SizedBox(height: 10),
                            Text(
                              'Swipe through the latest pieces. Touch and turn the rack to discover every angle.',
                              style: AppType.bodyMd(Colors.white.withOpacity(.76)),
                            ),
                          ],
                        ),
                      ),
                      if (_products.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(children: [
                            const Icon(Icons.checkroom_outlined, size: 38, color: AppColors.subtext),
                            const SizedBox(height: 12),
                            Text('The showroom is being refreshed',
                                style: AppType.headlineMd(AppColors.ink)),
                            const SizedBox(height: 6),
                            Text('New pieces will appear here as soon as they are available.',
                                textAlign: TextAlign.center, style: AppType.bodyMd(AppColors.subtext)),
                          ]),
                        )
                      else ...[
                        InteractiveRack(
                          products: _products.take(18).toList(),
                          title: 'The collection, in motion',
                          subtitle: 'Swipe to browse · Touch to turn',
                        ),
                        const SizedBox(height: 28),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(children: [
                            Expanded(
                              child: Text('Explore every piece',
                                  style: AppType.headlineLgMobile(AppColors.ink)),
                            ),
                            Text('${_products.length} pieces',
                                style: AppType.labelBadge(AppColors.subtext)),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        for (final product in _products.take(12))
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: SizedBox(
                              width: 58,
                              height: 72,
                              child: product.imageUrl == null || product.imageUrl!.isEmpty
                                  ? const ImageFallback()
                                  : Image.network(product.imageUrl!, fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const ImageFallback()),
                            ),
                            title: Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w600)),
                            subtitle: Text('KSh ${product.price}', style: AppType.bodySm(AppColors.ink)),
                            trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                            onTap: () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: product.slug))),
                          ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
