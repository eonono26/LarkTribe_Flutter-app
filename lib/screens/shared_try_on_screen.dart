import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'product_detail_screen.dart';

/// Public, read-only view of a shared AI try-on look.
class SharedTryOnScreen extends StatefulWidget {
  final String token;
  const SharedTryOnScreen({super.key, required this.token});

  @override
  State<SharedTryOnScreen> createState() => _SharedTryOnScreenState();
}

class _SharedTryOnScreenState extends State<SharedTryOnScreen> {
  late Future<Map<String, dynamic>> _look;

  @override
  void initState() {
    super.initState();
    _look = ApiService.instance.sharedTryOn(widget.token);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'A LarkTribe look'),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _look,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LarkLoading();
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.link_off, size: 40, color: AppColors.subtext),
                  const SizedBox(height: 14),
                  Text('This look is no longer available',
                      textAlign: TextAlign.center, style: AppType.headlineMd(AppColors.ink)),
                  const SizedBox(height: 8),
                  Text('The owner may have turned off sharing or the link may have expired.',
                      textAlign: TextAlign.center, style: AppType.bodyMd(AppColors.subtext)),
                ]),
              ),
            );
          }
          final look = snapshot.data!;
          final image = look['result_url']?.toString() ?? '';
          final slug = look['product_slug']?.toString() ?? '';
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
            children: [
              const Eyebrow('Shared fitting-room moment', dot: true),
              const SizedBox(height: 12),
              Text(look['product_name']?.toString() ?? 'Styled by LarkTribe',
                  style: AppType.display(AppColors.ink).copyWith(fontSize: 32)),
              if ((look['color']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(look['color'].toString(), style: AppType.bodyMd(AppColors.subtext)),
              ],
              const SizedBox(height: 18),
              AspectRatio(
                aspectRatio: .78,
                child: image.isEmpty
                    ? const ImageFallback()
                    : Image.network(
                        ApiService.instance.absoluteMediaUrl(image),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const ImageFallback(),
                      ),
              ),
              const SizedBox(height: 18),
              Text('Discover the piece', style: AppType.headlineMd(AppColors.ink)),
              const SizedBox(height: 7),
              Text('Explore the original item and create a look of your own.',
                  style: AppType.bodyMd(AppColors.subtext)),
              if (slug.isNotEmpty) ...[
                const SizedBox(height: 16),
                InkButton(
                  'Shop this piece',
                  trailingIcon: Icons.arrow_forward,
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: slug))),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
