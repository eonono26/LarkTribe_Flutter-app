import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

class SizeAdvisorSheet extends StatefulWidget {
  final int productId;
  const SizeAdvisorSheet({super.key, required this.productId});

  @override
  State<SizeAdvisorSheet> createState() => _SizeAdvisorSheetState();
}

class _SizeAdvisorSheetState extends State<SizeAdvisorSheet> {
  final _height = TextEditingController();
  final _chest = TextEditingController();
  final _age = TextEditingController();
  Map<String, dynamic>? _result;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _height.dispose();
    _chest.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _recommend() async {
    final height = double.tryParse(_height.text.trim());
    final chest = double.tryParse(_chest.text.trim());
    final age = double.tryParse(_age.text.trim());
    if (height == null && chest == null && age == null) {
      setState(() => _error = 'Enter at least one measurement.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ApiService.instance.sizeRecommendation(
        productId: widget.productId,
        heightCm: height,
        chestCm: chest,
        ageMonths: age,
      );
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Size advice is not available right now.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field(String label, String suffix, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final recommended = result?['size']?.toString();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.pageGutter, 20, AppSpacing.pageGutter, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Find your size', style: AppType.headlineLg(AppColors.ink)),
              const SizedBox(height: 6),
              Text('Use the product size chart for a closer fit recommendation.', style: AppType.bodySm(AppColors.subtext)),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: _field('Height', 'cm', _height)),
                const SizedBox(width: 10),
                Expanded(child: _field('Chest / bust', 'cm', _chest)),
              ]),
              const SizedBox(height: 12),
              _field('Age', 'months', _age),
              const SizedBox(height: 14),
              if (_error != null) Text(_error!, style: AppType.bodySm(AppColors.error)),
              InkButton(
                'Recommend size',
                loading: _loading,
                onPressed: _loading ? null : _recommend,
              ),
              if (result != null) ...[
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: AppColors.surfaceLow,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (recommended != null && recommended.isNotEmpty) ...[
                        Text('RECOMMENDED SIZE', style: AppType.labelBadge(AppColors.subtext)),
                        const SizedBox(height: 4),
                        Text(recommended, style: AppType.headlineLg(AppColors.ink)),
                        Text('Confidence: \${result['confidence'] ?? 'low'}', style: AppType.bodySm(AppColors.subtext)),
                        if (result['in_stock'] == false)
                          Text('This size is currently unavailable.', style: AppType.bodySm(AppColors.error)),
                      ],
                      if (result['reason'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(result['reason'].toString(), style: AppType.bodySm(AppColors.inkSoft)),
                        ),
                      if (result['alternatives'] is List && (result['alternatives'] as List).isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('Alternatives: \${(result['alternatives'] as List).join(', ')}', style: AppType.bodySm(AppColors.subtext)),
                        ),
                      if ((result['tip'] ?? '').toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(result['tip'].toString(), style: AppType.bodySm(AppColors.subtext)),
                        ),
                      if (result['disclaimer'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(result['disclaimer'].toString(), style: AppType.bodySm(AppColors.subtext)),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
