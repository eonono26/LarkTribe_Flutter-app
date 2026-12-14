import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  File? _lensPhoto;
  List<ProductListItem> _lensResults = [];
  Map<String, List<int>> _planner = {};
  List<Map<String, dynamic>> _community = [];
  Set<String> _votes = {};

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
      final communityRows = await ApiService.instance.fashionCommunity();
      final plannerRows = ApiService.instance.isLoggedIn ? await ApiService.instance.fashionPlanner() : <Map<String, dynamic>>[];
      final plannerData = <String, List<int>>{};
      for (final row in plannerRows) {
        final day = row['day']?.toString() ?? '';
        final id = int.tryParse(row['product_id']?.toString() ?? '');
        if (day.isNotEmpty && id != null) plannerData.putIfAbsent(day, () => []).add(id);
      }
      final scenes = <Map<String, dynamic>>[];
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
        _planner = plannerData;
        _community = communityRows;
        _votes = communityRows.where((row) => row['voted'] == true).map((row) => row['id'].toString()).toSet();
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


  Future<void> _pickLensPhoto() async {
    final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 88);
    if (image != null && mounted) setState(() { _lensPhoto = File(image.path); _lensResults = []; });
  }

  Future<void> _runLensSearch() async {
    if (_lensPhoto == null) { setState(() => _message = 'Choose an inspiration image first.'); return; }
    setState(() => _loading = true);
    try {
      final results = await ApiService.instance.imageSearch(_lensPhoto!);
      if (mounted) setState(() { _lensResults = results; _message = results.length.toString() + ' similar pieces found.'; });
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addPlannerPiece(String day, int productId) async {
    if (ApiService.instance.isLoggedIn) {
      try {
        await ApiService.instance.fashionPlannerAdd(day, productId);
        final rows = await ApiService.instance.fashionPlanner();
        final next = <String, List<int>>{};
        for (final row in rows) {
          final d = row['day']?.toString() ?? '';
          final id = int.tryParse(row['product_id']?.toString() ?? '');
          if (d.isNotEmpty && id != null) next.putIfAbsent(d, () => []).add(id);
        }
        if (mounted) setState(() => _planner = next);
      } catch (e) { if (mounted) setState(() => _message = e.toString()); }
      return;
    }
    final next = Map<String, List<int>>.from(_planner);
    next[day] = [...(next[day] ?? []), productId];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lt_fashion_planner', jsonEncode(next));
    if (mounted) setState(() => _planner = next);
  }

  Future<void> _publishCommunityLook() async {
    if (!ApiService.instance.isLoggedIn) { setState(() => _message = 'Sign in to publish a community look.'); return; }
    if (_selected.isEmpty) { setState(() => _message = 'Build a look before sharing it.'); return; }
    try {
      final post = await ApiService.instance.fashionCommunityPublish(
        name: _outfitName.text.trim().isEmpty ? 'Community look' : _outfitName.text.trim(),
        occasion: _occasion.text.trim(),
        productIds: _selected.map((p) => p.id).toList(),
      );
      if (mounted) setState(() { _community = [post, ..._community]; _message = 'Your look is now shared with LarkTribe shoppers.'; });
    } catch (e) { if (mounted) setState(() => _message = e.toString()); }
  }

  Future<void> _voteCommunity(String id) async {
    if (!ApiService.instance.isLoggedIn) { setState(() => _message = 'Sign in to vote for community looks.'); return; }
    final lookId = int.tryParse(id);
    if (lookId == null) return;
    try {
      final result = await ApiService.instance.fashionCommunityVote(lookId);
      final rows = _community.map((post) => post['id'].toString() == id
          ? {...post, 'votes': result['votes'], 'voted': result['voted']}
          : post).toList();
      final nextVotes = Set<String>.from(_votes);
      if (result['voted'] == true) { nextVotes.add(id); } else { nextVotes.remove(id); }
      if (mounted) setState(() { _votes = nextVotes; _community = rows; });
    } catch (e) { if (mounted) setState(() => _message = e.toString()); }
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
          const SizedBox(height: 30),
          _sectionTitle('05 · Plan your style', 'Weekly outfit planner'),
          Text('Your plan is saved on this device. Add pieces to each day as you build your week.', style: AppType.bodySm(AppColors.subtext)),
          ...['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].map((day) => Card(
            elevation: 0, color: AppColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(day.toUpperCase(), style: AppType.labelBadge(AppColors.subtext)),
                const SizedBox(height: 5),
                Text((_planner[day] ?? []).length.toString() + ' planned pieces', style: AppType.bodySm(AppColors.ink)),
                if ((_planner[day] ?? []).isNotEmpty)
                  Wrap(spacing: 5, children: (_planner[day] ?? []).map((id) => Chip(label: Text('Piece ' + id.toString()))).toList()),
                DropdownButton<int>(
                  isExpanded: true, hint: const Text('Add a piece to this day'),
                  items: _products.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (id) { if (id != null) _addPlannerPiece(day, id); },
                ),
              ]),
            ),
          )),
          const SizedBox(height: 30),
          _sectionTitle('06 · Share your style', 'Community looks'),
          Text('Publish your selected pieces in Outfit Builder and vote for looks shared on this device.', style: AppType.bodySm(AppColors.subtext)),
          OutlinedButton(onPressed: _publishCommunityLook, child: const Text('PUBLISH MY SELECTED LOOK')),
          if (_community.isEmpty) Text('No looks shared yet. Create the first one.', style: AppType.bodySm(AppColors.subtext)),
          ..._community.map((post) {
            final postId = post['id'].toString();
            final ids = (post['product_ids'] as List? ?? []).map((v) => int.tryParse(v.toString())).whereType<int>().toList();
            final pieces = _products.where((p) => ids.contains(p.id)).toList();
            final voted = _votes.contains(postId);
            return Card(
              elevation: 0, color: AppColors.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(post['occasion']?.toString() ?? 'STYLE LOOK', style: AppType.labelBadge(AppColors.subtext)),
                  const SizedBox(height: 5),
                  Text(post['name']?.toString() ?? 'Community look', style: AppType.headlineMd(AppColors.ink)),
                  if (pieces.isNotEmpty) SizedBox(height: 280, child: ListView(scrollDirection: Axis.horizontal, children: pieces.map(_productTile).toList())),
                  OutlinedButton(onPressed: () => _voteCommunity(postId), child: Text((voted ? '♥ VOTED' : '♡ VOTE') + ' · ' + (post['votes'] ?? 0).toString())),
                ]),
              ),
            );
          }),
          const SizedBox(height: 30),
          _sectionTitle('07 · Find your inspiration', 'Fashion lens'),
          Text('Upload an inspiration image to find visually similar pieces in the LarkTribe catalogue.', style: AppType.bodySm(AppColors.subtext)),
          OutlinedButton.icon(onPressed: _pickLensPhoto, icon: const Icon(Icons.image_search_outlined), label: Text(_lensPhoto == null ? 'CHOOSE INSPIRATION IMAGE' : 'CHANGE IMAGE')),
          if (_lensPhoto != null) Image.file(_lensPhoto!, height: 240, fit: BoxFit.contain),
          ElevatedButton(onPressed: _loading ? null : _runLensSearch, child: const Text('FIND SIMILAR PIECES')),
          if (_lensResults.isNotEmpty) SizedBox(height: 300, child: ListView(scrollDirection: Axis.horizontal, children: _lensResults.map(_productTile).toList())),
          const SizedBox(height: 18),
          Text('Fashion Studio experiences are 2D. AI previews are visual simulations, not fit guarantees.', style: AppType.bodySm(AppColors.subtext)),
          if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}
