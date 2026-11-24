# AGENTS.md — Karoto (cooking-app)

Offline Android kitchen app. Flutter 3.47.9 / Dart 3.13, SQLite via `sqflite`, Russian UI.
Product spec: `docs/spec/Kitchen_App_Spec.md`. Architecture decisions: `docs/PLAN.md`.
Local build notes (toolchain paths, keystore): `BUILD.md`.

## CI/CD

- **CI** (`.github/workflows/ci.yml`) runs on every push to `main` and every PR to `main`:
  `dart analyze --fatal-infos --fatal-warnings`, `flutter test --coverage`, then a debug APK build.
  Keep `main` green — a red CI blocks the release path.
- **Release** (`.github/workflows/release.yml`) runs on tags matching `v*.*.*`. It checks the tag
  against `version:` in `pubspec.yaml`, signs the split-per-ABI APKs with the keystore from
  repository secrets, and publishes a GitHub Release with checksums.
- **Full release rundown, required secrets, and gotchas: `RELEASE.md`.** Read it before tagging.

## Working rules

- Bump `version:` in `pubspec.yaml` (both `name+build` parts) before tagging; the tag must equal
  `major.minor.patch`.
- Never commit `android/key.properties`, `*.jks`, or `*.apk` — they are gitignored for a reason.
- Run `dart analyze --fatal-infos --fatal-warnings` and `flutter test` before pushing; that is
  exactly what CI enforces.
- Build locally with `./scripts/build-apk.sh --split-per-abi` (see `BUILD.md` for toolchain paths).
- The app is fully offline by design: no network calls, no accounts, no telemetry. Do not add a
  backend without an explicit product decision.
