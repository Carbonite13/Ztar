import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// 3-layer background that rasterizes the SVG tile once into a GPU [ui.Image]
/// so scrolling, swiping, and keyboard animations never re-tessellate vectors.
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

      // Rasterize at 720px logical width once into a reusable GPU texture
      const int targetW = 720;
      final int targetH = (targetW * (srcH / srcW)).round().clamp(1, 2048);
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
              painter: _CachedImageTilePainter(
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

class _CachedImageTilePainter extends CustomPainter {
  final ui.Image tile;
  final Color tint;

  const _CachedImageTilePainter({
    required this.tile,
    required this.tint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final srcRect = Rect.fromLTWH(
      0,
      0,
      tile.width.toDouble(),
      tile.height.toDouble(),
    );
    final tileHeight = size.width * (tile.height / tile.width);
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn);

    var y = 0.0;
    while (y < size.height) {
      final dstRect = Rect.fromLTWH(0, y, size.width, tileHeight);
      canvas.drawImageRect(tile, srcRect, dstRect, paint);
      y += tileHeight;
    }
  }

  @override
  bool shouldRepaint(covariant _CachedImageTilePainter oldDelegate) {
    return oldDelegate.tile != tile || oldDelegate.tint != tint;
  }
}
