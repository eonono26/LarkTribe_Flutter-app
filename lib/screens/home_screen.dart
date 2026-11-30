import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/chatbot_sheet.dart';
import '../widgets/common.dart';
import '../widgets/newsletter_form.dart';
import '../widgets/product_card.dart';
import '../widgets/rail_carousel.dart';
import '../widgets/story_bar.dart';
import '../widgets/video_showcase.dart';
import '../widgets/link_resolver.dart';
import 'product_list_screen.dart';

const _fallbackImages = <String, String>{
  'baby': 'https://images.unsplash.com/photo-1519689680058-324335c77eba?q=80&w=2070&auto=format&fit=crop',
  'kids': 'https://images.unsplash.com/photo-1503454537195-1dcabb73ffb9?q=80&w=2070&auto=format&fit=crop',
  'women': 'https://images.unsplash.com/photo-1483985988355-763728e1935b?q=80&w=2070&auto=format&fit=crop',
  'men': 'https://images.unsplash.com/photo-1490578474895-699cd4e2cf59?q=80&w=2071&auto=format&fit=crop',
};

T? _firstOrNull<T>(Iterable<T> values) {
  for (final value in values) {
    return value;
  }
  return null;
}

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
  List<ProductListItem> _recommended = [];
  List<ShowcaseVideoItem> _videos = [];
  Map<String, String> _departmentImages = _fallbackImages;

  Future<List<T>> _safe<T>(Future<List<T>> request, List<int> failures) async {
    try {
      return await request;
    } catch (_) {
      failures.add(1);
      return <T>[];
    }
  }

  Future<void> _load({bool force = false}) async {
    final api = ApiService.instance;
    if (force) api.clearCache();
    final failures = <int>[];
    if (mounted && !_loading) setState(() => _loading = _newArrivals.isEmpty);
    final results = await Future.wait<List<dynamic>>([
      _safe(api.campaigns(), failures),
      _safe(api.newArrivals(), failures),
      _safe(api.showcaseVideos(), failures),
      _safe(api.departments(), failures),
      _safe(api.ageGroups(), failures),
      _safe(api.recommendedForYou(), failures),
    ]);
    if (!mounted) return;

    final departments = results[3].cast<Department>();
    final ageGroups = results[4].cast<AgeGroup>();
    final images = await Future.wait<MapEntry<String, String>>([
      _departmentImage(
        'baby',
        departments,
        ageGroups.where((group) => group.stage == 'baby').toList(),
      ).then((value) => MapEntry('baby', value)),
      _departmentImage(
        'kids',
        departments,
        ageGroups.where((group) => group.stage == 'kids' || group.stage == 'teens').toList(),
      ).then((value) => MapEntry('kids', value)),
      _departmentImage('women', departments, const []).then((value) => MapEntry('women', value)),
      _departmentImage('men', departments, const []).then((value) => MapEntry('men', value)),
    ]);
    if (!mounted) return;

    setState(() {
      _campaigns = results[0].cast<Campaign>();
      _newArrivals = results[1].cast<ProductListItem>();
      _videos = results[2].cast<ShowcaseVideoItem>();
      _recommended = results[5].cast<ProductListItem>();
      _departmentImages = Map.fromEntries(images);
      _failed = failures.length >= 5;
      _loading = false;
    });
    if (mounted) precacheRailImages(context, _newArrivals);
  }

  bool _isStage(ProductListItem p, List<String> stages) =>
      p.ageGroups.any((g) => stages.contains(g.stage));

  List<StoryData> _stories() {
    List<StorySlide> slidesFor(String title, String cover, Iterable<ProductListItem> items) => [
          StorySlide(image: cover, title: title, subtitle: 'Shop the collection'),
          for (final p in items.take(4))
            if ((p.imageUrl ?? '').isNotEmpty)
              StorySlide(image: p.imageUrl!, title: p.name, subtitle: formatKES(p.price)),
        ];

    final a = _newArrivals;
    return [
      StoryData(
        title: 'New In',
        cover: a.isNotEmpty ? (a.first.imageUrl ?? _departmentImages['kids']!) : _departmentImages['kids']!,
        slides: slidesFor('New In', a.isNotEmpty ? (a.first.imageUrl ?? '') : _departmentImages['kids']!, a),
        onShop: () => _openList('New Arrivals', eyebrow: 'Just landed', ordering: '-updated_at'),
      ),
      StoryData(
        title: 'Baby',
        cover: _departmentImages['baby']!,
        slides: slidesFor('Baby', _departmentImages['baby']!, a.where((p) => _isStage(p, const ['baby']))),
        onShop: () => _openShop(title: 'Baby', stage: 'baby'),
      ),
      StoryData(
        title: 'Kids',
        cover: _departmentImages['kids']!,
        slides: slidesFor('Kids', _departmentImages['kids']!, a.where((p) => _isStage(p, const ['kids', 'teens']))),
        onShop: () => _openShop(title: 'Kids', stage: 'kids'),
      ),
      StoryData(
        title: 'Women',
        cover: _departmentImages['women']!,
        slides: slidesFor('Women', _departmentImages['women']!, a.where((p) => p.departmentSlug == 'women')),
        onShop: () => _openShop(title: 'Women', department: 'women'),
      ),
      StoryData(
        title: 'Men',
        cover: _departmentImages['men']!,
        slides: slidesFor('Men', _departmentImages['men']!, a.where((p) => p.departmentSlug == 'men')),
        onShop: () => _openShop(title: 'Men', department: 'men'),
      ),
    ];
  }

  Future<String> _departmentImage(
    String slug,
    List<Department> departments,
    List<AgeGroup> ageGroups,
  ) async {
    final department = _firstOrNull(departments.where((item) => item.slug == slug));
    if (department?.primaryImageUrl?.isNotEmpty == true) {
      return department!.primaryImageUrl!;
    }

    if (department != null) {
      try {
        final response = await ApiService.instance.departmentMedia(department.id);
        final media = _mediaItems(response);
        final primary = _firstOrNull(media.where((item) => item['is_primary'] == true)) ??
            (media.isNotEmpty ? media.first : null);
        final image = _mediaUrl(primary);
        if (image.isNotEmpty) return image;
      } catch (error) {
        debugPrint('Could not load $slug department media: $error');
      }
    }

    if (slug == 'baby') {
      return '/media/departments/media/image_72c3f6b1.jpg';
    }
    if (slug == 'kids') {
      return '/media/departments/media/download.jpeg';
    }

    final ageImage = _firstOrNull(ageGroups
        .where((group) => group.primaryImageUrl?.isNotEmpty == true)
        .map((group) => group.primaryImageUrl!));
    return ageImage ?? _fallbackImages[slug]!;
  }

  List<Map<String, dynamic>> _mediaItems(dynamic response) {
    if (response is List) {
      return response.whereType<Map<String, dynamic>>().toList();
    }
    if (response is Map) {
      for (final key in const ['results', 'media', 'media_files', 'files']) {
        final value = response[key];
        if (value is List) {
          return value.whereType<Map<String, dynamic>>().toList();
        }
      }
    }
    return const [];
  }

  String _mediaUrl(Map<String, dynamic>? media) {
    if (media == null) return '';
    for (final key in const ['file_url', 'image_url', 'media_url', 'file', 'image', 'url']) {
      final value = media[key];
      if (value is String && value.isNotEmpty) return value;
      if (value is Map<String, dynamic>) {
        for (final nestedKey in const ['file_url', 'url']) {
          final nested = value[nestedKey];
          if (nested is String && nested.isNotEmpty) return nested;
        }
      }
    }
    return '';
  }

  void _openList(String title, {String? eyebrow, String? ordering}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(title: title, eyebrow: eyebrow, ordering: ordering),
      ),
    );
  }

  void _openShop({required String title, String? department, String? stage}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(title: title, departmentSlug: department, stage: stage),
      ),
    );
  }

  Widget _categoryTile(String title, String image, {String? department, String? stage}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openShop(title: title, department: department, stage: stage),
      child: AspectRatio(
        aspectRatio: .8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetImage(image),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x33000000)],
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, .72),
              child: Text(
                title,
                style: AppType.headlineMd(Colors.white).copyWith(fontSize: 24, letterSpacing: .5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Campaign _fallbackCampaign() => Campaign(
        id: -1,
        title: 'The Kinship Edit',
        description: 'Minimal outerwear and soft tailoring for the whole family.',
        placement: 'homepage_banner',
        style: 'hero',
        backgroundColor: '#0A0A0A',
        ctaLabel: 'Explore',
        image: 'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?q=80&w=2070&auto=format&fit=crop',
        linkUrl: '/shop',
        isLive: true,
      );

  Widget _sectionTitle(String title, {VoidCallback? onViewAll}) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 24, 8, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(title, style: AppType.headlineLg(AppColors.ink).copyWith(fontSize: 30)),
            ),
            if (onViewAll != null)
              GestureDetector(
                onTap: onViewAll,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'VIEW ALL',
                    style: AppType.labelBadge(AppColors.subtext).copyWith(letterSpacing: 1.3),
                  ),
                ),
              ),
          ],
        ),
      );

  List<ProductListItem> get _kidsRing => _newArrivals
      .where((p) => _isStage(p, const ['baby', 'kids']))
      .take(8)
      .toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final homepageCampaigns = _campaigns
        .where((campaign) =>
            campaign.placement == 'homepage_banner' && campaign.isLive && campaign.image?.isNotEmpty == true)
        .toList();

    return Scaffold(
      backgroundColor: Colors.white,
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
                        },
                      )
                    : RefreshIndicator(
                        color: AppColors.ink,
                        onRefresh: () => _load(force: true),
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 32),
                          children: [
                            HeroCarousel(
                              campaigns: homepageCampaigns.isEmpty ? [_fallbackCampaign()] : homepageCampaigns,
                              aspectRatio: 16 / 6,
                            ),
                            StoryBar(stories: _stories()),
                            if (_newArrivals.length >= 3) ...[
                              _sectionTitle('The Rail'),
                              RailCarousel(products: _newArrivals.take(10).toList(), height: 400),
                            ],
                            if (_kidsRing.length >= 4) ...[
                              _sectionTitle('Kids, Spinning'),
                              RailCarousel(products: _kidsRing, height: 360, ring: true),
                            ],
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              child: GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: .8,
                                padding: EdgeInsets.zero,
                                children: [
                                  _categoryTile('Baby', _departmentImages['baby']!, stage: 'baby'),
                                  _categoryTile('Kids', _departmentImages['kids']!, stage: 'kids'),
                                  _categoryTile('Women', _departmentImages['women']!, department: 'women'),
                                  _categoryTile('Men', _departmentImages['men']!, department: 'men'),
                                ],
                              ),
                            ),
                            if (_newArrivals.isNotEmpty) ...[
                              _sectionTitle(
                                'New In',
                                onViewAll: () => _openList(
                                  'New Arrivals',
                                  eyebrow: 'Just landed',
                                  ordering: '-updated_at',
                                ),
                              ),
                              MasonryProducts(
                                products: _newArrivals.take(9).toList(),
                                imageAspectRatio: 1,
                              ),
                            ],
                            if (_videos.isNotEmpty) ...[
                              const SizedBox(height: 24),
                              VideoShowcase(videos: _videos),
                            ],
                            const NewsletterForm(),
                            if (_recommended.isNotEmpty) ...[
                              _sectionTitle('Just For You', onViewAll: () => _openList('Just For You')),
                              MasonryProducts(
                                products: _recommended.take(12).toList(),
                                imageAspectRatio: 1,
                              ),
                            ],
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
                              child: Column(
                                children: [
                                  Text(
                                    'Designed for modern Larktribe. Made in Kenya, worn everywhere.',
                                    textAlign: TextAlign.center,
                                    style: AppType.headlineMd(AppColors.ink).copyWith(fontSize: 24, height: 1.35),
                                  ),
                                  const SizedBox(height: 16),
                                  GestureDetector(
                                    onTap: () => openLink(context, '/about'),
                                    child: Text(
                                      'READ OUR STORY',
                                      style: AppType.labelBadge(AppColors.subtext)
                                          .copyWith(letterSpacing: 1.4, decoration: TextDecoration.underline),
                                    ),
                                  ),
                                ],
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
