import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _reply = <int, TextEditingController>{};
  List<SupportTicket> _tickets = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _subject.dispose(); _message.dispose();
    for (final c in _reply.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final api = ApiService.instance;
      if (!api.isLoggedIn && await api.me() == null) throw Exception('Please sign in to view your support requests.');
      final rows = await api.supportTickets();
      if (mounted) setState(() { _tickets = rows; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _create() async {
    if (_subject.text.trim().isEmpty || _message.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await ApiService.instance.openSupportTicket(_subject.text.trim(), _message.text.trim());
      _subject.clear(); _message.clear();
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your message has been sent.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally { if (mounted) setState(() => _sending = false); }
  }

  Future<void> _sendReply(SupportTicket ticket) async {
    final c = _reply.putIfAbsent(ticket.id, TextEditingController.new);
    if (c.text.trim().isEmpty) return;
    try {
      await ApiService.instance.replySupportTicket(ticket.id, c.text.trim());
      c.clear(); await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.paper,
    appBar: const AtelierAppBar(title: 'Help & support'),
    body: _loading ? const LarkLoading() : _error != null
      ? LarkErrorState(message: _error!, onRetry: _load)
      : RefreshIndicator(onRefresh: _load, child: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageGutter),
        children: [
          const Eyebrow('We are here to help'),
          Text('Let’s talk.', style: AppType.display(AppColors.ink).copyWith(fontSize: 36)),
          const SizedBox(height: 8),
          Text('Send our team a message and follow the conversation here.', style: AppType.bodyMd(AppColors.subtext)),
          const SizedBox(height: 20),
          TextField(controller: _subject, decoration: const InputDecoration(labelText: 'Subject')),
          const SizedBox(height: 10),
          TextField(controller: _message, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'How can we help?')),
          const SizedBox(height: 12),
          InkButton('Send message', loading: _sending, onPressed: _sending ? null : _create),
          const SizedBox(height: 28),
          Text('YOUR SUPPORT REQUESTS', style: AppType.labelCaps(AppColors.ink)),
          const SizedBox(height: 12),
          if (_tickets.isEmpty) Text('No support requests yet.', style: AppType.bodyMd(AppColors.subtext)),
          for (final t in _tickets) Container(
            margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(t.subject, style: AppType.headlineSm(AppColors.ink))),
                Text(t.status.replaceAll('_', ' ').toUpperCase(), style: AppType.labelBadge(AppColors.goldDeep))]),
              const SizedBox(height: 8),
              Text(t.message, style: AppType.bodyMd(AppColors.inkSoft)),
              for (final r in t.replies) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('${r['is_staff_reply'] == true ? 'LarkTribe support' : r['author_name'] ?? 'You'}: ${r['message'] ?? ''}',
                  style: AppType.bodySm(AppColors.subtext)),
              ),
              if (!['closed', 'resolved'].contains(t.status)) ...[
                const Divider(height: 22),
                TextField(controller: _reply.putIfAbsent(t.id, TextEditingController.new),
                  decoration: const InputDecoration(hintText: 'Write a reply')),
                Align(alignment: Alignment.centerRight,
                  child: TextButton(onPressed: () => _sendReply(t), child: const Text('Reply'))),
              ],
            ]),
          ),
        ],
      )),
  );
}
