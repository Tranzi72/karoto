# Build notes — cooking-app

Template: [Sprout — AI Recipe & Smart Kitchen Companion](https://github.com/Krishh19/Sprout-Recipe-app) (MIT).
Cloned as the starting point; app identity is still `com.example.sprout` until we rename it.

## Toolchain (installed on this host, no root)

| Tool | Path |
| --- | --- |
| Flutter 3.47.9 (stable) | `~/tools/flutter` |
| JDK 17 (Temurin) | `~/tools/jdk` |
| Android SDK (platform 35/36, build-tools 35/36) | `~/android-sdk` |
| Gradle | wrapper-managed, cached in `~/.gradle` |

`flutter` needs a writable XDG config dir on this host, so use:

```bash
export XDG_CONFIG_HOME=$HOME/fluttersdk-config
```

## Build

```bash
./scripts/build-apk.sh
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

The release build is currently signed with the debug keystore (template falls back to it when
`android/key.properties` is absent). That is fine for sideloading/testing, **not** for Play Store.
Create a real keystore before any store upload.

## APK variants

```bash
./scripts/build-apk.sh --split-per-abi
```

- `app-arm64-v8a-release.apk` (~78 MB) — most modern phones, use this one
- `app-armeabi-v7a-release.apk` (~74 MB) — older 32-bit devices
- `app-x86_64-release.apk` (~81 MB) — emulators

The universal APK is ~126 MB because it bundles all three ABIs.
