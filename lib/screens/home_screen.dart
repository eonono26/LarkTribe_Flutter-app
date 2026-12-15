import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_gate.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/interactive_campaign_rail.dart';
import '../widgets/chatbot_sheet.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/product_row.dart';
import '../widgets/video_showcase.dart';
import '../widgets/interactive_rack.dart';
import 'main_shell.dart';
import 'product_list_screen.dart';
import 'product_detail_screen.dart';
import 'showroom_screen.dart';

int _productFreshness(ProductListItem product) {
  final date = product.updatedAt ?? product.createdAt;
  // Keep the same deterministic ID fallback used by the web showroom when
  // older list responses do not include catalogue timestamps.
  return date?.millisecondsSinceEpoch ?? product.id;
}

String _homeDepartmentLabel(Department department) {
  final value = '${department.slug} ${department.name}'.toLowerCase();
  if (RegExp(r'\b(baby|babies)\b').hasMatch(value)) return 'Babies';
  return department.name;
}

int _homeDepartmentOrder(Department department) {
  final value = '${department.slug} ${department.name}'.toLowerCase();
  if (RegExp(r'\b(baby|babies)\b').hasMatch(value)) return 0;
  if (RegExp(r'\bkids?\b').hasMatch(value)) return 1;
  if (RegExp(r'\bwomen\b').hasMatch(value)) return 2;
  if (RegExp(r'\bmen\b').hasMatch(value)) return 3;
  return 4;
}

