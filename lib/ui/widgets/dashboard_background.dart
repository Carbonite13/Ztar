import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// 3-layer edge-to-edge background that rasterizes the SVG tile once into a GPU
/// [ui.Image] and repeats it vertically via [ui.ImageShader] with zero seams.
class DashboardBackground extends StatefulWidget {
  final ThemeSlots theme;

  const DashboardBackground({
    super.key,
    required this.theme,
  });

  @override
  State<DashboardBackground> createState() => _DashboardBackgroundState();
}

class _DashboardBackgroundState extends State<DashboardBackground> {
  ui.Image? _tileImage;
  String? _loadedAssetPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_rasterizeSvgTile());
      }
    });
  }

  @override
  void didUpdateWidget(covariant DashboardBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme.backgroundSvgPath != widget.theme.backgroundSvgPath) {
      unawaited(_rasterizeSvgTile());
    }
  }

  Future<void> _rasterizeSvgTile() async {
    final path = widget.theme.backgroundSvgPath;
    if (path.isEmpty || path == _loadedAssetPath) return;

    try {
      final info = await vg.loadPicture(SvgAssetLoader(path), null);
      final srcW = info.size.width;
      final srcH = info.size.height;
      if (srcW <= 0 || srcH <= 0) {
        info.picture.dispose();
        return;
      }

      const int targetW = 1080;
      final int targetH = (targetW * (srcH / srcW)).round().clamp(1, 4096);
      final scale = targetW / srcW;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(scale, scale);
      canvas.drawPicture(info.picture);
      final scaledPicture = recorder.endRecording();
      info.picture.dispose();

      final rasterized = await scaledPicture.toImage(targetW, targetH);
      scaledPicture.dispose();

      if (!mounted) {
        rasterized.dispose();
        return;
      }

      setState(() {
        _tileImage?.dispose();
        _tileImage = rasterized;
        _loadedAssetPath = path;
      });
    } catch (_) {
      // Fall back to base + gradient layers if SVG asset is unavailable
    }
  }

  @override
  void dispose() {
    _tileImage?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final tintedColor = t.backgroundSvgTint.withValues(
      alpha: t.backgroundSvgOpacity.clamp(0.0, 1.0),
    );

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: t.canvasBase),
          if (_tileImage != null)
            CustomPaint(
              painter: _SeamlessVerticalTilePainter(
                tile: _tileImage!,
                tint: tintedColor,
              ),
              isComplex: false,
              willChange: false,
            ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: <Color>[
                    t.backgroundGradientBottom,
                    t.backgroundGradientBottom.withAlpha(0),
                  ],
                  stops: <double>[
                    0.0,
                    t.backgroundGradientFadeEnd.clamp(0.05, 1.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeamlessVerticalTilePainter extends CustomPainter {
  final ui.Image tile;
  final Color tint;

  const _SeamlessVerticalTilePainter({
    required this.tile,
    required this.tint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || tile.width <= 0) return;

    final scale = size.width / tile.width;
    final matrix = Matrix4.diagonal3Values(scale, scale, 1.0).storage;

    final paint = Paint()
      ..shader = ui.ImageShader(
        tile,
        TileMode.clamp,
        TileMode.repeated,
        matrix,
        filterQuality: FilterQuality.medium,
      )
      ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn);

    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _SeamlessVerticalTilePainter oldDelegate) {
    return oldDelegate.tile != tile || oldDelegate.tint != tint;
  }
}
