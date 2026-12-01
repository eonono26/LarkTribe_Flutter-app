import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../screens/product_detail_screen.dart';
import '../screens/product_list_screen.dart';
import '../screens/order_detail_screen.dart';
import '../screens/shared_try_on_screen.dart';
import '../screens/showroom_screen.dart';
import '../screens/deals_screen.dart';
import '../screens/coupons_screen.dart';
import '../screens/support_screen.dart';
import '../screens/try_on_looks_screen.dart';
import '../screens/workspaces_screen.dart';
import '../screens/account_screen.dart';
import '../screens/orders_screen.dart';
import '../screens/addresses_screen.dart';
import '../screens/payments_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/wishlist_screen.dart';
import '../screens/catalog_screen.dart';
import '../screens/brands_screen.dart';
import '../screens/brand_detail_screen.dart';
import '../screens/search_screen.dart';
import '../screens/cart_screen.dart';
import '../screens/checkout_screen.dart';
import '../screens/login_screen.dart';
import '../screens/info/about_screen.dart';
import '../screens/info/contact_screen.dart';
import '../screens/info/delivery_screen.dart';
import '../screens/info/faq_screen.dart';
import '../screens/info/help_screen.dart';
import '../screens/info/privacy_screen.dart';
import '../screens/info/returns_screen.dart';
import '../screens/info/terms_screen.dart';

/// Resolves the same internal paths the web storefront uses
/// (/product/:slug, /category/:slug, /categories/:slug, /brand/:id, /deals)
/// to native screens, and falls back to an external browser for anything
/// else (e.g. a full https:// URL).
Future<void> openLink(BuildContext context, String? link) async {
  if (link == null || link.isEmpty || link == '#' || link == '/') return;

  final uri = Uri.tryParse(link);
  final isInternal = !link.startsWith('http') || uri?.host == 'larktribe.com' || uri?.host == 'www.larktribe.com';
  if (!isInternal) { if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication); return; }
  final path = uri?.path ?? link;
  final query = uri?.queryParameters ?? const <String, String>{};
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();

  if (segments.isEmpty) return;

  if (segments[0] == 'product' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: segments[1])));
    return;
  }
  if (segments[0] == 'category' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: segments[1], departmentSlug: segments[1], gender: query['gender'], stage: query['stage'], ordering: query['ordering'])));
    return;
  }
  if (segments[0] == 'categories' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: segments[1], categorySlug: segments[1], gender: query['gender'], ordering: query['ordering'])));
    return;
  }
  if (segments[0] == 'brand' && segments.length > 1) {
    final id = int.tryParse(segments[1]);
    if (id != null) Navigator.push(context, MaterialPageRoute(builder: (_) => BrandDetailScreen(brandId: id)));
    return;
  }
  if (segments[0] == 'search') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: query['q'])));
    return;
  }
  if (segments[0] == 'cart') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()));
    return;
  }
  if (segments[0] == 'checkout') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
    return;
  }
  if (segments[0] == 'login' || segments[0] == 'register') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    return;
  }
  if (segments[0] == 'showroom') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ShowroomScreen()));
    return;
  }
  if (segments[0] == 'look' && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => SharedTryOnScreen(token: segments[1])));
    return;
  }
  if (segments[0] == 'deals') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const DealsScreen()));
    return;
  }
  if (segments[0] == 'looks' || (segments[0] == 'account' && segments.length > 1 && segments[1] == 'looks')) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const TryOnLooksScreen()));
    return;
  }
  if (segments[0] == 'shop' && segments.length >= 3 && segments[1] == 'age') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: 'Shop by age', ageGroupSlug: segments[2])));
    return;
  }
  if (segments[0] == 'shop') {
    final department = query['department'];
    final category = query['category'];
    if (department != null || category != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: department ?? category ?? 'Shop', departmentSlug: department, categorySlug: category, gender: query['gender'], stage: query['stage'], ageGroupSlug: query['age_group'], ordering: query['ordering'])));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogScreen()));
    }
    return;
  }
  if (segments[0] == 'categories' && segments.length == 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CatalogScreen()));
    return;
  }
  if (segments[0] == 'brands') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const BrandsScreen()));
    return;
  }
  if (segments[0] == 'admin') {
    final section = segments.length < 2 ? 'overview' : switch (segments[1]) {
      'insights' => 'ai insights',
      'age-groups' => 'age groups',
      'branding' => 'branding',
      'dispatch' => 'dispatch',
      'drivers' => 'drivers',
      'products' => 'products',
      'orders' => 'orders',
      'vendors' => 'vendors',
      'users' => 'users',
      'support' => 'support',
      'promotions' => 'promotions',
      'categories' => 'categories',
      'departments' => 'departments',
      'brands' => 'brands',
      _ => 'overview',
    };
    Navigator.push(context, MaterialPageRoute(builder: (_) => WorkspacesScreen(initialSection: section)));
    return;
  }
  if (segments[0] == 'vendor' || segments[0] == 'driver') {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkspacesScreen()));
    return;
  }
  if (segments[0] == 'account' && segments.length == 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen()));
    return;
  }
  if (segments[0] == 'account' && segments.length > 1) {
    final page = segments[1];
    final Widget? screen = switch (page) {
      'coupons' => const CouponsScreen(),
      'support' => const SupportScreen(),
      'orders' => const OrdersScreen(),
      'addresses' => const AddressesScreen(),
      'payment-methods' => const PaymentsScreen(),
      'notifications' => const NotificationsScreen(),
      'wishlist' => const WishlistScreen(),
      _ => null,
    };
    if (screen != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
      return;
    }
  }
  final infoScreens = <String, Widget>{
    'about': const AboutScreen(),
    'contact': const ContactScreen(),
    'delivery': const DeliveryScreen(),
    'faq': const FaqScreen(),
    'help': const HelpScreen(),
    'privacy': const PrivacyScreen(),
    'returns': const ReturnsScreen(),
    'terms': const TermsScreen(),
    'download': const AboutScreen(),
  };
  if (infoScreens.containsKey(segments[0])) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => infoScreens[segments[0]]!));
    return;
  }
  if ((segments[0] == 'orders' || segments[0] == 'order') && segments.length > 1) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(orderNumber: segments[1])));
    return;
  }

  if (uri != null) {
    final destination = link.startsWith('http') ? uri : Uri.https('larktribe.com', uri.path, uri.queryParameters.isEmpty ? null : uri.queryParameters);
    await launchUrl(destination, mode: LaunchMode.externalApplication);
  }
}
