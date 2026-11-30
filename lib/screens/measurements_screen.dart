import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Customer measurements (cm), stored via /auth/me/body-profile/.
class MeasurementsScreen extends StatefulWidget {
  const MeasurementsScreen({super.key});
  @override
  State<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends State<MeasurementsScreen> {
  static const _keys = {
    'height_cm': 'Height (cm)',
    'chest_cm': 'Chest (cm)',
    'waist_cm': 'Waist (cm)',
    'hips_cm': 'Hips (cm)',
    'usual_size': 'Usual size',
  };
  final Map<String, TextEditingController> _c = {for (final k in _keys.keys) k: TextEditingController()};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ApiService.instance.bodyProfile().then((d) {
      if (!mounted) return;
      for (final k in _keys.keys) {
        _c[k]!.text = d[k]?.toString() ?? '';
      }
      setState(() => _loading = false);
    }).catchError((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final body = <String, dynamic>{
      for (final k in _keys.keys)
        k: k == 'usual_size' ? _c[k]!.text.trim().toUpperCase() : (_c[k]!.text.trim().isEmpty ? null : int.tryParse(_c[k]!.text.trim())),
    };
    try {
      await ApiService.instance.saveBodyProfile(body);
      if (mounted) toast(context, 'Measurements saved.');
    } catch (_) {
      if (mounted) toast(context, "Couldn't save measurements.");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.paper,
        appBar: const AtelierAppBar(title: 'Measurements'),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.ink, strokeWidth: 1.5))
            : ListView(padding: const EdgeInsets.all(20), children: [
                for (final e in _keys.entries) ...[
                  TextField(
                    controller: _c[e.key],
                    keyboardType: e.key == 'usual_size' ? TextInputType.text : TextInputType.number,
                    decoration: InputDecoration(labelText: e.value),
                  ),
                  const SizedBox(height: 16),
                ],
                FilledButton(onPressed: _saving ? null : _save, child: const Text('SAVE MEASUREMENTS')),
              ]),
      );
}