/// Discover — the editorial home feed (Stitch screen 01).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  bool _failed = false;

  List<Campaign> _campaigns = [];
  List<ProductListItem> _newArrivals = [];
  List<ProductListItem> _onSale = [];
  List<ProductListItem> _topRated = [];
  List<ProductListItem> _recommended = [];
  List<ShowcaseVideoItem> _videos = [];
  List<Department> _departments = [];
  String? _dept; // selected department slug; null = all
  List<ProductListItem> _nearbyProducts = [];
  String? _nearbyCity;
  String? _nearbyMessage;
  bool _nearbyLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<T>> _safe<T>(Future<List<T>> f, List<int> failures) async {
    try {
      return await f;
    } catch (_) {
      failures.add(1);
      return <T>[];
    }
  }

  Future<void> _load() async {
    final api = ApiService.instance;
    final failures = <int>[];
    if (mounted && !_loading) setState(() => _loading = _newArrivals.isEmpty);
    // The consolidated /catalog/home/ endpoint is deliberately not used:
    // composing the public list endpoints keeps the feed working even when
    // that aggregate endpoint errors, same fallback the website uses.
    final results = await Future.wait<List<dynamic>>([
      _safe(api.campaigns(), failures),
      _safe(api.newArrivals(), failures),
      _safe(api.onSaleProducts(), failures),
      _safe(api.topRatedProducts(), failures),
      _safe(api.showcaseVideos(), failures),
      _safe(api.departments(), failures),
      _safe(api.isLoggedIn ? api.recommendedForYou() : Future.value(<ProductListItem>[]), failures),
    ]);
    if (!mounted) return;
    setState(() {
      _campaigns = results[0].cast<Campaign>();
      _newArrivals = results[1].cast<ProductListItem>()
        ..sort((a, b) => _productFreshness(b).compareTo(_productFreshness(a)));
      _onSale = results[2].cast<ProductListItem>()
        ..sort((a, b) => _productFreshness(b).compareTo(_productFreshness(a)));
      _topRated = results[3].cast<ProductListItem>();
      _videos = results[4].cast<ShowcaseVideoItem>();
      _departments = results[5].cast<Department>()
        ..sort((a, b) => _homeDepartmentOrder(a).compareTo(_homeDepartmentOrder(b)));
      _recommended = results[6].cast<ProductListItem>();
      _failed = failures.length >= 5;
      _loading = false;
    });
  }

  Future<void> _loadNearby() async {
    setState(() {
      _nearbyLoading = true;
      _nearbyMessage = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Turn on location services to find nearby picks.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Location was not shared. You can keep browsing the full collection.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final api = ApiService.instance;
      final place = await api.locationPing(position.latitude, position.longitude);
      final products = await api.popularNear(lat: position.latitude, lng: position.longitude);
      if (!mounted) return;
      setState(() {
        _nearbyProducts = products;
        _nearbyCity = place['city']?.toString();
        _nearbyMessage = products.isEmpty ? 'No local trends yet. Showing the latest collection instead.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _nearbyMessage = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _nearbyLoading = false);
    }
  }

  void _openList(String title, {String? eyebrow, String? ordering, bool? onSale, String? departmentSlug, String? gender, String? stage, String? categorySlug, String? ageGroupSlug}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(
          title: title,
          eyebrow: eyebrow,
          ordering: ordering,
          onSale: onSale,
          departmentSlug: departmentSlug,
          gender: gender,
          stage: stage,
          categorySlug: categorySlug,
          ageGroupSlug: ageGroupSlug,
        ),
      ),
    );
  }

  Widget _fallbackHero() {
    final first = _newArrivals.isNotEmpty ? _newArrivals.first : null;
    return AspectRatio(
      aspectRatio: 1.6,
      child: Stack(fit: StackFit.expand, children: [
        Container(color: const Color(0xFF1A1A1A)),
        if (first?.imageUrl != null) NetImage(first!.imageUrl),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x55000000), Color(0x00000000), Color(0xE6000000)],
              stops: [0, .35, 1],
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 22,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Eyebrow('Just landed', color: Colors.white, dot: true),
            const SizedBox(height: 8),
            Text('THE LATEST EDIT', style: AppType.display(Colors.white).copyWith(fontSize: 28)),
            const SizedBox(height: 14),
            InkButton('Explore new arrivals',
                variant: InkVariant.white,
                trailingIcon: Icons.arrow_forward,
                expand: false,
                height: 48,
                onPressed: () => _openList('New Arrivals', eyebrow: 'Just landed', ordering: '-created_at')),
          ]),
        ),
      ]),
    );
  }

  Widget _latestFeature(ProductListItem product) {
    final ages = product.ageGroups.map((g) => g.name).where((name) => name.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('EDITORIAL · JUST ADDED', style: AppType.labelCaps(AppColors.ink)),
              ]),
              TextButton(
                onPressed: () => _openList('New Arrivals', eyebrow: 'Just landed', ordering: '-created_at'),
                child: const Text('View all'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(slug: product.slug),
                  )),
                  child: AspectRatio(
                    aspectRatio: .78,
                    child: Stack(fit: StackFit.expand, children: [
                      NetImage(product.imageUrl, fit: BoxFit.cover),
                      Positioned(
                        top: 9,
                        left: 9,
                        child: Container(
                          color: Colors.white.withOpacity(.94),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          child: Text('NEW', style: AppType.labelBadge(AppColors.ink).copyWith(fontSize: 9)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(product.categoryName ?? 'Latest collection',
                        style: AppType.labelBadge(AppColors.subtext)),
                    const SizedBox(height: 8),
                    Text(product.name, maxLines: 3, overflow: TextOverflow.ellipsis,
                        style: AppType.headlineSm(AppColors.ink).copyWith(fontSize: 19)),
                    if (ages.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(ages, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: AppType.bodySm(AppColors.subtext)),
                    ],
                    const SizedBox(height: 10),
                    Text(formatKES(product.price), style: AppType.bodyMd(AppColors.ink)),
                    const SizedBox(height: 14),
                    InkButton(
                      'Discover',
                      height: 42,
                      expand: false,
                      trailingIcon: Icons.arrow_forward,
                      onPressed: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(slug: product.slug),
                      )),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _categoryPillars() {
    final pillars = <({String label, IconData icon, VoidCallback onTap})>[
      (label: 'Babies', icon: Icons.child_friendly_outlined, onTap: () => _openList('Babies', stage: 'baby')),
      (label: 'Kids', icon: Icons.toys_outlined, onTap: () => _openList('Kids', stage: 'kids')),
      (label: 'Women', icon: Icons.woman_2_outlined, onTap: () => _openList('Women', departmentSlug: 'women')),
      (label: 'Men', icon: Icons.man_2_outlined, onTap: () => _openList('Men', departmentSlug: 'men')),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 22, AppSpacing.pageGutter, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('SHOP BY CATEGORY', style: AppType.labelCaps(AppColors.subtext)),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 2.9,
          children: pillars.map((pillar) => Material(
            color: AppColors.paper,
            child: InkWell(onTap: pillar.onTap, child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(children: [
                Icon(pillar.icon, color: AppColors.ink, size: 19),
                const SizedBox(width: 9),
                Expanded(child: Text(pillar.label, style: AppType.headlineSm(AppColors.ink))),
                const Icon(Icons.arrow_forward, size: 15, color: AppColors.subtext),
              ]),
            )),
          )).toList(),
        ),
      ]),
    );
  }

  Widget _storyCircles() {
    final stories = <({String label, List<ProductListItem> products, VoidCallback onTap})>[
      (label: 'New in', products: _newArrivals, onTap: () => _openList('New in', ordering: '-created_at')),
      (label: 'Girls', products: _newArrivals.where((p) => p.gender == 'girls').toList(), onTap: () => _openList('Girls', gender: 'girls')),
      (label: 'Boys', products: _newArrivals.where((p) => p.gender == 'boys').toList(), onTap: () => _openList('Boys', gender: 'boys')),
      (label: 'Sale', products: _onSale, onTap: () => _openList('The Sale Edit', onSale: true, ordering: '-discount_percentage')),
      (label: 'In 3D', products: _newArrivals.where((p) => p.has3dModel).toList(), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShowroomScreen()))),
    ];
    final visible = stories.where((s) => s.products.isNotEmpty).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          child: Row(children: [
            Text('THE STORIES', style: AppType.labelCaps(AppColors.subtext)),
            const Spacer(),
            Text('Explore the edit', style: AppType.bodySm(AppColors.subtext)),
          ]),
        ),
        const SizedBox(height: 12),
        SizedBox(height: 98, child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          scrollDirection: Axis.horizontal,
          itemCount: visible.length,
          separatorBuilder: (_, __) => const SizedBox(width: 16),
          itemBuilder: (context, index) {
            final story = visible[index];
            final image = story.products.isEmpty ? null : story.products.first.imageUrl;
            return GestureDetector(
              onTap: story.onTap,
              child: SizedBox(width: 64, child: Column(children: [
                Container(
                  width: 62, height: 62, padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.goldDeep, width: 1.4)),
                  child: ClipOval(child: image == null || image.isEmpty
                    ? Container(color: AppColors.paper, child: const Icon(Icons.auto_awesome_outlined, color: AppColors.ink))
                    : NetImage(image, fit: BoxFit.cover)),
                ),
                const SizedBox(height: 7),
                Text(story.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.labelBadge(AppColors.ink)),
              ])),
            );
          },
        )),
      ]),
    );
  }

  Widget _shopTheLook() {
    if (_newArrivals.length < 3) return const SizedBox.shrink();
    final groups = <({String title, List<ProductListItem> products})>[
      (title: 'The weekend', products: _newArrivals.take(3).toList()),
      (title: 'Out & about', products: _newArrivals.skip(3).take(3).toList()),
      (title: 'Dressed up', products: _newArrivals.skip(6).take(3).toList()),
    ].where((g) => g.products.length == 3).toList();
    if (groups.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 38),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('TRY THE LOOK', style: AppType.labelCaps(AppColors.goldDeep)),
            const SizedBox(height: 5),
            Text('Pieces that go together', style: AppType.headlineLgMobile(AppColors.ink)),
          ]),
        ),
        const SizedBox(height: 16),
        SizedBox(height: 246, child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          scrollDirection: Axis.horizontal,
          itemCount: groups.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final look = groups[index];
            return GestureDetector(
              onTap: () => showModalBottomSheet<void>(
                context: context, isScrollControlled: true, backgroundColor: AppColors.paper,
                builder: (ctx) => SafeArea(child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(look.title, style: AppType.display(AppColors.ink).copyWith(fontSize: 28)),
                    const SizedBox(height: 14),
                    for (final product in look.products) ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: SizedBox(width: 54, height: 66, child: NetImage(product.imageUrl, fit: BoxFit.cover)),
                      title: Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(formatKES(product.price)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(slug: product.slug))); },
                    ),
                    const SizedBox(height: 8),
                    InkButton('Explore this edit', onPressed: () { Navigator.pop(ctx); _openList(look.title, ordering: '-created_at'); }),
                  ]),
                )),
              ),
              child: Container(
                width: 220,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Row(children: [
                    for (final product in look.products)
                      Expanded(child: Padding(padding: const EdgeInsets.only(right: 4), child: NetImage(product.imageUrl, fit: BoxFit.cover))),
                  ])),
                  const SizedBox(height: 12),
                  Text(look.title.toUpperCase(), style: AppType.labelCaps(AppColors.ink)),
                  const SizedBox(height: 4),
                  Text('Three pieces · one point of view', style: AppType.bodySm(AppColors.subtext)),
                  const SizedBox(height: 8),
                  Row(children: [Text('DISCOVER', style: AppType.labelBadge(AppColors.goldDeep)), const Spacer(), const Icon(Icons.arrow_forward, size: 16)]),
                ]),
              ),
            );
          },
        )),
      ]),
    );
  }

  Widget _circleCard() {
    final signedIn = ApiService.instance.isLoggedIn;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0E0E0E), Color(0xFF2A2A2A)],
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.workspace_premium_outlined, color: AppColors.goldOnDark, size: 18),
            const SizedBox(width: 10),
            Text('MEMBER BENEFITS', style: AppType.labelBadge(AppColors.goldOnDark)),
          ]),
          const SizedBox(height: 14),
          Text(signedIn ? 'Your membership is active' : 'The LarkTribe Circle',
              style: AppType.headlineLgMobile(Colors.white).copyWith(fontSize: 26)),
          const SizedBox(height: 10),
          Text(
            signedIn
                ? 'You save 5% on every order — applied automatically at checkout — and your lookbook and orders stay in sync across devices.'
                : 'Members save 5% on every order, keep a private lookbook and follow deliveries live from dispatch to your door.',
            style: AppType.bodyMd(Colors.white.withOpacity(.72)),
          ),
          const SizedBox(height: 20),
          InkButton(
            signedIn ? 'View profile' : 'Sign in or join',
            variant: InkVariant.white,
            height: 48,
            onPressed: () async {
              if (signedIn) {
                shellTab.value = 3;
              } else if (await ensureSignedIn(context) && mounted) {
                _load();
              }
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const heroPlaceholder = 'https://lh3.googleusercontent.com/aida/ALJJyrALJi-Yi9HmgZUfKpZe1n0-hop0TU1UvarP0qq-5xKpBrk325FnRV0fyGuAm28DbFQ6pO1fCJXoUkbgXzjswgzmY77askt2mbmonq1YV3-rLxspIZE3sddRnXCTUnTlJZiXHEMqLZ4LVQGYyQTtCrOaOpONGNpKSqURHjNCUx-sntBotNPlPuVZ0ERKiaeDRj1CppS-Za2N3lVeFZ6OIwaIzDInq4j5h3aNaRxWf7TdmQlbg8zGuOBlhGeT_Sml';
    const runwayCoat = 'https://lh3.googleusercontent.com/aida/ALJJyrCSyMtGF7gd3iFwXy2npKFOJunmg6irsQBOXExUC2sfITk4LBrYrjAXgj9jjQwaXjiXOIzoQYAP17Kd7tR03oDPtxpbfBQm55uHDTg-vvXc-Rol3V0-Jm_7DdW5vsqkbpUwTxnjMvTKSyjWAAo7jsL72DagCBXbyQusVZjdn-MSuIiN9qo-31pUzdPmzm56N68slkGJbVVhyAFQr8OSSvyg6gO_xormZ74__3EsEE9i2bulVPxCA33x4xRQ';
    const runwayDress = 'https://lh3.googleusercontent.com/aida/ALJJyrAs0L3_45K2hZF-xUpMO3leXS6b97s0SwGm4nBXskrct6gW-wyKWOPvaQd2ZwtjBPHfL-q9ATnkc02kVxTaufaymrRxxLeeW4mwgBx5aY0DRXEA74YKitekUDsRxoZFbFdag0ilOBnS8so8NZjE_EP31z18WHF7zzQ_fHF_EOO2dvKWGGzce8V0gRSxdw-ng0FCNXpwi4sDym_6t_xeuxeeb_Ups3XYjmC3oBn3hZ_UWd9l0LmPAPEocXTfw2E';
    const blazer = 'https://lh3.googleusercontent.com/aida/ALJJyrAYn5btn287qMkXMIpl6OipSlwtnAL7RCAUkGtGMrd_UyOFOPZ88LUkopXS9G8rWvPkd7WikRzAUuMArVCVlLuT0jp_WB0DWWbRAXjXLkCGqbfGFtawoyUzhRXFUX5ddGV22Kd45PBFE19Glj70o7YCKr3Yw7AYzbdqb586PubcOeV1rRArZ2iM62m-T3UBRXmtGd972nmW9RJsjb8ZcjpJtuKEZn1uwwPk5sJ9v51XC6vNMwX889saobMl2p8';
    const tote = 'https://lh3.googleusercontent.com/aida/ALJJyrDAgWJKVJ0hQ-oJRKYbyMcERnh2G277Cgr6VnTBO217s15ApUtNxu6mvkyio27abDMjFq_rGKe6rz_hcmkKV3GtL6ZRTyYrxnvjJyNVsSdIsTudhxda7C-V5oyP8d8RkU5OqdC6IjAoga32GdSuluws553J3XUk48fnkiXR3M51VONs3oonY72oQp5_BFP6Hnk-aWn2qb5a_J_keUsJcC6rposc3ivP_cqFWRnNgfWMpgPkXsWojFg6ugg';
    const loafers = 'https://lh3.googleusercontent.com/aida/ALJJyrDvUp6y_v6fjcZT6q9pkqA8LwPZhPKZf3w6tvHDxKnXpDN-mz5rXCHSWJUaqcNQdtR7FFMBVwjHXFLeFlSZObHsopGewEh3DdBBbAaSPWkv5kGHWMvd4Bq7IPVsssV6QaQoNAxl5_Q26K_zJxQP7gyfexRN-V2wuyPWb67HzvOPN8IMNJQZMVmexbyYrPZ55T8B0-sal1LZnwUCV9fDM2984hAVBCh0qIWqlfi0iUrICO3p26tkTL34QSy5dTk';
    const womenPlaceholder = 'https://lh3.googleusercontent.com/aida/ALJJyrBMXQgxEvCsccGBl3pep_HfqW7e46SHrf8fQZ35rEvdPFTzNdgt-Lv92EYVtMlPu9_1h-gsxV55786jGYPV5BKzjtHIyDbXXgdWDyHSCzURlnj0hT1CjNFuuB4iCadIQdBzWcOS0BDwYb3uci1HtszNLlB-AowUmEJYU3nVnxxW4T55HOxkMMHUh9naQOjlt3hI63ycIsQHyQ3dO25mwzGPkEMDwo3Hha--WghlvoHg4jBJtIc-lofendalrdtqOHLnHvz0';
    const menPlaceholder = 'https://lh3.googleusercontent.com/aida/ALJJyrD2ZQ4WjIxkxfCEJzz-vEIKA3yYYyjY2m45Cat5KYfkwDH-Arcyq1CcZ24XTPlvZ85wQdGdBUMgpJY_YtxHzCAdCnitHhrW8oQKHvL1oL79PNnmyz0xII_IyMyLp8FRJd9U2XQlxp5ucBCmLHtyljp57UtZ-0wCNF7kCUBXhSTCvcmv0Xs0EypNE87jGzfKAB-ooEshKfUnhBmTcz7DHv0r4zbjjFS6ZnUoAtURfhwziz3_eqH5rKwtcR1IMNuBFB8Egw';
    const trench = 'https://lh3.googleusercontent.com/aida/ALJJyrCpV-sUN5Eb4VdmhB0BBJ3683_XfcLfTOluBJHzOSrEvkZ1Aa-MHvxO6QIBq4BP6LnVTRyPXTSEVtBI0d9AgVMoH-MbRxIsAvV_RpjQ4NSxIekpU96Ptb-AMZkAc8U9JABu3RODoHpFxBYKOP5QSvJ-sSfNJLWJbiiegru5EtJh_wISEdMuOSqDnVwuudUjYZjyZSPV63QNROpESKYzQeD8nnHejCBgBDq3h9X1Up7vPQj83mRurN9_2WW1vXajKSA';
    const knitwear = 'https://lh3.googleusercontent.com/aida/ALJJyrBt_RLiTeVv0C_VXfCW_-yWPL6VLbGEuMhMx_UD92pnA8OwLGJvOZ7aMzL17KzmIlRjcnGVKADEZS-oXH6tPuwryHe1LxG3VixmXl-B4JgW20KjcFdKX1fdxatuQkzKgYnA0SXnUqFIKZCM-kAS3QCbnaJCYCOlcC1MFzx7mlzV5KSRR-Pvdbk6rs0fJrVZDIbn9zi61fFMIphMbfIT4HMz-dosDFXLGnoVYoBBiSOXRD5v5caPsfzxhxlzkmw';
    const featuredPlaceholder = 'https://lh3.googleusercontent.com/aida/ALJJyrDOxdZyX790fzTiIjXdDUnVrgAmI_cqzsxAHlBEp0n0oEzMOlrfHpW1xHzw6A-FtwAdNyZvjf0DNlq2nTRVDUkf_EbUwamQofHVpWWRwyMuivDrpprAstJdmoIeeqVxYV_QMfhvBQP-ocx24wVYGCVj7Hn6ATCqq9OSDT1WM5GBU_dneGad93rPVkEfbZ3H17s6vkM4uUuQ2TOlijYvbL17SNouE_zO0nNfAjeT1-45Ce299RIavUHUnafyf6FNE8GQVQM';

    final heroCampaigns = _campaigns.where((c) =>
        c.placement == 'homepage_banner' && c.isLive && c.image != null && c.image!.isNotEmpty).toList();
    final featuredCampaigns = _campaigns.where((c) =>
        c.placement == 'category_banner' && c.isLive && c.image != null && c.image!.isNotEmpty).toList();
    final heroImage = heroCampaigns.isNotEmpty ? heroCampaigns.first.image! : heroPlaceholder;
    final featuredImage = featuredCampaigns.isNotEmpty ? featuredCampaigns.first.image! : featuredPlaceholder;
    final women = _departments.where((d) => d.slug.toLowerCase() == 'women').toList();
    final men = _departments.where((d) => d.slug.toLowerCase() == 'men').toList();
    final womenImage = women.isNotEmpty && (women.first.primaryImageUrl?.isNotEmpty ?? false)
        ? women.first.primaryImageUrl! : womenPlaceholder;
    final menImage = men.isNotEmpty && (men.first.primaryImageUrl?.isNotEmpty ?? false)
        ? men.first.primaryImageUrl! : menPlaceholder;

    Widget sectionHeading(String eyebrow, String title, {String? action, VoidCallback? onAction}) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(eyebrow.toUpperCase(), style: AppType.labelBadge(AppColors.subtext)),
              const SizedBox(height: 5),
              Text(title, style: AppType.headlineLgMobile(AppColors.ink).copyWith(fontSize: 28)),
            ])),
            if (action != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: AppColors.ink, padding: EdgeInsets.zero),
                child: Text(action.toUpperCase(), style: AppType.labelBadge(AppColors.ink)),
              ),
          ],
        ),
      );
    }

    Widget productGrid(List<ProductListItem> products, List<String> placeholders, List<String> labels) {
      if (products.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 22,
            childAspectRatio: .59,
            children: List.generate(placeholders.length, (index) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: NetImage(placeholders[index], fit: BoxFit.cover)),
                const SizedBox(height: 9),
                Text(labels[index], maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyMd(AppColors.ink)),
                const SizedBox(height: 4),
                Text('View collection', style: AppType.bodySm(AppColors.subtext)),
              ],
            )),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GridView.builder(
          itemCount: products.length < placeholders.length ? products.length : placeholders.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 22,
            childAspectRatio: .59,
          ),
          itemBuilder: (context, index) => ProductCard(
            product: products[index],
            placeholderImage: placeholders[index % placeholders.length],
          ),
        ),
      );
    }

    Widget collectionTile(String title, String subtitle, String image, String department) {
      return GestureDetector(
        onTap: () => _openList(title, eyebrow: subtitle, departmentSlug: department),
        child: AspectRatio(
          aspectRatio: 1.18,
          child: Stack(fit: StackFit.expand, children: [
            NetImage(image, fit: BoxFit.cover),
            const DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xB9000000)],
              ),
            )),
            Positioned(
              left: 16, right: 16, bottom: 17,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title.toUpperCase(), style: AppType.labelBadge(Colors.white)),
                const SizedBox(height: 5),
                Text(subtitle, style: AppType.headlineLgMobile(Colors.white).copyWith(fontSize: 24)),
                const SizedBox(height: 8),
                Text('SHOP NOW  →', style: AppType.labelBadge(Colors.white)),
              ]),
            ),
          ]),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          const AtelierTopBar(line: false, showAnnouncement: false, showAvatar: false),
          Expanded(
            child: _loading
                ? const HomeSkeleton()
                : _failed
                    ? LarkErrorState(
                        message: "We couldn't reach LarkTribe. Check your connection and try again.",
                        onRetry: () {
                          setState(() => _loading = true);
                          _load();
                        },
                      )
                    : RefreshIndicator(
                        color: AppColors.ink,
                        onRefresh: _load,
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            // Hero: exact 3:4 editorial campaign frame from Stitch.
                            AspectRatio(
                              aspectRatio: .75,
                              child: Stack(fit: StackFit.expand, children: [
                                NetImage(heroImage, fit: BoxFit.cover, fallbackUrl: heroPlaceholder),
                                const DecoratedBox(decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0x10000000), Color(0x1A000000), Color(0xC9000000)],
                                  ),
                                )),
                                Positioned(
                                  left: 20, right: 20, bottom: 24,
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('AUTUMN / WINTER 2026', style: AppType.labelBadge(Colors.white)),
                                    const SizedBox(height: 9),
                                    Text('Architectural\nRestraint',
                                      style: AppType.display(Colors.white).copyWith(fontSize: 36, height: 1.04)),
                                    const SizedBox(height: 18),
                                    Row(children: [
                                      Expanded(child: InkButton('Shop Women', height: 44, variant: InkVariant.white,
                                        onPressed: () => _openList('Women', departmentSlug: 'women'))),
                                      const SizedBox(width: 10),
                                      Expanded(child: InkButton('Shop Men', height: 44, variant: InkVariant.outline,
                                        onPressed: () => _openList('Men', departmentSlug: 'men'))),
                                    ]),
                                  ]),
                                ),
                              ]),
                            ),

                            // RUNWAY — two shoppable product cards, on the white canvas.
                            Padding(
                              padding: const EdgeInsets.only(top: 26, bottom: 28),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                sectionHeading('Editorial Capsule', 'RUNWAY',
                                  action: 'View All',
                                  onAction: () => _openList('Runway', eyebrow: 'Limited studio pieces', ordering: '-created_at')),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 16),
                                  child: Text('Limited studio silhouettes cut in heavyweight Italian wool and brushed silk.',
                                    style: TextStyle(fontSize: 13, height: 1.55, color: AppColors.subtext)),
                                ),
                                const SizedBox(height: 18),
                                productGrid(_newArrivals.take(2).toList(), [runwayCoat, runwayDress],
                                  ['Runway Wool Overcoat', 'Draped Silk Column Dress']),
                              ]),
                            ),

                            // New Arrivals — two-column image-first product grid.
                            Padding(
                              padding: const EdgeInsets.only(bottom: 30),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                sectionHeading('Just Landed', 'New Arrivals',
                                  action: 'Shop All',
                                  onAction: () => _openList('New Arrivals', ordering: '-created_at')),
                                productGrid(_newArrivals.skip(2).take(4).toList(), [blazer, tote, loafers, runwayDress],
                                  ['Structured Blazer', 'Sculpted Tote', 'Leather Loafers', 'Silk Midi Dress']),
                              ]),
                            ),

                            // Womenswear / Menswear campaign tiles.
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                              child: Column(children: [
                                collectionTile('Womenswear', 'Fluid Tailoring', womenImage, 'women'),
                                const SizedBox(height: 14),
                                collectionTile('Menswear', 'Modern Utility', menImage, 'men'),
                              ]),
                            ),

                            // Trending Now.
                            Padding(
                              padding: const EdgeInsets.only(bottom: 30),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                sectionHeading('Most Coveted', 'Trending Now',
                                  action: 'Explore',
                                  onAction: () => _openList('Trending Now', ordering: '-rating_avg')),
                                productGrid(_topRated.take(2).toList(), [trench, knitwear],
                                  ['Gabardine Trench', 'Merino Ribbed Knit']),
                              ]),
                            ),

                            // Featured edit campaign.
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                              child: GestureDetector(
                                onTap: () => _openList('The Monochrome Study', eyebrow: 'Featured Edit'),
                                child: AspectRatio(
                                  aspectRatio: 1.12,
                                  child: Stack(fit: StackFit.expand, children: [
                                    NetImage(featuredImage, fit: BoxFit.cover, fallbackUrl: featuredPlaceholder),
                                    const DecoratedBox(decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0x00000000), Color(0xB9000000)],
                                      ),
                                    )),
                                    Positioned(
                                      left: 18, right: 18, bottom: 20,
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text('FEATURED EDIT', style: AppType.labelBadge(Colors.white)),
                                        const SizedBox(height: 7),
                                        Text('The Monochrome Study', style: AppType.headlineLgMobile(Colors.white).copyWith(fontSize: 28)),
                                        const SizedBox(height: 10),
                                        Text('DISCOVER EDIT  →', style: AppType.labelBadge(Colors.white)),
                                      ]),
                                    ),
                                  ]),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
