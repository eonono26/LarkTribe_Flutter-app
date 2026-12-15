import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/recent_searches.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'brands_screen.dart';
import 'product_list_screen.dart';
import 'search_screen.dart';
import 'cart_screen.dart';

String _departmentLabel(Department d) {
  final value = '${d.slug} ${d.name}'.toLowerCase();
  if (RegExp(r'\b(baby|babies)\b').hasMatch(value)) return 'Babies';
  if (RegExp(r'\bkids?\b').hasMatch(value)) return 'Kids';
  if (RegExp(r'\bwomen\b').hasMatch(value)) return 'Women';
  if (RegExp(r'\bmen\b').hasMatch(value)) return 'Men';
  return d.name;
}

int _departmentOrder(Department d) {
  final label = _departmentLabel(d);
  const order = ['Babies', 'Kids', 'Women', 'Men'];
  final index = order.indexOf(label);
  return index < 0 ? 4 : index;
}

String _roman(int n) {
  const map = [
    [10, 'X'], [9, 'IX'], [5, 'V'], [4, 'IV'], [1, 'I'],
  ];
  var out = '';
  var v = n;
  for (final m in map) {
    while (v >= (m[0] as int)) {
      out += m[1] as String;
      v -= m[0] as int;
    }
  }
  return out;
}

