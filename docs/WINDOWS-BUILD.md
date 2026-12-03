# Glass Music — Windows desktop build

This is a Windows desktop target for the existing Flutter app. Android remains
on its existing Chaquopy / Media3 implementation.

## Build in GitHub Actions

1. Open the **Actions** tab of this repository.
2. Select **Build Glass Music for Windows**.
3. Run the workflow, or push a commit to the `windows-desktop` branch.
4. Open the completed workflow run and download the
   `glass-music-windows-x64` artifact.
5. Extract the ZIP to a normal folder and launch `glass_music.exe`.

Keep the EXE beside the DLLs and data folders from the ZIP. Do not copy the
EXE by itself.

## Build locally on Windows 11

Flutter desktop builds require Visual Studio with the **Desktop development
with C++** workload. Android Studio alone does not provide the Windows C++
toolchain.

In PowerShell, from the repository folder, run one command per line:

```powershell
flutter doctor -v
flutter config --enable-windows-desktop
flutter create --platforms=windows --org com.example --project-name glass_music .
flutter pub get
flutter build windows --release
```

The local release folder is:

```text
build\windows\x64\runner\Release\
```

Launch `glass_music.exe` from that folder.

## Platform backends

- Android keeps `yt_flutter_musicapi` and `advanced_music_player`.
- Windows uses `youtube_explode_dart` for video search and stream lookup.
- Windows uses `just_audio` with `just_audio_windows` for audio playback.
- Downloads and library metadata continue to use the app documents directory
  supplied by `path_provider`.

## Important differences

The Windows build does not use Android Media3 background playback, Android
notifications, or phone lock-screen controls. Playback is managed by the
Windows desktop audio player.

YouTube extraction is dependent on changes made by YouTube and its availability
can change without notice. Use content you are authorized to access, and follow
the service's terms and applicable copyright rules.

The Android release workflow is separate. Its APK build steps have not been
replaced by the Windows workflow.
