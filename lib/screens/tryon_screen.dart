import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// AI virtual try-on: pick a photo, consent, get a before/after preview.
/// Mirrors the website's TryOnModal and talks to the same /api/tryon/ endpoints.
class TryOnScreen extends StatefulWidget {
  final int productId;
  final String productName;
  final List<String> colors;
  final String? initialColor;
  const TryOnScreen({super.key, required this.productId, required this.productName, this.colors = const [], this.initialColor});

  @override
  State<TryOnScreen> createState() => _TryOnScreenState();
}

class _TryOnScreenState extends State<TryOnScreen> {
  final _picker = ImagePicker();
  XFile? _photo;
  bool _consent = false;
  bool _working = false;
  String? _error;
  String _color = '';
  Map<String, dynamic>? _look;
  double _split = .5;

  @override
  void initState() {
    super.initState();
    _color = (widget.initialColor?.isNotEmpty ?? false) ? widget.initialColor! : (widget.colors.isNotEmpty ? widget.colors.first : '');
  }

  Future<void> _pick(ImageSource src) async {
    final f = await _picker.pickImage(source: src, maxWidth: 2048, imageQuality: 90);
    if (f != null) setState(() => _photo = f);
  }

  Future<void> _run() async {
    if (!ApiService.instance.isLoggedIn) {
      setState(() => _error = 'Please sign in from the Account tab to use virtual try-on.');
      return;
    }
    if (_photo == null || !_consent) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      var look = await ApiService.instance.tryOnCreate(productId: widget.productId, photoPath: _photo!.path, color: _color);
      for (var i = 0; i < 60 && (look['status'] == 'pending' || look['status'] == 'processing'); i++) {
        await Future.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        look = await ApiService.instance.tryOnGet(look['id'] as int);
      }
      if (look['status'] != 'done' || look['result_url'] == null) {
        throw ApiException((look['error'] ?? 'We could not create your preview. Try a clearer full-length photo.').toString(), 0);
      }
      if (mounted) setState(() => _look = look);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _save() async {
    final l = _look;
    if (l == null) return;
    final u = await ApiService.instance.tryOnSave(l['id'] as int, !(l['is_saved'] == true));
    if (mounted) setState(() => _look = u);
  }

  Future<void> _share() async {
    final l = _look;
    if (l == null) return;
    final u = await ApiService.instance.tryOnShare(l['id'] as int);
    final path = u['share_path']?.toString();
    if (path != null) {
      // The storefront serves /look/<token>.
      await launchUrl(Uri.parse('${const String.fromEnvironment('STOREFRONT_URL', defaultValue: 'https://larktribe.co.ke')}$path'), mode: LaunchMode.externalApplication);
      if (mounted) setState(() => _look = u);
    }
  }

  Future<void> _delete() async {
    final l = _look;
    if (l == null) return;
    await ApiService.instance.tryOnDelete(l['id'] as int);
    if (mounted) setState(() => _look = null);
  }

  Widget _compare() {
    final after = _look!['result_url'].toString();
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: LayoutBuilder(builder: (context, c) {
        return GestureDetector(
          onHorizontalDragUpdate: (d) => setState(() => _split = (_split + d.delta.dx / c.maxWidth).clamp(0.0, 1.0)),
          child: Stack(fit: StackFit.expand, children: [
            Image.network(after, fit: BoxFit.cover),
            ClipRect(
              clipper: _LeftClipper(_split),
              child: Image.file(File(_photo!.path), fit: BoxFit.cover),
            ),
            Positioned(
              left: c.maxWidth * _split - 1,
              top: 0,
              bottom: 0,
              child: Container(width: 2, color: Colors.white),
            ),
            Positioned(
              left: c.maxWidth * _split - 18,
              top: c.maxHeight / 2 - 18,
              child: const CircleAvatar(radius: 18, backgroundColor: Colors.white, child: Icon(Icons.swap_horiz, color: Colors.black, size: 18)),
            ),
            const Positioned(top: 10, left: 10, child: _Tag('BEFORE')),
            const Positioned(top: 10, right: 10, child: _Tag('AFTER')),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = _look;
    return Scaffold(
      appBar: AppBar(title: Text('TRY IT ON', style: AppType.labelCaps(AppColors.ink))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.productName, style: AppType.bodyMd(AppColors.ink).copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        if (_working)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 80),
            child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 16), Text('Creating your look… usually 10–30 seconds')])),
          )
        else if (look != null && _photo != null) ...[
          _compare(),
          const SizedBox(height: 6),
          Text('AI-generated preview. Real fit and colour may vary slightly.', style: AppType.bodySm(AppColors.subtext).copyWith(fontSize: 11)),
          const SizedBox(height: 14),
          if (widget.colors.length > 1) ...[
            Wrap(spacing: 8, children: [
              for (final c in widget.colors)
                ChoiceChip(label: Text(c), selected: _color == c, onSelected: (_) {
                  setState(() {
                    _color = c;
                    _look = null;
                  });
                  _run();
                }),
            ]),
            const SizedBox(height: 14),
          ],
          Row(children: [
            Expanded(child: InkButton(look['is_saved'] == true ? 'Saved' : 'Save look', icon: Icons.favorite_border, variant: InkVariant.outline, onPressed: _save)),
            const SizedBox(width: 10),
            Expanded(child: InkButton('Share', icon: Icons.ios_share, variant: InkVariant.outline, onPressed: _share)),
          ]),
          TextButton.icon(onPressed: _delete, icon: const Icon(Icons.delete_outline, size: 16), label: const Text('Delete this look')),
        ] else ...[
          GestureDetector(
            onTap: () => _pick(ImageSource.gallery),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: Container(
                color: AppColors.surfaceLow,
                child: _photo == null
                    ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.photo_camera_outlined, size: 30),
                        const SizedBox(height: 10),
                        const Text('Upload a photo'),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 30),
                          child: Text('Full-length, facing the camera, good light', textAlign: TextAlign.center, style: AppType.bodySm(AppColors.subtext)),
                        ),
                      ])
                    : Image.file(File(_photo!.path), fit: BoxFit.cover),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => _pick(ImageSource.camera), icon: const Icon(Icons.photo_camera, size: 16), label: const Text('Camera'))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(onPressed: () => _pick(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined, size: 16), label: const Text('Gallery'))),
          ]),
          if (widget.colors.length > 1) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              for (final c in widget.colors) ChoiceChip(label: Text(c), selected: _color == c, onSelected: (_) => setState(() => _color = c)),
            ]),
          ],
          const SizedBox(height: 10),
          CheckboxListTile(
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              'I agree to LarkTribe processing my photo with an AI service to create this preview. We delete your original photo as soon as the preview is ready, and you can delete any look at any time.',
              style: AppType.bodySm(AppColors.inkSoft),
            ),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, style: AppType.bodySm(Colors.red.shade700))),
          InkButton('Try it on', onPressed: (_photo != null && _consent) ? _run : null),
        ],
        if (look != null && _error != null) Text(_error!, style: AppType.bodySm(Colors.red.shade700)),
      ]),
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  final double f;
  _LeftClipper(this.f);
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, 0, s.width * f, s.height);
  @override
  bool shouldReclip(_LeftClipper o) => o.f != f;
}

class _Tag extends StatelessWidget {
  final String t;
  const _Tag(this.t);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        color: Colors.black54,
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10, letterSpacing: 1.4)),
      );
}
