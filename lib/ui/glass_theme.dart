import 'package:flutter/material.dart';

/// Corner radius shared by every glass panel in the app (cards, bars, fields).
const double kGlassCornerRadius = 20.0;

/// Default fill opacity of a glass panel layered over the wallpaper.
const double kGlassDefaultOpacity = 0.08;

/// Semi-transparent "glass" decoration — the visual fallback for every
/// liquid_glass_widgets widget used in this UI (see the defensive comments in
/// search_page.dart / now_playing_bar.dart: if a widget name differs in
/// liquid_glass_widgets 0.24.x, wrap the child in a plain Container with this
/// decoration instead).
///
/// On the target device (Redmi Note 11 / Snapdragon 680) real-time Gaussian
/// blur lags, so we use fixed semi-transparent backgrounds over the fixed
/// wallpaper (assets/wallpaper.png) instead of real-time blur.
/// `adaptiveQuality` is already set at the root in main.dart
/// (`LiquidGlassWidgets.wrap(child: ..., adaptiveQuality: true)`), which makes
/// the package itself drop to this cheaper rendering on weak GPUs.
BoxDecoration glassDecoration({double opacity = kGlassDefaultOpacity}) {
  return BoxDecoration(
    color: Colors.white.withOpacity(opacity),
    borderRadius: BorderRadius.circular(kGlassCornerRadius),
    border: Border.all(color: Colors.white.withOpacity(0.2)),
  );
}
