import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'product_detail_screen.dart';

class FashionStudioScreen extends StatefulWidget {
  const FashionStudioScreen({super.key});

  @override
  State<FashionStudioScreen> createState() => _FashionStudioScreenState();
}

class _FashionStudioScreenState extends State<FashionStudioScreen> {
  final _search = TextEditingController();
  final _qr = TextEditingController();
  final _outfitName = TextEditingController(text: 'My outfit');
  final _occasion = TextEditingController(text: 'Everyday');
  final _category = TextEditingController();
  final _maxPrice = TextEditingController();
  final _scanner = MobileScannerController();
  final _picker = ImagePicker();
  File? _tryOnPhoto;
  bool _photoConsent = false;
  bool _multiTryOnEnabled = false;
  List<String> _tryOnResults = [];
  List<ProductListItem> _results = [];
  List<ProductListItem> _selected = [];
  List<Map<String, dynamic>> _wardrobe = [];
  List<Map<String, dynamic>> _outfits = [];
  List<Map<String, dynamic>> _scenes = [];
  List<ProductListItem> _suggestions = [];
  ProductListItem? _qrProduct;
  Map<String, dynamic>? _qrScene;
  bool _loading = false;
  bool _scanning = false;
  bool _resolving = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _qr.dispose();
    _outfitName.dispose();
    _occasion.dispose();
    _category.dispose();
    _maxPrice.dispose();
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final config = await ApiService.instance.fashionStudioConfig();
      final scenes = await ApiService.instance.fashionArScenes();
      final wardrobe = ApiService.instance.isLoggedIn
          ? await ApiService.instance.fashionWardrobe()
          : <Map<String, dynamic>>[];
      final outfits = ApiService.instance.isLoggedIn
          ? await ApiService.instance.fashionOutfits()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _multiTryOnEnabled = config['multi_garment_ai_tryon'] == true;
        _scenes = scenes;
        _wardrobe = wardrobe;
        _outfits = outfits;
      });
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    }
  }

  Future<void> _searchProducts() async {
    if (_search.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      final page = await ApiService.instance.productsPage(search: _search.text.trim());
      if (mounted) setState(() => _results = page.items);
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(ProductListItem product) {
    setState(() {
      if (_selected.any((p) => p.id == product.id)) {
        _selected.removeWhere((p) => p.id == product.id);
      } else if (_selected.length < 8) {
        _selected.add(product);
      } else {
        _message = 'An outfit can contain up to 8 products.';
      }
    });
  }

  Future<void> _shareOutfit(Map<String, dynamic> outfit) async {
    final token = outfit['share_token']?.toString() ?? '';
    if (token.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: 'https://larktribe.com/fashion-studio/outfits/shared/$token'));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Share link copied.')));
  }

  Future<void> _saveOutfit() async {
    if (!ApiService.instance.isLoggedIn) {
      setState(() => _message = 'Sign in to save your outfits.');
      return;
    }
    if (_selected.isEmpty) {
      setState(() => _message = 'Choose at least one product.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiService.instance.fashionOutfitSave(
        name: _outfitName.text.trim().isEmpty ? 'My outfit' : _outfitName.text.trim(),
        productIds: _selected.map((p) => p.id).toList(),
        isPublic: true,
      );
      await _load();
      if (mounted) setState(() {
        _selected = [];
        _message = 'Outfit saved to your collection.';
      });
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }


  Future<void> _pickTryOnPhoto() async {
    final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (image != null && mounted) setState(() => _tryOnPhoto = File(image.path));
  }

  Future<void> _runOutfitTryOn() async {
    if (!_multiTryOnEnabled) {
      setState(() => _message = 'Multi-item try-on is not enabled by the store yet.');
      return;
    }
    if (_selected.length < 2 || _tryOnPhoto == null || !_photoConsent) {
      setState(() => _message = 'Select at least two garments, upload a full-body photo and give consent.');
      return;
    }
    setState(() { _loading = true; _tryOnResults = []; });
    try {
      var job = await ApiService.instance.fashionOutfitTryOnCreate(
        _tryOnPhoto!, _selected.map((p) => p.id).toList(), consent: true,
      );
      for (var i = 0; i < 75 && (job['status'] == 'pending' || job['status'] == 'processing'); i++) {
        await Future.delayed(const Duration(seconds: 4));
        job = await ApiService.instance.fashionOutfitTryOnGet(job['id'] as int);
      }
      final urls = (job['result_urls'] as List? ?? []).map((v) => v.toString()).toList();
      if (job['status'] != 'done' || urls.isEmpty) {
        throw ApiException(job['error']?.toString() ?? 'The outfit preview did not complete.');
      }
      if (mounted) setState(() {
        _tryOnResults = urls;
        _message = 'Outfit preview ready. Provider credits used: ${job['credits_used'] ?? 0}.';
      });
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addWardrobe(ProductListItem product) async {
    if (!ApiService.instance.isLoggedIn) {
      setState(() => _message = 'Sign in to build your digital wardrobe.');
      return;
    }
    try {
      await ApiService.instance.fashionWardrobeAdd(product.id);
      await _load();
      if (mounted) setState(() => _message = 'Added to your wardrobe.');
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    }
  }

  Future<void> _getStylist() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.instance.fashionStylist(
        occasion: _occasion.text.trim(),
        category: _category.text.trim(),
        maxPrice: double.tryParse(_maxPrice.text.trim()),
      );
      final products = (data['products'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ProductListItem.fromJson)
          .toList();
      if (mounted) setState(() {
        _suggestions = products;
        _message = data['message']?.toString();
      });
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolveQr(String code) async {
    if (_resolving || code.trim().isEmpty) return;
    setState(() {
      _resolving = true;
      _loading = true;
      _scanning = false;
    });
    await _scanner.stop();
    try {
      final data = await ApiService.instance.fashionResolveQr(code.trim());
      if (data['type'] == 'ar_scene' && data['scene'] is Map) {
        if (mounted) setState(() {
          _qrScene = (data['scene'] as Map).cast<String, dynamic>();
          _qrProduct = null;
          _message = 'AR campaign scene found.';
        });
      } else {
        final product = ProductListItem.fromJson((data['product'] as Map).cast<String, dynamic>());
        if (mounted) setState(() {
          _qrProduct = product;
          _qrScene = null;
          _message = data['ar_available'] == true
              ? 'Product found. Its existing 3D model is available.'
              : 'Product found. No 3D model has been published for this product yet.';
        });
      }
    } catch (e) {
      if (mounted) setState(() {
        _qrProduct = null;
        _message = e.toString();
      });
    } finally {
      if (mounted) setState(() {
        _resolving = false;
        _loading = false;
      });
    }
  }

  Widget _productTile(ProductListItem p) {
    final selected = _selected.any((x) => x.id == p.id);
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: p.slug))),
      child: Container(
        width: 164,
        margin: const EdgeInsets.only(right: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: .76,
            child: p.imageUrl != null
                ? Image.network(ApiService.instance.absoluteMediaUrl(p.imageUrl), fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: AppColors.surface))
                : Container(color: AppColors.surface),
          ),
          const SizedBox(height: 7),
          Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodySm(AppColors.ink)),
          Text('KES ${p.price}', style: AppType.bodySm(AppColors.subtext)),
          const SizedBox(height: 6),
          Wrap(spacing: 5, children: [
            TextButton(
              onPressed: () => _toggle(p),
              child: Text(selected ? 'SELECTED' : 'ADD TO OUTFIT', style: AppType.labelBadge(AppColors.ink)),
            ),
            TextButton(
              onPressed: () => _addWardrobe(p),
              child: Text('WARDROBE +', style: AppType.labelBadge(AppColors.ink)),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _sectionTitle(String eyebrow, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(eyebrow.toUpperCase(), style: AppType.labelBadge(AppColors.subtext)),
      const SizedBox(height: 4),
      Text(title, style: AppType.headlineLg(AppColors.ink)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final signedIn = ApiService.instance.isLoggedIn;
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(title: const Text('Fashion Studio')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          Text('DISCOVER · STYLE · SAVE', style: AppType.labelBadge(AppColors.subtext)),
          const SizedBox(height: 8),
          Text('Your digital fashion space', style: AppType.display(AppColors.ink).copyWith(fontSize: 34)),
          const SizedBox(height: 10),
          Text('Build outfits from the live collection, save your wardrobe and scan LarkTribe product QR codes.',
              style: AppType.bodyMd(AppColors.subtext)),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Container(color: AppColors.surface, padding: const EdgeInsets.all(12), child: Text(_message!, style: AppType.bodySm(AppColors.ink))),
          ],
          const SizedBox(height: 28),
          _sectionTitle('01 · Mix and match', 'Outfit builder'),
          Row(children: [
            Expanded(child: TextField(controller: _search, decoration: const InputDecoration(hintText: 'Search collection'))),
            IconButton(onPressed: _loading ? null : _searchProducts, icon: const Icon(Icons.search)),
          ]),
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(height: 300, child: ListView(scrollDirection: Axis.horizontal, children: _results.map(_productTile).toList())),
          ],
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('${_selected.length} pieces selected', style: AppType.bodySm(AppColors.ink)),
            TextField(controller: _outfitName, decoration: const InputDecoration(labelText: 'Outfit name')),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _loading ? null : _saveOutfit, child: const Text('SAVE OUTFIT')),
          ],
          if (_selected.length >= 2) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.white, border: Border.all(color: AppColors.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('AI COMPLETE-OUTFIT TRY-ON', style: AppType.labelBadge(AppColors.subtext)),
                const SizedBox(height: 6),
                Text(_multiTryOnEnabled
                    ? 'Try your selected garments together on your own full-body photo.'
                    : 'This experimental provider feature is currently disabled by the store.',
                    style: AppType.bodySm(AppColors.subtext)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickTryOnPhoto,
                  icon: const Icon(Icons.photo_outlined),
                  label: Text(_tryOnPhoto == null ? 'CHOOSE FULL-BODY PHOTO' : 'CHANGE PHOTO'),
                ),
                if (_tryOnPhoto != null) Text('Photo selected', style: AppType.bodySm(AppColors.success)),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _photoConsent,
                  onChanged: (v) => setState(() => _photoConsent = v == true),
                  title: const Text('I consent to sending my photo and selected garment images to FASHN for this preview.'),
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _loading || !_multiTryOnEnabled ? null : _runOutfitTryOn,
                    child: const Text('GENERATE COMPLETE OUTFIT'),
                  ),
                ),
                ..._tryOnResults.map((url) => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text('Preview image could not be loaded.'),
                  ),
                )),
                Text('AI previews are visual simulations, not fit guarantees. Your original photo is sent to FASHN for this request and is not saved by LarkTribe.',
                    style: AppType.bodySm(AppColors.subtext)),
              ]),
            ),
          ],
          const SizedBox(height: 30),
          _sectionTitle('02 · Personal styling', 'Ask the stylist'),
          TextField(controller: _occasion, decoration: const InputDecoration(labelText: 'Occasion')),
          TextField(controller: _category, decoration: const InputDecoration(labelText: 'Category (optional)')),
          TextField(controller: _maxPrice, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Maximum price · KES')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _loading ? null : _getStylist, child: const Text('FIND AVAILABLE PIECES')),
          if (_suggestions.isNotEmpty) SizedBox(height: 300, child: ListView(scrollDirection: Axis.horizontal, children: _suggestions.map(_productTile).toList())),
          const SizedBox(height: 30),
          _sectionTitle('03 · Personal collection', 'Digital wardrobe'),
          if (!signedIn)
            Text('Sign in to save and manage wardrobe pieces.', style: AppType.bodySm(AppColors.subtext))
          else if (_wardrobe.isEmpty)
            Text('Add products from the collection to start your wardrobe.', style: AppType.bodySm(AppColors.subtext))
          else
            ..._wardrobe.map((entry) {
              final productJson = entry['product'];
              if (productJson is! Map) return const SizedBox.shrink();
              final product = ProductListItem.fromJson(productJson.cast<String, dynamic>());
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: product.imageUrl == null ? const Icon(Icons.checkroom) : Image.network(ApiService.instance.absoluteMediaUrl(product.imageUrl), width: 52, fit: BoxFit.cover),
                title: Text(product.name),
                subtitle: Text(entry['color']?.toString().isNotEmpty == true ? entry['color'].toString() : 'Saved wardrobe piece'),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                  await ApiService.instance.fashionWardrobeDelete(entry['id'] as int);
                  await _load();
                }),
              );
            }),
          const SizedBox(height: 30),
          _sectionTitle('04 · Saved combinations', 'Your outfits'),
          if (!signedIn)
            Text('Sign in to access saved outfits.', style: AppType.bodySm(AppColors.subtext))
          else if (_outfits.isEmpty)
            Text('Your saved outfits will appear here.', style: AppType.bodySm(AppColors.subtext))
          else
            ..._outfits.map((outfit) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(outfit['name']?.toString() ?? 'Saved outfit'),
              subtitle: Text('${(outfit['product_ids'] as List? ?? []).length} pieces'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if ((outfit['share_token']?.toString() ?? '').isNotEmpty)
                  IconButton(icon: const Icon(Icons.share_outlined), onPressed: () => _shareOutfit(outfit)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                  await ApiService.instance.fashionOutfitDelete(outfit['id'] as int);
                  await _load();
                }),
              ]),
            )),
          const SizedBox(height: 30),
          _sectionTitle('05 · Scan and discover', 'QR product finder'),
          TextField(controller: _qr, decoration: const InputDecoration(labelText: 'Paste QR content or product slug')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _loading ? null : () => _resolveQr(_qr.text), child: const Text('LOOK UP PRODUCT')),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () async {
              setState(() => _scanning = !_scanning);
              if (_scanning) { await _scanner.start(); } else { await _scanner.stop(); }
            },
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(_scanning ? 'CLOSE SCANNER' : 'OPEN CAMERA SCANNER'),
          ),
          if (_scanning)
            SizedBox(
              height: 280,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: MobileScanner(
                  controller: _scanner,
                  onDetect: (capture) {
                    if (capture.barcodes.isNotEmpty) {
                      final value = capture.barcodes.first.rawValue;
                      if (value != null && value.isNotEmpty) {
                        _qr.text = value;
                        _resolveQr(value);
                      }
                    }
                  },
                ),
              ),
            ),
          if (_qrScene != null) ...[
            const SizedBox(height: 10),
            Text(_qrScene!['title']?.toString() ?? 'AR fashion scene', style: AppType.headlineMd(AppColors.ink)),
            if ((_qrScene!['model_url']?.toString() ?? '').isNotEmpty)
              SizedBox(
                height: 300,
                child: ModelViewer(
                  src: _qrScene!['model_url'].toString(),
                  alt: _qrScene!['title']?.toString() ?? 'AR fashion scene',
                  ar: true,
                  arModes: const ['scene-viewer', 'quick-look', 'webxr'],
                  cameraControls: true,
                  autoRotate: true,
                  backgroundColor: Colors.white,
                ),
              ),
            if ((_qrScene!['video_url']?.toString() ?? '').isNotEmpty)
              TextButton(
                onPressed: () => launchUrl(Uri.parse(_qrScene!['video_url'].toString()), mode: LaunchMode.externalApplication),
                child: const Text('WATCH FASHION MOMENT'),
              ),
            if ((_qrScene!['product_slug']?.toString() ?? '').isNotEmpty)
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ProductDetailScreen(slug: _qrScene!['product_slug'].toString()),
                )),
                child: Text(_qrScene!['cta_label']?.toString() ?? 'SHOP THIS LOOK'),
              ),
          ],
          if (_qrProduct != null) ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _qrProduct!.imageUrl == null ? const Icon(Icons.checkroom) : Image.network(ApiService.instance.absoluteMediaUrl(_qrProduct!.imageUrl), width: 54, fit: BoxFit.cover),
            title: Text(_qrProduct!.name),
            subtitle: Text('KES ${_qrProduct!.price} · Open to view product AR if available'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: _qrProduct!.slug))),
          ),
          const SizedBox(height: 30),
          _sectionTitle('06 · Campaign experiences', 'AR fashion moments'),
          if (_scenes.isEmpty)
            Text('No AR campaign scenes have been published yet.', style: AppType.bodySm(AppColors.subtext))
          else
            ..._scenes.map((scene) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.view_in_ar_outlined),
              title: Text(scene['title']?.toString() ?? 'AR scene'),
              subtitle: Text(scene['description']?.toString() ?? ''),
              trailing: IconButton(
                icon: const Icon(Icons.qr_code_2_outlined, size: 20),
                onPressed: () async {
                  final marker = scene['marker_code']?.toString() ?? '';
                  if (marker.isEmpty) return;
                  await Clipboard.setData(ClipboardData(text: 'LARKTRIBE-AR:$marker'));
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AR QR payload copied.')));
                },
              ),
              onTap: () async {
                final productSlug = scene['product_slug']?.toString() ?? '';
                if (productSlug.isNotEmpty) {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: productSlug)));
                  return;
                }
                final url = scene['video_url']?.toString().isNotEmpty == true
                    ? scene['video_url'].toString()
                    : scene['model_url']?.toString() ?? '';
                if (url.isNotEmpty) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              },
            )),
          const SizedBox(height: 18),
          Text('AI previews are visual simulations, not fit guarantees. Multi-item AI generation and physical RFID mirrors are not enabled until their provider and hardware requirements are verified.',
              style: AppType.bodySm(AppColors.subtext)),
          if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}
