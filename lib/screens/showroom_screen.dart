import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/model_stage.dart';
import 'product_detail_screen.dart';

/// "THE COLLECTION, IN THE ROUND" — shows only products whose backend
/// record has a generated GLB (and USDZ for iOS AR).
class ShowroomScreen extends StatefulWidget {
  const ShowroomScreen({super.key});

  @override
  State<ShowroomScreen> createState() => _ShowroomScreenState();
}

class _ShowroomScreenState extends State<ShowroomScreen> {
  bool _loading = true;
  bool _failed = false;
  List<ProductListItem> _items = [];
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final list = await ApiService.instance.products(has3d: true, ordering: '-updated_at');
      if (!mounted) return;
      setState(() {
        _items = list.where((p) => p.has3d).toList();
        _index = 0;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  String _sentence(String s) {
    final t = s.trim().toLowerCase();
    return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: AppColors.ink, strokeWidth: 1.5));
    } else if (_failed) {
      body = LarkErrorState(onRetry: _load);
    } else if (_items.isEmpty) {
      body = const LarkEmptyState(
        icon: Icons.view_in_ar_outlined,
        title: 'No 3D models yet',
        message: 'Models appear here as soon as they are generated for a product.',
      );
    } else {
      final cur = _items[_index.clamp(0, _items.length - 1)];
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Text('THE COLLECTION, IN THE ROUND',
              textAlign: TextAlign.center, style: AppType.headlineLgMobile(AppColors.ink)),
          const SizedBox(height: 10),
          Text('DRAG TO SPIN',
              textAlign: TextAlign.center, style: AppType.labelCaps(AppColors.subtext)),
          const SizedBox(height: 24),
          ModelStage(
            glbUrl: cur.modelGlbUrl,
            usdzUrl: cur.modelUsdzUrl,
            poster: cur.imageUrl,
            alt: _sentence(cur.name),
            height: MediaQuery.of(context).size.height * 0.52,
          ),
          const SizedBox(height: 20),
          Text(_sentence(cur.name), style: AppType.headlineSm(AppColors.ink)),
          const SizedBox(height: 14),
          if (_items.length > 1)
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final on = i == _index;
                  return GestureDetector(
                    onTap: () => setState(() => _index = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: on ? AppColors.ink : Colors.transparent,
                        border: Border.all(color: on ? AppColors.ink : AppColors.line),
                      ),
                      child: Text(_sentence(_items[i].name),
                          style: AppType.bodySm(on ? Colors.white : AppColors.ink)),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: cur.slug))),
            child: const Text('VIEW PRODUCT'),
          ),
        ],
      );
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const AtelierAppBar(title: '3D Room'),
      body: body,
    );
  }
}
