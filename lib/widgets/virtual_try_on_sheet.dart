import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';
import '../services/tryon_service.dart';
import '../theme/app_theme.dart';
import 'product_card.dart';

/// One thing the shopper can try on: a colour of this product, or a
/// suggested product for mix-and-match styling.
class TryOnGarment {
  final String id; // "<productId>" or "<productId>:<colour>"
  final String name;
  final String? imageUrl;
  final String color;

  const TryOnGarment({required this.id, required this.name, this.imageUrl, this.color = ''});

  int get productId => int.tryParse(id.split(':').first) ?? 0;
}

Future<void> showVirtualTryOnSheet(
  BuildContext context, {
  required int productId,
  required String productName,
  String? productImageUrl,
  List<TryOnGarment> colors = const [],
  List<TryOnGarment> suggestions = const [],
  bool hasSizeGuide = false,
  String? selectedColor,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.paper,
    builder: (_) => _VirtualTryOnSheet(
      productId: productId,
      productName: productName,
      productImageUrl: productImageUrl,
      colors: colors,
      suggestions: suggestions,
      hasSizeGuide: hasSizeGuide,
      selectedColor: selectedColor,
    ),
  );
}

class _Look {
  final TryOnGarment garment;
  final Uint8List bytes;
  const _Look(this.garment, this.bytes);
}

class _VirtualTryOnSheet extends StatefulWidget {
  final int productId;
  final String productName;
  final String? productImageUrl;
  final List<TryOnGarment> colors;
  final List<TryOnGarment> suggestions;
  final bool hasSizeGuide;
  final String? selectedColor;

  const _VirtualTryOnSheet({
    required this.productId,
    required this.productName,
    required this.productImageUrl,
    required this.colors,
    required this.suggestions,
    required this.hasSizeGuide,
    required this.selectedColor,
  });

  @override
  State<_VirtualTryOnSheet> createState() => _VirtualTryOnSheetState();
}

class _VirtualTryOnSheetState extends State<_VirtualTryOnSheet> {
  static const _maxPicked = 4;

  final _picker = ImagePicker();
  final _svc = TryOnService.instance;

  Uint8List? _photo;
  bool _consent = false;
  bool _loading = false; // picking a photo
  bool _busy = false; // generating
  bool _notEnabled = false;
  bool _outfitMode = false;
  String? _message;
  bool _showSaved = false;

  final List<String> _picked = [];
  List<_Look> _looks = [];
  int? _active; // index into _looks, null = original photo
  List<SavedLook> _saved = [];

  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _age = TextEditingController();
  SizeAdvice? _advice;

  late final List<TryOnGarment> _garments = [
    if (widget.colors.isNotEmpty)
      ...widget.colors
    else
      TryOnGarment(id: '${widget.productId}', name: widget.productName, imageUrl: widget.productImageUrl),
    ...widget.suggestions,
  ];

