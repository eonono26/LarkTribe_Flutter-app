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
                shellTab.value = 4;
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
    final heroCampaigns = homepageBanners(_campaigns);

    final filtered = _dept == null
        ? _newArrivals
        : _newArrivals.where((p) => p.departmentSlug == _dept).toList();
    final shown = filtered.take(12).toList();

    return Scaffold(
      backgroundColor: AppColors.paper,
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'home-chat',
        elevation: 0,
        backgroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.xs)),
        onPressed: () => showChatbotSheet(context),
        child: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 18),
      ),
      body: Column(
        children: [
          const AtelierTopBar(line: false),
          Expanded(
            child: _loading
                ? const HomeSkeleton()
                : _failed
                    ? LarkErrorState(
                        message: "We couldn't reach LarkTribe. Check your connection and try again.",
                        onRetry: () {
                          setState(() => _loading = true);
                          _load();
                        })
                    : RefreshIndicator(
                        color: AppColors.ink,
                        onRefresh: _load,
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            heroCampaigns.isNotEmpty
                                ? HeroCarousel(campaigns: heroCampaigns)
                                : _fallbackHero(),
                            InteractiveCampaignRail(
                              campaigns: _campaigns.where((campaign) => campaign.placement == 'interactive_banner' && campaign.isLive && campaign.image != null && campaign.image!.isNotEmpty).toList(),
                            ),
                            _categoryPillars(),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 14, AppSpacing.pageGutter, 2),
                              child: Material(
                                color: AppColors.ink,
                                child: InkWell(
                                  onTap: () => Navigator.push(context,
                                      MaterialPageRoute(builder: (_) => const ShowroomScreen())),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                                    child: Row(children: [
                                      const Icon(Icons.view_in_ar_outlined, color: AppColors.goldOnDark, size: 22),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text('STEP INSIDE THE SHOWROOM',
                                              style: AppType.labelBadge(AppColors.goldOnDark)),
                                          const SizedBox(height: 3),
                                          Text('Explore the collection in motion',
                                              style: AppType.bodyMd(Colors.white)),
                                        ]),
                                      ),
                                      const Icon(Icons.arrow_forward, color: Colors.white, size: 18),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                            if (_departments.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(AppSpacing.pageGutter, 18, AppSpacing.pageGutter, 8),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    PillChip('All', selected: _dept == null, onTap: () => setState(() => _dept = null)),
                                    for (final d in _departments)
                                      PillChip(_homeDepartmentLabel(d),
                                          selected: _dept == d.slug,
                                          onTap: () => setState(() => _dept = d.slug)),
                                  ],
                                ),
                              ),
                            _storyCircles(),
                            if (_newArrivals.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              _latestFeature(_newArrivals.first),
                              const SizedBox(height: 20),
                            ],
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('AROUND YOU', style: AppType.labelBadge(AppColors.subtext)),
                                      Text(_nearbyCity == null ? 'Popular nearby' : 'Popular in $_nearbyCity',
                                          style: AppType.headlineSm(AppColors.ink)),
                                    ]),
                                  ),
                                  TextButton.icon(
                                    onPressed: _nearbyLoading ? null : _loadNearby,
                                    icon: _nearbyLoading
                                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                        : const Icon(Icons.my_location, size: 16),
                                    label: Text(_nearbyLoading ? 'Finding' : 'Use my location'),
                                  ),
                                ],
                              ),
                            ),
                            if (_nearbyMessage != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter, vertical: 6),
                                child: Text(_nearbyMessage!, style: AppType.bodySm(AppColors.subtext)),
                              ),
                            if (_nearbyProducts.isNotEmpty)
                              ProductRow(
                                eyebrow: 'Near you',
                                title: _nearbyCity == null ? 'Trending in your area' : 'Trending in $_nearbyCity',
                                products: _nearbyProducts.take(10).toList(),
                              ),
                            const SizedBox(height: 22),
                            if (_newArrivals.length > 2) ...[
                              const SizedBox(height: 28),
                              InteractiveRack(
                                products: shown,
                                title: 'The rail',
                                subtitle: 'Take one off. Turn it around.',
                              ),
                              const SizedBox(height: 24),
                            ],
                            if (_newArrivals.where((p) => p.ageGroups.any((g) => g.stage == 'baby' || g.stage == 'kids')).length > 3) ...[
                              InteractiveRack(
                                products: _newArrivals
                                    .where((p) => p.ageGroups.any((g) => g.stage == 'baby' || g.stage == 'kids'))
                                    .take(12)
                                    .toList(),
                                title: 'Babies & kids',
                                subtitle: 'Spin the ring. Find the fit.',
                                ring: true,
                              ),
                              const SizedBox(height: 24),
                            ],
                            const SizedBox(height: 18),
                            SectionHeading(
                              eyebrow: 'New arrivals',
                              title: 'Curated Archive',
                              trailing: 'View all',
                              onTrailing: () => _openList('New Arrivals',
                                  eyebrow: 'Just landed', ordering: '-created_at', departmentSlug: _dept),
                            ),
                            const SizedBox(height: 16),
                            if (shown.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter, vertical: 24),
                                child: Text('Nothing here yet — check back soon.',
                                    style: AppType.bodyMd(AppColors.subtext)),
                              )
                            else
                              MasonryProducts(products: shown),
                            if (_topRated.isNotEmpty) ...[
                              const SizedBox(height: 40),
                              ProductRow(
                                eyebrow: 'Top rated',
                                title: 'Trending Now',
                                products: _topRated.take(10).toList(),
                                arrows: true,
                              ),
                            ],
                            if (_onSale.isNotEmpty) ...[
                              const SizedBox(height: 36),
                              ProductRow(
                                eyebrow: 'Limited time',
                                title: 'The Sale Edit',
                                products: _onSale.take(10).toList(),
                                onViewAll: () => _openList('The Sale Edit',
                                    eyebrow: 'Limited time', ordering: '-discount_percentage', onSale: true),
                              ),
                            ],
                            if (_videos.isNotEmpty) ...[
                              const SizedBox(height: 36),
                              VideoShowcase(videos: _videos),
                            ],
                            if (_recommended.isNotEmpty) ...[
                              const SizedBox(height: 36),
                              ProductRow(
                                eyebrow: 'Curated for you',
                                title: 'Recommended',
                                products: _recommended.take(10).toList(),
                              ),
                            ],
                            _shopTheLook(),
                            const SizedBox(height: 40),
                            _circleCard(),
                            const SizedBox(height: 48),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
