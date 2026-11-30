import 'dart:ui';

import 'package:flutter/material.dart';

/// iOS-inspired translucent surfaces, built from cheap gradients and edge
/// highlights instead of live backdrop blur. This keeps scrolling smooth on
/// mid-range GPUs while preserving the Liquid Glass look.
abstract final class GlassColors {
  static const Color ink = Color(0xFF08172B);
  static const Color blue = Color(0xFFBDEBFF);
  static const Color violet = Color(0xFFD8CCFF);
  static const Color cyan = Color(0xFFA8F1F4);
  static const Color muted = Color(0xFFD2E1F0);
  static const Color surface = Color(0xFF142B45);
}

const double kGlassCornerRadius = 24;
const double kGlassDefaultOpacity = 0.15;

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = kGlassCornerRadius,
    this.blur = 0,
    this.liveBlur = false,
    this.opacity = kGlassDefaultOpacity,
    this.borderOpacity = 0.24,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Kept for call-site compatibility. Live blur is intentionally disabled:
  /// stacked BackdropFilters were the main source of scrolling jank.
  final double blur;
  final bool liveBlur;
  final double borderRadius;
  final double opacity;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final fill = opacity.clamp(0.06, 0.34).toDouble();
    final edge = borderOpacity.clamp(0.12, 0.48).toDouble();

    Widget surface = Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Colors.white.withOpacity(fill + 0.15),
              Colors.white.withOpacity(fill * 0.78),
              const Color(0xFF72CFFF).withOpacity(fill * 0.62),
            ],
            stops: const <double>[0, 0.52, 1],
          ),
          border: Border.all(
            color: Colors.white.withOpacity(edge),
            width: 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFF020817).withOpacity(0.24),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: const Color(0xFF9BE5FF).withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.white.withOpacity(0.19),
                        Colors.white.withOpacity(0.035),
                        Colors.transparent,
                      ],
                      stops: const <double>[0, 0.24, 1],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: padding,
              child: child,
            ),
          ],
        ),
      );

    // Only the bottom navigation dock opts into a small, clipped live blur.
    // Large cards and scrolling rows keep the zero-blur path for performance.
    if (liveBlur) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: surface,
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: surface,
    );
  }
}

/// Small surfaces that do not need the full glass panel treatment.
BoxDecoration glassDecoration({double opacity = kGlassDefaultOpacity}) {
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        Colors.white.withOpacity(opacity + 0.10),
        Colors.white.withOpacity(opacity * 0.8),
        const Color(0xFF7BCFFF).withOpacity(opacity * 0.55),
      ],
    ),
    borderRadius: BorderRadius.circular(kGlassCornerRadius),
    border: Border.all(color: Colors.white.withOpacity(0.25)),
  );
}

ThemeData buildGlassTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: GlassColors.ink,
    colorScheme: ColorScheme.fromSeed(
      seedColor: GlassColors.blue,
      brightness: Brightness.dark,
      surface: GlassColors.surface,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    dividerColor: Colors.white.withOpacity(0.12),
    splashColor: GlassColors.blue.withOpacity(0.10),
    highlightColor: Colors.white.withOpacity(0.045),
  );
}
