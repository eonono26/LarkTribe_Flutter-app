import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/cart_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/form_bits.dart';
import '../widgets/product_card.dart';
import 'main_shell.dart';
import 'order_detail_screen.dart';

/// Secure checkout — same fields and totals as the storefront, styled to
/// match the bag. Pops `true` after an order is placed.
class CheckoutScreen extends StatefulWidget {
  final String couponCode;
  final double couponDiscount;
  const CheckoutScreen({super.key, this.couponCode = '', this.couponDiscount = 0});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();

  String _payment = 'mpesa';
  List<SavedAddress> _saved = [];
  int? _selectedAddress;
  bool _placing = false;
  bool _cardEnabled = false;
  bool _mpesaEnabled = false;
  List<String> _cardProviders = [];
  bool _whatsappUpdates = false;
  Position? _deliveryPosition;
  double? _deliveryFee;
  String? _locationNote;
  String? _error;
  int _currentStep = 0;
  Map<String, dynamic>? _placedOrder;

  @override
  void initState() {
    super.initState();
    _loadPublicConfig();
    _prefill();
  }

  @override
  void dispose() {
    for (final c in [_email, _name, _phone, _address, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _prefill() async {
    final api = ApiService.instance;
    if (!api.isLoggedIn) return;
    final profile = api.cachedProfile ?? await api.me();
    final addresses = await api.addresses();
    final methods = await api.paymentMethods();
    if (!mounted) return;
    setState(() {
      _saved = addresses;
      if (profile != null) {
        if (_name.text.isEmpty) _name.text = profile.displayName;
        if (_phone.text.isEmpty) _phone.text = profile.phone;
      }
      final def = addresses.where((a) => a.isDefault).toList();
      if (def.isNotEmpty) {
        _useAddress(def.first);
      } else if (addresses.isNotEmpty) {
        _useAddress(addresses.first);
      }
      final defMethod = methods.where((m) => m.isDefault).toList();
      if (defMethod.isNotEmpty && (defMethod.first.type == 'mpesa' && _mpesaEnabled || defMethod.first.type == 'card' && _cardEnabled)) _payment = defMethod.first.type;
    });
  }

  Future<void> _loadPublicConfig() async {
    try {
      final config = await ApiService.instance.publicIntegrationsConfig();
      final payments = (config['payments'] as Map?)?.cast<String, dynamic>() ?? {};
      final providers = payments['card_providers'];
      final enabled = providers is List && providers.isNotEmpty;
      final mpesaEnabled = payments['mpesa'] == true;
      final providerNames = providers is List ? providers.map((value) => value.toString()).toList() : <String>[];
      if (!mounted) return;
      setState(() {
        _cardEnabled = enabled;
        _mpesaEnabled = mpesaEnabled;
        _cardProviders = providerNames;
        final available = [
          if (mpesaEnabled) 'mpesa',
          if (enabled) 'card',
        ];
        if (!available.contains(_payment)) _payment = available.isNotEmpty ? available.first : '';
      });
    } catch (_) {
      if (mounted) setState(() {
        _cardEnabled = false;
        _mpesaEnabled = false;
        _payment = '';
      });
    }
  }

  Future<void> _captureDeliveryLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _locationNote = 'Turn on location services or enter your address manually.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        setState(() => _locationNote = 'Location permission was not granted. You can still enter your address.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final api = ApiService.instance;
      final quote = await api.deliveryEstimate(position.latitude, position.longitude, context.read<CartProvider>().subtotal);
      await api.locationPing(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() {
        _deliveryPosition = position;
        _deliveryFee = (quote['fee'] as num?)?.toDouble();
        _locationNote = 'Delivery estimate: ${quote['eta'] ?? 'to be confirmed'}';
      });
    } catch (_) {
      if (mounted) setState(() => _locationNote = 'Could not estimate delivery from this location. Enter your address manually.');
    }
  }

  void _useAddress(SavedAddress a) {
    _selectedAddress = a.id;
    _name.text = a.fullName;
    _phone.text = a.phone;
    _address.text = a.addressLine;
    _city.text = a.city;
  }

  Future<void> _place() async {
    final api = ApiService.instance;
    if (!api.isLoggedIn && _email.text.trim().isEmpty) {
      setState(() => _error = 'Enter your email so we can send your receipt.');
      return;
    }
    if (_name.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _address.text.trim().isEmpty ||
        _city.text.trim().isEmpty) {
      setState(() => _error = 'Please complete your delivery details.');
      return;
    }
    final paymentEnabled = _payment == 'mpesa' ? _mpesaEnabled : _payment == 'card' && _cardEnabled;
    if (!paymentEnabled) {
      setState(() => _error = 'Choose an available payment method.');
      return;
    }
    setState(() {
      _placing = true;
      _error = null;
    });
    try {
      final order = await api.checkout(
        guestEmail: api.isLoggedIn ? null : _email.text.trim(),
        paymentMethod: _payment,
        shippingName: _name.text.trim(),
        shippingPhone: _phone.text.trim(),
        shippingAddress: _address.text.trim(),
        shippingCity: _city.text.trim(),
        couponCode: widget.couponCode,
        shippingLat: _deliveryPosition?.latitude,
        shippingLng: _deliveryPosition?.longitude,
        whatsappUpdatesOptIn: _whatsappUpdates,
      );
      if (!mounted) return;
      if (_payment == 'card') {
        final payment = (order['payment'] as Map?)?.cast<String, dynamic>() ?? {};
        final redirect = payment['redirect_url']?.toString() ?? '';
        if (redirect.isEmpty || !await launchUrl(Uri.parse(redirect), mode: LaunchMode.externalApplication)) {
          throw ApiException('Secure card checkout could not be opened. Please try again.');
        }
      }
      await context.read<CartProvider>().refresh();
      if (!mounted) return;
      setState(() {
        _placedOrder = order;
        _currentStep = 5;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Checkout failed. Please try again.');
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  void _finishCheckout() {
    Navigator.popUntil(context, (route) => route.isFirst);
    shellTab.value = 1;
  }

  Future<void> _continueCheckout() async {
    setState(() => _error = null);
    switch (_currentStep) {
      case 0:
        if (!ApiService.instance.isLoggedIn && _email.text.trim().isEmpty) {
          setState(() => _error = 'Enter your email so we can send your receipt.');
          return;
        }
        if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
          setState(() => _error = 'Enter your full name and phone number.');
          return;
        }
        setState(() => _currentStep = 1);
        break;
      case 1:
        if (_address.text.trim().isEmpty || _city.text.trim().isEmpty) {
          setState(() => _error = 'Enter your town and delivery address.');
          return;
        }
        setState(() => _currentStep = 2);
        break;
      case 2:
        setState(() => _currentStep = 3);
        break;
      case 3:
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle('Step 4 / 6', 'Payment', 'Choose how you would like to pay for your order.'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: InkButton(
                    'M-Pesa',
                    height: 44,
                    onPressed: _mpesaEnabled ? () => setState(() => _payment = 'mpesa') : null,
                    variant: _payment == 'mpesa' ? InkVariant.filled : InkVariant.outline,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkButton(
                    'Card',
                    height: 44,
                    onPressed: _cardEnabled ? () => setState(() => _payment = 'card') : null,
                    variant: _payment == 'card' ? InkVariant.filled : InkVariant.outline,
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              if (_payment == 'mpesa' && _mpesaEnabled)
                Panel(
                  margin: EdgeInsets.zero,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('M-Pesa Express (STK Push)', style: AppType.headlineSm(AppColors.ink))),
                      Text('SAFARICOM', style: AppType.labelBadge(AppColors.success)),
                    ]),
                    const SizedBox(height: 8),
                    Text('Payment request will be sent to ${_phone.text}. Confirm it on your phone. Your order will only show as paid after Safaricom confirms it.',
                        style: AppType.bodySm(AppColors.inkSoft)),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _currentStep = 0),
                        child: const Text('Change phone number'),
                      ),
                    ),
                  ]),
                ),
              if (_payment == 'card' && _cardEnabled)
                Panel(
                  margin: EdgeInsets.zero,
                  child: Text(
                    'Secure card checkout via ${_cardProviders.contains("stripe") ? "Stripe" : "Paystack"}. You will be redirected to the payment provider to complete your payment.',
                    style: AppType.bodySm(AppColors.inkSoft),
                  ),
                ),
            ]),
          ),
          if (!_mpesaEnabled && !_cardEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Checkout is temporarily unavailable. Please contact support.', style: AppType.bodySm(AppColors.error)),
            ),
        ]);
        break;
      case 4:
        await _place();
        break;
      case 5:
        _finishCheckout();
        break;
    }
  }

  Widget _progressHeader() {
    const labels = ['Info', 'Address', 'Delivery', 'Payment', 'Review', 'Done'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Row(
        children: List.generate(labels.length, (index) {
          final active = index <= _currentStep;
          return Expanded(
            child: Column(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? AppColors.ink : AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: active ? AppColors.ink : AppColors.line),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: AppType.labelBadge(active ? Colors.white : AppColors.subtext).copyWith(fontSize: 9),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  labels[index].toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.labelBadge(active ? AppColors.ink : AppColors.subtext).copyWith(fontSize: 8),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _stepTitle(String eyebrow, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(eyebrow.toUpperCase(), style: AppType.labelBadge(AppColors.subtext)),
        const SizedBox(height: 5),
        Text(title, style: AppType.headlineLgMobile(AppColors.ink).copyWith(fontSize: 27)),
        const SizedBox(height: 6),
        Text(subtitle, style: AppType.bodySm(AppColors.subtext)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final api = ApiService.instance;
    final member = api.isLoggedIn;
    final totals = CartTotals.compute(
      cartProvider.subtotal,
      member: member,
      coupon: widget.couponDiscount,
      shippingOverride: _deliveryFee,
    );
    final items = cartProvider.cart?.items ?? const <CartItem>[];
    final placed = _placedOrder ?? const <String, dynamic>{};
    final orderNumber = placed['order_number']?.toString() ?? '';
    final orderTotal = placed['total']?.toString() ?? totals.total.toStringAsFixed(0);

    Widget content;
    switch (_currentStep) {
      case 0:
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle('Step 1 / 6', 'Customer Information', 'Where should we send your order updates?'),
          if (member)
            Panel(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                const Icon(Icons.verified_user_outlined, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text('Signed in as ${api.cachedProfile?.displayName ?? 'member'}', style: AppType.bodyMd(AppColors.ink))),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LabeledField(label: 'Email Address', controller: _email, keyboardType: TextInputType.emailAddress),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LabeledField(label: 'Full Name', controller: _name, capitalization: TextCapitalization.words),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LabeledField(label: 'Phone Number (Kenya)', controller: _phone, keyboardType: TextInputType.phone, hint: '+254 7XX XXX XXX'),
          ),
          CheckboxListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            value: _whatsappUpdates,
            onChanged: (value) => setState(() => _whatsappUpdates = value == true),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Send my order updates on WhatsApp', style: AppType.bodySm(AppColors.inkSoft)),
          ),
        ]);
        break;
      case 1:
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle('Step 2 / 6', 'Delivery Address', 'Add the Kenyan address where your order should arrive.'),
          if (_saved.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final address in _saved)
                    ChoiceChip(
                      label: Text(address.label.isEmpty ? 'Saved address' : address.label),
                      selected: _selectedAddress == address.id,
                      onSelected: (_) => setState(() => _useAddress(address)),
                      selectedColor: AppColors.surface,
                      backgroundColor: Colors.white,
                      shape: const RoundedRectangleBorder(side: BorderSide(color: AppColors.line)),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LabeledField(label: 'Town / Estate / Area', controller: _city, capitalization: TextCapitalization.words),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LabeledField(label: 'Building / Apartment / Landmark', controller: _address, hint: 'Street, building, apartment'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _captureDeliveryLocation,
                icon: const Icon(Icons.my_location, size: 17),
                label: Text(_deliveryPosition == null ? 'Use my location' : 'Location saved'),
              ),
            ),
          ),
          if (_locationNote != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(_locationNote!, style: AppType.bodySm(AppColors.subtext)),
            ),
        ]);
        break;
      case 2:
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle('Step 3 / 6', 'Delivery Method', 'Your delivery estimate is based on the address provided.'),
          Panel(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.local_shipping_outlined, size: 22),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_city.text.toLowerCase().contains('nairobi') ? 'Nairobi Express Delivery' : 'Kenya Courier Delivery',
                    style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(_locationNote ?? 'Delivery timing is confirmed for your address after checkout.',
                    style: AppType.bodySm(AppColors.subtext)),
              ])),
              Text(
                _deliveryFee == null ? (totals.shipping == 0 ? 'Complimentary' : formatKES(totals.shipping.toStringAsFixed(0))) : formatKES(_deliveryFee!.toStringAsFixed(0)),
                style: AppType.labelBadge(AppColors.ink),
              ),
            ]),
          ),
        ]);
        break;
      case 3:
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle('Step 4 / 6', 'Payment', 'Choose how you would like to pay for your order.'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: InkButton(
                    'M-Pesa',
                    height: 44,
                    onPressed: _mpesaEnabled ? () => setState(() => _payment = 'mpesa') : null,
                    variant: _payment == 'mpesa' ? InkVariant.filled : InkVariant.outline,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkButton(
                    'Card',
                    height: 44,
                    onPressed: _cardEnabled ? () => setState(() => _payment = 'card') : null,
                    variant: _payment == 'card' ? InkVariant.filled : InkVariant.outline,
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              if (_payment == 'mpesa' && _mpesaEnabled)
                Panel(
                  margin: EdgeInsets.zero,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('M-Pesa Express (STK Push)', style: AppType.headlineSm(AppColors.ink))),
                      Text('SAFARICOM', style: AppType.labelBadge(AppColors.success)),
                    ]),
                    const SizedBox(height: 8),
                    Text('Payment request will be sent to ${_phone.text}. Confirm it on your phone. Your order will only show as paid after Safaricom confirms it.',
                        style: AppType.bodySm(AppColors.inkSoft)),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _currentStep = 0),
                        child: const Text('Change phone number'),
                      ),
                    ),
                  ]),
                ),
              if (_payment == 'card' && _cardEnabled)
                Panel(
                  margin: EdgeInsets.zero,
                  child: Text(
                    'Secure card checkout via ${_cardProviders.contains("stripe") ? "Stripe" : "Paystack"}. You will be redirected to the payment provider to complete your payment.',
                    style: AppType.bodySm(AppColors.inkSoft),
                  ),
                ),
            ]),
          ),
          if (!_mpesaEnabled && !_cardEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Checkout is temporarily unavailable. Please contact support.', style: AppType.bodySm(AppColors.error)),
            ),
        ]);
        break;
      case 4:
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _stepTitle('Step 5 / 6', 'Order Review', 'Check your delivery details and items before placing the order.'),
          Panel(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('DELIVER TO', style: AppType.labelBadge(AppColors.subtext)),
              const SizedBox(height: 5),
              Text('${_name.text} · ${_address.text}, ${_city.text}', style: AppType.bodyMd(AppColors.ink)),
              const Divider(height: 24),
              Text('DELIVERY', style: AppType.labelBadge(AppColors.subtext)),
              const SizedBox(height: 5),
              Text(_city.text.toLowerCase().contains('nairobi') ? 'Nairobi Express Delivery' : 'Kenya Courier Delivery', style: AppType.bodyMd(AppColors.ink)),
              const Divider(height: 24),
              Text('PAYMENT', style: AppType.labelBadge(AppColors.subtext)),
              const SizedBox(height: 5),
              Text(_payment == 'mpesa' ? 'M-Pesa Express' : _payment == 'card' ? 'Card' : 'Cash on delivery', style: AppType.bodyMd(AppColors.ink)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Text('ITEMS IN YOUR ORDER', style: AppType.labelBadge(AppColors.ink)),
          ),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(children: [
                Expanded(child: Text('${item.product.name} × ${item.quantity}', style: AppType.bodySm(AppColors.ink))),
                Text(formatKES(((double.tryParse(item.product.price) ?? 0) * item.quantity).toStringAsFixed(0)), style: AppText.price(13)),
              ]),
            ),
          Panel(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(children: [
              KeyValueRow('Subtotal', formatKES(totals.subtotal.toStringAsFixed(0))),
              KeyValueRow('Delivery', totals.shipping == 0 ? 'Complimentary' : formatKES(totals.shipping.toStringAsFixed(0))),
              if (totals.member > 0) KeyValueRow('Member discount', '− ${formatKES(totals.member.toStringAsFixed(0))}'),
              if (totals.coupon > 0) KeyValueRow('Promo ${widget.couponCode}', '− ${formatKES(totals.coupon.toStringAsFixed(0))}'),
              const Divider(height: 24),
              Row(children: [
                Expanded(child: Text('TOTAL', style: AppType.headlineMd(AppColors.ink))),
                Text(formatKES(totals.total.toStringAsFixed(0)), style: AppText.price(19)),
              ]),
            ]),
          ),
        ]);
        break;
      default:
        content = Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          const SizedBox(height: 48),
          const Icon(Icons.receipt_long_outlined, size: 54, color: AppColors.ink),
          const SizedBox(height: 18),
          _stepTitle('Step 6 / 6', 'Order Submitted', 'Your order has been received by LarkTribe.'),
          if (orderNumber.isNotEmpty) Text('Order #${orderNumber}', style: AppType.headlineMd(AppColors.ink)),
          const SizedBox(height: 8),
          Text('Total ${formatKES(orderTotal)}', style: AppText.price(17)),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _payment == 'card'
                  ? 'Complete payment in the secure card window. Payment status will update after the provider confirms it.'
                  : 'Confirm the M-Pesa prompt on your phone. Payment status will update after Safaricom confirms it.',
              textAlign: TextAlign.center,
              style: AppType.bodyMd(AppColors.inkSoft),
            ),
          ),
          const SizedBox(height: 26),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              if (orderNumber.isNotEmpty)
                InkButton('Track Order', trailingIcon: Icons.arrow_forward, onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => OrderDetailScreen(orderNumber: orderNumber)),
                )),
              const SizedBox(height: 10),
              InkButton('Continue Shopping', variant: InkVariant.outline, onPressed: _finishCheckout),
            ]),
          ),
        ]);
    }

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const AtelierAppBar(title: 'Checkout'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _progressHeader(),
          content,
          if (_error != null && _currentStep != 5)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text(_error!, style: AppType.bodySm(AppColors.error)),
            ),
          if (_currentStep < 5)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
              child: Row(children: [
                if (_currentStep > 0)
                  Expanded(
                    child: InkButton('Back', variant: InkVariant.outline, onPressed: () => setState(() => _currentStep--)),
                  ),
                if (_currentStep > 0) const SizedBox(width: 10),
                Expanded(
                  child: InkButton(
                    _currentStep == 4 ? 'Place Order' : 'Continue',
                    trailingIcon: Icons.arrow_forward,
                    loading: _placing,
                    onPressed: _currentStep == 3 && !_mpesaEnabled && !_cardEnabled ? null : _continueCheckout,
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
