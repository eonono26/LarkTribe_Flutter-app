import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../screens/product_detail_screen.dart';
import '../screens/product_list_screen.dart';
import '../screens/order_detail_screen.dart';
import '../screens/search_screen.dart';
import '../screens/info/about_screen.dart';

String _titleFromSlug(String value) => value
    .split(RegExp(r'[-_]'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

/// Resolves storefront links, including /shop filters, to native screens.
Future<void> openLink(BuildContext context, String? link) async {
  if (link == null || link.isEmpty || link == '#') return;

  final uri = Uri.tryParse(link);
  if (uri == null) return;
  final path = uri.path;
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  final query = uri.queryParameters;

  if (segments.isEmpty) {
    if (link.startsWith('http')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return;
  }

  if (segments[0] == 'product' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: segments[1])));
    return;
  }
  if (segments[0] == 'category' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: segments[1], departmentSlug: segments[1])));
    return;
  }
  if (segments[0] == 'categories' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: segments[1], categorySlug: segments[1])));
    return;
  }
  if (segments[0] == 'brand' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: 'Brand', brandSlug: segments[1])));
    return;
  }
  if (segments[0] == 'deals') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductListScreen(title: 'Deals', ordering: '-discount_percentage', onSale: true)));
    return;
  }
  if (segments[0] == 'shop') {
    final search = query['search'] ?? query['q'];
    if (search != null && search.isNotEmpty) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: search)));
      return;
    }
    final department = query['department'];
    final category = query['category'];
    final brand = query['brand'];
    final stage = query['stage'];
    final ageGroup = query['age_group'];
    final gender = query['gender'];
    final title = [
      if (department != null) _titleFromSlug(department),
      if (category != null) _titleFromSlug(category),
      if (stage != null) _titleFromSlug(stage),
      if (gender != null) _titleFromSlug(gender),
    ].join(' ');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(
          title: title.isEmpty ? 'All Products' : title,
          departmentSlug: department,
          categorySlug: category,
          brandSlug: brand,
          stage: stage,
          ageGroupSlug: ageGroup,
          gender: gender,
          ordering: query['sort'] ?? query['ordering'],
          onSale: query['on_sale'] == 'true' ? true : null,
          initialSize: query['size'],
          initialPriceRange: query['price_range'],
        ),
      ),
    );
    return;
  }
  if (segments[0] == 'about') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()));
    return;
  }
  if ((segments[0] == 'orders' || segments[0] == 'order') && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(orderNumber: segments[1])));
    return;
  }

  if (link.startsWith('http')) {
    final uri = Uri.tryParse(link);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
