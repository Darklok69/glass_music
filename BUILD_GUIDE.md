# Glass Music — Build & Deploy Guide

**Target device:** Redmi Note 11 (Snapdragon 680, Android 11, MIUI 13)  
**Personal use only — do not redistribute** (bypasses YouTube ads/ToS)

---

## Quick Start (GitHub Actions — Recommended)

The easiest way to get an APK without installing Flutter/Android SDK locally:

1. **Push this folder to a new GitHub repo**
   ```powershell
   cd C:\Users\darkl\Downloads\projects\glass_music
   git init
   git add .
   git commit -m "Initial commit"
   git branch -M main
   git remote add origin https://github.com/YOUR_USERNAME/glass_music.git
   git push -u origin main
   ```

2. **Trigger the build**
   - Go to your repo on GitHub → **Actions** tab → **Build Glass Music APK** → **Run workflow**
   - Or just push a commit — the workflow runs on every push to `main`

3. **Download the APK**
   - Wait ~5–10 minutes for the build to complete
   - Go to the workflow run → **Artifacts** → download `glass-music-apk-arm64`
   - Extract the `.apk` file

4. **Install on your Redmi Note 11**
   - Enable **USB debugging** (Settings → Additional settings → Developer options)
   - Connect phone via USB
   - `adb install app-arm64-v8a-release.apk`

---

## Local Build (Windows 11 PowerShell)

If you prefer to build locally:

### 1. Prerequisites

```powershell
# Install Flutter SDK (stable, Dart 3.5+)
# Download from https://docs.flutter.dev/get-started/install/windows
# Extract to C:\flutter, then:
$env:Path = "C:\flutter\bin;$env:Path"
flutter --version

# Install Android Studio + SDK tools
# - Android SDK Command-line Tools (latest)
# - Android 15 (API 36) platform
# - NDK (side by side)

# Point Flutter at Android SDK
flutter config --android-sdk "C:\Users\$env:USERNAME\AppData\Local\Android\Sdk"
flutter doctor --android-licenses  # accept all
flutter doctor  # verify no issues
```

### 2. Generate Wallpaper Asset

```powershell
cd C:\Users\darkl\Downloads\projects\glass_music
python generate_wallpaper.py
# Creates assets/wallpaper.png (1080x2400 dark gradient)
```

### 3. CRITICAL: Pin Python Dependencies BEFORE First Build

The `yt_flutter_musicapi` plugin embeds Python (`yt-dlp` + `ytmusicapi`) via Chaquopy. **You must pin exact versions before the first Gradle sync, or search will return empty results.**

Edit the plugin's `android/build.gradle` (located in your Flutter pub cache):

```powershell
# Find the plugin directory
flutter pub cache dir yt_flutter_musicapi
# Or: %LOCALAPPDATA%\Pub\Cache\hosted\pub.dev\yt_flutter_musicapi-*/android
```

Open `android/build.gradle` and in the `chaquopy { python { pip { ... } } }` block, add:

```groovy
pip {
    install "yt-dlp==2026.11.23"
    install "ytmusicapi==1.12.4"
}
```

Or create `android/requirements.txt` with those two lines and reference it:
```groovy
pip {
    options "-r", "requirements.txt"
}
```

**Re-check weekly** — yt-dlp updates frequently when YouTube changes break extraction.

### 4. Build

