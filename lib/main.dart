import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'services/download_service.dart';
import 'services/library_service.dart';
import 'services/player_service.dart';
import 'services/yt_service.dart';
import 'ui/glass_theme.dart';
import 'ui/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await LiquidGlassWidgets.initialize();
  } catch (error, stack) {
    debugPrint('Liquid glass initialization failed: $error\n$stack');
  }

  // The YouTube plugin acknowledges this call before its Python runtime is
  // fully ready. YtMusicService handles that asynchronous startup safely
  // when the first search or playback request is made.
  try {
    await YtMusicService.instance.initialize();
  } catch (error, stack) {
    debugPrint('YouTube Music initialization request failed: $error\n$stack');
  }

  try {
    await PlayerService.instance.initialize();
  } catch (error, stack) {
    debugPrint('Player initialization failed: $error\n$stack');
  }

  try {
    await DownloadService.instance.initialize();
  } catch (error, stack) {
    debugPrint('Download library initialization failed: $error\n$stack');
  }

  try {
    await LibraryService.instance.initialize();
  } catch (error, stack) {
    debugPrint('Music library initialization failed: $error\n$stack');
  }

  runApp(
    LiquidGlassWidgets.wrap(
      child: const GlassMusicApp(),
      adaptiveQuality: true,
    ),
  );
}

class GlassMusicApp extends StatelessWidget {
  const GlassMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Glass Music',
      debugShowCheckedModeBanner: false,
      theme: buildGlassTheme(),
      home: const HomeShell(),
    );
  }
}
