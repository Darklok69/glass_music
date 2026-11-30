import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'services/download_service.dart';
import 'services/library_service.dart';
import 'services/player_service.dart';
import 'services/yt_service.dart';
import 'ui/glass_theme.dart';
import 'ui/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Bound decoded image memory for devices with limited RAM.
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.maximumSize = 160;
  imageCache.maximumSizeBytes = 36 * 1024 * 1024;

  // Render the first frame immediately. Native/Python service startup runs
  // alongside the UI instead of holding the splash screen open.
  runApp(const GlassMusicApp());
  unawaited(_initializeServices());
}

Future<void> _initializeServices() async {
  await Future.wait<void>(<Future<void>>[
    _safeInitialize('YouTube Music', YtMusicService.instance.initialize),
    _safeInitialize('Player', PlayerService.instance.initialize),
    _safeInitialize('Downloads', DownloadService.instance.initialize),
    _safeInitialize('Library', LibraryService.instance.initialize),
  ]);
}

Future<void> _safeInitialize(
  String name,
  Future<void> Function() initialize,
) async {
  try {
    await initialize();
  } catch (error, stack) {
    debugPrint('$name initialization failed: $error\n$stack');
  }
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
