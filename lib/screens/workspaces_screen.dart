import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_gate.dart';
import '../widgets/common.dart';

/// Native entry point for vendor, driver and platform-admin workspaces.
/// Every mutation is sent to the existing role-protected Django endpoint.
class WorkspacesScreen extends StatefulWidget {
  final String initialSection;
  const WorkspacesScreen({super.key, this.initialSection = 'overview'});
  @override
  State<WorkspacesScreen> createState() => _WorkspacesScreenState();
}

class _WorkspacesScreenState extends State<WorkspacesScreen> {
  UserProfile? _user;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _vendor = {};
  Map<String, dynamic> _vendorStats = {};
  List<Map<String, dynamic>> _vendorProducts = [];
  List<Map<String, dynamic>> _vendorOrders = [];
  List<Map<String, dynamic>> _vendorCoupons = [];
  List<Map<String, dynamic>> _pricingSuggestions = [];
  List<Map<String, dynamic>> _demandForecast = [];
  final _couponCode = TextEditingController();
  final _couponPercent = TextEditingController();
  final _couponAmount = TextEditingController();
  final _couponExpiry = TextEditingController();
  Timer? _locationTimer;
  File? _storeLogo;
  Map<String, dynamic> _driver = {};
  List<Map<String, dynamic>> _myDeliveries = [];
  List<Map<String, dynamic>> _availableDeliveries = [];
  Map<String, dynamic> _admin = {};
  Map<String, dynamic> _adminAi = {};
  String _logoUrl = '';
  File? _brandingLogo;
  String _adminSection = 'overview';
  List<Map<String, dynamic>> _adminRows = [];
  bool _acting = false;

  final _storeName = TextEditingController();
  final _storeSlug = TextEditingController();
  final _storeDescription = TextEditingController();
  final _productName = TextEditingController();
  final _productPrice = TextEditingController();
  final _productComparePrice = TextEditingController();
  final _productStock = TextEditingController(text: '1');
  final _productDescription = TextEditingController();
  final _productCategory = TextEditingController();
  List<File> _productImages = [];
  List<Category> _vendorCategories = [];
  List<AgeGroup> _vendorAgeGroups = [];
  final Set<int> _selectedAgeGroupIds = {};
  int? _selectedCategoryId;
  String _productGender = 'unisex';
  final _productSku = TextEditingController();

  @override
  void initState() { super.initState(); _bootstrap(); }

