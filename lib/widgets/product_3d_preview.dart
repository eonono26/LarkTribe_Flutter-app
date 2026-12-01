import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Inline GLB preview shared by product cards, editorial rails and quick views.
/// Only creates the model-viewer platform view after the shopper requests 3D.
class Product3DPreview extends StatefulWidget {
  final ProductListItem product;
  final Widget fallback;
  final bool showToggle;
  final double toggleTop;
  final Color backgroundColor;

  const Product3DPreview({
    super.key,
    required this.product,
    required this.fallback,
    this.showToggle = true,
    this.toggleTop = 48,
    this.backgroundColor = Colors.white,
  });

  @override
  State<Product3DPreview> createState() => _Product3DPreviewState();
}

class _Product3DPreviewState extends State<Product3DPreview> {
  bool _show3d = false;

  @override
  Widget build(BuildContext context) {
    final glb = widget.product.model3dUrl?.trim() ?? '';
    final usdz = widget.product.model3dIosUrl?.trim() ?? '';
    final available = glb.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_show3d && available)
          ClipRect(
            child: ModelViewer(
              key: ValueKey('product-model-${widget.product.id}'),
              src: glb,
              iosSrc: usdz.isEmpty ? null : usdz,
              alt: '${widget.product.name} 3D model',
              ar: true,
              arModes: const ['scene-viewer', 'quick-look', 'webxr'],
              cameraControls: true,
              autoRotate: true,
              backgroundColor: widget.backgroundColor,
            ),
          )
        else
          widget.fallback,
        if (available && widget.showToggle)
          Positioned(
            top: widget.toggleTop,
            right: 8,
            child: Material(
              color: _show3d ? AppColors.ink : Colors.white.withOpacity(.94),
              borderRadius: BorderRadius.circular(99),
              elevation: 3,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => setState(() => _show3d = !_show3d),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.view_in_ar_rounded, size: 15,
                      color: _show3d ? Colors.white : AppColors.ink),
                    const SizedBox(width: 4),
                    Text(_show3d ? 'PHOTOS' : '3D VIEW',
                      style: AppType.labelBadge(_show3d ? Colors.white : AppColors.ink)
                        .copyWith(fontSize: 8, letterSpacing: .8)),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
