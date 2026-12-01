import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/link_resolver.dart';
import '../widgets/product_row.dart';
import 'product_list_screen.dart';

/// Native campaign hub combining live promotions and the real sale catalogue.
class DealsScreen extends StatefulWidget {
  const DealsScreen({super.key});

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  List<Campaign> _campaigns = [];
  List<ProductListItem> _sale = [];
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
      final results = await Future.wait([
        ApiService.instance.campaigns(),
        ApiService.instance.onSaleProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        _campaigns = results[0] as List<Campaign>;
        _sale = results[1] as List<ProductListItem>;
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

  Widget _campaignCard(Campaign campaign) {
    final image = campaign.image;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: () => openLink(context, campaign.linkUrl),
        child: AspectRatio(
          aspectRatio: 1.65,
          child: Stack(fit: StackFit.expand, children: [
            Container(color: AppColors.stone900),
            if (image != null && image.isNotEmpty)
              Image.network(
                ApiService.instance.absoluteMediaUrl(image),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [Color(0xAA000000), Color(0x00000000)],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              top: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(campaign.title.toUpperCase(),
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: AppType.display(Colors.white).copyWith(fontSize: 25)),
                  if (campaign.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(campaign.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: AppType.bodySm(Colors.white.withOpacity(.88))),
                  ],
                  const SizedBox(height: 10),
                  Row(children: [
                    Text(campaign.ctaLabel.toUpperCase(),
                        style: AppType.labelBadge(AppColors.goldOnDark)),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward, color: Colors.white, size: 15),
                  ]),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'The edit'),
      body: _loading
          ? const LarkLoading()
          : _error != null
              ? LarkErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: AppColors.ink,
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                    children: [
                      const Eyebrow('Offers worth discovering', dot: true),
                      const SizedBox(height: 8),
                      Text('The latest edits', style: AppType.display(AppColors.ink).copyWith(fontSize: 34)),
                      const SizedBox(height: 8),
                      Text('Live campaigns, considered offers and pieces currently on sale.',
                          style: AppType.bodyMd(AppColors.subtext)),
                      const SizedBox(height: 22),
                      for (final campaign in _campaigns) _campaignCard(campaign),
                      if (_campaigns.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(18),
                          color: Colors.white,
                          child: Text('No featured campaigns at the moment. Explore the current sale below.',
                              style: AppType.bodyMd(AppColors.subtext)),
                        ),
                      const SizedBox(height: 24),
                      if (_sale.isNotEmpty)
                        ProductRow(
                          eyebrow: 'Limited time',
                          title: 'The sale edit',
                          products: _sale,
                          arrows: true,
                          onViewAll: () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => const ProductListScreen(
                                title: 'The sale edit',
                                ordering: '-discount_percentage',
                                onSale: true,
                              ))),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Text('There are no sale pieces right now. Check back for the next edit.',
                              style: AppType.bodyMd(AppColors.subtext)),
                        ),
                    ],
                  ),
                ),
    );
  }
}
