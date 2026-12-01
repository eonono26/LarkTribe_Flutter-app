import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_gate.dart';
import '../widgets/common.dart';

class CouponsScreen extends StatefulWidget {
  const CouponsScreen({super.key});
  @override
  State<CouponsScreen> createState() => _CouponsScreenState();
}

class _CouponsScreenState extends State<CouponsScreen> {
  List<WalletCoupon> _available = [];
  List<WalletCoupon> _saved = [];
  bool _loading = true;
  String? _error;
  String? _claiming;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final api = ApiService.instance;
      final signedIn = api.isLoggedIn || await api.me() != null;
      if (!signedIn) {
        if (mounted) setState(() { _loading = false; _error = 'Sign in to manage your coupon wallet.'; });
        return;
      }
      final values = await Future.wait([api.availableCoupons(), api.myCoupons()]);
      if (mounted) setState(() { _available = values[0]; _saved = values[1]; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _claim(WalletCoupon coupon) async {
    setState(() => _claiming = coupon.code);
    try {
      await ApiService.instance.claimCoupon(coupon.code);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Coupon saved to your wallet.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _claiming = null);
    }
  }

  Widget _coupon(WalletCoupon c, {bool saved = false}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Container(width: 52, height: 52, alignment: Alignment.center,
        decoration: const BoxDecoration(color: AppColors.ink),
        child: const Icon(Icons.local_offer_outlined, color: Colors.white)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.code, style: AppType.labelCaps(AppColors.ink).copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(c.summary, style: AppType.headlineMd(AppColors.ink)),
        if (c.validUntil != null) Text('Valid until ${c.validUntil!.toLocal().toString().split(' ').first}', style: AppType.bodySm(AppColors.subtext)),
      ])),
      if (saved)
        const Icon(Icons.check_circle_outline, color: AppColors.goldDeep)
      else
        TextButton(onPressed: _claiming == c.code ? null : () => _claim(c),
          child: Text(_claiming == c.code ? 'Saving…' : 'Save')),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.paper,
    appBar: const AtelierAppBar(title: 'Your coupon wallet'),
    body: _loading ? const LarkLoading() : _error != null
      ? LarkErrorState(message: _error!, onRetry: _load)
      : RefreshIndicator(onRefresh: _load, child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageGutter),
          children: [
            const Eyebrow('Offers worth keeping'),
            const SizedBox(height: 8),
            Text('Saved for later.', style: AppType.display(AppColors.ink).copyWith(fontSize: 34)),
            const SizedBox(height: 6),
            Text('Save eligible offers here, then enter the code at checkout. Discounts are validated by LarkTribe at checkout.',
              style: AppType.bodyMd(AppColors.subtext)),
            const SizedBox(height: 28),
            Text('MY SAVED COUPONS', style: AppType.labelCaps(AppColors.ink)),
            const SizedBox(height: 12),
            if (_saved.isEmpty) Text('Your wallet is empty. Save an offer below.', style: AppType.bodyMd(AppColors.subtext))
            else for (final c in _saved) _coupon(c, saved: true),
            const SizedBox(height: 24),
            Text('AVAILABLE OFFERS', style: AppType.labelCaps(AppColors.ink)),
            const SizedBox(height: 12),
            if (_available.isEmpty) Text('There are no public coupons available right now.', style: AppType.bodyMd(AppColors.subtext))
            else for (final c in _available) _coupon(c, saved: c.saved),
          ],
        )),
  );
}
