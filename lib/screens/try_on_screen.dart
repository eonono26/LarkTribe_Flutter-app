import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_gate.dart';
import '../widgets/common.dart';

class TryOnScreen extends StatefulWidget {
  final int productId;
  final String productName;
  final String color;

  const TryOnScreen({
    super.key,
    required this.productId,
    required this.productName,
    this.color = '',
  });

  @override
  State<TryOnScreen> createState() => _TryOnScreenState();
}

class _TryOnScreenState extends State<TryOnScreen> {
  final _picker = ImagePicker();
  File? _selfie;
  File? _fullBody;
  Map<String, dynamic>? _config;
  Map<String, dynamic>? _look;
  bool _consent = false;
  bool _working = false;
  bool _saved = false;
  bool _hasAvatar = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final api = ApiService.instance;
    try {
      final value = await api.tryOnConfig();
      if (mounted) setState(() => _config = value);
    } catch (_) {
      if (mounted) setState(() => _config = {'enabled': false});
    }
    try {
      await api.me();
      if (api.isLoggedIn) {
        final avatar = await api.tryOnAvatar();
        if (mounted) setState(() => _hasAvatar = avatar['has_avatar'] == true);
      }
    } catch (_) {}
  }

  Future<void> _pick(bool selfie) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1800,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (selfie) {
        _selfie = File(picked.path);
      } else {
        _fullBody = File(picked.path);
      }
      _error = null;
    });
  }

  Future<void> _createLook() async {
    if (!_consent || (!_hasAvatar && (_selfie == null || _fullBody == null))) return;
    final api = ApiService.instance;
    try { await api.me(); } catch (_) {}
    if (!api.isLoggedIn) {
      final signedIn = await ensureSignedIn(context);
      if (!signedIn || !mounted) return;
    }
    try {
      final avatar = await api.tryOnAvatar();
      if (avatar['has_avatar'] == true && mounted) setState(() => _hasAvatar = true);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _working = true;
      _error = null;
      _look = null;
      _saved = false;
    });
    try {
      var look = await api.tryOnCreate(
        productId: widget.productId,
        selfie: _selfie,
        fullBody: _fullBody,
        color: widget.color,
      );
      for (var i = 0; i < 60 && ['pending', 'processing'].contains(look['status']); i++) {
        await Future.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        look = await api.tryOnGet((look['id'] as num).toInt());
      }
      if (look['status'] != 'done' || (look['result_url']?.toString().isEmpty ?? true)) {
        throw ApiException(look['error']?.toString() ?? 'Could not create your try-on. Try clearer photos.');
      }
      if (mounted) setState(() { _look = look; _hasAvatar = true; });
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Try-on could not be completed. Please try again.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _toggleSave() async {
    final look = _look;
    if (look == null) return;
    try {
      final updated = await ApiService.instance.tryOnSave(
        (look['id'] as num).toInt(),
        !_saved,
      );
      if (mounted) setState(() => _saved = updated['is_saved'] == true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save this look.');
    }
  }

  Widget _photoTile({
    required String title,
    required String hint,
    required File? file,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: .78,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceLow,
            border: Border.all(color: AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: file == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_a_photo_outlined, size: 25, color: AppColors.subtext),
                    const SizedBox(height: 10),
                    Text(title, style: AppType.bodyMd(AppColors.ink)),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(hint, textAlign: TextAlign.center, style: AppType.bodySm(AppColors.subtext)),
                    ),
                  ],
                )
              : Stack(fit: StackFit.expand, children: [
                  Image.file(file, fit: BoxFit.cover),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(7),
                      child: const Icon(Icons.edit_outlined, size: 16),
                    ),
                  ),
                ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _config?['enabled'] == true;
    final resultUrl = _look?['result_url']?.toString();

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const AtelierAppBar(title: 'AI virtual try-on'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageGutter),
        children: [
          Text(widget.productName, style: AppType.headlineLg(AppColors.ink)),
          const SizedBox(height: 6),
          if (widget.color.isNotEmpty)
            Text(widget.color, style: AppType.bodySm(AppColors.subtext)),
          if (resultUrl != null && resultUrl.isNotEmpty) ...[
            const SizedBox(height: 18),
            AspectRatio(
              aspectRatio: .78,
              child: Image.network(
                resultUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(child: CircularProgressIndicator()),
                errorBuilder: (_, __, ___) => const ImageFallback(),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _toggleSave,
              icon: Icon(_saved ? Icons.favorite : Icons.favorite_border),
              label: Text(_saved ? 'Saved to your looks' : 'Save this look'),
            ),
            TextButton(
              onPressed: () => setState(() { _look = null; _saved = false; }),
              child: const Text('Try another outfit'),
            ),
          ] else ...[
            const SizedBox(height: 12),
            if (_config == null)
              const Center(child: CircularProgressIndicator())
            else if (!enabled)
              const Text('AI try-on will be available when the provider key is configured.')
            else ...[
              if (_hasAvatar)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'Your personal avatar is ready. Try other products without uploading your photos again.',
                    style: AppType.bodyMd(AppColors.inkSoft),
                  ),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _photoTile(
                        title: 'Selfie',
                        hint: 'Clear face photo, facing the camera',
                        file: _selfie,
                        onTap: () => _pick(true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _photoTile(
                        title: 'Full-body photo',
                        hint: 'Full length, standing, good light',
                        file: _fullBody,
                        onTap: () => _pick(false),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _consent,
                onChanged: (value) => setState(() => _consent = value == true),
                title: Text(
                  'I consent to secure AI processing of these photos to create my avatar and try-on preview.',
                  style: AppType.bodySm(AppColors.inkSoft),
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (_config?['privacy_notice'] != null)
                Text(_config!['privacy_notice'].toString(), style: AppType.bodySm(AppColors.subtext)),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: AppType.bodySm(AppColors.error)),
              ],
              const SizedBox(height: 16),
              InkButton(
                'Create my try-on',
                loading: _working,
                onPressed: !_consent || (!_hasAvatar && (_selfie == null || _fullBody == null)) || !enabled || _working ? null : _createLook,
              ),
              const SizedBox(height: 8),
              Text(
                '\${_config?['daily_limit'] ?? 5} previews per day · max \${_config?['max_upload_mb'] ?? 10} MB per photo',
                textAlign: TextAlign.center,
                style: AppType.bodySm(AppColors.subtext),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
