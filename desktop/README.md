# Glass Music — HTML desktop version

This folder contains a separate Windows desktop application built with
HTML, CSS, JavaScript, and Tauri 2. The Android Flutter app remains in the
repository root and is not modified by this desktop frontend.

## Features

- Purple glass-style layout inspired by the supplied reference.
- YouTube video search through the official YouTube Data API v3.
- Playback through the official YouTube IFrame Player API.
- Favourites and recently played history saved locally in the app.
- A Windows installer created by GitHub Actions.

The YouTube player remains visible in its own player window and uses YouTube's
original controls. YouTube ads and video availability restrictions still apply.
This app does not extract direct YouTube audio URLs or remove advertisements.

## Search setup

To search by song or artist, enter a YouTube Data API v3 key in **Settings**.
The key is saved in this Windows app's local storage and is not included in
the repository or the Windows installer source.

Enable YouTube Data API v3 for the key in Google Cloud and restrict the key to
that API. Search uses the official \`search.list\` API and filters to videos
which are marked as embeddable.

You can also paste a YouTube video URL or 11-character video ID into the search
box without an API key. That loads the video directly in the embedded player.
The creator may have disabled embedding, or the video may be unavailable in
your region; those restrictions cannot be bypassed.

## Build on Windows 11

Install Node.js 22 LTS, Rust stable (MSVC toolchain), and Visual Studio 2022
with the **Desktop development with C++** workload.

In PowerShell, run one command per line:

\`\`\`powershell
cd desktop
npm install
npm run tauri
npm run tauri:build
\`\`\`

The installer is generated under:

\`\`\`text
src-tauri\\target\\release\\bundle\\nsis\\
\`\`\`

## GitHub Actions build

Push a change to the \`windows-html\` branch or run **Build Glass Music HTML
for Windows** manually from the repository's Actions tab. Download the
\`glass-music-html-windows-x64\` artifact from the completed workflow.

Windows 11 includes the Microsoft WebView2 runtime. The installer uses the
WebView2 bootstrapper as a fallback for systems where the runtime is missing.

## Playback limitations

This desktop edition uses YouTube's embedded player rather than a direct
audio-stream downloader. Videos that cannot be embedded, are private, removed,
age-restricted, or unavailable in the user's region will not play in the app.
The embedded player may show ads and YouTube branding.

The HTML app is an independent Windows target. It does not replace the
Flutter/Android project or the Android APK workflow.