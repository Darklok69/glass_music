# Glass Music — GitHub Actions Build

This folder contains the CI workflow to automatically build a release APK for the Glass Music app.

## How it works

On every push to `main` (or manual trigger), the workflow:
1. Sets up Flutter 3.24.5 + Java 17 + Android SDK API 36
2. **Patches the `yt_flutter_musicapi` plugin** with pinned Python dependencies (`yt-dlp==2026.11.23`, `ytmusicapi==1.12.4`)
3. Runs `flutter pub get`
4. Builds a **release APK for arm64-v8a** (Redmi Note 11)
5. Uploads the APK as a downloadable artifact (kept 30 days)
6. On tag push (e.g., `v1.0.0`), creates a GitHub Release with the APK attached

## Quick Start

1. **Push this repo to GitHub** (the parent `glass_music` folder should be the repo root)
2. **Go to Actions tab** → "Build Glass Music APK" → "Run workflow"
3. **Wait ~5-10 minutes**
4. **Download the APK** from the workflow run's Artifacts section

## The APK

- **Architecture:** arm64-v8a (Redmi Note 11 / Snapdragon 680)
- **Install:** `adb install app-arm64-v8a-release.apk`
- **Post-install:** Must apply MIUI 13 whitelisting (see `BUILD_GUIDE.md`)

## Why the plugin patch step?

The `yt_flutter_musicapi` plugin embeds Python (`yt-dlp` + `ytmusicapi`) via Chaquopy. It ships **without version pins**, so an unpinned `yt-dlp` goes stale within days and search returns empty results. The workflow patches the plugin's `build.gradle` at build time to pin the exact working versions.

**Re-check weekly** — update the pins in `.github/workflows/build-apk.yml` when yt-dlp releases new versions.