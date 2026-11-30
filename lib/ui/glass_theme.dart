import 'dart:ui';

import 'package:flutter/material.dart';

/// iOS-inspired cool glass palette used throughout Glass Music.
abstract final class GlassColors {
  static const Color ink = Color(0xFF080D18);
  static const Color blue = Color(0xFF9CCBFF);
  static const Color violet = Color(0xFFC5B8FF);
  static const Color cyan = Color(0xFF9DEBEE);
  static const Color muted = Color(0xFFB4BECE);
  static const Color surface = Color(0xFF111827);
}

const double kGlassCornerRadius = 24;
const double kGlassDefaultOpacity = 0.105;

/// Lightweight frosted surface. Keep blur modest for mid-range Android GPUs.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = kGlassCornerRadius,
    this.blur = 13,
    this.opacity = kGlassDefaultOpacity,
    this.borderOpacity = 0.20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;
  final double opacity;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withOpacity(opacity + 0.055),
                Colors.white.withOpacity(opacity * 0.52),
                const Color(0xFF9EBBFF).withOpacity(0.035),
              ],
            ),
            border: Border.all(
              color: Colors.white.withOpacity(borderOpacity),
              width: 0.9,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withOpacity(0.16),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.white.withOpacity(0.035),
                blurRadius: 1,
                spreadRadius: 0.5,
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Fallback decoration for small elements that do not need a blur layer.
BoxDecoration glassDecoration({double opacity = kGlassDefaultOpacity}) {
  return BoxDecoration(
    color: Colors.white.withOpacity(opacity),
    borderRadius: BorderRadius.circular(kGlassCornerRadius),
    border: Border.all(color: Colors.white.withOpacity(0.20)),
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
    dividerColor: Colors.white.withOpacity(0.10),
    splashColor: GlassColors.blue.withOpacity(0.08),
    highlightColor: Colors.white.withOpacity(0.035),
  );
}