/// Catalog tab — search plus visual taxonomy (Stitch screen 11).
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _search = TextEditingController();
  bool _loading = true;
  bool _failed = false;
  List<Department> _departments = [];
  List<Category> _categories = [];
  List<AgeGroup> _ageGroups = [];
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _load();
    RecentSearches.load().then((r) {
      if (mounted) setState(() => _recent = r);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = ApiService.instance;
    try {
      final r = await Future.wait<List<dynamic>>([
        api.departments(),
        api.categories(),
        api.ageGroups().catchError((_) => <AgeGroup>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _departments = r[0].cast<Department>()
          ..sort((a, b) => _departmentOrder(a).compareTo(_departmentOrder(b)));
        _categories = r[1].cast<Category>();
        _ageGroups = r[2].cast<AgeGroup>();
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = _departments.isEmpty;
        });
      }
    }
  }

  Future<void> _runSearch(String q) async {
    final query = q.trim();
    if (query.isEmpty) return;
    final updated = await RecentSearches.add(query);
    if (!mounted) return;
    setState(() => _recent = updated);
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: query)));
  }

  void _go(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Widget _caps(String text, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(children: [
          Expanded(child: Text(text.toUpperCase(), style: AppType.labelCaps(AppColors.ink))),
          if (trailing != null) trailing,
        ]),
      );

  Widget _quickTile(IconData icon, String top, String bottom, VoidCallback onTap) => Expanded(
        child: Material(
          color: AppColors.surfaceLow,
          borderRadius: BorderRadius.circular(AppRadii.xs),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.xs),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(icon, size: 20, color: AppColors.goldDeep),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(top.toUpperCase(), style: AppType.labelBadge(AppColors.ink).copyWith(fontSize: 10)),
                    const SizedBox(height: 2),
                    Text(bottom, style: AppType.bodySm(AppColors.inkSoft), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _chip(String label, VoidCallback onTap) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.xs),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.xs),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Text(label, style: AppType.bodyMd(AppColors.ink)),
          ),
        ),
      );

  String _subtitleFor(Department d) {
    final names = _categories
        .where((c) => c.department?.slug == d.slug)
        .take(3)
        .map((c) => c.name)
        .toList();
    return names.isEmpty ? (d.description ?? '') : names.join(', ');
  }

  Widget _volumeTile(int index, Department d, {required double aspect, bool large = false}) {
    final title = _departmentLabel(d);
    return GestureDetector(
      onTap: () => _go(ProductListScreen(
          title: title, eyebrow: 'Collections / $title', departmentSlug: d.slug)),
      child: AspectRatio(
        aspectRatio: aspect,
        child: Stack(fit: StackFit.expand, children: [
          Container(color: AppColors.stone900),
          if (d.primaryImageUrl != null) NetImage(d.primaryImageUrl),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xE6000000)],
                stops: [.4, 1],
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              color: Colors.white,
              child: Text('VOL. ${_roman(index + 1)}',
                  style: AppType.labelBadge(AppColors.ink).copyWith(fontSize: 9.5)),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_subtitleFor(d),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodySm(Colors.white.withOpacity(.85))),
              const SizedBox(height: 4),
              Text(title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.headlineMd(Colors.white).copyWith(fontSize: large ? 26 : 20)),
              const SizedBox(height: 4),
              Text('${d.productCount} Items',
                  style: AppType.labelBadge(AppColors.goldOnDark).copyWith(letterSpacing: 1)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const featured = 'https://lh3.googleusercontent.com/aida/ALJJyrBMXQgxEvCsccGBl3pep_HfqW7e46SHrf8fQZ35rEvdPFTzNdgt-Lv92EYVtMlPu9_1h-gsxV55786jGYPV5BKzjtHIyDbXXgdWDyHSCzURlnj0hT1CjNFuuB4iCadIQdBzWcOS0BDwYb3uci1HtszNLlB-AowUmEJYU3nVnxxW4T55HOxkMMHUh9naQOjlt3hI63ycIsQHyQ3dO25mwzGPkEMDwo3Hha--WghlvoHg4jBJtIc-lofendalrdtqOHLnHvz0';
    const arrivals = 'https://lh3.googleusercontent.com/aida/ALJJyrAYn5btn287qMkXMIpl6OipSlwtnAL7RCAUkGtGMrd_UyOFOPZ88LUkopXS9G8rWvPkd7WikRzAUuMArVCVlLuT0jp_WB0DWWbRAXjXLkCGqbfGFtawoyUzhRXFUX5ddGV22Kd45PBFE19Glj70o7YCKr3Yw7AYzbdqb586PubcOeV1rRArZ2iM62m-T3UBRXmtGd972nmW9RJsjb8ZcjpJtuKEZn1uwwPk5sJ9v51XC6vNMwX889saobMl2p8';
    const clothing = 'https://lh3.googleusercontent.com/aida/ALJJyrBtAb1m8qtyGzFcD0XkovCsGYtwpbRD4xrI1yqKFGqPQcG-emjlwlausqBlrebx7PyhjPoesbuV1hn7DEr-odwaHvO0uOe1iYespQ_VkQ2Wy-tO40DGbAbuTXi0SHhxe3IY-M-mfmNclVIGfszZBZTvbBJPTrtBjtFVfeP3kGbhSSYRS4GkcMtOVcHc7LAy69m1kYNBAPLzdG4KO5VemVDrsAEnSkrjTzHOwS49E9Vgcgb8xO59dAu27Q';
    const shoes = 'https://lh3.googleusercontent.com/aida/ALJJyrDKxhzDYBoMU0EMYU_28JTmtAkJpFngv-zD8ELulRCKAYoTHrW-Y45LUZklfbfdoBSRdCAA-Z_G1vhWBcb5Lxm4pQVt5mkMRCrIo5vXbOAXCtLHpu5-dqPAn9Qlnl01DB8Va0gU-CQHkVGD6goESytujSBXfz-8Wx5DMkrTDj_3llCUXga9jiD2InilCyUn3drf3ltN-wSzWP_busKi3ydilqMPaL0X2TwPq2gQEk7rcPsUroxg2kSfy4AmNfA';
    const bags = 'https://lh3.googleusercontent.com/aida/ALJJyrDAgWJKVJ0hQ-oJRKYbyMcERnh2G277Cgr6VnTBO217s15ApUtNxu6mvkyio27abDMjFq_rGKe6rz_hcmkKV3GtL6ZRTyYrxnvjJyNVsSdIsTudhxda7C-V5oyP8d8RkU5OqdC6IjAoga32GdSuluws553J3XUk48fnkiXR3M51VONs3oonY72oQp5_BFP6Hnk-aWn2qb5a_J_keUsJcC6rposc3ivP_cqFWRnNgfWMpgPkXsWojFg6ugg';
    const accessories = 'https://lh3.googleusercontent.com/aida/ALJJyrBEyoiAzuzqGKTV9dbgrSoWP86u6xpfcU4kmlExJSu52WbsrG74q2Bjj8TNWiySbgMCYjDCIhRVHo9ts69HnJrdORo86ZQp3BXOMuMALdDttNV250u49aW8CH-8xHx7RqJCixfEbnbYC51AB8eoP9bg0j-A31AurAqjOAmN40tW7BL8l4-wWvnZAujQWh511iy8bYeb9durOeZBxefBfhEU8mNuhJizfe15qncS4XjbwFI734HqSoc2';
    const mensOuterwear = 'https://lh3.googleusercontent.com/aida/ALJJyrArjZzxugzhPi-FEEK5mwi37li7xaf6VaTyoAqRGAgNXC4V9ygIAbMBegVNPDnqpBR418wBcFF5Rv7_3YLRDHBb8SNesr9qXZ24yJEtzduPpZCmYTe076oqgxJwaJZtY1wP5DoZho73uGsjQ6dLDV-6n38LU0d_yVJNvZBSiSDT4Ebnti8KH17MzJzTcuGEtSA0UGayxbjpPiLTUbm10UDSglvequTRb3SrROQ0P6XwN9BEIZONMhmIsQ';
    const mensShirts = 'https://lh3.googleusercontent.com/aida/ALJJyrApe4v-FTtvxp_KLEPxSQf8_A1hl_I8SVd_HmoqhcypLIwSkkWR2DCgyo1C2LPSQ1T69siF768rVTkhP6bRmJnnhup4GMzNITF8gAvVfUf4EpoEwYNU9XlcpWvdyq1RrE9hqJnN4Vp4juqNtgGcOydCl0hSbmUVKGQOMv74oiSLlNivws6QNXWYOP8DWMMkL92rMmdF440xAF80wFoqOU3wSEl2sI8PGdDcoxsPaKy8l3yht0xr1JPC3cHo_dVo';
    const campaign = 'https://lh3.googleusercontent.com/aida/ALJJyrDOxdZyX790fzTiIjXdDUnVrgAmI_cqzsxAHlBEp0n0oEzMOlrfHpW1xHzw6A-FtwAdNyZvjf0DNlq2nTRVDUkf_EbUwamQofHVpWWRwyMuivDrpprAstJdmoIeeqVxYV_QMfhvBQP-ocx24wVYGCVj7Hn6ATCqq9OSDT1WM5GBU_dneGad93rPVkEfbZ3H17s6vkM4uUuQ2TOlijYvbL17SNouE_zO0nNfAjeT1-45Ce299RIavUHUnafyf6FNE8GQVQM';
    const essentials = 'https://lh3.googleusercontent.com/aida/ALJJyrDEmHS3KWf0bpgukY0kZUN2UR1_19-gYDCa6eJ8wZRKbNRH7daH6n-PGVRD0myXxjhkzfg4NK9UlIDHRuF_r9gEt8rIrc_bvs3velBe5yDba5hglBo9ie1CfFPCuYlKWtUTimYfZtFWJaSZi0-VyQms39lgfgcjeGt1UUQVgI_NH5Ai5_Qdxf_NFXN5y2YK6LckI4_TRBLX2--8_wLbfQzBQuX0U7Ffcr8WEG9sqhhivmdNaW_4Yk4XyMIy9zA4Iw';

    Category? categoryFor(String needle) {
      for (final category in _categories) {
        if ('${category.name} ${category.slug}'.toLowerCase().contains(needle)) return category;
      }
      return null;
    }

    void openCategory(String title, String needle, String fallbackSlug, {String? department}) {
      final category = categoryFor(needle);
      _go(ProductListScreen(
        title: title,
        categorySlug: category?.slug ?? fallbackSlug,
        departmentSlug: department,
      ));
    }

    final women = _departments.where((d) => d.slug.toLowerCase() == 'women').toList();
    final womenImage = women.isNotEmpty && (women.first.primaryImageUrl?.isNotEmpty ?? false)
        ? women.first.primaryImageUrl!
        : featured;

    Widget categoryTile(String title, String count, String image, VoidCallback onTap) {
      return GestureDetector(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1.02,
            child: Stack(fit: StackFit.expand, children: [
              NetImage(image, fit: BoxFit.cover, fallbackUrl: image),
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  width: 32,
                  height: 32,
                  color: Colors.white,
                  child: const Icon(Icons.chevron_right, size: 19, color: AppColors.ink),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyMd(AppColors.ink)),
          const SizedBox(height: 2),
          Text(count, style: AppType.bodySm(AppColors.subtext)),
        ]),
      );
    }

    Widget editTile(String eyebrow, String title, String subtitle, String image, VoidCallback onTap) {
      return GestureDetector(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 1.35,
          child: Stack(fit: StackFit.expand, children: [
            NetImage(image, fit: BoxFit.cover, fallbackUrl: image),
            const DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xB8000000)],
              ),
            )),
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(eyebrow.toUpperCase(), style: AppType.labelBadge(Colors.white)),
                const SizedBox(height: 5),
                Text(title, style: AppType.headlineSm(Colors.white).copyWith(fontSize: 19)),
                Text(subtitle, style: AppType.bodySm(Colors.white.withOpacity(.85))),
              ]),
            ),
          ]),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(children: [
        const AtelierTopBar(line: false),
        Expanded(
          child: _loading
              ? const LarkLoading()
              : _failed
                  ? LarkErrorState(onRetry: () {
                      setState(() => _loading = true);
                      _load();
                    })
                  : RefreshIndicator(
                      color: AppColors.ink,
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 28),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                            child: Row(children: [
                              Expanded(child: Text('Shop', style: AppType.headlineLgMobile(AppColors.ink).copyWith(fontSize: 30))),
                              IconButton(onPressed: () => _go(const CartScreen()), icon: const Icon(Icons.shopping_bag_outlined)),
                              IconButton(onPressed: () => _go(const SearchScreen()), icon: const Icon(Icons.search)),
                            ]),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                              controller: _search,
                              textInputAction: TextInputAction.search,
                              onSubmitted: _runSearch,
                              decoration: InputDecoration(
                                hintText: 'Search coats, dresses, trousers...',
                                prefixIcon: const Icon(Icons.search, size: 19),
                                filled: true,
                                fillColor: AppColors.surfaceLow,
                                border: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.hairline)),
                                enabledBorder: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.hairline)),
                                focusedBorder: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.ink)),
                                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
                            child: Row(children: [
                              for (final item in [
                                ('Women', () => _go(ProductListScreen(title: "Women's Clothing", departmentSlug: 'women'))),
                                ('Men', () => _go(ProductListScreen(title: "Men's Clothing", departmentSlug: 'men'))),
                                ('Edits', () => _go(const ProductListScreen(title: 'Featured Edits', eyebrow: 'Curated collections'))),
                              ])
                                Expanded(child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: OutlinedButton(
                                    onPressed: item.$2,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.ink,
                                      side: const BorderSide(color: AppColors.hairline),
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                                    ),
                                    child: Text(item.$1.toUpperCase(), style: AppType.labelBadge(AppColors.ink)),
                                  ),
                                )),
                            ]),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                            child: GestureDetector(
                              onTap: () => _go(ProductListScreen(title: "Women's New Arrivals", departmentSlug: 'women', ordering: '-created_at')),
                              child: AspectRatio(
                                aspectRatio: 1.32,
                                child: Stack(fit: StackFit.expand, children: [
                                  NetImage(womenImage, fit: BoxFit.cover, fallbackUrl: featured),
                                  const DecoratedBox(decoration: BoxDecoration(
                                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB9000000)]),
                                  )),
                                  Positioned(
                                    left: 16,
                                    right: 16,
                                    bottom: 16,
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('NEW SEASON', style: AppType.labelBadge(Colors.white)),
                                      const SizedBox(height: 5),
                                      Text("Women's New Arrivals", style: AppType.headlineLgMobile(Colors.white).copyWith(fontSize: 25)),
                                    ]),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              _caps('Shop Categories'),
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 18,
                                childAspectRatio: .78,
                                padding: EdgeInsets.zero,
                                children: [
                                  categoryTile('New Arrivals', 'New season', arrivals, () => _go(const ProductListScreen(title: 'New Arrivals', ordering: '-created_at'))),
                                  categoryTile('Clothing & Outerwear', '', clothing, () => openCategory('Clothing & Outerwear', 'clothing', 'clothing')),
                                  categoryTile('Shoes', '', shoes, () => openCategory('Shoes', 'shoe', 'shoes')),
                                  categoryTile('Bags', '', bags, () => openCategory('Bags', 'bag', 'bags')),
                                  categoryTile('Accessories', '', accessories, () => openCategory('Accessories', 'accessor', 'accessories')),
                                  categoryTile('Seasonal Sale', 'Selected pieces', mensOuterwear, () => _go(const ProductListScreen(title: 'Seasonal Sale', onSale: true))),
                                  categoryTile('Jackets & Tailoring', '', mensOuterwear, () => openCategory('Jackets & Tailoring', 'jacket', 'outerwear')),
                                  categoryTile('Shirts & Knitwear', '', mensShirts, () => openCategory('Shirts & Knitwear', 'shirt', 'shirts')),
                                  categoryTile('Footwear', '', shoes, () => openCategory('Footwear', 'footwear', 'footwear', department: 'men')),
                                ],
                              ),
                            ]),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              editTile('Limited Studio Pieces', 'RUNWAY Capsule', 'Explore the runway edit', campaign, () => _go(const ProductListScreen(title: 'RUNWAY Capsule', eyebrow: 'Limited Studio Pieces'))),
                              const SizedBox(height: 12),
                              editTile('Trending Now', 'Most saved this week', 'Explore trending pieces', essentials, () => _go(const ProductListScreen(title: 'Trending Now', ordering: '-rating_avg'))),
                            ]),
                          ),
                        ],
                      ),
                    ),
        ),
      ]),
    );
  }
}}
