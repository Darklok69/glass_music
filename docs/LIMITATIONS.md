# Known limitations — Glass Music

Things that look like bugs but aren't. Read before filing an issue against
yourself.

## 1. Audio tops out at ~130–160 kbps (Opus)

YouTube Music serves this app's streams as **Opus, capped at ~130–160 kbps**.
That is a **platform limit, not a bug** — there is no 320 kbps MP3/AAC option
for these streams either. If you want lossless, use YouTube Music with a
Premium subscription; this app cannot deliver more than the platform gives.

## 2. APK is ~25 MB bigger because of embedded Python

The `yt_flutter_musicapi` plugin embeds a **Python runtime (Chaquopy) plus
`yt-dlp` and `ytmusicapi`** on-device, adding roughly **+25 MB** to the APK
size. That is inherent to on-device extraction; a pure-Dart alternative
(`youtube_explode_dart`) would avoid it but lags YouTube's changes — see
[dependency-checklist.md](dependency-checklist.md) §4–5.

## 3. Stream URLs expire — re-fetched on every play

YouTube **expires stream URLs server-side** (usually within a few hours).
`YtMusicService.resolveStreamUrl()` therefore re-resolves a fresh URL for
**every playback** and only keeps it in memory for a ~5-minute TTL
(rapid track changes / pre-buffering). URLs are never cached across sessions.
If playback suddenly fails mid-session on an old track, that is why — replay
the track and a fresh URL is resolved.

## 4. Empty search results = outdated yt-dlp / ytmusicapi

If search returns nothing (or only errors), the `yt-dlp`/`ytmusicapi` versions
bundled with the plugin are almost always **too old for YouTube's current
responses**. Fix: pin current versions in the plugin's Chaquopy `pip` block
**before the first Gradle sync** — see
[dependency-checklist.md](dependency-checklist.md) (current pins as of
2026-11-29: `yt-dlp==2026.11.23`, `ytmusicapi==1.12.4`). The plugin itself is
effectively unmaintained, so re-check weekly while developing.

## 5. MIUI may kill background playback without whitelisting

MIUI 13 can kill the `MediaSessionService` foreground service **~5 minutes
after screen-off** unless the app is whitelisted (battery saver → No
restrictions, autostart on, background pop-up allowed, lock-screen allowed).
These steps are manual on the phone — see [MIUI-GUIDE.md](MIUI-GUIDE.md).
Verify with:

```powershell
adb shell dumpsys activity services | Select-String -Pattern MusicService
```

## 6. Real-time blur lags on Snapdragon 680

The Redmi Note 11's Snapdragon 680 struggles with real-time Gaussian blur.
The app therefore runs `LiquidGlassWidgets.wrap(..., adaptiveQuality: true)`
(see `lib/main.dart`) and renders a **fixed `assets/wallpaper.png`**
background instead of blurring live content. Expect reduced glass fidelity on
this device — that is deliberate, not a rendering bug.

## 7. Terms of Service

This app **bypasses YouTube ads and YouTube's Terms of Service** (background
playback, ad skipping). **Personal use only — do not redistribute the app or
its streams.** To support the artists you listen to, consider YouTube Premium.
