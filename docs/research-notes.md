# glass_music — Research Notes (as of 2026-11-29)

Scope: dependency situation for a Flutter YouTube-Music app built on `yt_flutter_musicapi` (https://github.com/golanpiyush/yt_flutter_musicapi.git), which wraps Python `ytmusicapi` + `yt-dlp` on-device (Chaquopy).

CONFIRMED = verified against a live source on 2026-11-29 (URL given). `[verify]` = NOT confirmed this session — never trust it without re-checking. No version numbers were invented.

## 1. Latest yt-dlp stable release — CONFIRMED

- **2026.11.23**, released **2026-11-23** (newest non-dev entry; 2026.11.24.232653.dev0 and similar are nightly dev builds).
- Source: https://pypi.org/rss/project/yt-dlp/releases.xml (checked 2026-11-29). Cross-check: https://github.com/yt-dlp/yt-dlp/releases `[verify]`.

## 2. Latest ytmusicapi PyPI version — CONFIRMED

- **1.12.4** (PyPI `info.version`). Exact upload date of 1.12.x `[verify]`; recent releases seen in the JSON: 1.11.1 — 2025-08-30, 1.11.0 — 2025-07-31, 1.10.3 — 2025-04-03, 1.10.2 — 2025-03-05, 1.10.1 — 2025-02-02. `requires_python >=3.10`, deps: `requests>=2.22` only.
- Source: https://pypi.org/pypi/ytmusicapi/json (checked 2026-11-29).

## 3. golanpiyush/yt_flutter_musicapi — maintenance status and android/ pins — CONFIRMED (structure), `[verify]` (file contents)

- Repo metadata (https://api.github.com/repos/golanpiyush/yt_flutter_musicapi, checked 2026-11-29):
  - default_branch: **main**; created 2025-07-04; **pushed_at 2026-08-14T22:58:34Z** (~107 days before 2026-11-29); **archived: false**; open_issues: 1; forks: 3; stars: 2.
  - Description: "A Flutter plugin for accessing YouTube Music's search and related songs functionality through ytmusicapi & yt_dlp."
  - Verdict: alive but very low activity (last push ~3.5 months ago, tiny community). Treat as effectively unmaintained: **fork it and pin deps yourself**.
- Full file tree (`.../git/trees/main?recursive=1`, checked 2026-11-29, truncated=false):
  - **`android/` contains NO `requirements.txt`** (none anywhere in the repo). Files: `android/build.gradle` (3,378 B), `android/settings.gradle`, `android/gradle/wrapper/*`, `android/src/main/AndroidManifest.xml`, Kotlin under `android/src/main/kotlin/com/golanpiyush/yt_flutter_musicapi/` (`YtFlutterMusicapiPlugin.kt` 73,677 B, `StreamHandlers.kt` 101,294 B, `SearchManager.kt`, `PyObjectExtensions.kt`, `models/*.kt`), and Python at **`android/src/main/python/globalsearcher.py` (154,320 B)** + `howitworks.txt`.
  - So Python deps are pinned/installed via the Chaquopy `pip` block in `android/build.gradle` — its exact current pins (if any) `[verify]`: fetch https://raw.githubusercontent.com/golanpiyush/yt_flutter_musicapi/main/android/build.gradle and `.../main/android/src/main/python/globalsearcher.py` (look for hardcoded innertube client names, API keys, yt-dlp args).
- Recommended pins once forked: `yt-dlp==2026.11.23`, `ytmusicapi==1.12.4` (see dependency-checklist.md §1–2).

## 4. Known 2025–2026 YouTube extraction breakages (PO tokens, innertube clients) and workarounds

- A dedicated WebSearch for this was attempted on 2026-11-29 but the search backend timed out (two attempts), so **no live source was retrieved — the search failed; nothing below is confirmed**. All bullets `[verify]`:
  - 2025: YouTube expanded PO-token requirements to more innertube clients; yt-dlp/ytmusicapi `web`-family clients started failing with 403 / "Sign in to confirm you're not a bot" / "Precondition check failed". Workarounds reported in the community: supply a PO token (`--extractor-args "youtube:po_token=..."` for yt-dlp; `YTMusic(po_token=...)` for ytmusicapi) or switch `player_client` to token-free clients (candidates: `tv_embedded`, `mweb`, `web_safari`, `android_vr`). `[verify]`
  - Innertube API key/client-version rotation breaks pinned keys (HTTP 400 from InnerTube); fix = upgrade ytmusicapi/yt-dlp. `[verify]`
  - yt-dlp nsig/player fixes land within days of a breakage — hence exact pins + weekly updates. `[verify]`
- Canonical sources to check manually (no budget left this session): https://github.com/yt-dlp/yt-dlp/releases, https://github.com/yt-dlp/yt-dlp/issues?q=PO+token, https://github.com/yt-dlp/yt-dlp/wiki, ytmusicapi changelog/docs (https://ytmusicapi.readthedocs.io — changelog page `[verify]`), https://github.com/yt-dlp/ytmusicapi/issues `[verify]`.

## 5. Maintained alternatives

- No search budget remained after §3/§4, so the following are `[verify]` — check the given URLs; no versions invented:
  - **`youtube_explode_dart`** (pure Dart, no on-device Python): latest version, published date, discontinued status, repo activity — `[verify]` at https://pub.dev/packages/youtube_explode_dart (machine-readable: https://pub.dev/api/packages/youtube_explode_dart) and its GitHub repo. Known pattern: lags YouTube's changes; pin and patch innertube client args if 2026 breakages hit. `[verify]`
  - **Chaquopy + yt-dlp directly** (skip the plugin's bridge): latest Chaquopy version `[verify]` — check https://pub.dev/packages/chaquopy and the changelog at https://chaquopy.readthedocs.io/en/latest/ `[verify]`. Then run a pinned `yt-dlp==2026.11.23` on-device with the §4 extractor args.
  - **Pure-Dart Innertube**: Dart packages implementing YouTube's InnerTube API directly (e.g. an `innertube` package on pub.dev `[verify]` — search https://pub.dev/packages?q=innertube). Status/versions `[verify]`.
- Recommendation for glass_music: primary = **fork of yt_flutter_musicapi with `yt-dlp==2026.11.23` + `ytmusicapi==1.12.4` pinned and a PO-token-free player client configured**; fallback = pure-Dart `youtube_explode_dart` `[verify]` if on-device Python proves flaky; last resort = small server-side yt-dlp/ytmusicapi proxy.

## Search budget note (per task constraints: max 6 WebSearch/WebFetch calls)

6 successful calls were used on 2026-11-29: (1) https://pypi.org/pypi/yt-dlp/json (too large; partial), (2) https://pypi.org/pypi/ytmusicapi/json (→ 1.12.4), (3) https://pypi.org/rss/project/yt-dlp/releases.xml (→ 2026.11.23), (4) https://api.github.com/repos/golanpiyush/yt_flutter_musicapi (metadata), (5) `.../contents/android` (dir listing), (6) `.../git/trees/main?recursive=1` (full tree). Two further attempts (PO-token WebSearch, repo-metadata WebFetch) were rejected by a backend timeout and yielded no data — that is why §4 and parts of §5 remain `[verify]`. Re-run those checks manually before relying on them.
