import 'package:flutter/material.dart';
import 'section_page.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = [
    InfoSection(
      '1. Information we collect',
      'We collect account details, order and delivery information, and shopping activity such as product views, '
          'searches, wishlist activity and cart actions. If you use AI virtual try-on, you provide a selfie and a '
          'full-body photo. If you tap Use my location, your device shares location for delivery estimates and nearby picks.',
    ),
    InfoSection(
      '2. How we use your data',
      'We use information to process orders and payments, estimate delivery, provide support, improve search, '
          'recommend products, protect accounts and understand aggregate shopping trends. Location analytics stores '
          'the resolved city; a precise delivery pin is attached to an order only when you choose to share it.',
    ),
    InfoSection(
      '3. Service providers',
      'Payment details are processed by the selected provider, including Stripe for hosted card checkout and M-Pesa '
          'for mobile money. AI try-on photos are sent to FASHN only after you consent. Unmatched support questions '
          'may be sent to Google Gemini when the AI assistant is enabled. WhatsApp order updates are sent through Meta's WhatsApp Cloud API only if you opt in at checkout. Providers process data under their own privacy terms.',
    ),
    InfoSection(
      '4. AI virtual try-on',
      'The first try-on uses your selfie and full-body photo to create a reusable avatar, then generates a product '
          'preview. LarkTribe does not save the original uploaded photos in its application database. Generated '
          'avatar and preview images are hosted by the AI provider and may expire after a limited period. Your avatar '
          'is reused for subsequent try-ons for up to two days.',
    ),
    InfoSection(
      '5. Location and delivery',
      'We do not request background location tracking. The app asks for location only after you tap Use my location. '
          'City-level analytics supports nearby recommendations. If you attach a delivery pin to an order, those '
          'coordinates are stored with that order for fulfilment. You can enter your address manually instead.',
    ),
    InfoSection(
      '6. Your choices',
      'You can update your account details, manage notification preferences and marketing consent, decline location '
          'access, and request account data deletion by contacting support.',
    ),
    InfoSection(
      '7. Data security',
      'We use encryption in transit and restrict access to personal data on a need-to-know basis. No online platform '
          'can guarantee absolute security, so please use a strong, unique password.',
    ),
    InfoSection(
      '8. Changes to this policy',
      'We will update this page when our practices change materially. Significant changes will also be communicated '
          'through the storefront or app.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return const SectionPage(
      title: 'Privacy policy',
      subtitle: 'Last updated November 2026',
      sections: _sections,
    );
  }
}
