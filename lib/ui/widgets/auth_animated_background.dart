// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Renders an animated SVG background anchored vertically 10% from the bottom
/// edge of the entry authentication screen using the browser's native SVG engine.
class AuthAnimatedBackground extends StatefulWidget {
  final ThemeSlots theme;

  const AuthAnimatedBackground({
    super.key,
    required this.theme,
  });

  @override
  State<AuthAnimatedBackground> createState() => _AuthAnimatedBackgroundState();
}

class _AuthAnimatedBackgroundState extends State<AuthAnimatedBackground> {
  static final Set<String> _registeredViews = <String>{};
  late String _viewType;

  @override
  void initState() {
    super.initState();
    _registerViewFactory();
  }

  @override
  void didUpdateWidget(covariant AuthAnimatedBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme.authBackgroundSvgPath !=
            widget.theme.authBackgroundSvgPath ||
        oldWidget.theme.authBackgroundOpacity !=
            widget.theme.authBackgroundOpacity) {
      _registerViewFactory();
    }
  }

  void _registerViewFactory() {
    final assetPath = widget.theme.authBackgroundSvgPath;
    final opacity = widget.theme.authBackgroundOpacity.clamp(0.0, 1.0);
    _viewType = 'ztar-auth-anim-svg-${assetPath.hashCode}-${opacity.hashCode}';

    if (assetPath.isEmpty || _registeredViews.contains(_viewType)) {
      return;
    }

    _registeredViews.add(_viewType);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final resolvedUrl = ui_web.assetManager.getAssetUrl(assetPath);

      final container = html.DivElement()
        ..style.position = 'relative'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.pointerEvents = 'none'
        ..style.userSelect = 'none';

      final img = html.ImageElement()
        ..src = resolvedUrl
        ..draggable = false
        ..style.position = 'absolute'
        ..style.left = '0'
        ..style.right = '0'
        ..style.bottom = '10%'
        ..style.width = '100%'
        ..style.height = '20%'
        ..style.objectFit = 'contain'
        ..style.objectPosition = 'bottom center'
        ..style.opacity = opacity.toString()
        ..style.pointerEvents = 'none'
        ..style.userSelect = 'none';

      container.append(img);
      return container;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.theme.authBackgroundSvgPath.isEmpty) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: IgnorePointer(
        child: HtmlElementView(
          key: ValueKey<String>(_viewType),
          viewType: _viewType,
        ),
      ),
    );
  }
}
