# Glass Music

A personal, ad-free YouTube Music player with a liquid-glass UI, built with
Flutter and targeting a **Redmi Note 11 (Snapdragon 680, Android 11, MIUI 13)**.

> **Terms of Service note:** this app bypasses YouTube ads and YouTube's Terms
> of Service (background playback / ad skipping). **Personal use only — do not
> redistribute.** If you want to support the artists you listen to, consider
> YouTube Premium.

## Windows HTML desktop app

A separate HTML/CSS/JavaScript desktop client is in [desktop/](desktop/).
It is packaged with Tauri 2 and built independently from Flutter.

- **UI:** HTML, CSS and JavaScript, styled after the purple glass reference.
- **Windows runtime:** Tauri 2 with Microsoft's WebView2.
- **Search:** official YouTube Data API v3 (requires your own API key entered in app Settings).
- **Playback:** official YouTube embedded player (ads and embedding restrictions remain).
- **Build guide:** [desktop/README.md](desktop/README.md).
- **Build workflow:** `.github/workflows/build-windows-html.yml`.

You can paste a YouTube video URL or ID and play it without a search API key.
Searching by title or artist requires a YouTube Data API v3 key. The key stays
in local app storage and is not committed to this repository.

The earlier experimental Flutter Windows build is on the separate
`windows-desktop` branch. The HTML/Tauri Windows client is on
`windows-html`. Neither changes the Android APK workflow.

## How it works

- **Search & metadata** — `yt_flutter_musicapi` (git dependency) runs Python
  `ytmusicapi` + `yt-dlp` **on-device** via Chaquopy to search YouTube Music and
  extract audio stream URLs.
- **Playback** — `advanced_music_player` plays the resolved stream through a
  Media3 `MediaSessionService` foreground service, so audio continues with the
  screen off and shows lock-screen / notification controls.
- **UI** — `liquid_glass_widgets` provides the frosted-glass panels over a
  fixed `assets/wallpaper.png` background.
- **Offline downloads** — the download icon on any search result saves the
  resolved audio stream to the app-private documents dir
  (`downloads/` + `manifest.json`, no storage permission needed on
  Android 11 scoped storage). Downloaded songs play offline (local file is
  preferred over streaming) and are listed under the Downloads button in the
  app bar, where they can be played or deleted.

## Architecture

```text
glass_music/
├── lib/
│   ├── main.dart              # app entry: initializes plugins, wraps app in LiquidGlassWidgets (adaptiveQuality: true)
│   ├── ui/                    # screens (search page, player UI) — liquid-glass widgets
│   ├── services/
│   │   ├── yt_service.dart    # YtMusicService: search + resolveStreamUrl() (fresh URL per play, ~5 min in-memory TTL)
│   │   └── player_service.dart# PlayerService: queue + play/toggle/seek/next/previous via advanced_music_player
│   └── models/
│       └── song.dart          # Song model (id, title, artists, album, thumbnailUrl, audioUrl)
├── assets/
│   └── wallpaper.png          # fixed background behind the glass panels (cuts GPU blur load)
├── android/                   # Gradle project; plugin's Chaquopy pip block pins yt-dlp/ytmusicapi (see docs/)
├── docs/
│   ├── dependency-checklist.md# yt-dlp / ytmusicapi version pins + plugin internals (owned separately)
│   ├── research-notes.md      # research on the plugin, breakages, alternatives (owned separately)
│   ├── MIUI-GUIDE.md          # manual MIUI 13 battery/autostart whitelisting steps
│   └── LIMITATIONS.md         # known platform limits (bitrate cap, APK size, MIUI kills, ...)
└── pubspec.yaml               # dependencies (Dart >=3.5, Flutter stable)
```

## Setup on Windows 11 (PowerShell)

### 1. Install the Flutter SDK (stable channel, Dart >= 3.5)

```powershell
# Download the stable SDK zip from https://docs.flutter.dev/get-started/install/windows
# and extract it, e.g. to C:\flutter, then add it to PATH for this session:
$env:Path = "C:\flutter\bin;$env:Path"
flutter --version        # stable channel; Dart SDK >= 3.5.0
```

### 2. Install Android Studio command-line tools

Install Android Studio, then in **Settings → Languages & Frameworks → Android
SDK → SDK Tools** install **Android SDK Command-line Tools (latest)**, and in
**SDK Platforms** install **Android 15 (API 36)** (`platform-36`). Install the
**NDK (side by side)** via SDK Manager → SDK Tools → NDK.

### 3. Point Flutter at the Android SDK and accept licenses

```powershell
flutter config --android-sdk "C:\Users\$env:USERNAME\AppData\Local\Android\Sdk"
flutter doctor --android-licenses    # accept all license prompts (type y)
flutter doctor                       # should show no [!] issues for Android
```

### 4. Use the existing scaffold

This folder is already a Flutter project skeleton, so you do **not** need to
run `flutter create`. Either:

- run `flutter pub get` directly in this folder (fastest), **or**
- create a fresh project and copy these files over it:
  `flutter create glass_music` in the parent folder, then replace its `lib/`,
  `android/`, `pubspec.yaml`, `assets/` with the ones from this folder.

```powershell
cd C:\Users\darkl\Downloads\projects\glass_music
flutter pub get
```

### 5. Build

```powershell
flutter build apk --debug      # fast, for development
flutter build apk --release    # signed release build (configure signing in android/app/build.gradle if needed)
```

### 6. Install on the Redmi Note 11

Enable **USB debugging** on the phone (MIUI: Settings → Additional settings →
Developer options → USB debugging), connect via USB, then either:

```powershell
flutter install                                   # installs the last built debug/release APK
# or explicitly:
adb install android\app\build\outputs\apk\release\app-release.apk
```

## First-run checklist

1. **BEFORE the first Gradle sync**, pin `yt-dlp` / `ytmusicapi` inside the
   `yt_flutter_musicapi` plugin (Chaquopy `pip` block in the plugin's
   `android/build.gradle`, or an `android/requirements.txt`). The plugin ships
   with no pins — an unpinned yt-dlp goes stale within days and **empty search
   results are the symptom of an outdated yt-dlp**. Exact versions and steps:
   see [docs/dependency-checklist.md](docs/dependency-checklist.md).
2. On the phone, apply the MIUI 13 whitelisting steps (battery saver → No
   restrictions, autostart, background pop-up, lock screen) or MIUI will kill
   playback ~5 min after screen-off: see [docs/MIUI-GUIDE.md](docs/MIUI-GUIDE.md).
3. Read [docs/LIMITATIONS.md](docs/LIMITATIONS.md) for what to expect (Opus
   bitrate cap, ~+25 MB APK, expiring stream URLs, blur performance).
4. Search for a song and play it. If search returns nothing, go back to step 1.

## Docs

- [docs/dependency-checklist.md](docs/dependency-checklist.md) — yt-dlp/ytmusicapi pins, plugin internals, breakage workarounds, fallbacks
- [docs/research-notes.md](docs/research-notes.md) — research on the plugin and alternatives
- [docs/MIUI-GUIDE.md](docs/MIUI-GUIDE.md) — manual MIUI 13 settings for background playback
- [docs/LIMITATIONS.md](docs/LIMITATIONS.md) — known limitations and ToS note
