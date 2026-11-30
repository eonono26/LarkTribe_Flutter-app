import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// "Find my size" — AI size guidance from the shopper's measurements.
/// Guidance only: the server's no-guarantee disclaimer is always shown.
class SizeAdvisor extends StatefulWidget {
  final int productId;
  final List<String> availableSizes;
  final ValueChanged<String>? onPick;
  const SizeAdvisor({super.key, required this.productId, this.availableSizes = const [], this.onPick});

  @override
  State<SizeAdvisor> createState() => _SizeAdvisorState();
}

class _SizeAdvisorState extends State<SizeAdvisor> {
  final _height = TextEditingController();
  final _chest = TextEditingController();
  final _age = TextEditingController();
  bool _years = false;
  bool _open = false;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _rec;

  @override
  void dispose() {
    _height.dispose();
    _chest.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_height.text.trim().isEmpty && _age.text.trim().isEmpty) {
      setState(() => _error = 'Enter a height or an age.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _rec = null;
    });
    try {
      final age = double.tryParse(_age.text.trim());
      final rec = await ApiService.instance.sizeRecommendation({
        'product_id': widget.productId,
        if (_height.text.trim().isNotEmpty) 'height_cm': double.tryParse(_height.text.trim()),
        if (_chest.text.trim().isNotEmpty) 'chest_cm': double.tryParse(_chest.text.trim()),
        if (age != null) 'age_months': _years ? age * 12 : age,
      });
      if (mounted) setState(() => _rec = rec);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not work out a size.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    final size = rec?['size']?.toString();
    return Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.surface)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              const Icon(Icons.straighten, size: 16, color: AppColors.ink),
              const SizedBox(width: 8),
              Expanded(child: Text('FIND MY SIZE', style: AppType.labelBadge(AppColors.ink))),
              Icon(_open ? Icons.remove : Icons.add, size: 16, color: AppColors.subtext),
            ]),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [_field(_height, 'Height (cm)'), const SizedBox(width: 10), _field(_chest, 'Chest (cm) · optional')]),
              const SizedBox(height: 10),
              Row(children: [
                _field(_age, "Or child's age"),
                const SizedBox(width: 10),
                ToggleButtons(
                  isSelected: [!_years, _years],
                  onPressed: (i) => setState(() => _years = i == 1),
                  borderRadius: BorderRadius.zero,
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
                  children: const [Text('months'), Text('years')],
                ),
              ]),
              const SizedBox(height: 14),
              InkButton('Suggest my size', loading: _busy, onPressed: _busy ? null : _submit),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: AppType.bodySm(Colors.red.shade700))),
              if (rec != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  color: AppColors.surfaceLow,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (size != null) ...[
                      Text('Your best size is $size', style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(rec['reason']?.toString() ?? '', style: AppType.bodySm(AppColors.inkSoft)),
                      if (widget.onPick != null && widget.availableSizes.contains(size))
                        TextButton(onPressed: () => widget.onPick!(size), child: Text('SELECT $size')),
                    ] else
                      Text(rec['reason']?.toString() ?? '', style: AppType.bodySm(AppColors.inkSoft)),
                    const SizedBox(height: 8),
                    Text(rec['disclaimer']?.toString() ?? '', style: AppType.bodySm(AppColors.subtext).copyWith(fontSize: 11)),
                  ]),
                ),
              ],
            ]),
          ),
      ]),
    );
  }
}
