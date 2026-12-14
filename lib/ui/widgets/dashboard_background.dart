import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Full-viewport 3-layer background stack for the dashboard:
///
/// ```
/// Stack(
///   children: [
///     1. Base solid fill inherited from [ThemeSlots.canvasBase]
///     2. Full-width 1:1 SVG overlay with external tint & opacity controls
///     3. Bottom-to-top linear gradient using [ThemeSlots.backgroundGradientFadeEnd] stop
///   ],
/// )
/// ```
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
  PictureInfo? _pictureInfo;
  String? _loadedPath;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSvgAsset());
  }

  @override
  void didUpdateWidget(covariant DashboardBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme.backgroundSvgPath != widget.theme.backgroundSvgPath) {
      unawaited(_loadSvgAsset());
    }
  }

  Future<void> _loadSvgAsset() async {
    final path = widget.theme.backgroundSvgPath;
    if (path.isEmpty || path == _loadedPath) return;

    try {
      final info = await vg.loadPicture(SvgAssetLoader(path), null);
      if (!mounted) return;

      setState(() {
        _pictureInfo = info;
        _loadedPath = path;
      });
    } catch (_) {
      // Gracefully keep base fill + gradient if asset path is missing
    }
  }

  @override
  void dispose() {
    _pictureInfo = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final fadeEnd = t.backgroundGradientFadeEnd.clamp(0.05, 1.0);
    final bottomColor = t.backgroundGradientBottom;
    final transparentBottom = bottomColor.withAlpha(0);

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Layer 1: Theme-inherited base background color
            ColoredBox(color: t.canvasBase),

            // Layer 2: Tinted & opacity-controlled full-width SVG layer
            if (_pictureInfo != null)
              Opacity(
                opacity: t.backgroundSvgOpacity.clamp(0.0, 1.0),
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    t.backgroundSvgTint,
                    BlendMode.srcIn,
                  ),
                  child: CustomPaint(
                    painter: _VerticalFullWidthSvgPainter(
                      pictureInfo: _pictureInfo!,
                    ),
                  ),
                ),
              ),

            // Layer 3: Controlled bottom-to-top black -> transparent gradient
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: [0.0, fadeEnd, 1.0],
                  colors: [
                    bottomColor,
                    transparentBottom,
                    transparentBottom,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerticalFullWidthSvgPainter extends CustomPainter {
  final PictureInfo pictureInfo;

  const _VerticalFullWidthSvgPainter({
    required this.pictureInfo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final srcWidth = pictureInfo.size.width;
    final srcHeight = pictureInfo.size.height;
    if (srcWidth <= 0 || srcHeight <= 0 || size.width <= 0) return;

    final scale = size.width / srcWidth;
    final tileHeight = srcHeight * scale;
    if (tileHeight <= 0) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    for (double y = 0; y < size.height; y += tileHeight) {
      canvas.save();
      canvas.translate(0, y);
      canvas.scale(scale, scale);
      canvas.drawPicture(pictureInfo.picture);
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VerticalFullWidthSvgPainter oldDelegate) {
    return oldDelegate.pictureInfo != pictureInfo;
  }
}