  @override
  void initState() {
    super.initState();
    final first = _garments.firstWhere(
      (g) => g.color.isNotEmpty && g.color == widget.selectedColor,
      orElse: () => _garments.first,
    );
    _picked.add(first.id);
    _svc.savedLooks().then((v) {
      if (mounted) setState(() => _saved = v);
    });
  }

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto(ImageSource source) async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final photo = await _picker.pickImage(source: source, maxWidth: 1800, imageQuality: 85);
      if (photo == null) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 10 * 1024 * 1024) {
        setState(() => _message = 'Choose an image smaller than 10 MB.');
        return;
      }
      setState(() {
        _photo = bytes;
        _looks = [];
        _active = null;
        _notEnabled = false;
      });
    } on PlatformException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not open that photo. Please choose another image.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(String id) {
    setState(() {
      if (_picked.contains(id)) {
        _picked.remove(id);
      } else if (_picked.length < _maxPicked) {
        _picked.add(id);
      }
    });
  }

  Future<void> _create() async {
    if (_photo == null || !_consent || _busy || _picked.isEmpty) return;
    setState(() {
      _busy = true;
      _message = null;
      _notEnabled = false;
    });
    final made = <_Look>[];
    try {
      var base = _photo!;
      for (final id in _picked) {
        final g = _garments.firstWhere((x) => x.id == id);
        final out = await _svc.generate(photo: base, productId: g.productId, color: g.color);
        if (_outfitMode) base = out; // layer each item on the previous result
        made.add(_Look(g, out));
      }
    } on TryOnNotConfigured {
      _notEnabled = true;
    } on ApiException catch (e) {
      _message = e.message;
    } catch (_) {
      _message = 'We couldn\'t create this look. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (made.isNotEmpty) {
        _looks = _outfitMode ? [made.last] : made;
        _active = 0;
      }
    });
  }

  Future<void> _saveActive() async {
    final i = _active;
    if (i == null) return;
    final look = _looks[i];
    await _svc.saveLook(
      productId: look.garment.productId,
      productName: look.garment.name,
      bytes: look.bytes,
      color: look.garment.color,
    );
    final all = await _svc.savedLooks();
    if (mounted) setState(() {
          _saved = all;
          _message = 'Look saved.';
        });
  }

  Future<void> _copyShare() async {
    final name = _active != null ? _looks[_active!].garment.name : widget.productName;
    await Clipboard.setData(ClipboardData(text: 'Take a look at $name on LarkTribe.'));
    if (mounted) setState(() => _message = 'Copied. Paste it to share with a friend.');
  }

  Future<void> _suggestSize() async {
    setState(() => _advice = null);
    try {
      final a = await _svc.sizeAdvice(
        productId: widget.productId,
        heightCm: double.tryParse(_height.text),
        weightKg: double.tryParse(_weight.text),
        ageYears: double.tryParse(_age.text),
      );
      if (mounted) setState(() => _advice = a);
    } catch (e) {
      if (mounted) setState(() => _advice = SizeAdvice(detail: '$e'));
    }
  }

  Widget _stage() {
    final photo = _photo;
    Widget child;
    if (photo == null) {
      child = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.person_outline, size: 34, color: AppColors.inkSoft),
        const SizedBox(height: 8),
        Text('Add a full-length photo', style: AppType.bodySm(AppColors.inkSoft)),
      ]);
    } else if (_active != null) {
      child = _BeforeAfter(before: photo, after: _looks[_active!].bytes);
    } else {
      child = Image.memory(photo, fit: BoxFit.contain);
    }
    return AspectRatio(
      aspectRatio: .75,
      child: Container(
        color: AppColors.surfaceLow,
        alignment: Alignment.center,
        child: Stack(fit: StackFit.expand, children: [
          Center(child: child),
          if (_busy)
            Container(
              color: Colors.white70,
              alignment: Alignment.center,
              child: const Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(strokeWidth: 2),
                SizedBox(height: 10),
                Text('Creating the look…'),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _thumb(Widget image, bool on, VoidCallback onTap, {String? tip}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 62,
          height: 82,
          decoration: BoxDecoration(
            color: AppColors.surfaceLow,
            border: Border.all(color: on ? AppColors.ink : AppColors.stone400, width: on ? 1.6 : 1),
          ),
          child: Tooltip(message: tip ?? '', child: image),
        ),
      ),
    );
  }

  Widget _studio() {
    final canCreate = _photo != null && _consent && _picked.isNotEmpty && !_busy;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _stage(),
      if (_photo != null && _looks.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text('COMPARE STYLES', style: AppType.labelBadge(AppColors.inkSoft)),
        const SizedBox(height: 6),
        SizedBox(
          height: 84,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            _thumb(Image.memory(_photo!, fit: BoxFit.cover), _active == null, () => setState(() => _active = null),
                tip: 'Original'),
            for (var i = 0; i < _looks.length; i++)
              _thumb(Image.memory(_looks[i].bytes, fit: BoxFit.cover), _active == i, () => setState(() => _active = i),
                  tip: _looks[i].garment.name),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      CheckboxListTile(
        value: _consent,
        onChanged: (v) => setState(() => _consent = v ?? false),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: AppColors.ink,
        title: Text(
          'I own this photo or have permission from the person shown. I agree it is sent to our try-on service to '
          'create a preview; it is not stored, and a look is only kept if I tap “Save look”.',
          style: AppType.bodySm(AppColors.ink),
        ),
      ),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: (_loading || !_consent) ? null : () => _choosePhoto(ImageSource.gallery),
            icon: _loading
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(_photo == null ? 'CHOOSE A PHOTO' : 'CHANGE PHOTO'),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: (_loading || !_consent) ? null : () => _choosePhoto(ImageSource.camera),
          child: const Icon(Icons.photo_camera_outlined),
        ),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: Text('CHOOSE UP TO $_maxPicked', style: AppType.labelBadge(AppColors.inkSoft))),
        TextButton(
          onPressed: () => setState(() => _outfitMode = false),
          child: Text('COMPARE LOOKS',
              style: TextStyle(fontWeight: _outfitMode ? FontWeight.w400 : FontWeight.w700, fontSize: 11)),
        ),
        TextButton(
          onPressed: () => setState(() => _outfitMode = true),
          child: Text('FULL OUTFIT',
              style: TextStyle(fontWeight: _outfitMode ? FontWeight.w700 : FontWeight.w400, fontSize: 11)),
        ),
      ]),
      SizedBox(
        height: 84,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final g in _garments)
            _thumb(
              g.imageUrl == null || g.imageUrl!.isEmpty
                  ? Center(child: Text(g.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9)))
                  : NetImage(g.imageUrl!, fit: BoxFit.cover),
              _picked.contains(g.id),
              () => _toggle(g.id),
              tip: g.name,
            ),
        ]),
      ),
      if (_outfitMode)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Items are layered in the order you pick them.', style: AppType.bodySm(AppColors.inkSoft)),
        ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: canCreate ? _create : null,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text(_busy ? 'CREATING…' : (_looks.isEmpty ? 'CREATE MY LOOK' : 'CREATE AGAIN')),
        ),
      ),
      if (_photo == null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Confirm permission and add a photo to continue.', style: AppType.bodySm(AppColors.inkSoft)),
        ),
      if (_notEnabled)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(14),
          color: AppColors.surfaceLow,
          child: Text(
            'Try-on preview is coming soon. AI try-on is in pilot setup and not switched on yet, so nothing was '
            'uploaded. Your photo stays on this device.',
            style: AppType.bodySm(AppColors.inkSoft),
          ),
        ),
      if (_message != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!, style: AppType.bodySm(AppColors.ink))),
      if (_active != null) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _saveActive, icon: const Icon(Icons.favorite_border), label: const Text('SAVE LOOK')),
          OutlinedButton.icon(onPressed: _copyShare, icon: const Icon(Icons.ios_share), label: const Text('SHARE')),
        ]),
      ],
      if (widget.hasSizeGuide) ...[
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('SIZE GUIDANCE', style: AppType.labelBadge(AppColors.ink)),
          children: [
            Row(children: [
              for (final f in [MapEntry(_height, 'Height (cm)'), MapEntry(_weight, 'Weight (kg)'), MapEntry(_age, 'Age (yrs)')])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextField(
                      controller: f.key,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: f.value, isDense: true),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(onPressed: _suggestSize, child: const Text('SUGGEST A SIZE')),
            ),
            if (_advice != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Text(
                  '${_advice!.size != null ? 'Suggested size: ${_advice!.size}' : (_advice!.detail ?? '')}\n'
                  '${_advice!.note.isEmpty ? 'Guidance only — not a guarantee of fit.' : _advice!.note}',
                  style: AppType.bodySm(AppColors.ink),
                ),
              ),
          ],
        ),
      ],
    ]);
  }

  Widget _savedTab() {
    if (_saved.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text('No saved looks yet. Create a look and tap “Save look”.', style: AppType.bodySm(AppColors.inkSoft)),
      );
    }
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: .66,
      children: [
        for (final l in _saved)
          Stack(children: [
            Positioned.fill(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Container(
                    color: AppColors.surfaceLow,
                    width: double.infinity,
                    child: l.bytes != null ? Image.memory(l.bytes!, fit: BoxFit.cover) : NetImage(l.url, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(height: 4),
                Text(l.productName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodySm(AppColors.ink)),
              ]),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: IconButton(
                tooltip: 'Delete saved look',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await _svc.deleteLook(l);
                  final all = await _svc.savedLooks();
                  if (mounted) setState(() => _saved = all);
                },
              ),
            ),
          ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(color: AppColors.stone400, borderRadius: BorderRadius.circular(AppRadii.pill)),
            ),
          ),
          const SizedBox(height: 22),
          Text('VIRTUAL STYLING STUDIO', style: AppType.labelBadge(AppColors.goldDeep)),
          const SizedBox(height: 8),
          Text('Try ${widget.productName}', style: AppType.headlineLg(AppColors.ink)),
          const SizedBox(height: 10),
          Row(children: [
            TextButton(
              onPressed: () => setState(() => _showSaved = false),
              child: Text('TRY ON', style: TextStyle(fontWeight: _showSaved ? FontWeight.w400 : FontWeight.w700)),
            ),
            TextButton(
              onPressed: () => setState(() => _showSaved = true),
              child: Text('SAVED LOOKS (${_saved.length})',
                  style: TextStyle(fontWeight: _showSaved ? FontWeight.w700 : FontWeight.w400)),
            ),
          ]),
          const SizedBox(height: 8),
          if (_showSaved) _savedTab() else _studio(),
        ]),
      ),
    );
  }
}

