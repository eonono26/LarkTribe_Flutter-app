import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Shown on an unpaid card order: (re)opens the hosted payment page and
/// confirms the payment with the server when the shopper comes back.
class CardPaymentPanel extends StatefulWidget {
  final String orderNumber;
  final VoidCallback onPaid;
  const CardPaymentPanel({super.key, required this.orderNumber, required this.onPaid});

  @override
  State<CardPaymentPanel> createState() => _CardPaymentPanelState();
}

class _CardPaymentPanelState extends State<CardPaymentPanel> with WidgetsBindingObserver {
  bool _busy = false;
  String? _message;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _verify();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  // Returning from the browser/payment app -> check the payment right away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _verify();
  }

  Future<void> _verify() async {
    try {
      final r = await ApiService.instance.verifyCard(widget.orderNumber);
      if (!mounted) return;
      if (r['payment_status'] == 'paid' || r['order_status'] != 'pending_payment') {
        _poll?.cancel();
        widget.onPaid();
      } else {
        setState(() => _message = r['message']?.toString());
      }
    } catch (_) {}
  }

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final p = await ApiService.instance.payWithCard(widget.orderNumber);
      final url = p['redirect_url']?.toString();
      if (url != null) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        _poll?.cancel();
        _poll = Timer.periodic(const Duration(seconds: 4), (_) => _verify());
      } else if (p['status'] == 'paid') {
        widget.onPaid();
      } else {
        setState(() => _message = p['message']?.toString() ?? 'Could not start card payment.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(border: Border.all(color: AppColors.ink.withOpacity(.25))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.credit_card, size: 18),
          const SizedBox(width: 8),
          Text('COMPLETE YOUR CARD PAYMENT', style: AppType.labelBadge(AppColors.ink)),
        ]),
        const SizedBox(height: 8),
        Text(_message ?? 'Your order is reserved while payment is pending. Pay securely by Visa, Mastercard or Amex.',
            style: AppType.bodySm(AppColors.inkSoft)),
        const SizedBox(height: 12),
        InkButton('Pay by card', icon: Icons.lock_outline, loading: _busy, onPressed: _busy ? null : _pay),
      ]),
    );
  }
}
