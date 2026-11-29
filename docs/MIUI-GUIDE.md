# MIUI 13 guide — keeping Glass Music alive in the background

Target device: **Redmi Note 11 — Android 11, MIUI 13**.

MIUI aggressively kills background apps. These steps are **manual on the
phone and cannot be automated** from the dev machine — apply them once after
installing the app. Without them, MIUI may kill the playback
`MediaSessionService` roughly **5 minutes after the screen turns off**.

## 1. Battery saver — No restrictions

1. **Settings → Apps → Manage apps → Glass Music**
2. Tap **Battery saver**
3. Select **No restrictions**

## 2. Autostart

1. Same app page: **Settings → Apps → Manage apps → Glass Music → Autostart**
2. Toggle **ON**

## 3. Background pop-up

1. **Settings → Apps → Manage apps → Glass Music**
2. **Display pop-up while running in background** → **Allow**
3. Also check **Settings → Privacy → Permission manager → Background pop-up**
   (or **Special app access → Display pop-up in background**, depending on
   MIUI point release) → Glass Music → **Allow**

## 4. Lock screen

1. **Settings → Apps → Manage apps → Glass Music → Notifications** — make sure
   media/lock-screen notification access is allowed
2. **Settings → Lock screen** → enable **Show on lock screen** / lock-screen
   background for media controls (MIUI: *Lock screen → Advanced settings* or
   the media notification panel on the lock screen must be enabled)

## 5. MIUI cleaner / memory extensions

If your MIUI build has them, disable anything that kills background apps:

- **Settings → Apps → Manage apps → (⋮) → Special permissions / Clean cache
  automatically** — turn off auto-clean for Glass Music
- **Security app → Cleaner / Memory** — disable "kill background apps" /
  memory-extension features that target Glass Music, if present

## 6. Verify the service is running (from the Windows dev machine, PowerShell)

With the phone connected over USB (USB debugging on) and music playing with
the screen off:

```powershell
adb shell dumpsys activity services | Select-String -Pattern MusicService
```

You should see the `MediaSessionService` / player service of Glass Music in
the `Running services` list. If it disappears while the screen is off, one of
the whitelisting steps above was missed (most often Battery saver or Autostart).

## Android 13+ note — POST_NOTIFICATIONS

The Redmi Note 11 ships Android 11, where notifications (and therefore the
media playback notification with its controls) appear without a runtime
permission. On **Android 13+ (API 33+)** the app must hold the
`POST_NOTIFICATIONS` runtime permission or the media notification — and with
it the foreground-service visibility — is suppressed. If you ever move the app
to an Android 13+ device, grant it:

- **Settings → Apps → Manage apps → Glass Music → Permissions → Notifications → Allow**, or
- at runtime via `Permission.notification.request()` before starting playback.

## Related

- Known limitation this works around: [LIMITATIONS.md](LIMITATIONS.md)
  ("foreground service may be killed by MIUI without whitelisting").
- The service is provided by the `advanced_music_player` plugin
  (`FOREGROUND_SERVICE_MEDIA_PLAYBACK` is declared in
  `android/app/src/main/AndroidManifest.xml`).
