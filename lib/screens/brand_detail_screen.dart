import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

class BrandDetailScreen extends StatefulWidget {
  final int brandId;
  const BrandDetailScreen({super.key, required this.brandId});
  @override
  State<BrandDetailScreen> createState() => _BrandDetailScreenState();
}

class _BrandDetailScreenState extends State<BrandDetailScreen> {
  Brand? _brand;
  List<ProductListItem> _products = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiService.instance.brandProducts(widget.brandId);
      final brand = Brand.fromJson((data['brand'] as Map).cast<String, dynamic>());
      final products = (data['products'] as List? ?? const [])
        .whereType<Map>().map((p) => ProductListItem.fromJson(p.cast<String, dynamic>())).toList();
      if (mounted) setState(() { _brand = brand; _products = products; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.paper,
    appBar: AtelierAppBar(title: _brand?.name ?? 'Brand'),
    body: _loading ? const LarkLoading()
      : _error != null ? LarkErrorState(message: _error!, onRetry: _load)
      : RefreshIndicator(onRefresh: _load, child: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Container(
            color: AppColors.ink,
            padding: const EdgeInsets.fromLTRB(24, 34, 24, 30),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Eyebrow('The LarkTribe edit', color: AppColors.goldOnDark),
              const SizedBox(height: 14),
              Row(children: [
                if (_brand?.logoUrl?.isNotEmpty == true) Container(
                  width: 76, height: 76, padding: const EdgeInsets.all(8),
                  color: Colors.white, child: Image.network(ApiService.instance.absoluteMediaUrl(_brand!.logoUrl!), fit: BoxFit.contain),
                ),
                if (_brand?.logoUrl?.isNotEmpty == true) const SizedBox(width: 16),
                Expanded(child: Text(_brand?.name ?? 'Brand', style: AppType.display(Colors.white).copyWith(fontSize: 34))),
              ]),
              const SizedBox(height: 10),
              Text('${_brand?.productCount ?? _products.length} pieces in the collection', style: AppType.bodySm(Colors.white70)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 24, AppSpacing.pageGutter, 12),
            child: Row(children: [
              const Eyebrow('Shop the label'),
              const Spacer(),
              Text('${_products.length} ITEMS', style: AppType.labelBadge(AppColors.subtext)),
            ]),
          ),
          if (_products.isEmpty)
            const LarkEmptyState(icon: Icons.storefront_outlined, title: 'No pieces available', message: 'This brand has no active products right now.')
          else
            Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
              child: MasonryProducts(products: _products)),
        ],
      )),
  );
}
