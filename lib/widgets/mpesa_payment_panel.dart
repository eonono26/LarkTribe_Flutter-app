import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'form_bits.dart';

/// Shown on the order screen while an M-Pesa order is unpaid — same behaviour as the
/// website: polls for the STK Push result, and lets the shopper (re)send the PIN
/// prompt to any Safaricom number. Calls [onPaid] once the payment is confirmed.
class MpesaPaymentPanel extends StatefulWidget {
  final String orderNumber;
  final String defaultPhone;
  final VoidCallback onPaid;
  const MpesaPaymentPanel({
    super.key,
    required this.orderNumber,
    required this.onPaid,
    this.defaultPhone = '',
  });

  @override
  State<MpesaPaymentPanel> createState() => _MpesaPaymentPanelState();
}

class _MpesaPaymentPanelState extends State<MpesaPaymentPanel> {
  static const _pollEvery = Duration(seconds: 3);
  static const _resendAfterSeconds = 75;

  late final TextEditingController _phone = TextEditingController(text: widget.defaultPhone);
  MpesaPayment? _snap;
  Timer? _poll;
  Timer? _tick;
  int _waited = 0;
  bool _busy = false;
  bool _paidFired = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _phone.dispose();
    super.dispose();
  }

  void _apply(MpesaPayment s) {
    if (!mounted) return;
    setState(() => _snap = s);
    if (s.isPending) {
      _poll ??= Timer.periodic(_pollEvery, (_) => _check());
      _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _waited++);
      });
    } else {
      _poll?.cancel();
      _tick?.cancel();
      _poll = null;
      _tick = null;
    }
    if ((s.isPaid || (s.orderStatus.isNotEmpty && s.orderStatus != 'pending_payment')) && !_paidFired) {
      _paidFired = true;
      widget.onPaid();
    }
  }

  Future<void> _check() async {
    try {
      _apply(await ApiService.instance.mpesaStatus(widget.orderNumber));
    } catch (_) {
      // transient network error: keep polling
    }
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = await ApiService.instance.payWithMpesa(
        orderNumber: widget.orderNumber,
        phone: _phone.text.trim(),
      );
      _waited = 0;
      _apply(s);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send the M-Pesa prompt.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _snap;
    if (s == null) {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.all(18),
        color: Colors.white,
        child: Text('Checking payment…', style: AppType.bodySm(AppColors.inkSoft)),
      );
    }
    if (s.paymentStatus == 'review') {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.all(18),
        color: Colors.white,
        child: Text(s.message, style: AppType.bodyMd(AppColors.ink)),
      );
    }

    final pending = s.isPending;
    final none = s.paymentStatus == 'none';
    final canResend = (!pending || _waited >= _resendAfterSeconds) && s.paymentStatus != 'expired';

    final title = pending
        ? 'Check your phone'
        : none
            ? 'Complete your M-Pesa payment'
            : 'Payment not completed';
    final body = pending
        ? 'An M-Pesa prompt was sent to your phone. Enter your PIN to pay. This screen updates automatically.'
        : none
            ? "We couldn't send the prompt yet. Enter your M-Pesa number and try again."
            : s.message;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(18),
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (pending)
            const SizedBox(
                width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.ink))
          else
            Icon(none ? Icons.phone_android : Icons.error_outline,
                size: 20, color: none ? AppColors.ink : AppColors.error),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(body, style: AppType.bodySm(AppColors.inkSoft)),
            ]),
          ),
        ]),
        if (canResend) ...[
          const SizedBox(height: 16),
          LabeledField(
            label: 'M-Pesa number',
            controller: _phone,
            keyboardType: TextInputType.phone,
            hint: '07XX XXX XXX',
          ),
          InkButton(
            pending ? 'Resend prompt' : 'Pay with M-Pesa',
            icon: Icons.phone_android,
            loading: _busy,
            onPressed: _busy ? null : _send,
          ),
        ] else if (pending)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text("Didn't get a prompt? You can resend it in a minute.",
                style: AppType.bodySm(AppColors.subtext)),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: AppType.bodySm(AppColors.error)),
          ),
      ]),
    );
  }
}
