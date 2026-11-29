import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:yt_flutter_musicapi/yt_flutter_musicapi.dart';

import 'ui/downloads_page.dart';
import 'ui/search_page.dart';
import 'ui/now_playing_bar.dart';
import 'services/download_service.dart';
import 'services/player_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Each init step gets its own try/catch so one failing plugin
  // cannot prevent the rest of the app from starting.
  try {
    // verified: liquid_glass_widgets 0.24.3 exposes
    // static Future<void> initialize({bool enablePerformanceMonitor = true})
    await LiquidGlassWidgets.initialize();
  } catch (e, st) {
    debugPrint('LiquidGlassWidgets.initialize() failed: $e\n$st');
  }

  try {
    // verify method name against actual plugin API
    await YtFlutterMusicapi().initialize(proxy: null, country: 'US');
  } catch (e, st) {
    debugPrint('YtFlutterMusicapi().initialize() failed: $e\n$st');
  }

  try {
    // verify method name against actual plugin API
    await PlayerService.instance.initialize();
  } catch (e, st) {
    debugPrint('PlayerService.instance.initialize() failed: $e\n$st');
  }

  try {
    await DownloadService.instance.initialize();
  } catch (e, st) {
    debugPrint('DownloadService.instance.initialize() failed: $e\n$st');
  }

  runApp(
    // adaptiveQuality mandatory on Snapdragon 680 — real-time Gaussian blur lags
    LiquidGlassWidgets.wrap(child: const GlassMusicApp(), adaptiveQuality: true),
  );
}

class GlassMusicApp extends StatelessWidget {
  const GlassMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // fixed background instead of live blur cuts GPU load
            Image.asset('assets/wallpaper.png', fit: BoxFit.cover),
            SafeArea(
              child: Column(
                children: [
                  // glass-style app bar
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Glass Music',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  shadows: const [
                                    Shadow(
                                      blurRadius: 8,
                                      color: Colors.black54,
                                    ),
                                  ],
                                ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Downloads',
                          icon: const Icon(Icons.download, color: Colors.white),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const DownloadsPage(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: const SearchPage()),
                  const NowPlayingBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
