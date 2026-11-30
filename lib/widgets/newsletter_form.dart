import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Email signup — posts to /promotions/newsletter/.
class NewsletterForm extends StatefulWidget {
  const NewsletterForm({super.key});
  @override
  State<NewsletterForm> createState() => _NewsletterFormState();
}

class _NewsletterFormState extends State<NewsletterForm> {
  final _c = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
    final email = _c.text.trim();
    if (!email.contains('@')) {
      toast(context, 'Enter a valid email address.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.instance.subscribeNewsletter(email);
      if (!mounted) return;
      _c.clear();
      toast(context, "You're subscribed.");
    } catch (_) {
      if (mounted) toast(context, "Couldn't subscribe. Try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('NEWSLETTER', style: AppType.labelCaps(AppColors.subtext)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _c,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(hintText: 'Your email'),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: const Text('JOIN'),
            ),
          ]),
        ]),
      );
}
