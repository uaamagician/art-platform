import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';


import '../theme/app_theme.dart';


class FadedCoverBackground extends StatelessWidget {
  const FadedCoverBackground({
    super.key,
    required this.assetPath,
    this.blurred = true,
    this.fadeToColor = true,
  });

  final String assetPath;
  final bool blurred;
  final bool fadeToColor;

  static const _saturation = ColorFilter.matrix([
    1.1181,
    -0.1073,
    -0.0108,
    0,
    0,
    -0.0319,
    1.0427,
    -0.0108,
    0,
    0,
    -0.0319,
    -0.1073,
    1.1392,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  Widget _cover() {
    Widget image = Image.asset(
      assetPath,
      fit: BoxFit.cover,
      alignment: Alignment.center,
    );
    image = ColorFiltered(
      colorFilter: ColorFilter.mode(
        Colors.white.withValues(alpha: 0.15),
        BlendMode.screen,
      ),
      child: image,
    );
    return ColorFiltered(colorFilter: _saturation, child: image);
  }

  @override
  Widget build(BuildContext context) {
    final surface = context.appColors.paper;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _cover(),
          if (blurred)
            Positioned.fill(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.white, Colors.white],
                  stops: [0.3, 0.7, 1],
                ).createShader(bounds),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: _cover(),
                ),
              ),
            ),
          if (fadeToColor)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      surface.withValues(alpha: 0.07),
                      surface.withValues(alpha: 0.2),
                      surface.withValues(alpha: 0.4),
                      surface,
                    ],
                    stops: [0, 0.45, 0.78, 1],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
