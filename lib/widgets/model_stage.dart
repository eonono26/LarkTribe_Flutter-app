import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../theme/app_theme.dart';

const kViewerHint = 'Drag to rotate · Pinch to zoom · AR on supported phones';

/// Interactive 3D / AR viewer for the product's real generated model.
/// Renders nothing when the backend has not produced a GLB — never a fake.
class ModelStage extends StatelessWidget {
  final String glbUrl;
  final String usdzUrl;
  final String? poster;
  final String alt;
  final double height;
  final bool showHint;
  const ModelStage({
    super.key,
    required this.glbUrl,
    this.usdzUrl = '',
    this.poster,
    required this.alt,
    this.height = 420,
    this.showHint = true,
  });

  @override
  Widget build(BuildContext context) {
    if (glbUrl.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.paper,
          border: Border.all(color: AppColors.line),
        ),
        child: ModelViewer(
          key: ValueKey(glbUrl),
          src: glbUrl,
          iosSrc: usdzUrl.isEmpty ? null : usdzUrl,
          poster: poster,
          alt: alt,
          ar: true,
          arModes: const ['scene-viewer', 'webxr', 'quick-look'],
          autoRotate: true,
          cameraControls: true,
          disableZoom: false,
          shadowIntensity: 0.6,
          backgroundColor: Colors.transparent,
        ),
      ),
      if (showHint) ...[
        const SizedBox(height: 10),
        Text(kViewerHint.toUpperCase(),
            textAlign: TextAlign.center,
            style: AppType.labelBadge(AppColors.subtext).copyWith(fontSize: 9, letterSpacing: 1.4)),
      ],
    ]);
  }
}