```powershell
cd C:\Users\darkl\Downloads\projects\glass_music
flutter pub get
flutter build apk --release --target-platform android-arm64 --split-per-abi
# Output: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

---

## Post-Install: MIUI 13 Whitelisting (REQUIRED)

**Without these steps, MIUI kills playback ~5 minutes after screen-off.**

On the Redmi Note 11, do ALL of these:

1. **Battery saver → No restrictions**
   - Settings → Apps → Manage apps → Glass Music → Battery saver → **No restrictions**

2. **Autostart ON**
   - Same page → **Autostart** → toggle **ON**

3. **Background pop-up → Allow**
   - Same page → **Display pop-up while running in background** → **Allow**
   - Also: Settings → Privacy → Permission manager → Background pop-up → Glass Music → **Allow**

4. **Lock screen media controls**
   - Settings → Apps → Manage apps → Glass Music → Notifications → allow media/lock-screen
   - Settings → Lock screen → enable **Show on lock screen** / media controls

5. **Disable MIUI cleaner auto-kill**
   - Settings → Apps → Manage apps → (⋮) → Special permissions → Clean cache automatically → OFF for Glass Music
   - Security app → Cleaner / Memory → disable "kill background apps" for Glass Music

**Verify it works:**
```powershell
# With phone connected, USB debugging on, music playing, screen OFF:
adb shell dumpsys activity services | Select-String -Pattern MusicService
# Should show the MediaSessionService as "Running"
```

---

## Known Limitations (Not Bugs)

| Limitation | Details |
|------------|---------|
| **Audio quality** | Opus ~130–160 kbps max (platform limit, no 320 kbps available) |
| **APK size** | ~25 MB larger due to embedded Python runtime (Chaquopy + yt-dlp + ytmusicapi) |
| **Stream URLs expire** | Re-fetched on every play (5-min in-memory TTL only) — never cached across sessions |
| **Empty search = outdated yt-dlp** | Re-pin versions in plugin's `build.gradle` (see step 3 above) |
| **MIUI kills background** | Must whitelist manually (see MIUI guide above) |
| **Blur performance** | Snapdragon 680 can't do real-time Gaussian blur — app uses fixed wallpaper + `adaptiveQuality: true` |

---

## Architecture Overview

```
lib/
├── main.dart              # App entry, plugin init, LiquidGlassWidgets wrap
├── ui/
│   ├── search_page.dart   # Search field + glass result cards
│   └── now_playing_bar.dart # Bottom playback bar (auto-shows on play)
├── services/
│   ├── yt_service.dart    # YtMusicService: search + resolveStreamUrl (fresh URL/play)
│   └── player_service.dart# PlayerService: queue + play/toggle/seek/next/prev
└── models/
    └── song.dart          # Song model (id, title, artists, album, thumb, audioUrl)

android/
├── app/build.gradle       # arm64-v8a + armeabi-v7a, minify OFF (breaks plugin)
├── app/src/main/AndroidManifest.xml # Permissions: INTERNET, WAKE_LOCK, FOREGROUND_SERVICE_MEDIA_PLAYBACK, POST_NOTIFICATIONS
└── build.gradle           # AGP 8.7.3, Kotlin 2.1.0, Chaquopy plugin

.github/workflows/
└── build-apk.yml          # CI: Flutter 3.24.5, Java 17, API 36, patches plugin pins, builds arm64 APK
```

---

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| **Search returns nothing** | Plugin's `yt-dlp`/`ytmusicapi` too old → re-pin in plugin's `android/build.gradle` (step 3) |
| **Playback stops when screen off** | MIUI whitelisting incomplete → re-do all 5 steps above |
| **APK won't install** | Ensure `flutter build apk --release --target-platform android-arm64` (not universal APK) |
| **Gradle sync fails** | Plugin's Chaquopy version may need update → check `chaquopy { python { ... } }` block in plugin's `build.gradle` |
| **Build fails on CI** | Check workflow logs — usually a missing plugin patch or SDK version mismatch |

---

## Updating the App

1. **Weekly:** Check `yt-dlp` releases (https://github.com/yt-dlp/yt-dlp/releases) and update pins in plugin's `build.gradle`
2. **Monthly:** Run `flutter upgrade` and rebuild
3. **When YouTube breaks things:** Check `docs/dependency-checklist.md` §3 for known breakages (PO tokens, innertube keys, nsig)

---

## License / Legal

**Personal use only.** This app bypasses YouTube ads and YouTube's Terms of Service (background playback, ad skipping). Do not redistribute. Consider YouTube Premium to support artists.