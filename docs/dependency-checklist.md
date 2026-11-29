# glass_music — Dependency Checklist (YouTube Music search/stream via `yt_flutter_musicapi`)

- Researched: 2026-11-29
- Plugin under test: https://github.com/golanpiyush/yt_flutter_musicapi.git — "A Flutter plugin for accessing YouTube Music's search and related songs functionality through ytmusicapi & yt_dlp."
- App: `C:\Users\darkl\Downloads\projects\glass_music` (Flutter, Windows 11 dev host, Android target)
- CONFIRMED values were verified against a live source on 2026-11-29 (URL + date in Sources). Anything marked `[verify]` was NOT confirmed in this session — re-check before pinning. Never trust a `[verify]` version number.

## 0. How the plugin pulls in Python deps (mechanism — confirmed from repo tree)

- The plugin runs Python **on-device via Chaquopy** (Android). There are TWO dependency surfaces:
  1. **Python packages** (`ytmusicapi`, `yt-dlp`) installed at build time by the Chaquopy `pip` block in `android/build.gradle` — the repo has **NO `requirements.txt` anywhere** (confirmed via full git tree of `main`, 2026-11-29), so version pinning must be added by you, either as a new `android/requirements.txt` referenced from the gradle `pip` block, or as explicit `install "yt-dlp==..."` lines in the `python { pip { ... } }` block of `android/build.gradle` (exact current contents `[verify]` — see §2).
  2. **Gradle/Chaquopy config** in the plugin's `android/` directory (Chaquopy plugin version, `minSdkVersion`, pip installs).
- The actual Python logic is a single embedded script: `android/src/main/python/globalsearcher.py` (154,320 bytes) — this is where any hardcoded innertube client / `yt-dlp` extractor args live (`[verify]`).

## 1. Python dependencies (pip pins) — copy-paste

```text
yt-dlp==2026.11.23        # CONFIRMED latest stable, released 2026-11-23 (PyPI RSS, checked 2026-11-29)
ytmusicapi==1.12.4        # CONFIRMED latest on PyPI (info.version, checked 2026-11-29); its exact upload date [verify]
```

- yt-dlp: latest stable **2026.11.23** (2026-11-23); newer entries are `.dev0` nightly builds (e.g. 2026.11.24.232653.dev0) — do not pin those. Source: https://pypi.org/rss/project/yt-dlp/releases.xml (checked 2026-11-29); mirror: https://github.com/yt-dlp/yt-dlp/releases.
- ytmusicapi: latest **1.12.4**; recent history visible in session: 1.11.1 (2025-08-30), 1.11.0 (2025-07-31), 1.10.3 (2025-04-03), 1.10.2 (2025-03-05), 1.10.1 (2025-02-02); `requires_python >=3.10`, `requires_dist: requests>=2.22`. Source: https://pypi.org/pypi/ytmusicapi/json (checked 2026-11-29).
- Rule: ALWAYS pin `yt-dlp==<exact>`. yt-dlp ships YouTube-extraction fixes within days of breakages (see §3); an unpinned yt-dlp goes stale fast. Re-check the RSS feed weekly during development.

## 2. Exact files inside the plugin's `android/` dir (confirmed tree, branch `main`)

After adding the plugin as a git dependency, these are the files in `<plugin>/android/` (paths confirmed 2026-11-29 via GitHub git-tree API):

```
android/.gitignore
android/build.gradle                          # 3,378 bytes — Chaquopy plugin + pip block  << EDIT THIS
android/settings.gradle                       # 41 bytes
android/gradle/wrapper/gradle-wrapper.properties
android/gradle/wrapper/gradle-wrapper.jar
android/src/main/AndroidManifest.xml
android/src/main/kotlin/com/golanpiyush/yt_flutter_musicapi/YtFlutterMusicapiPlugin.kt   # 73,677 B  << EDIT if it hardcodes versions/args
android/src/main/kotlin/com/golanpiyush/yt_flutter_musicapi/StreamHandlers.kt           # 101,294 B  << EDIT (stream URL logic)
android/src/main/kotlin/com/golanpiyush/yt_flutter_musicapi/SearchManager.kt            # 7,894 B
android/src/main/kotlin/com/golanpiyush/yt_flutter_musicapi/PyObjectExtensions.kt       # 1,071 B
android/src/main/kotlin/com/golanpiyush/yt_flutter_musicapi/models/{AudioQuality,RelatedSong,SearchResult}.kt
android/src/main/python/globalsearcher.py     # 154,320 B — the embedded ytmusicapi+yt-dlp script  << EDIT THIS
android/src/main/python/howitworks.txt
```

App-side file to edit:

```yaml
# pubspec.yaml (app side)
dependencies:
  yt_flutter_musicapi:
    git:
      url: https://github.com/golanpiyush/yt_flutter_musicapi.git
      ref: main        # or pin a commit SHA once you have a known-good fork [verify]
```

