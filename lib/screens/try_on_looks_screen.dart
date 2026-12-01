import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'product_detail_screen.dart';

/// Saved AI try-on results with native share-link controls.
class TryOnLooksScreen extends StatefulWidget {
  const TryOnLooksScreen({super.key});

  @override
  State<TryOnLooksScreen> createState() => _TryOnLooksScreenState();
}

class _TryOnLooksScreenState extends State<TryOnLooksScreen> {
  List<Map<String, dynamic>> _looks = [];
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
      final looks = await ApiService.instance.tryOnLooks();
      if (!mounted) return;
      setState(() {
        _looks = looks;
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

  Future<void> _share(Map<String, dynamic> look) async {
    final id = (look['id'] as num?)?.toInt();
    if (id == null) return;
    final enable = look['is_shared'] != true;
    try {
      final updated = await ApiService.instance.tryOnShare(id, enable);
      if (!mounted) return;
      setState(() {
        final index = _looks.indexWhere((item) => item['id'] == id);
        if (index >= 0) _looks[index] = updated;
      });
      if (enable) {
        final path = updated['share_path']?.toString() ?? '';
        final parts = path.split('/').where((part) => part.isNotEmpty).toList();
        final token = parts.isEmpty ? null : parts.last;
        if (token == null || token.isEmpty) {
          throw ApiException('The share link was not returned. Please try again.');
        }
        final link = 'https://larktribe.com/look/$token';
        await Clipboard.setData(ClipboardData(text: link));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Private look link copied. Anyone with the link can view it.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sharing turned off for this look.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _lookCard(Map<String, dynamic> look) {
    final image = look['result_url']?.toString() ?? '';
    final name = look['product_name']?.toString() ?? 'Your LarkTribe look';
    final color = look['color']?.toString() ?? '';
    final slug = look['product_slug']?.toString() ?? '';
    final shared = look['is_shared'] == true;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: .76,
            child: image.isEmpty
                ? const ImageFallback()
                : Image.network(
                    ApiService.instance.absoluteMediaUrl(image),
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    errorBuilder: (_, __, ___) => const ImageFallback(),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 12, 11, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: AppType.headlineSm(AppColors.ink).copyWith(fontSize: 15)),
                if (color.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(color, style: AppType.bodySm(AppColors.subtext)),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _share(look),
                    icon: Icon(shared ? Icons.link_off : Icons.ios_share, size: 16),
                    label: Text(shared ? 'Turn off link' : 'Share look'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: AppType.labelBadge(AppColors.ink).copyWith(letterSpacing: .5),
                    ),
                  ),
                ),
                if (slug.isNotEmpty)
                  TextButton(
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: slug))),
                    child: const Text('VIEW PIECE'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'Your saved looks'),
      body: _loading
          ? const LarkLoading()
          : _error != null
              ? LarkErrorState(message: _error!, onRetry: _load)
              : _looks.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 90),
                        const Icon(Icons.auto_awesome_outlined, size: 42, color: AppColors.goldDeep),
                        const SizedBox(height: 16),
                        Center(child: Text('Your fitting-room moments live here',
                            style: AppType.headlineMd(AppColors.ink))),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 36),
                          child: Text(
                            'Try on a piece, save the result and build a lookbook you can revisit or share.',
                            textAlign: TextAlign.center,
                            style: AppType.bodyMd(AppColors.subtext),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: TextButton.icon(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('EXPLORE THE COLLECTION'),
                          ),
                        ),
                      ],
                    )
                  : RefreshIndicator(
                      color: AppColors.ink,
                      onRefresh: _load,
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: _looks.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 14,
                          childAspectRatio: .53,
                        ),
                        itemBuilder: (_, index) => _lookCard(_looks[index]),
                      ),
                    ),
    );
  }
}