  @override
  void dispose() {
    _storeName.dispose(); _storeSlug.dispose(); _storeDescription.dispose();
    _productName.dispose(); _productPrice.dispose(); _productComparePrice.dispose(); _productStock.dispose();
    _productDescription.dispose(); _productCategory.dispose(); _productSku.dispose();
    _couponCode.dispose(); _couponPercent.dispose(); _couponAmount.dispose(); _couponExpiry.dispose();
    _locationTimer?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() { _loading = true; _error = null; });
    try {
      final api = ApiService.instance;
      final user = await api.me();
      if (!mounted) return;
      if (user == null) {
        setState(() { _user = null; _loading = false; });
        return;
      }
      _user = user;
      if (user.role == 'vendor') {
        await _loadVendor();
      } else if (user.role == 'driver') {
        await _loadDriver();
      } else if (user.role == 'admin' || user.role == 'staff' || user.isStaff) {
        await _loadAdmin();
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadVendor() async {
    final api = ApiService.instance;
    final values = await Future.wait([api.vendorProfile(), api.vendorDashboard(), api.vendorProducts(), api.vendorOrderItems(), api.vendorCoupons(), api.categories(), api.ageGroups()]);
    _vendor = values[0] as Map<String, dynamic>;
    _vendorStats = values[1] as Map<String, dynamic>;
    _vendorProducts = values[2] as List<Map<String, dynamic>>;
    _vendorOrders = values[3] as List<Map<String, dynamic>>;
    _vendorCoupons = values[4] as List<Map<String, dynamic>>;
    _vendorCategories = values[5] as List<Category>;
    _vendorAgeGroups = values[6] as List<AgeGroup>;
    try { _pricingSuggestions = await api.vendorPricingSuggestions(); } catch (_) { _pricingSuggestions = []; }
    try { _demandForecast = await api.vendorDemandForecast(); } catch (_) { _demandForecast = []; }
  }

  Future<void> _loadDriver() async {
    final api = ApiService.instance;
    final values = await Future.wait([
      api.driverProfile(),
      api.driverDeliveries(scope: 'mine'),
      api.driverDeliveries(scope: 'available'),
    ]);
    _driver = values[0] as Map<String, dynamic>;
    _myDeliveries = values[1] as List<Map<String, dynamic>>;
    _availableDeliveries = values[2] as List<Map<String, dynamic>>;
    if (_driver['is_online'] == true && _locationTimer == null) {
      _locationTimer = Timer.periodic(const Duration(seconds: 15), (_) => _driverLocation());
    }
  }

  Future<void> _loadAdmin() async {
    _admin = await ApiService.instance.adminOverview();
    await _loadAdminSection('overview');
    if (widget.initialSection != 'overview') await _loadAdminSection(widget.initialSection);
  }

  Future<void> _loadAdminSection(String section) async {
    final paths = <String, String>{
      'products': '/admin-panel/products/',
      'orders': '/admin-panel/orders/',
      'users': '/admin-panel/users/',
      'vendors': '/vendors/admin/',
      'dispatch': '/delivery/admin/deliveries/',
      'support': '/notifications/support-tickets/',
      'promotions': '/promotions/coupons/',
      'campaigns': '/promotions/campaigns/',
      'videos': '/promotions/showcase-videos/',
      'categories': '/admin-panel/categories/',
      'brands': '/admin-panel/brands/',
      'departments': '/admin-panel/departments/',
      'age groups': '/admin-panel/age-groups/',
      'drivers': '/delivery/admin/drivers/',
    };
    setState(() { _adminSection = section; _adminRows = []; });
    if (section == 'overview') return;
    if (section == 'ai insights') {
      try { _adminAi = await ApiService.instance.adminAIDashboard(); if (mounted) setState(() {}); }
      catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
      return;
    }
    if (section == 'branding') {
      try { final config = await ApiService.instance.publicIntegrationsConfig(); _logoUrl = config['logo_url']?.toString() ?? ''; if (mounted) setState(() {}); }
      catch (_) {}
      return;
    }
    try {
      final rows = await ApiService.instance.adminList(paths[section]!);
      if (mounted) setState(() => _adminRows = rows);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _applyVendor() async {
    if (_storeName.text.trim().isEmpty) return;
    setState(() => _acting = true);
    try {
      final slug = _storeSlug.text.trim().isEmpty
        ? _storeName.text.toLowerCase().trim().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '')
        : _storeSlug.text.trim();
      await ApiService.instance.vendorApply(storeName: _storeName.text.trim(), slug: slug, description: _storeDescription.text.trim(), logo: _storeLogo);
      await _bootstrap();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor application submitted.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted) setState(() => _acting = false); }
  }

  Future<void> _createProduct() async {
    final categoryId = _selectedCategoryId ?? int.tryParse(_productCategory.text.trim());
    final price = double.tryParse(_productPrice.text.trim());
    final stock = int.tryParse(_productStock.text.trim());
    if (_productName.text.trim().isEmpty || categoryId == null || price == null || stock == null || _productSku.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a product name, category, valid price, stock and unique SKU.')));
      return;
    }
    setState(() => _acting = true);
    try {
      final p = await ApiService.instance.vendorSaveProduct({
        'name': _productName.text.trim(), 'description': _productDescription.text.trim(),
        'category': categoryId, 'price': price, 'stock': stock, 'gender': _productGender,
        'age_groups': _selectedAgeGroupIds.toList(),
        if (_productComparePrice.text.trim().isNotEmpty) 'compare_at_price': double.tryParse(_productComparePrice.text.trim()),
        if (_productSku.text.trim().isNotEmpty) 'sku': _productSku.text.trim(),
      });
      if (_productImages.isNotEmpty && p['id'] is num) {
        final id = (p['id'] as num).toInt();
        for (var i = 0; i < _productImages.length; i++) {
          await ApiService.instance.vendorUploadProductImage(id, _productImages[i], primary: i == 0, view: i == 0 ? 'front' : i == 1 ? 'back' : 'other');
        }
      }
      _productName.clear(); _productPrice.clear(); _productStock.text = '1';
      _productDescription.clear(); _productCategory.clear(); _productSku.clear(); _productComparePrice.clear(); _selectedCategoryId = null; _selectedAgeGroupIds.clear(); _productImages = [];
      await _loadVendor();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted) setState(() => _acting = false); }
  }

  Future<void> _editVendorProduct(Map<String, dynamic> product) async {
    final id = (product['id'] as num).toInt();
    final name = TextEditingController(text: product['name']?.toString() ?? '');
    final description = TextEditingController(text: product['description']?.toString() ?? '');
    final price = TextEditingController(text: product['price']?.toString() ?? '');
    final compare = TextEditingController(text: product['compare_at_price']?.toString() ?? '');
    final stock = TextEditingController(text: product['stock']?.toString() ?? '0');
    final sku = TextEditingController(text: product['sku']?.toString() ?? '');
    final rawCategory = product['category'];
    int? categoryId = rawCategory is num ? rawCategory.toInt() : rawCategory is Map ? (rawCategory['id'] as num?)?.toInt() : null;
    String gender = product['gender']?.toString() ?? 'unisex';
    final ages = <int>{};
    for (final value in (product['age_groups'] as List? ?? const [])) {
      if (value is num) ages.add(value.toInt());
      if (value is Map && value['id'] is num) ages.add((value['id'] as num).toInt());
    }
    final images = (product['images'] as List? ?? const []).whereType<Map>().map((v) => v.cast<String, dynamic>()).toList();
    final newImages = <File>[];
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) => AlertDialog(
      title: const Text('Edit product'),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Product name')),
        TextField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
        DropdownButtonFormField<int>(
          value: categoryId, decoration: const InputDecoration(labelText: 'Category'),
          items: _vendorCategories.map((v) => DropdownMenuItem(value: v.id, child: Text(v.name))).toList(),
          onChanged: (v) => setLocal(() => categoryId = v),
        ),
        DropdownButtonFormField<String>(
          value: ['girls','boys','unisex'].contains(gender) ? gender : 'unisex',
          decoration: const InputDecoration(labelText: 'Gender'),
          items: const [DropdownMenuItem(value: 'unisex', child: Text('Unisex')), DropdownMenuItem(value: 'girls', child: Text('Girls')), DropdownMenuItem(value: 'boys', child: Text('Boys'))],
          onChanged: (v) => setLocal(() => gender = v ?? 'unisex'),
        ),
        Align(alignment: Alignment.centerLeft, child: Text('AGE GROUPS', style: AppType.labelCaps(AppColors.ink))),
        Wrap(spacing: 6, children: _vendorAgeGroups.map((age) => FilterChip(
          label: Text(age.name), selected: ages.contains(age.id),
          onSelected: (v) => setLocal(() { if (v) { ages.add(age.id); } else { ages.remove(age.id); } }),
        )).toList()),
        TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (KSh)')),
        TextField(controller: compare, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Compare-at price')),
        TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
        TextField(controller: sku, decoration: const InputDecoration(labelText: 'Unique SKU')),
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: Text('CURRENT PHOTOS', style: AppType.labelCaps(AppColors.ink))),
        Wrap(spacing: 6, children: images.map((img) => InputChip(
          label: Text(img['view']?.toString() ?? 'photo'),
          onDeleted: () async {
            final imageId = (img['id'] as num?)?.toInt();
            if (imageId != null) {
              await ApiService.instance.vendorDeleteProductImage(id, imageId);
              setLocal(() => images.removeWhere((x) => x['id'] == imageId));
            }
          },
        )).toList()),
        OutlinedButton.icon(onPressed: () async {
          final picked = await ImagePicker().pickMultiImage(imageQuality: 88, maxWidth: 1800);
          newImages.addAll(picked.map((x) => File(x.path)));
          setLocal(() {});
        }, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text('Add photos ${newImages.isEmpty ? '' : '(${newImages.length})'}')),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save changes')),
      ],
    )));
    if (ok == true) {
      try {
        await ApiService.instance.vendorSaveProduct({
          'name': name.text.trim(), 'description': description.text.trim(),
          'category': categoryId, 'gender': gender, 'age_groups': ages.toList(),
          'price': double.tryParse(price.text), 'compare_at_price': compare.text.trim().isEmpty ? null : double.tryParse(compare.text),
          'stock': int.tryParse(stock.text), 'sku': sku.text.trim(),
        }, id: id);
        for (var i = 0; i < newImages.length; i++) {
          await ApiService.instance.vendorUploadProductImage(id, newImages[i], primary: images.isEmpty && i == 0, view: i == 0 && images.isEmpty ? 'front' : i == 1 ? 'back' : 'other');
        }
        await _loadVendor();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    name.dispose(); description.dispose(); price.dispose(); compare.dispose(); stock.dispose(); sku.dispose();
  }

  Future<void> _pickProductImages() async {
    final files = await ImagePicker().pickMultiImage(imageQuality: 88, maxWidth: 1800);
    if (mounted) setState(() => _productImages = files.map((x) => File(x.path)).toList());
  }

  Future<void> _driverLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required to share your delivery position.');
      }
      final p = await Geolocator.getCurrentPosition();
      _driver = await ApiService.instance.driverUpdate({'current_lat': p.latitude, 'current_lng': p.longitude});
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _driverToggle() async {
    _driver = await ApiService.instance.driverUpdate({'is_online': !(_driver['is_online'] == true)});
    await _loadDriver();
    if (_driver['is_online'] == true) {
      _locationTimer?.cancel();
      await _driverLocation();
      _locationTimer = Timer.periodic(const Duration(seconds: 15), (_) => _driverLocation());
    } else {
      _locationTimer?.cancel();
      _locationTimer = null;
    }
    if (mounted) setState(() {});
  }

  Future<void> _openDeliveryMap(Map<String, dynamic> delivery) async {
    final lat = delivery['dropoff_lat'] ?? delivery['destination_lat'] ?? delivery['latitude'];
    final lng = delivery['dropoff_lng'] ?? delivery['destination_lng'] ?? delivery['longitude'];
    if (lat == null || lng == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This delivery has no map coordinates yet.')));
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1', 'destination': '$lat,$lng', 'travelmode': 'driving',
    });
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _driverAction(int id, String action) async {
    setState(() => _acting = true);
    try { await ApiService.instance.driverAction(id, action); await _loadDriver(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    finally { if (mounted) setState(() => _acting = false); }
  }

  Future<void> _createAdminProduct() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final vendor = TextEditingController();
    final category = TextEditingController();
    final price = TextEditingController();
    final stock = TextEditingController(text: '0');
    final sku = TextEditingController();
    String gender = 'unisex';
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Create catalogue product'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Product name')),
        TextField(controller: vendor, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Vendor ID')),
        TextField(controller: category, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Category ID')),
        TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (KSh)')),
        TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
        TextField(controller: sku, decoration: const InputDecoration(labelText: 'SKU')),
        TextField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
        DropdownButtonFormField<String>(value: gender, decoration: const InputDecoration(labelText: 'Gender'),
          items: const [DropdownMenuItem(value: 'unisex', child: Text('Unisex')), DropdownMenuItem(value: 'girls', child: Text('Girls')), DropdownMenuItem(value: 'boys', child: Text('Boys'))],
          onChanged: (v) => gender = v ?? 'unisex'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create product'))],
    ));
    if (accepted == true) {
      try {
        await ApiService.instance.adminMutate('POST', '/admin-panel/products/', body: {
          'name': name.text.trim(), 'vendor': int.tryParse(vendor.text), 'category': int.tryParse(category.text),
          'price': double.tryParse(price.text), 'stock': int.tryParse(stock.text), 'sku': sku.text.trim(),
          'description': description.text.trim(), 'gender': gender, 'status': 'pending',
        });
        await _loadAdminSection('products');
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    }
    name.dispose(); description.dispose(); vendor.dispose(); category.dispose(); price.dispose(); stock.dispose(); sku.dispose();
  }

  Future<void> _createAdminRecord() async {
    final title = TextEditingController();
    final slug = TextEditingController();
    final description = TextEditingController();
    final extra = TextEditingController();
    final extra2 = TextEditingController();
    final priceOrPercent = TextEditingController();
    final filePicker = ImagePicker();
    File? upload;
    final isVideo = _adminSection == 'videos';
    final isCoupon = _adminSection == 'promotions';
    final isCampaign = _adminSection == 'campaigns';
    final canCreate = ['departments','categories','brands','age groups','promotions','campaigns','videos'].contains(_adminSection);
    if (!canCreate) return;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Create ${_adminSection == 'age groups' ? 'age group' : _adminSection.substring(0, _adminSection.length - ( _adminSection.endsWith('s') ? 1 : 0))}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: InputDecoration(labelText: isCoupon ? 'Coupon code' : isVideo ? 'Video title' : isCampaign ? 'Campaign title' : 'Name')),
        if (!isCoupon && !isVideo) TextField(controller: slug, decoration: const InputDecoration(labelText: 'Slug (optional)')),
        if (!isCoupon && !isVideo) TextField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
        if (_adminSection == 'categories') TextField(controller: extra, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Department ID')),
        if (_adminSection == 'age groups') ...[
          TextField(controller: extra, decoration: const InputDecoration(labelText: 'Stage: baby, kids or teens')),
          TextField(controller: extra2, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Minimum age in years')),
          TextField(controller: priceOrPercent, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Maximum age in years (optional)')),
        ],
        if (isCoupon) ...[
          TextField(controller: priceOrPercent, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Percent off (optional)')),
          TextField(controller: extra, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount off in KSh (optional)')),
          TextField(controller: extra2, decoration: const InputDecoration(labelText: 'Valid until YYYY-MM-DD (optional)')),
        ],
        if (isCampaign) ...[
          TextField(controller: extra, decoration: const InputDecoration(labelText: 'Destination link (optional)')),
          OutlinedButton.icon(onPressed: () async { final x = await filePicker.pickImage(source: ImageSource.gallery, imageQuality: 88); if (x != null) upload = File(x.path); }, icon: const Icon(Icons.image_outlined), label: const Text('Choose campaign image (optional)')),
        ],
        if (isVideo) OutlinedButton.icon(onPressed: () async {
          final x = await filePicker.pickVideo(source: ImageSource.gallery);
          if (x != null) upload = File(x.path);
        }, icon: const Icon(Icons.video_library_outlined), label: const Text('Choose video')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create'))],
    ));
    if (accepted != true || title.text.trim().isEmpty) {
      title.dispose(); slug.dispose(); description.dispose(); extra.dispose(); extra2.dispose(); priceOrPercent.dispose(); return;
    }
    final payload = <String, dynamic>{};
    final generatedSlug = slug.text.trim().isNotEmpty
        ? slug.text.trim()
        : title.text.toLowerCase().trim().replaceAll(RegExp('[^a-z0-9]+'), '-');
    var normalizedSlug = generatedSlug;
    while (normalizedSlug.startsWith('-')) { normalizedSlug = normalizedSlug.substring(1); }
    while (normalizedSlug.endsWith('-')) { normalizedSlug = normalizedSlug.substring(0, normalizedSlug.length - 1); }
    String path;
    switch (_adminSection) {
      case 'departments':
        path = '/admin-panel/departments/';
        payload.addAll({'name': title.text.trim(), 'slug': normalizedSlug, 'description': description.text.trim(), 'is_active': true});
        break;
      case 'categories':
        path = '/admin-panel/categories/';
        payload.addAll({'name': title.text.trim(), 'slug': normalizedSlug, 'description': description.text.trim(), 'department': int.tryParse(extra.text), 'is_active': true});
        break;
      case 'brands':
        path = '/admin-panel/brands/';
        payload.addAll({'name': title.text.trim(), 'slug': normalizedSlug, 'description': description.text.trim(), 'is_active': true});
        break;
      case 'age groups':
        path = '/admin-panel/age-groups/';
        payload.addAll({'name': title.text.trim(), 'slug': normalizedSlug, 'stage': extra.text.trim().isEmpty ? 'kids' : extra.text.trim(), 'min_age_years': double.tryParse(extra2.text) ?? 0, if (priceOrPercent.text.trim().isNotEmpty) 'max_age_years': double.tryParse(priceOrPercent.text), 'is_active': true});
        break;
      case 'promotions':
        path = '/promotions/coupons/';
        final percent = int.tryParse(priceOrPercent.text);
        final amount = double.tryParse(extra.text);
        if ((percent == null && amount == null) || (percent != null && amount != null)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter either a percentage or a fixed amount discount.')));
          title.dispose(); slug.dispose(); description.dispose(); extra.dispose(); extra2.dispose(); priceOrPercent.dispose(); return;
        }
        payload.addAll({'code': title.text.trim().toUpperCase(), if (percent != null) 'percent_off': percent, if (amount != null) 'amount_off': amount, if (extra2.text.trim().isNotEmpty) 'valid_until': DateTime.parse(extra2.text.trim()).toIso8601String(), 'active': true, 'is_public': true});
        break;
      case 'campaigns':
        path = '/promotions/campaigns/';
        payload.addAll({'title': title.text.trim(), 'description': description.text.trim(), 'placement': 'homepage_banner', 'style': 'hero', 'cta_label': 'Shop now', 'link_url': extra.text.trim(), 'active': true});
        break;
      default:
        path = '/promotions/showcase-videos/';
        break;
    }
    try {
      if (isVideo && upload == null) throw Exception('Choose a video file before creating the showcase video.');
      if ((isVideo || isCampaign) && upload != null) {
        final fields = isVideo
          ? {'title': title.text.trim(), 'active': 'true'}
          : {'title': title.text.trim(), 'description': description.text.trim(), 'placement': 'homepage_banner', 'style': 'hero', 'cta_label': 'Shop now', 'link_url': extra.text.trim(), 'active': 'true'};
        await ApiService.instance.adminUploadFile(path, upload!, field: isVideo ? 'video' : 'image', fields: fields);
      } else {
        await ApiService.instance.adminMutate('POST', path, body: payload);
      }
      await _loadAdminSection(_adminSection);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    title.dispose(); slug.dispose(); description.dispose(); extra.dispose(); extra2.dispose(); priceOrPercent.dispose();
  }

  Future<void> _editAdminVariant(int productId, {Map<String, dynamic>? variant}) async {
    final size = TextEditingController(text: variant?['size']?.toString() ?? '');
    final color = TextEditingController(text: variant?['color']?.toString() ?? '');
    final sku = TextEditingController(text: variant?['sku_suffix']?.toString() ?? '');
    final stock = TextEditingController(text: variant?['stock']?.toString() ?? '0');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(variant == null ? 'Add product variant' : 'Edit product variant'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: size, decoration: const InputDecoration(labelText: 'Size')),
        TextField(controller: color, decoration: const InputDecoration(labelText: 'Colour')),
        TextField(controller: sku, decoration: const InputDecoration(labelText: 'SKU suffix')),
        TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
    ));
    if (ok == true) {
      final payload = {'size': size.text.trim(), 'color': color.text.trim(), 'sku_suffix': sku.text.trim(), 'stock': int.tryParse(stock.text) ?? 0};
      final path = variant == null
        ? '/admin-panel/products/$productId/variants/'
        : '/admin-panel/products/$productId/variants/${variant['id']}/';
      await ApiService.instance.adminMutate(variant == null ? 'POST' : 'PATCH', path, body: payload);
    }
    size.dispose(); color.dispose(); sku.dispose(); stock.dispose();
  }

  Future<void> _manageAdminVariants(int productId) async {
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      return FutureBuilder<Map<String, dynamic>>(
        future: ApiService.instance.adminProductDetail(productId),
        builder: (ctx, snap) {
          final variants = (snap.data?['variants'] as List? ?? const []).whereType<Map>().map((v) => v.cast<String, dynamic>()).toList();
          return AlertDialog(
            title: const Text('Product variants'),
            content: SizedBox(width: 420, child: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(value: view, decoration: const InputDecoration(labelText: 'Photo view'),
                    items: const [DropdownMenuItem(value: 'front', child: Text('Front')), DropdownMenuItem(value: 'back', child: Text('Back')), DropdownMenuItem(value: 'other', child: Text('Other'))], onChanged: (v) => setLocal(() => view = v ?? 'front')),
                  TextField(controller: color, decoration: const InputDecoration(labelText: 'Colour (optional)')),
                  Flexible(child: ListView(shrinkWrap: true, children: [
                  if (variants.isEmpty) const Text('No size or colour variants have been added.'),
                  for (final v in variants) ListTile(
                    title: Text('${v['size'] ?? ''} · ${v['color'] ?? ''}'),
                    subtitle: Text('SKU ${v['sku_suffix'] ?? ''} · stock ${v['stock'] ?? 0}'),
                    trailing: PopupMenuButton<String>(onSelected: (action) async {
                      if (action == 'edit') await _editAdminVariant(productId, variant: v);
                      if (action == 'delete') await ApiService.instance.adminMutate('DELETE', '/admin-panel/products/$productId/variants/${v['id']}/');
                      setLocal(() {});
                    }, itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ]),
                  ),
                ])),
            actions: [
              TextButton(onPressed: () async { await _editAdminVariant(productId); setLocal(() {}); }, child: const Text('Add variant')),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
            ],
          );
        },
      );
    }));
  }

  Future<void> _manageAdminImages(int productId) async {
    String view = 'front';
    final color = TextEditingController();
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      return FutureBuilder<Map<String, dynamic>>(
        future: ApiService.instance.adminProductDetail(productId),
        builder: (ctx, snap) {
          final images = (snap.data?['images'] as List? ?? const [])
              .whereType<Map>().map((v) => v.cast<String, dynamic>()).toList();
          return AlertDialog(
            title: const Text('Product gallery'),
            content: SizedBox(width: 420, child: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                    value: view,
                    decoration: const InputDecoration(labelText: 'Photo view'),
                    items: const [
                      DropdownMenuItem(value: 'front', child: Text('Front')),
                      DropdownMenuItem(value: 'back', child: Text('Back')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (v) => setLocal(() => view = v ?? 'front'),
                  ),
                  TextField(controller: color, decoration: const InputDecoration(labelText: 'Colour (optional)')),
                  Flexible(child: ListView(shrinkWrap: true, children: [
                    if (images.isEmpty) const Text('No product images uploaded yet.'),
                    for (final img in images) ListTile(
                      title: Text('${img['view'] ?? 'front'} · ${img['color'] ?? 'general'}'),
                      subtitle: Text(img['alt_text']?.toString() ?? ''),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          final imageId = (img['id'] as num).toInt();
                          if (action == 'primary') {
                            await ApiService.instance.adminMutate('POST', '/admin-panel/products/$productId/images/$imageId/set-primary/');
                          } else if (action == 'delete') {
                            await ApiService.instance.adminMutate('DELETE', '/admin-panel/products/$productId/images/$imageId/');
                          }
                          setLocal(() {});
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'primary', child: Text('Set primary')),
                          PopupMenuItem(value: 'delete', child: Text('Delete image')),
                        ],
                      ),
                    ),
                  ])),
                ])),
            actions: [
              TextButton(onPressed: () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
                if (picked != null) {
                  await ApiService.instance.adminUploadFile('/admin-panel/products/$productId/images/', File(picked.path),
                    field: 'image', fields: {'view': view, 'color': color.text.trim(), 'is_primary': images.isEmpty ? 'true' : 'false'});
                  setLocal(() {});
                }
              }, child: const Text('Upload image')),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
            ],
          );
        },
      );
    }));
    color.dispose();
  }

  Future<void> _adminRowAction(Map<String, dynamic> row, String action) async {
    final id = (row['id'] as num?)?.toInt();
    if (id == null) return;
    if (_adminSection == 'products' && action == 'variants') { await _manageAdminVariants(id); return; }
    if (_adminSection == 'products' && action == 'media') { await _manageAdminImages(id); return; }
    if (action == 'edit' && ['products','departments','categories','brands','age groups'].contains(_adminSection)) {
      final name = TextEditingController(text: row['name']?.toString() ?? '');
      final slug = TextEditingController(text: row['slug']?.toString() ?? '');
      final description = TextEditingController(text: row['description']?.toString() ?? '');
      final price = TextEditingController(text: row['price']?.toString() ?? '');
      final stock = TextEditingController(text: row['stock']?.toString() ?? '');
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Edit record'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          if (_adminSection != 'products') TextField(controller: slug, decoration: const InputDecoration(labelText: 'Slug')),
          if (_adminSection != 'products') TextField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
          if (_adminSection == 'products') TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price')),
          if (_adminSection == 'products') TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
      ));
      if (ok == true) {
        final endpoint = _adminSection == 'age groups' ? 'age-groups' : _adminSection;
        final payload = <String, dynamic>{'name': name.text.trim()};
        if (_adminSection != 'products') { payload['slug'] = slug.text.trim(); payload['description'] = description.text.trim(); }
        if (_adminSection == 'products') { payload['price'] = double.tryParse(price.text); payload['stock'] = int.tryParse(stock.text); }
        await ApiService.instance.adminMutate('PATCH', '/admin-panel/$endpoint/$id/', body: payload);
        await _loadAdminSection(_adminSection);
      }
      name.dispose(); slug.dispose(); description.dispose(); price.dispose(); stock.dispose();
      return;
    }
    if (action == 'media' && ['products','departments','categories','brands','age groups'].contains(_adminSection)) {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
      if (x == null) return;
      final endpoint = _adminSection == 'age groups' ? 'age-groups' : _adminSection;
      final isProduct = _adminSection == 'products';
      final path = isProduct ? '/admin-panel/products/$id/images/' : '/admin-panel/$endpoint/$id/media/';
      await ApiService.instance.adminUploadFile(path, File(x.path), field: isProduct ? 'image' : 'file',
        fields: {'is_primary': 'true'});
      await _loadAdminSection(_adminSection);
      return;
    }
    if (_adminSection == 'vendors') {
      await _adminAction('/vendors/admin/$id/$action/');
    } else if (_adminSection == 'products') {
      await _adminAction('/admin-panel/products/$id/$action/');
    } else if (_adminSection == 'orders' && action == 'status') {
      const statuses = ['paid','processing','shipped','delivered','cancelled','refunded'];
      String selected = row['status']?.toString() ?? 'paid';
      final choice = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Update order status'),
        content: StatefulBuilder(builder: (ctx, setLocal) => DropdownButtonFormField<String>(
          value: selected, items: statuses.map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase()))).toList(),
          onChanged: (v) => setLocal(() => selected = v ?? selected))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save'))],
      ));
      if (choice != null) await _adminAction('/admin-panel/orders/$id/set-status/', body: {'status': choice});
    } else if (_adminSection == 'support') {
      if (action == 'resolve') {
        await _adminAction('/notifications/support-tickets/$id/resolve/');
      } else {
        final controller = TextEditingController();
        final message = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Reply to customer'),
          content: TextField(controller: controller, minLines: 2, maxLines: 5, decoration: const InputDecoration(hintText: 'Write a reply')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Send'))],
        ));
        if (message != null && message.isNotEmpty) await _adminAction('/notifications/support-tickets/$id/reply/', body: {'message': message});
        controller.dispose();
      }
    } else if (_adminSection == 'dispatch' && action == 'map') {
      await _openDeliveryMap(row);
    } else if (_adminSection == 'dispatch' && action == 'assign') {
      final drivers = await ApiService.instance.adminDrivers();
      if (!mounted || drivers.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No driver accounts are available.')));
        return;
      }
      int selected = (drivers.first['id'] as num).toInt();
      final driverId = await showDialog<int>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Assign a driver'),
        content: StatefulBuilder(builder: (ctx, setLocal) => DropdownButtonFormField<int>(
          value: selected,
          items: drivers.map((d) => DropdownMenuItem(value: (d['id'] as num).toInt(), child: Text(d['name']?.toString() ?? d['username']?.toString() ?? 'Driver'))).toList(),
          onChanged: (v) => setLocal(() => selected = v ?? selected))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Assign'))],
      ));
      if (driverId != null) {
        setState(() => _acting = true);
        try { await ApiService.instance.adminAssignDelivery(id, driverId); await _loadAdminSection('dispatch'); }
        finally { if (mounted) setState(() => _acting = false); }
      }
    } else if (['promotions','campaigns','videos'].contains(_adminSection)) {
      final resource = _adminSection == 'promotions' ? 'coupons' : _adminSection == 'videos' ? 'showcase-videos' : 'campaigns';
      await ApiService.instance.adminMutate('PATCH', '/promotions/$resource/$id/', body: {'active': !(row['active'] == true)});
      await _loadAdminSection(_adminSection);
    } else if (_adminSection == 'drivers') {
      await ApiService.instance.adminMutate('PATCH', '/delivery/admin/drivers/$id/', body: {'is_active': !(row['is_active'] == true)});
      await _loadAdminSection(_adminSection);
    } else if (_adminSection == 'users') {
      await ApiService.instance.adminMutate('PATCH', '/admin-panel/users/$id/', body: {'is_active': !(row['is_active'] == true)});
      await _loadAdminSection(_adminSection);
    } else if (['categories','brands','departments','age groups'].contains(_adminSection)) {
      final endpoint = _adminSection == 'age groups' ? 'age-groups' : _adminSection;
      await ApiService.instance.adminMutate('PATCH', '/admin-panel/$endpoint/$id/', body: {'is_active': !(row['is_active'] == true)});
      await _loadAdminSection(_adminSection);
    }
  }

  Future<void> _createDriver() async {
    final username = TextEditingController();
    final password = TextEditingController();
    final first = TextEditingController();
    final last = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final plate = TextEditingController();
    String vehicle = 'bike';
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Create driver account'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: username, decoration: const InputDecoration(labelText: 'Username')),
        TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Temporary password (8+ characters)')),
        TextField(controller: first, decoration: const InputDecoration(labelText: 'First name')),
        TextField(controller: last, decoration: const InputDecoration(labelText: 'Last name')),
        TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
        TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone')),
        TextField(controller: plate, decoration: const InputDecoration(labelText: 'Vehicle plate')),
        DropdownButtonFormField<String>(value: vehicle, decoration: const InputDecoration(labelText: 'Vehicle'),
          items: const [DropdownMenuItem(value: 'bicycle', child: Text('Bicycle')), DropdownMenuItem(value: 'bike', child: Text('Motorbike')), DropdownMenuItem(value: 'car', child: Text('Car')), DropdownMenuItem(value: 'van', child: Text('Van'))],
          onChanged: (v) => vehicle = v ?? 'bike'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create driver'))],
    ));
    if (accepted == true) {
      try {
        await ApiService.instance.adminCreateDriver({
          'username': username.text.trim(), 'password': password.text,
          'first_name': first.text.trim(), 'last_name': last.text.trim(),
          'account_email': email.text.trim(), 'phone': phone.text.trim(),
          'vehicle_type': vehicle, 'vehicle_plate': plate.text.trim(),
        });
        await _loadAdminSection('drivers');
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    }
    username.dispose(); password.dispose(); first.dispose(); last.dispose(); email.dispose(); phone.dispose(); plate.dispose();
  }

  Future<void> _adminAction(String path, {Object? body}) async {
    setState(() => _acting = true);
    try {
      await ApiService.instance.adminAction(path, body: body);
      await _loadAdminSection(_adminSection);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted) setState(() => _acting = false); }
  }

  Widget _field(TextEditingController c, String label, {int lines = 1, TextInputType? type}) =>
    Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: c, maxLines: lines, keyboardType: type,
      decoration: InputDecoration(labelText: label, filled: true, fillColor: Colors.white, border: const OutlineInputBorder())));

  Widget _metric(String label, String value) => Expanded(child: Container(
    margin: const EdgeInsets.only(right: 8, bottom: 8), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: AppType.headlineMd(AppColors.ink)),
      const SizedBox(height: 4), Text(label.toUpperCase(), style: AppType.labelBadge(AppColors.subtext)),
    ]),
  ));

  Widget _vendorView() {
    final status = _vendor['status']?.toString() ?? 'pending';
    return ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
      const Eyebrow('LarkTribe marketplace'),
      Text(_vendor['store_name']?.toString() ?? 'Your store', style: AppType.display(AppColors.ink).copyWith(fontSize: 34)),
      Text('APPLICATION STATUS · ${status.toUpperCase()}', style: AppType.labelCaps(AppColors.goldDeep)),
      const SizedBox(height: 18),
      Row(children: [
        _metric('Revenue', 'KSh ${_vendorStats['total_revenue'] ?? 0}'),
        _metric('Orders', '${_vendorStats['orders'] ?? 0}'),
      ]),
      Row(children: [
        _metric('Units sold', '${_vendorStats['units_sold'] ?? 0}'),
        _metric('Active products', '${_vendorStats['active_products'] ?? 0}'),
      ]),
      const SizedBox(height: 20),
      Text('ADD A PRODUCT', style: AppType.labelCaps(AppColors.ink)),
      const SizedBox(height: 10),
      _field(_productName, 'Product name'),
      if (_vendorCategories.isNotEmpty) DropdownButtonFormField<int>(
        value: _selectedCategoryId,
        decoration: const InputDecoration(labelText: 'Category', filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
        items: _vendorCategories.map((cat) => DropdownMenuItem(value: cat.id, child: Text(cat.name))).toList(),
        onChanged: (value) => setState(() => _selectedCategoryId = value),
      ) else _field(_productCategory, 'Category ID', type: TextInputType.number),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: _productGender,
        decoration: const InputDecoration(labelText: 'Collection', filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'girls', child: Text('Girls')), DropdownMenuItem(value: 'boys', child: Text('Boys')), DropdownMenuItem(value: 'unisex', child: Text('Unisex'))],
        onChanged: (value) => setState(() => _productGender = value ?? 'unisex'),
      ),
      const SizedBox(height: 10),
      _field(_productSku, 'SKU (unique)'),
      if (_vendorAgeGroups.isNotEmpty) ...[
        Text('AGE GROUPS', style: AppType.labelCaps(AppColors.ink)),
        Wrap(spacing: 6, runSpacing: 6, children: _vendorAgeGroups.map((age) => FilterChip(
          label: Text(age.name), selected: _selectedAgeGroupIds.contains(age.id),
          onSelected: (selected) => setState(() { if (selected) { _selectedAgeGroupIds.add(age.id); } else { _selectedAgeGroupIds.remove(age.id); } }),
        )).toList()),
      ],
      _field(_productPrice, 'Price (KSh)', type: const TextInputType.numberWithOptions(decimal: true)),
      _field(_productComparePrice, 'Compare-at price (optional)', type: const TextInputType.numberWithOptions(decimal: true)),
      _field(_productStock, 'Stock quantity', type: TextInputType.number),
      _field(_productDescription, 'Description', lines: 3),
      OutlinedButton.icon(onPressed: _pickProductImages, icon: const Icon(Icons.image_outlined), label: Text(_productImages.isEmpty ? 'Choose product photos' : '${_productImages.length} photos selected (front, back, more)')),
      const SizedBox(height: 8),
      InkButton('Create product', loading: _acting, onPressed: _acting || status != 'approved' ? null : _createProduct),
      const SizedBox(height: 24),
      Text('PROMOTIONS & COUPONS', style: AppType.labelCaps(AppColors.ink)),
      const SizedBox(height: 8),
      _field(_couponCode, 'Coupon code'),
      _field(_couponPercent, 'Percent off (optional)', type: TextInputType.number),
      _field(_couponAmount, 'Amount off in KSh (optional)', type: const TextInputType.numberWithOptions(decimal: true)),
      _field(_couponExpiry, 'Expiry date (YYYY-MM-DD, optional)'),
      OutlinedButton(onPressed: _acting ? null : () async {
        final percent = int.tryParse(_couponPercent.text.trim());
        final amount = double.tryParse(_couponAmount.text.trim());
        if (_couponCode.text.trim().isEmpty || (percent == null && amount == null) || (percent != null && amount != null)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a coupon code and either a percentage or amount discount.')));
          return;
        }
        setState(() => _acting = true);
        try {
          await ApiService.instance.vendorSaveCoupon({
            'code': _couponCode.text.trim().toUpperCase(),
            if (percent != null) 'percent_off': percent,
            if (amount != null) 'amount_off': amount,
            if (_couponExpiry.text.trim().isNotEmpty) 'valid_until': DateTime.parse(_couponExpiry.text.trim()).toIso8601String(),
            'active': true, 'is_public': true,
          });
          _couponCode.clear(); _couponPercent.clear(); _couponAmount.clear(); _couponExpiry.clear();
          await _loadVendor(); if (mounted) setState(() {});
        } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
        finally { if (mounted) setState(() => _acting = false); }
      }, child: const Text('Create coupon')),
      for (final coupon in _vendorCoupons) ListTile(
        title: Text(coupon['code']?.toString() ?? ''),
        subtitle: Text(coupon['percent_off'] != null ? '${coupon['percent_off']}% off' : 'KSh ${coupon['amount_off'] ?? ''} off'),
        trailing: PopupMenuButton<String>(onSelected: (action) async {
          final id = (coupon['id'] as num).toInt();
          if (action == 'toggle') await ApiService.instance.vendorSaveCoupon({'active': !(coupon['active'] == true)}, id: id);
          if (action == 'delete') await ApiService.instance.vendorDeleteCoupon(id);
          await _loadVendor(); if (mounted) setState(() {});
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'toggle', child: Text('Pause / activate')),
          PopupMenuItem(value: 'delete', child: Text('Delete coupon')),
        ]),
      ),
      if (_pricingSuggestions.isNotEmpty || _demandForecast.isNotEmpty) ...[
        const SizedBox(height: 22),
        Text('AI INVENTORY INTELLIGENCE', style: AppType.labelCaps(AppColors.ink)),
        for (final suggestion in _pricingSuggestions) ListTile(
          title: Text(_vendorProducts.firstWhere((p) => p['id'] == suggestion['product_id'], orElse: () => {'name': 'Product #${suggestion['product_id']}'})['name']?.toString() ?? 'Pricing recommendation'),
          subtitle: Text('KSh ${suggestion['current_price'] ?? '—'} → KSh ${suggestion['suggested_price'] ?? '—'} · ${suggestion['change_percent'] ?? 0}% · ${suggestion['reason'] ?? ''}'),
          trailing: TextButton(onPressed: () async {
            final id = suggestion['product_id'] ?? suggestion['id'];
            if (id is num) { await ApiService.instance.vendorApplyPricingSuggestion(id.toInt()); await _loadVendor(); if (mounted) setState(() {}); }
          }, child: const Text('Apply')),
        ),
        for (final forecast in _demandForecast) ListTile(
          title: Text(_vendorProducts.firstWhere((p) => p['id'] == forecast['product_id'], orElse: () => {'name': 'Product #${forecast['product_id']}'})['name']?.toString() ?? 'Demand forecast'),
          subtitle: Text('Forecast ${forecast['forecast_units_next_period'] ?? '—'} units · stock ${forecast['current_stock'] ?? '—'} · reorder point ${forecast['reorder_point'] ?? '—'}'),
          trailing: TextButton(onPressed: () async {
            final id = forecast['product_id'] ?? forecast['id'];
            if (id is num) await ApiService.instance.vendorRequestReorder(id.toInt());
          }, child: const Text('Request stock')),
        ),
      ],
      const SizedBox(height: 24),
      Text('YOUR PRODUCTS', style: AppType.labelCaps(AppColors.ink)),
      for (final p in _vendorProducts) ListTile(
        title: Text(p['name']?.toString() ?? 'Product'),
        subtitle: Text('${p['status'] ?? 'pending'} · KSh ${p['price'] ?? ''} · stock ${p['stock'] ?? 0}'),
        trailing: PopupMenuButton<String>(onSelected: (action) async {
          final id = (p['id'] as num).toInt();
          if (action == 'delete') {
            await ApiService.instance.vendorDeleteProduct(id);
          } else if (action == 'front' || action == 'back') {
            final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
            if (x != null) await ApiService.instance.vendorUploadProductImage(id, File(x.path), view: action, primary: action == 'front');
          } else if (action == 'edit') {
            await _editVendorProduct(p);
          }
          await _loadVendor(); if (mounted) setState(() {});
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit name, price & stock')),
          PopupMenuItem(value: 'front', child: Text('Upload front image')),
          PopupMenuItem(value: 'back', child: Text('Upload back image')),
          PopupMenuItem(value: 'delete', child: Text('Delete product')),
        ]),
      ),
      const SizedBox(height: 20),
      Text('ORDER FULFILMENT', style: AppType.labelCaps(AppColors.ink)),
      for (final o in _vendorOrders) Card(color: Colors.white, child: ListTile(
        title: Text('${o['product_name'] ?? 'Order item'} · ×${o['quantity'] ?? 1}'),
        subtitle: Text('Order ${o['order_number'] ?? ''} · ${o['shipping_city'] ?? ''} · ${o['fulfillment_status'] ?? ''}'),
        trailing: PopupMenuButton<String>(onSelected: (v) async {
          await ApiService.instance.vendorUpdateOrderItem((o['id'] as num).toInt(), v); await _loadVendor(); if (mounted) setState(() {});
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'processing', child: Text('Processing')),
          PopupMenuItem(value: 'shipped', child: Text('Shipped')),
          PopupMenuItem(value: 'delivered', child: Text('Delivered')),
          PopupMenuItem(value: 'cancelled', child: Text('Cancelled')),
        ]),
      )),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: _bootstrap, child: const Text('Refresh workspace')),
    ]);
  }

  Widget _driverCard(Map<String, dynamic> d, {required bool available}) {
    final status = d['status']?.toString() ?? 'unassigned';
    final next = available ? 'accept' : switch (status) {
      'assigned' => 'pickup', 'picked_up' => 'en_route', 'en_route' => 'deliver', _ => '',
    };
    final label = switch (next) {
      'accept' => 'Accept delivery', 'pickup' => 'Mark picked up',
      'en_route' => 'Start delivery', 'deliver' => 'Mark delivered', _ => 'No action',
    };
    return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ORDER ${d['order_number'] ?? ''}', style: AppType.labelCaps(AppColors.goldDeep)),
        const SizedBox(height: 5),
        Text('${d['shipping_name'] ?? ''}', style: AppType.headlineSm(AppColors.ink)),
        Text('${d['shipping_address'] ?? d['dropoff_label'] ?? d['shipping_city'] ?? ''} · ${d['item_count'] ?? 0} items', style: AppType.bodySm(AppColors.subtext)),
        const SizedBox(height: 10),
        TextButton.icon(onPressed: () => _openDeliveryMap(d), icon: const Icon(Icons.directions_outlined), label: const Text('Open directions')),
        if (next.isNotEmpty) OutlinedButton(onPressed: _acting ? null : () => _driverAction((d['id'] as num).toInt(), next), child: Text(label)),
      ]),
    );
  }

  Widget _driverView() => ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
    const Eyebrow('Delivery partner'),
    Text('Your route.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
    Text(_driver['name']?.toString() ?? _user?.displayName ?? '', style: AppType.headlineMd(AppColors.ink)),
    const SizedBox(height: 14),
    SwitchListTile(
      contentPadding: EdgeInsets.zero, value: _driver['is_online'] == true,
      title: Text(_driver['is_online'] == true ? 'Online · accepting jobs' : 'Offline'),
      subtitle: Text(_driver['is_active'] == true ? 'Account active' : 'Account inactive — contact operations'),
      onChanged: _driver['is_active'] == true ? (_) => _driverToggle() : null,
    ),
    OutlinedButton.icon(onPressed: _driverLocation, icon: const Icon(Icons.my_location), label: const Text('Update my live location')),
    const SizedBox(height: 20),
    Text('YOUR ACTIVE DELIVERIES', style: AppType.labelCaps(AppColors.ink)),
    if (_myDeliveries.isEmpty) const Text('No active deliveries assigned.'),
    for (final d in _myDeliveries) _driverCard(d, available: false),
    const SizedBox(height: 16),
    Text('AVAILABLE JOBS', style: AppType.labelCaps(AppColors.ink)),
    if (_availableDeliveries.isEmpty) const Text('No jobs available right now. Go online to receive jobs.'),
    for (final d in _availableDeliveries) _driverCard(d, available: true),
  ]);

  Widget _adminView() {
    final sections = ['overview','products','orders','dispatch','drivers','vendors','users','support','promotions','campaigns','videos','departments','categories','brands','age groups','ai insights','branding'];
    return ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
      const Eyebrow('Platform operations'),
      Text('Control room.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
      Wrap(spacing: 8, runSpacing: 8, children: sections.map((s) => ChoiceChip(
        label: Text(s.toUpperCase()), selected: _adminSection == s, onSelected: (_) => _loadAdminSection(s),
      )).toList()),
      const SizedBox(height: 18),
      if (_adminSection == 'overview') ...[
        Row(children: [
          _metric('Orders', '${_admin['orders'] ?? _admin['total_orders'] ?? 0}'),
          _metric('Revenue', 'KSh ${_admin['revenue'] ?? _admin['total_revenue'] ?? 0}'),
        ]),
        Row(children: [
          _metric('Customers', '${(_admin['totals'] as Map?)?['customers'] ?? 0}'),
          _metric('Products', '${(_admin['totals'] as Map?)?['products'] ?? 0}'),
        ]),
        const SizedBox(height: 18),
        Text('SALES PERFORMANCE', style: AppType.labelCaps(AppColors.ink)),
        const SizedBox(height: 10),
        Builder(builder: (context) {
          final series = (_admin['sales_by_day'] as List? ?? const []).take(14).toList();
          final maxValue = series.fold<double>(0, (m, e) => (e['revenue'] as num? ?? 0).toDouble() > m ? (e['revenue'] as num).toDouble() : m);
          if (series.isEmpty) return Text('Sales data will appear here as orders are placed.', style: AppType.bodySm(AppColors.subtext));
          return SizedBox(height: 112, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: series.map((day) {
            final value = (day['revenue'] as num? ?? 0).toDouble();
            final height = maxValue <= 0 ? 4.0 : (value / maxValue * 78).clamp(4.0, 78.0).toDouble();
            return Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Container(height: height, decoration: const BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.vertical(top: Radius.circular(3)))),
              const SizedBox(height: 5),
              Text((day['date']?.toString() ?? '').length >= 10 ? day['date'].toString().substring(8, 10) : '', style: AppType.labelBadge(AppColors.subtext).copyWith(fontSize: 8)),
            ])));
          }).toList()));
        }),
        const SizedBox(height: 18),
        Text('RECENT ORDERS', style: AppType.labelCaps(AppColors.ink)),
        for (final order in (_admin['recent_orders'] as List? ?? const []).take(5))
          ListTile(dense: true, contentPadding: EdgeInsets.zero,
            title: Text(order['order_number']?.toString() ?? 'Order'),
            subtitle: Text('${order['shipping_name'] ?? ''} · ${order['status'] ?? ''}'),
            trailing: Text('KSh ${order['total'] ?? ''}', style: AppType.labelBadge(AppColors.ink))),
        const SizedBox(height: 10),
        const Text('Choose a workspace section above to manage live records.'),
      ] else if (_adminSection == 'ai insights') ...[
        Text('CUSTOMER SEGMENTS', style: AppType.labelCaps(AppColors.ink)),
        Text((_adminAi['customer_segments'] ?? {}).toString(), style: AppType.bodyMd(AppColors.ink)),
        const SizedBox(height: 16),
        Text('TOP CITIES', style: AppType.labelCaps(AppColors.ink)),
        for (final city in (_adminAi['top_cities'] as List? ?? const []))
          ListTile(title: Text(city['city']?.toString() ?? 'Unknown'), subtitle: Text('${city['visits'] ?? 0} visits · ${city['shoppers'] ?? 0} shoppers')),
        final forecast = (_adminAi['sales_forecast'] as Map?) ?? const {};
        Text('SALES FORECAST', style: AppType.labelCaps(AppColors.ink)),
        Text('Projected next week · KSh ${forecast['projected_next_week_revenue'] ?? 0}', style: AppType.headlineSm(AppColors.ink)),
        const SizedBox(height: 14),
        Text('AT-RISK CUSTOMERS', style: AppType.labelCaps(AppColors.ink)),
        for (final customer in (_adminAi['at_risk_customers'] as List? ?? const []).take(6))
          ListTile(dense: true, contentPadding: EdgeInsets.zero,
            title: Text(customer['customer_name']?.toString() ?? customer['username']?.toString() ?? 'Customer'),
            subtitle: Text('${customer['segment'] ?? 'at risk'} · LTV KSh ${customer['monetary'] ?? 0}')),
        Text('MARKETING SUGGESTIONS', style: AppType.labelCaps(AppColors.ink)),
        for (final suggestion in (_adminAi['marketing_suggestions'] as List? ?? const []).take(5))
          ListTile(dense: true, contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.auto_awesome_outlined, size: 18),
            title: Text(suggestion is Map ? (suggestion['title']?.toString() ?? 'Suggestion') : suggestion.toString()),
            subtitle: suggestion is Map ? Text((suggestion['description'] ?? suggestion['message'] ?? '').toString()) : null),
        Text('FLAGGED ORDERS', style: AppType.labelCaps(AppColors.ink)),
        for (final item in (_adminAi['flagged_orders'] as List? ?? const []))
          ListTile(title: Text('Order ${item['order_number'] ?? item['order'] ?? ''}'), subtitle: Text(item['reason']?.toString() ?? 'Review required')),
        OutlinedButton(onPressed: () async { await ApiService.instance.adminAction('/ai/admin/segments/recompute/'); await _loadAdminSection('ai insights'); }, child: const Text('Recompute customer segments')),
      ] else if (_adminSection == 'branding') ...[
        Text('STOREFRONT LOGO', style: AppType.labelCaps(AppColors.ink)),
        const SizedBox(height: 12),
        if (_logoUrl.isNotEmpty) Image.network(_logoUrl, height: 90, fit: BoxFit.contain) else const Text('No custom logo uploaded.'),
        OutlinedButton.icon(onPressed: () async {
          final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90);
          if (x != null && mounted) setState(() => _brandingLogo = File(x.path));
        }, icon: const Icon(Icons.image_outlined), label: Text(_brandingLogo == null ? 'Choose new logo' : 'Logo selected')),
        InkButton('Save storefront logo', onPressed: _brandingLogo == null ? null : () async {
          try { final data = await ApiService.instance.uploadSiteBranding(_brandingLogo!); _logoUrl = data['logo_url']?.toString() ?? _logoUrl; _brandingLogo = null; if (mounted) setState(() {}); }
          catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
        }),
      ] else ...[
        if (_adminSection == 'drivers') Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: _createDriver, icon: const Icon(Icons.add), label: const Text('Create driver'))),
        if (_adminSection == 'products') Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: _createAdminProduct, icon: const Icon(Icons.add), label: const Text('Create product'))),
        if (['departments','categories','brands','age groups','promotions','campaigns','videos'].contains(_adminSection)) Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: _createAdminRecord, icon: const Icon(Icons.add), label: const Text('Create new'))),
        Text('${_adminRows.length} records', style: AppType.bodySm(AppColors.subtext)),
        for (final row in _adminRows) Card(color: Colors.white, child: ListTile(
          title: Text(row['name']?.toString() ?? row['store_name']?.toString() ?? row['order_number']?.toString() ?? row['subject']?.toString() ?? row['code']?.toString() ?? row['title']?.toString() ?? 'Record #${row['id'] ?? ''}'),
          subtitle: Text((row['status'] ?? row['email'] ?? row['description'] ?? row['active'] ?? '').toString()),
          trailing: PopupMenuButton<String>(
            onSelected: (v) => _adminRowAction(row, v),
            itemBuilder: (_) {
              if (_adminSection == 'vendors') return const [
                PopupMenuItem(value: 'approve', child: Text('Approve vendor')),
                PopupMenuItem(value: 'suspend', child: Text('Suspend vendor')),
              ];
              if (_adminSection == 'products') return const [
                PopupMenuItem(value: 'approve', child: Text('Approve product')),
                PopupMenuItem(value: 'reject', child: Text('Reject product')),
                PopupMenuItem(value: 'edit', child: Text('Edit product')),
                PopupMenuItem(value: 'media', child: Text('Manage product gallery')),
                PopupMenuItem(value: 'variants', child: Text('Manage size / colour variants')),
              ];
              if (_adminSection == 'orders') return const [PopupMenuItem(value: 'status', child: Text('Change order status'))];
              if (_adminSection == 'support') return const [
                PopupMenuItem(value: 'reply', child: Text('Reply to customer')),
                PopupMenuItem(value: 'resolve', child: Text('Resolve ticket')),
              ];
              if (_adminSection == 'dispatch') return const [PopupMenuItem(value: 'assign', child: Text('Assign driver')), PopupMenuItem(value: 'map', child: Text('Open destination map'))];
      if (_adminSection == 'drivers') return const [PopupMenuItem(value: 'toggle', child: Text('Activate / deactivate driver'))];
              if (['promotions','campaigns','videos'].contains(_adminSection)) return const [PopupMenuItem(value: 'toggle', child: Text('Toggle active'))];
              if (_adminSection == 'users') return const [PopupMenuItem(value: 'toggle', child: Text('Activate / deactivate'))];
              return const [PopupMenuItem(value: 'edit', child: Text('Edit details')), PopupMenuItem(value: 'toggle', child: Text('Activate / deactivate'))];
            },
          ),
        )),
      ],
      const SizedBox(height: 16),
      OutlinedButton(onPressed: _bootstrap, child: const Text('Refresh dashboard')),
    ]);
  }

  Widget _applyView() => ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
    const Eyebrow('Join the marketplace'),
    Text('Build your store.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
    Text('Apply to sell on LarkTribe. Your application is reviewed by the platform team before products can go live.',
      style: AppType.bodyMd(AppColors.subtext)),
    const SizedBox(height: 20),
    _field(_storeName, 'Store name'),
    _field(_storeSlug, 'Store URL slug (optional)'),
    _field(_storeDescription, 'What do you sell?', lines: 4),
    OutlinedButton.icon(onPressed: () async { final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85); if (x != null && mounted) setState(() => _storeLogo = File(x.path)); }, icon: const Icon(Icons.image_outlined), label: Text(_storeLogo == null ? 'Choose store logo' : 'Logo selected')),
    InkButton('Submit vendor application', loading: _acting, onPressed: _acting ? null : _applyVendor),
    const SizedBox(height: 14),
    Text('Already a vendor? Sign in with your vendor account in Profile, then reopen this workspace.', style: AppType.bodySm(AppColors.subtext)),
  ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'Workspaces'),
      body: _loading ? const LarkLoading()
        : _error != null ? LarkErrorState(message: _error!, onRetry: _bootstrap)
        : _user == null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Sign in to continue', style: AppType.headlineLg(AppColors.ink)),
              const SizedBox(height: 10),
              InkButton('Sign in', onPressed: () async { if (await ensureSignedIn(context) && mounted) _bootstrap(); }),
            ])))
          : _user!.role == 'vendor' ? _vendorView()
          : _user!.role == 'driver' ? _driverView()
          : (_user!.role == 'admin' || _user!.role == 'staff' || _user!.isStaff) ? _adminView()
          : _applyView(),
    );
  }
}
), '');
    String path;
    switch (_adminSection) {
      case 'departments':
        path = '/admin-panel/departments/';
        payload.addAll({'name': title.text.trim(), 'slug': slug.text.trim(), 'description': description.text.trim(), 'is_active': true});
        break;
      case 'categories':
        path = '/admin-panel/categories/';
        payload.addAll({'name': title.text.trim(), 'slug': slug.text.trim(), 'description': description.text.trim(), 'department': int.tryParse(extra.text), 'is_active': true});
        break;
      case 'brands':
        path = '/admin-panel/brands/';
        payload.addAll({'name': title.text.trim(), 'slug': slug.text.trim(), 'description': description.text.trim(), 'is_active': true});
        break;
      case 'age groups':
        path = '/admin-panel/age-groups/';
        payload.addAll({'name': title.text.trim(), 'slug': slug.text.trim(), 'stage': extra.text.trim().isEmpty ? 'kids' : extra.text.trim(), 'is_active': true});
        break;
      case 'promotions':
        path = '/promotions/coupons/';
        payload.addAll({'code': title.text.trim().toUpperCase(), 'percent_off': int.tryParse(priceOrPercent.text), 'active': true, 'is_public': true});
        break;
      case 'campaigns':
        path = '/promotions/campaigns/';
        payload.addAll({'title': title.text.trim(), 'description': description.text.trim(), 'placement': 'homepage_banner', 'style': 'hero', 'cta_label': 'Shop now', 'link_url': extra.text.trim(), 'active': true});
        break;
      default:
        path = '/promotions/showcase-videos/';
        break;
    }
    try {
      if (isVideo && upload != null) {
        await ApiService.instance.adminUploadFile(path, upload!, field: 'video', fields: {'title': title.text.trim(), 'active': 'true'});
      } else {
        await ApiService.instance.adminMutate('POST', path, body: payload);
      }
      await _loadAdminSection(_adminSection);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    title.dispose(); slug.dispose(); description.dispose(); extra.dispose(); priceOrPercent.dispose();
  }

  Future<void> _adminRowAction(Map<String, dynamic> row, String action) async {
    final id = (row['id'] as num?)?.toInt();
    if (id == null) return;
    if (action == 'edit' && ['products','departments','categories','brands','age groups'].contains(_adminSection)) {
      final name = TextEditingController(text: row['name']?.toString() ?? '');
      final slug = TextEditingController(text: row['slug']?.toString() ?? '');
      final description = TextEditingController(text: row['description']?.toString() ?? '');
      final price = TextEditingController(text: row['price']?.toString() ?? '');
      final stock = TextEditingController(text: row['stock']?.toString() ?? '');
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Edit record'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          if (_adminSection != 'products') TextField(controller: slug, decoration: const InputDecoration(labelText: 'Slug')),
          if (_adminSection != 'products') TextField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
          if (_adminSection == 'products') TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price')),
          if (_adminSection == 'products') TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
      ));
      if (ok == true) {
        final endpoint = _adminSection == 'age groups' ? 'age-groups' : _adminSection;
        final payload = <String, dynamic>{'name': name.text.trim()};
        if (_adminSection != 'products') { payload['slug'] = slug.text.trim(); payload['description'] = description.text.trim(); }
        if (_adminSection == 'products') { payload['price'] = double.tryParse(price.text); payload['stock'] = int.tryParse(stock.text); }
        await ApiService.instance.adminMutate('PATCH', '/admin-panel/$endpoint/$id/', body: payload);
        await _loadAdminSection(_adminSection);
      }
      name.dispose(); slug.dispose(); description.dispose(); price.dispose(); stock.dispose();
      return;
    }
    if (action == 'media' && ['products','departments','categories','brands','age groups'].contains(_adminSection)) {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
      if (x == null) return;
      final endpoint = _adminSection == 'age groups' ? 'age-groups' : _adminSection;
      final isProduct = _adminSection == 'products';
      final path = isProduct ? '/admin-panel/products/$id/images/' : '/admin-panel/$endpoint/$id/media/';
      await ApiService.instance.adminUploadFile(path, File(x.path), field: isProduct ? 'image' : 'file',
        fields: {'is_primary': 'true'});
      await _loadAdminSection(_adminSection);
      return;
    }
    if (_adminSection == 'vendors') {
      await _adminAction('/vendors/admin/$id/$action/');
    } else if (_adminSection == 'products') {
      await _adminAction('/admin-panel/products/$id/$action/');
    } else if (_adminSection == 'orders' && action == 'status') {
      const statuses = ['paid','processing','shipped','delivered','cancelled','refunded'];
      String selected = row['status']?.toString() ?? 'paid';
      final choice = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Update order status'),
        content: StatefulBuilder(builder: (ctx, setLocal) => DropdownButtonFormField<String>(
          value: selected, items: statuses.map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase()))).toList(),
          onChanged: (v) => setLocal(() => selected = v ?? selected))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save'))],
      ));
      if (choice != null) await _adminAction('/admin-panel/orders/$id/set-status/', body: {'status': choice});
    } else if (_adminSection == 'support') {
      if (action == 'resolve') {
        await _adminAction('/notifications/support-tickets/$id/resolve/');
      } else {
        final controller = TextEditingController();
        final message = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Reply to customer'),
          content: TextField(controller: controller, minLines: 2, maxLines: 5, decoration: const InputDecoration(hintText: 'Write a reply')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Send'))],
        ));
        if (message != null && message.isNotEmpty) await _adminAction('/notifications/support-tickets/$id/reply/', body: {'message': message});
        controller.dispose();
      }
    } else if (_adminSection == 'dispatch' && action == 'assign') {
      final drivers = await ApiService.instance.adminDrivers();
      if (!mounted || drivers.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No driver accounts are available.')));
        return;
      }
      int selected = (drivers.first['id'] as num).toInt();
      final driverId = await showDialog<int>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Assign a driver'),
        content: StatefulBuilder(builder: (ctx, setLocal) => DropdownButtonFormField<int>(
          value: selected,
          items: drivers.map((d) => DropdownMenuItem(value: (d['id'] as num).toInt(), child: Text(d['name']?.toString() ?? d['username']?.toString() ?? 'Driver'))).toList(),
          onChanged: (v) => setLocal(() => selected = v ?? selected))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Assign'))],
      ));
      if (driverId != null) {
        setState(() => _acting = true);
        try { await ApiService.instance.adminAssignDelivery(id, driverId); await _loadAdminSection('dispatch'); }
        finally { if (mounted) setState(() => _acting = false); }
      }
    } else if (['promotions','campaigns','videos'].contains(_adminSection)) {
      final resource = _adminSection == 'promotions' ? 'coupons' : _adminSection == 'videos' ? 'showcase-videos' : 'campaigns';
      await ApiService.instance.adminMutate('PATCH', '/promotions/$resource/$id/', body: {'active': !(row['active'] == true)});
      await _loadAdminSection(_adminSection);
    } else if (_adminSection == 'drivers') {
      await ApiService.instance.adminMutate('PATCH', '/delivery/admin/drivers/$id/', body: {'is_active': !(row['is_active'] == true)});
      await _loadAdminSection(_adminSection);
    } else if (_adminSection == 'users') {
      await ApiService.instance.adminMutate('PATCH', '/admin-panel/users/$id/', body: {'is_active': !(row['is_active'] == true)});
      await _loadAdminSection(_adminSection);
    } else if (['categories','brands','departments','age groups'].contains(_adminSection)) {
      final endpoint = _adminSection == 'age groups' ? 'age-groups' : _adminSection;
      await ApiService.instance.adminMutate('PATCH', '/admin-panel/$endpoint/$id/', body: {'is_active': !(row['is_active'] == true)});
      await _loadAdminSection(_adminSection);
    }
  }

  Future<void> _createDriver() async {
    final username = TextEditingController();
    final password = TextEditingController();
    final first = TextEditingController();
    final last = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final plate = TextEditingController();
    String vehicle = 'bike';
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Create driver account'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: username, decoration: const InputDecoration(labelText: 'Username')),
        TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Temporary password (8+ characters)')),
        TextField(controller: first, decoration: const InputDecoration(labelText: 'First name')),
        TextField(controller: last, decoration: const InputDecoration(labelText: 'Last name')),
        TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
        TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone')),
        TextField(controller: plate, decoration: const InputDecoration(labelText: 'Vehicle plate')),
        DropdownButtonFormField<String>(value: vehicle, decoration: const InputDecoration(labelText: 'Vehicle'),
          items: const [DropdownMenuItem(value: 'bicycle', child: Text('Bicycle')), DropdownMenuItem(value: 'bike', child: Text('Motorbike')), DropdownMenuItem(value: 'car', child: Text('Car')), DropdownMenuItem(value: 'van', child: Text('Van'))],
          onChanged: (v) => vehicle = v ?? 'bike'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create driver'))],
    ));
    if (accepted == true) {
      try {
        await ApiService.instance.adminCreateDriver({
          'username': username.text.trim(), 'password': password.text,
          'first_name': first.text.trim(), 'last_name': last.text.trim(),
          'account_email': email.text.trim(), 'phone': phone.text.trim(),
          'vehicle_type': vehicle, 'vehicle_plate': plate.text.trim(),
        });
        await _loadAdminSection('drivers');
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    }
    username.dispose(); password.dispose(); first.dispose(); last.dispose(); email.dispose(); phone.dispose(); plate.dispose();
  }

  Future<void> _adminAction(String path, {Object? body}) async {
    setState(() => _acting = true);
    try {
      await ApiService.instance.adminAction(path, body: body);
      await _loadAdminSection(_adminSection);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted) setState(() => _acting = false); }
  }

  Widget _field(TextEditingController c, String label, {int lines = 1, TextInputType? type}) =>
    Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: c, maxLines: lines, keyboardType: type,
      decoration: InputDecoration(labelText: label, filled: true, fillColor: Colors.white, border: const OutlineInputBorder())));

  Widget _metric(String label, String value) => Expanded(child: Container(
    margin: const EdgeInsets.only(right: 8, bottom: 8), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: AppType.headlineMd(AppColors.ink)),
      const SizedBox(height: 4), Text(label.toUpperCase(), style: AppType.labelBadge(AppColors.subtext)),
    ]),
  ));

  Widget _vendorView() {
    final status = _vendor['status']?.toString() ?? 'pending';
    return ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
      const Eyebrow('LarkTribe marketplace'),
      Text(_vendor['store_name']?.toString() ?? 'Your store', style: AppType.display(AppColors.ink).copyWith(fontSize: 34)),
      Text('APPLICATION STATUS · ${status.toUpperCase()}', style: AppType.labelCaps(AppColors.goldDeep)),
      const SizedBox(height: 18),
      Row(children: [
        _metric('Revenue', 'KSh ${_vendorStats['total_revenue'] ?? 0}'),
        _metric('Orders', '${_vendorStats['orders'] ?? 0}'),
      ]),
      Row(children: [
        _metric('Units sold', '${_vendorStats['units_sold'] ?? 0}'),
        _metric('Active products', '${_vendorStats['active_products'] ?? 0}'),
      ]),
      const SizedBox(height: 20),
      Text('ADD A PRODUCT', style: AppType.labelCaps(AppColors.ink)),
      const SizedBox(height: 10),
      _field(_productName, 'Product name'),
      if (_vendorCategories.isNotEmpty) DropdownButtonFormField<int>(
        value: _selectedCategoryId,
        decoration: const InputDecoration(labelText: 'Category', filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
        items: _vendorCategories.map((cat) => DropdownMenuItem(value: cat.id, child: Text(cat.name))).toList(),
        onChanged: (value) => setState(() => _selectedCategoryId = value),
      ) else _field(_productCategory, 'Category ID', type: TextInputType.number),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: _productGender,
        decoration: const InputDecoration(labelText: 'Collection', filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'girls', child: Text('Girls')), DropdownMenuItem(value: 'boys', child: Text('Boys')), DropdownMenuItem(value: 'unisex', child: Text('Unisex'))],
        onChanged: (value) => setState(() => _productGender = value ?? 'unisex'),
      ),
      const SizedBox(height: 10),
      _field(_productSku, 'SKU (optional)'),
      _field(_productPrice, 'Price (KSh)', type: const TextInputType.numberWithOptions(decimal: true)),
      _field(_productStock, 'Stock quantity', type: TextInputType.number),
      _field(_productDescription, 'Description', lines: 3),
      OutlinedButton.icon(onPressed: _pickProductImage, icon: const Icon(Icons.image_outlined), label: Text(_productImage == null ? 'Choose product image' : 'Image selected')),
      const SizedBox(height: 8),
      InkButton('Create product', loading: _acting, onPressed: _acting || status != 'approved' ? null : _createProduct),
      const SizedBox(height: 24),
      Text('PROMOTIONS & COUPONS', style: AppType.labelCaps(AppColors.ink)),
      const SizedBox(height: 8),
      _field(_couponCode, 'Coupon code'),
      _field(_couponPercent, 'Percent off (optional)', type: TextInputType.number),
      _field(_couponAmount, 'Amount off in KSh (optional)', type: const TextInputType.numberWithOptions(decimal: true)),
      _field(_couponExpiry, 'Expiry date (YYYY-MM-DD, optional)'),
      OutlinedButton(onPressed: _acting ? null : () async {
        final percent = int.tryParse(_couponPercent.text.trim());
        final amount = double.tryParse(_couponAmount.text.trim());
        if (_couponCode.text.trim().isEmpty || (percent == null && amount == null) || (percent != null && amount != null)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a coupon code and either a percentage or amount discount.')));
          return;
        }
        setState(() => _acting = true);
        try {
          await ApiService.instance.vendorSaveCoupon({
            'code': _couponCode.text.trim().toUpperCase(),
            if (percent != null) 'percent_off': percent,
            if (amount != null) 'amount_off': amount,
            if (_couponExpiry.text.trim().isNotEmpty) 'valid_until': DateTime.parse(_couponExpiry.text.trim()).toIso8601String(),
            'active': true, 'is_public': true,
          });
          _couponCode.clear(); _couponPercent.clear(); _couponAmount.clear(); _couponExpiry.clear();
          await _loadVendor(); if (mounted) setState(() {});
        } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
        finally { if (mounted) setState(() => _acting = false); }
      }, child: const Text('Create coupon')),
      for (final coupon in _vendorCoupons) ListTile(
        title: Text(coupon['code']?.toString() ?? ''),
        subtitle: Text(coupon['percent_off'] != null ? '${coupon['percent_off']}% off' : 'KSh ${coupon['amount_off'] ?? ''} off'),
        trailing: PopupMenuButton<String>(onSelected: (action) async {
          final id = (coupon['id'] as num).toInt();
          if (action == 'toggle') await ApiService.instance.vendorSaveCoupon({'active': !(coupon['active'] == true)}, id: id);
          if (action == 'delete') await ApiService.instance.vendorDeleteCoupon(id);
          await _loadVendor(); if (mounted) setState(() {});
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'toggle', child: Text('Pause / activate')),
          PopupMenuItem(value: 'delete', child: Text('Delete coupon')),
        ]),
      ),
      if (_pricingSuggestions.isNotEmpty || _demandForecast.isNotEmpty) ...[
        const SizedBox(height: 22),
        Text('AI INVENTORY INTELLIGENCE', style: AppType.labelCaps(AppColors.ink)),
        for (final suggestion in _pricingSuggestions) ListTile(
          title: Text(_vendorProducts.firstWhere((p) => p['id'] == suggestion['product_id'], orElse: () => {'name': 'Product #${suggestion['product_id']}'})['name']?.toString() ?? 'Pricing recommendation'),
          subtitle: Text('KSh ${suggestion['current_price'] ?? '—'} → KSh ${suggestion['suggested_price'] ?? '—'} · ${suggestion['change_percent'] ?? 0}% · ${suggestion['reason'] ?? ''}'),
          trailing: TextButton(onPressed: () async {
            final id = suggestion['product_id'] ?? suggestion['id'];
            if (id is num) { await ApiService.instance.vendorApplyPricingSuggestion(id.toInt()); await _loadVendor(); if (mounted) setState(() {}); }
          }, child: const Text('Apply')),
        ),
        for (final forecast in _demandForecast) ListTile(
          title: Text(_vendorProducts.firstWhere((p) => p['id'] == forecast['product_id'], orElse: () => {'name': 'Product #${forecast['product_id']}'})['name']?.toString() ?? 'Demand forecast'),
          subtitle: Text('Forecast ${forecast['forecast_units_next_period'] ?? '—'} units · stock ${forecast['current_stock'] ?? '—'} · reorder point ${forecast['reorder_point'] ?? '—'}'),
          trailing: TextButton(onPressed: () async {
            final id = forecast['product_id'] ?? forecast['id'];
            if (id is num) await ApiService.instance.vendorRequestReorder(id.toInt());
          }, child: const Text('Request stock')),
        ),
      ],
      const SizedBox(height: 24),
      Text('YOUR PRODUCTS', style: AppType.labelCaps(AppColors.ink)),
      for (final p in _vendorProducts) ListTile(
        title: Text(p['name']?.toString() ?? 'Product'),
        subtitle: Text('${p['status'] ?? 'pending'} · KSh ${p['price'] ?? ''} · stock ${p['stock'] ?? 0}'),
        trailing: PopupMenuButton<String>(onSelected: (action) async {
          final id = (p['id'] as num).toInt();
          if (action == 'delete') {
            await ApiService.instance.vendorDeleteProduct(id);
          } else if (action == 'front' || action == 'back') {
            final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
            if (x != null) await ApiService.instance.vendorUploadProductImage(id, File(x.path), view: action, primary: action == 'front');
          } else if (action == 'edit') {
            final name = TextEditingController(text: p['name']?.toString() ?? '');
            final price = TextEditingController(text: p['price']?.toString() ?? '');
            final stock = TextEditingController(text: p['stock']?.toString() ?? '0');
            final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
              title: const Text('Edit product'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
                TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price')),
                TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')),
              ]),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
            ));
            if (ok == true) await ApiService.instance.vendorSaveProduct({'name': name.text.trim(), 'price': double.tryParse(price.text) ?? 0, 'stock': int.tryParse(stock.text) ?? 0}, id: id);
            name.dispose(); price.dispose(); stock.dispose();
          }
          await _loadVendor(); if (mounted) setState(() {});
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit name, price & stock')),
          PopupMenuItem(value: 'front', child: Text('Upload front image')),
          PopupMenuItem(value: 'back', child: Text('Upload back image')),
          PopupMenuItem(value: 'delete', child: Text('Delete product')),
        ]),
      ),
      const SizedBox(height: 20),
      Text('ORDER FULFILMENT', style: AppType.labelCaps(AppColors.ink)),
      for (final o in _vendorOrders) Card(color: Colors.white, child: ListTile(
        title: Text('${o['product_name'] ?? 'Order item'} · ×${o['quantity'] ?? 1}'),
        subtitle: Text('Order ${o['order_number'] ?? ''} · ${o['shipping_city'] ?? ''} · ${o['fulfillment_status'] ?? ''}'),
        trailing: PopupMenuButton<String>(onSelected: (v) async {
          await ApiService.instance.vendorUpdateOrderItem((o['id'] as num).toInt(), v); await _loadVendor(); if (mounted) setState(() {});
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'processing', child: Text('Processing')),
          PopupMenuItem(value: 'shipped', child: Text('Shipped')),
          PopupMenuItem(value: 'delivered', child: Text('Delivered')),
          PopupMenuItem(value: 'cancelled', child: Text('Cancelled')),
        ]),
      )),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: _bootstrap, child: const Text('Refresh workspace')),
    ]);
  }

  Widget _driverCard(Map<String, dynamic> d, {required bool available}) {
    final status = d['status']?.toString() ?? 'unassigned';
    final next = available ? 'accept' : switch (status) {
      'assigned' => 'pickup', 'picked_up' => 'en_route', 'en_route' => 'deliver', _ => '',
    };
    final label = switch (next) {
      'accept' => 'Accept delivery', 'pickup' => 'Mark picked up',
      'en_route' => 'Start delivery', 'deliver' => 'Mark delivered', _ => 'No action',
    };
    return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ORDER ${d['order_number'] ?? ''}', style: AppType.labelCaps(AppColors.goldDeep)),
        const SizedBox(height: 5),
        Text('${d['shipping_name'] ?? ''}', style: AppType.headlineSm(AppColors.ink)),
        Text('${d['shipping_city'] ?? ''} · ${d['item_count'] ?? 0} items', style: AppType.bodySm(AppColors.subtext)),
        const SizedBox(height: 10),
        if (next.isNotEmpty) OutlinedButton(onPressed: _acting ? null : () => _driverAction((d['id'] as num).toInt(), next), child: Text(label)),
      ]),
    );
  }

  Widget _driverView() => ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
    const Eyebrow('Delivery partner'),
    Text('Your route.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
    Text(_driver['name']?.toString() ?? _user?.displayName ?? '', style: AppType.headlineMd(AppColors.ink)),
    const SizedBox(height: 14),
    SwitchListTile(
      contentPadding: EdgeInsets.zero, value: _driver['is_online'] == true,
      title: Text(_driver['is_online'] == true ? 'Online · accepting jobs' : 'Offline'),
      subtitle: Text(_driver['is_active'] == true ? 'Account active' : 'Account inactive — contact operations'),
      onChanged: _driver['is_active'] == true ? (_) => _driverToggle() : null,
    ),
    OutlinedButton.icon(onPressed: _driverLocation, icon: const Icon(Icons.my_location), label: const Text('Update my live location')),
    const SizedBox(height: 20),
    Text('YOUR ACTIVE DELIVERIES', style: AppType.labelCaps(AppColors.ink)),
    if (_myDeliveries.isEmpty) const Text('No active deliveries assigned.'),
    for (final d in _myDeliveries) _driverCard(d, available: false),
    const SizedBox(height: 16),
    Text('AVAILABLE JOBS', style: AppType.labelCaps(AppColors.ink)),
    if (_availableDeliveries.isEmpty) const Text('No jobs available right now. Go online to receive jobs.'),
    for (final d in _availableDeliveries) _driverCard(d, available: true),
  ]);

  Widget _adminView() {
    final sections = ['overview','products','orders','dispatch','drivers','vendors','users','support','promotions','campaigns','videos','departments','categories','brands','age groups','ai insights','branding'];
    return ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
      const Eyebrow('Platform operations'),
      Text('Control room.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
      Wrap(spacing: 8, runSpacing: 8, children: sections.map((s) => ChoiceChip(
        label: Text(s.toUpperCase()), selected: _adminSection == s, onSelected: (_) => _loadAdminSection(s),
      )).toList()),
      const SizedBox(height: 18),
      if (_adminSection == 'overview') ...[
        Row(children: [
          _metric('Orders', '${_admin['orders'] ?? _admin['total_orders'] ?? 0}'),
          _metric('Revenue', 'KSh ${_admin['revenue'] ?? _admin['total_revenue'] ?? 0}'),
        ]),
        Row(children: [
          _metric('Customers', '${(_admin['totals'] as Map?)?['customers'] ?? 0}'),
          _metric('Products', '${(_admin['totals'] as Map?)?['products'] ?? 0}'),
        ]),
        const SizedBox(height: 10),
        const Text('Choose a workspace section above to load live records.'),
      ] else if (_adminSection == 'ai insights') ...[
        Text('CUSTOMER SEGMENTS', style: AppType.labelCaps(AppColors.ink)),
        Text((_adminAi['customer_segments'] ?? {}).toString(), style: AppType.bodyMd(AppColors.ink)),
        const SizedBox(height: 16),
        Text('TOP CITIES', style: AppType.labelCaps(AppColors.ink)),
        for (final city in (_adminAi['top_cities'] as List? ?? const []))
          ListTile(title: Text(city['city']?.toString() ?? 'Unknown'), subtitle: Text('${city['visits'] ?? 0} visits · ${city['shoppers'] ?? 0} shoppers')),
        Text('FLAGGED ORDERS', style: AppType.labelCaps(AppColors.ink)),
        for (final item in (_adminAi['flagged_orders'] as List? ?? const []))
          ListTile(title: Text('Order ${item['order_number'] ?? item['order'] ?? ''}'), subtitle: Text(item['reason']?.toString() ?? 'Review required')),
        OutlinedButton(onPressed: () async { await ApiService.instance.adminAction('/ai/admin/segments/recompute/'); await _loadAdminSection('ai insights'); }, child: const Text('Recompute customer segments')),
      ] else if (_adminSection == 'branding') ...[
        Text('STOREFRONT LOGO', style: AppType.labelCaps(AppColors.ink)),
        const SizedBox(height: 12),
        if (_logoUrl.isNotEmpty) Image.network(_logoUrl, height: 90, fit: BoxFit.contain) else const Text('No custom logo uploaded.'),
        OutlinedButton.icon(onPressed: () async {
          final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90);
          if (x != null && mounted) setState(() => _brandingLogo = File(x.path));
        }, icon: const Icon(Icons.image_outlined), label: Text(_brandingLogo == null ? 'Choose new logo' : 'Logo selected')),
        InkButton('Save storefront logo', onPressed: _brandingLogo == null ? null : () async {
          try { final data = await ApiService.instance.uploadSiteBranding(_brandingLogo!); _logoUrl = data['logo_url']?.toString() ?? _logoUrl; _brandingLogo = null; if (mounted) setState(() {}); }
          catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
        }),
      ] else ...[
        if (_adminSection == 'drivers') Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: _createDriver, icon: const Icon(Icons.add), label: const Text('Create driver'))),
        if (['departments','categories','brands','age groups','promotions','campaigns','videos'].contains(_adminSection)) Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: _createAdminRecord, icon: const Icon(Icons.add), label: const Text('Create new'))),
        Text('${_adminRows.length} records', style: AppType.bodySm(AppColors.subtext)),
        for (final row in _adminRows) Card(color: Colors.white, child: ListTile(
          title: Text(row['name']?.toString() ?? row['store_name']?.toString() ?? row['order_number']?.toString() ?? row['subject']?.toString() ?? row['code']?.toString() ?? row['title']?.toString() ?? 'Record #${row['id'] ?? ''}'),
          subtitle: Text((row['status'] ?? row['email'] ?? row['description'] ?? row['active'] ?? '').toString()),
          trailing: PopupMenuButton<String>(
            onSelected: (v) => _adminRowAction(row, v),
            itemBuilder: (_) {
              if (_adminSection == 'vendors') return const [
                PopupMenuItem(value: 'approve', child: Text('Approve vendor')),
                PopupMenuItem(value: 'suspend', child: Text('Suspend vendor')),
              ];
              if (_adminSection == 'products') return const [
                PopupMenuItem(value: 'approve', child: Text('Approve product')),
                PopupMenuItem(value: 'reject', child: Text('Reject product')),
                PopupMenuItem(value: 'edit', child: Text('Edit product')),
                PopupMenuItem(value: 'media', child: Text('Upload product image')),
              ];
              if (_adminSection == 'orders') return const [PopupMenuItem(value: 'status', child: Text('Change order status'))];
              if (_adminSection == 'support') return const [
                PopupMenuItem(value: 'reply', child: Text('Reply to customer')),
                PopupMenuItem(value: 'resolve', child: Text('Resolve ticket')),
              ];
              if (_adminSection == 'dispatch') return const [PopupMenuItem(value: 'assign', child: Text('Assign driver'))];
      if (_adminSection == 'drivers') return const [PopupMenuItem(value: 'toggle', child: Text('Activate / deactivate driver'))];
              if (['promotions','campaigns','videos'].contains(_adminSection)) return const [PopupMenuItem(value: 'toggle', child: Text('Toggle active'))];
              if (_adminSection == 'users') return const [PopupMenuItem(value: 'toggle', child: Text('Activate / deactivate'))];
              return const [PopupMenuItem(value: 'edit', child: Text('Edit details')), PopupMenuItem(value: 'media', child: Text('Upload image')), PopupMenuItem(value: 'toggle', child: Text('Activate / deactivate'))];
            },
          ),
        )),
      ],
      const SizedBox(height: 16),
      OutlinedButton(onPressed: _bootstrap, child: const Text('Refresh dashboard')),
    ]);
  }

  Widget _applyView() => ListView(padding: const EdgeInsets.all(AppSpacing.pageGutter), children: [
    const Eyebrow('Join the marketplace'),
    Text('Build your store.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
    Text('Apply to sell on LarkTribe. Your application is reviewed by the platform team before products can go live.',
      style: AppType.bodyMd(AppColors.subtext)),
    const SizedBox(height: 20),
    _field(_storeName, 'Store name'),
    _field(_storeSlug, 'Store URL slug (optional)'),
    _field(_storeDescription, 'What do you sell?', lines: 4),
    OutlinedButton.icon(onPressed: () async { final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85); if (x != null && mounted) setState(() => _storeLogo = File(x.path)); }, icon: const Icon(Icons.image_outlined), label: Text(_storeLogo == null ? 'Choose store logo' : 'Logo selected')),
    InkButton('Submit vendor application', loading: _acting, onPressed: _acting ? null : _applyVendor),
    const SizedBox(height: 14),
    Text('Already a vendor? Sign in with your vendor account in Profile, then reopen this workspace.', style: AppType.bodySm(AppColors.subtext)),
  ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'Workspaces'),
      body: _loading ? const LarkLoading()
        : _error != null ? LarkErrorState(message: _error!, onRetry: _bootstrap)
        : _user == null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Sign in to continue', style: AppType.headlineLg(AppColors.ink)),
              const SizedBox(height: 10),
              InkButton('Sign in', onPressed: () async { if (await ensureSignedIn(context) && mounted) _bootstrap(); }),
            ])))
          : _user!.role == 'vendor' ? _vendorView()
          : _user!.role == 'driver' ? _driverView()
          : (_user!.role == 'admin' || _user!.role == 'staff') ? _adminView()
          : _applyView(),
    );
  }
}