Gradle/pip lines to set (exact current contents of the plugin's `android/build.gradle` were NOT fetched — `[verify]` by reading it; expected shape):

```groovy
// <plugin>/android/build.gradle  — inside plugins {} and chaquopy/python {} blocks
plugins {
    id "com.chaquopy.python" version "16.x.y" apply false   // [verify] latest Chaquopy as of 2026-11-29 (check https://pub.dev/packages/chaquopy)
}
// ...
chaquopy {
    python {
        pip {
            install "yt-dlp==2026.11.23"        // CONFIRMED latest stable 2026-11-23
            install "ytmusicapi==1.12.4"        // CONFIRMED latest 2026-11-29
            // alternative: options "-r", "requirements.txt" with a new android/requirements.txt containing the two pins
        }
    }
}
```

```groovy
// app android/app/build.gradle
android {
    defaultConfig {
        minSdkVersion 24   // [verify] minimum for the Chaquopy version used (Chaquopy 16.x needs 24+)
    }
}
```

## 3. Known 2025–2026 YouTube breakages to pre-empt

A dedicated web search for these was attempted on 2026-11-29 but the search backend timed out, so **no live source was retrieved** — everything in this section is `[verify]` against the canonical sources listed in research-notes.md §4 before relying on it:

- PO tokens: since 2025 YouTube requires PO (proof-of-origin) tokens for several innertube clients; yt-dlp/ytmusicapi calls from `web`-family clients began failing (403 / "Sign in to confirm you're not a bot" / "Precondition check failed"). `[verify]`
- Workaround knobs to set in `globalsearcher.py` / yt-dlp args `[verify] exact kwarg names per version`:

```python
# ytmusicapi side: force a PO-token-free client or supply a token
YTMusic(client="tv_embedded")                 # [verify] which clients still work in 2026 (candidates: tv_embedded, mweb, web_safari, android_vr)
YTMusic(po_token="...")                       # [verify] if using a PO-token provider
# yt-dlp side:
#   yt-dlp -g --extractor-args "youtube:player_client=tv_embedded,mweb"
#   yt-dlp -g --extractor-args "youtube:po_token=..."   # [verify]
```

- Innertube API key/client-version rotation: YouTube rotates innertube keys; old pinned keys start returning HTTP 400. Fix = upgrade `ytmusicapi`/`yt-dlp` to the pins in §1. `[verify]`
- nsig deciphering changes: fixed upstream in yt-dlp within days — the reason for the exact `yt-dlp==` pin and weekly re-check. `[verify]`

## 4. Fallback plan if the plugin is dead / unmaintained

Repo status (confirmed 2026-11-29): last push **2026-08-14** (~3.5 months ago), not archived, only 1 open issue, 3 forks, 2 stars — low-activity but not dead. Plan anyway:

1. **Fork and pin**: fork `golanpiyush/yt_flutter_musicapi`, add the `yt-dlp==2026.11.23` + `ytmusicapi==1.12.4` pins in `android/build.gradle` (or a new `android/requirements.txt`), point `pubspec.yaml` at your fork.
2. **Patch the Python layer only**: keep the Kotlin bridge; edit `android/src/main/python/globalsearcher.py` to use `ytmusicapi` for search (most stable surface) and `yt-dlp -g`/`--get-url` only for stream URLs, with the client/PO-token args from §3.
3. **Pure-Dart alternative**: `youtube_explode_dart` — version/status `[verify]` (no search budget left; check https://pub.dev/packages/youtube_explode_dart). No on-device Python, but historically lags YouTube changes.
4. **Chaquopy + your own yt-dlp**: if the plugin's bridge is the broken part, keep Chaquopy and call a pinned `yt-dlp` directly via platform channels with `--extractor-args "youtube:player_client=..."`.
5. **Last resort — server-side proxy**: run `ytmusicapi`+`yt-dlp` on a small backend (e.g. Cloud Run) and have the Flutter app call it over HTTPS; removes all on-device extraction fragility.

## 5. Pre-flight verification commands (run on a machine WITH Flutter/Python — not this Windows box)

```bash
pip index versions yt-dlp        # confirm 2026.11.23 or newer
pip index versions ytmusicapi    # confirm 1.12.4 or newer
python -c "import ytmusicapi, yt_dlp; print(ytmusicapi.__version__, yt_dlp.version.__version__)"
yt-dlp --version                 # expect 2026.11.23
yt-dlp -g --extractor-args "youtube:player_client=tv_embedded" "https://www.youtube.com/watch?v=dQw4w9WgXcQ"   # [verify] client still works
python -c "from ytmusicapi import YTMusic; y=YTMusic(); print(len(y.search('lofi hip hop', filter='songs')))"
```

## Sources (all checked 2026-11-29)

- https://pypi.org/rss/project/yt-dlp/releases.xml — yt-dlp 2026.11.23, 2026-11-23 (CONFIRMED)
- https://pypi.org/pypi/ytmusicapi/json — ytmusicapi 1.12.4 latest; 1.11.x dates (CONFIRMED); https://pypi.org/pypi/yt-dlp/json (too large to parse in one pass; RSS used instead)
- https://github.com/yt-dlp/yt-dlp/releases — cross-check `[verify]`
- https://api.github.com/repos/golanpiyush/yt_flutter_musicapi — pushed_at 2026-08-14T22:58:34Z, default_branch main, archived=false (CONFIRMED)
- https://api.github.com/repos/golanpiyush/yt_flutter_musicapi/contents/android and `.../git/trees/main?recursive=1` — full android/ file inventory, no requirements.txt (CONFIRMED)
- Breakages/alternatives: see research-notes.md §4–5 — searches blocked/ out of budget, `[verify]`