/// Drag-to-compare Before / After view.
class _BeforeAfter extends StatefulWidget {
  final Uint8List before;
  final Uint8List after;
  const _BeforeAfter({required this.before, required this.after});

  @override
  State<_BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends State<_BeforeAfter> {
  double _pos = .5;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      void move(double dx) => setState(() => _pos = (dx / c.maxWidth).clamp(0.0, 1.0));
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => move(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => move(d.localPosition.dx),
        child: Stack(fit: StackFit.expand, children: [
          Image.memory(widget.after, fit: BoxFit.contain),
          ClipRect(
            clipper: _LeftClip(_pos),
            child: Image.memory(widget.before, fit: BoxFit.contain),
          ),
          Positioned(
            left: c.maxWidth * _pos - 1,
            top: 0,
            bottom: 0,
            child: Container(width: 2, color: Colors.white),
          ),
          Positioned(
            left: c.maxWidth * _pos - 18,
            top: c.maxHeight / 2 - 18,
            child: const CircleAvatar(
              radius: 18,
              backgroundColor: Colors.white,
              child: Icon(Icons.compare_arrows, size: 18, color: Colors.black),
            ),
          ),
          const Positioned(left: 8, top: 8, child: _Tag('BEFORE', Colors.white, Colors.black)),
          const Positioned(right: 8, top: 8, child: _Tag('AFTER', Colors.black, Colors.white)),
        ]),
      );
    });
  }
}

class _LeftClip extends CustomClipper<Rect> {
  final double fraction;
  _LeftClip(this.fraction);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_LeftClip old) => old.fraction != fraction;
}

class _Tag extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const _Tag(this.text, this.bg, this.fg);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        color: bg.withOpacity(.9),
        child: Text(text, style: TextStyle(color: fg, fontSize: 10, letterSpacing: 1.4)),
      );
}
