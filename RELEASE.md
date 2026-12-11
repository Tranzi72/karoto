# Release process — Karoto

Two GitHub Actions workflows live in `.github/workflows/`:

| Workflow | Trigger | What it does |
| --- | --- | --- |
| `ci.yml` | push to `main`, PR to `main`, manual | `dart analyze` → `flutter test --coverage` → debug APK build; uploads coverage + debug APK as artifacts |
| `release.yml` | tag `v*.*.*`, manual | verifies tag vs `pubspec.yaml`, restores the signing keystore, builds split-per-ABI release APKs, publishes a GitHub Release with the APKs and `SHA256SUMS.txt` |

## Cutting a release

1. Bump the version in `pubspec.yaml` — `version: 0.1.10+11` is `versionName+versionCode`.
   Increment `versionCode` for every upload, even a re-tag of the same name.
2. Commit and push to `main`; wait for `CI` to go green.
3. Tag with the exact same `major.minor.patch` as `pubspec.yaml` (the `+build` suffix is ignored):

   ```bash
   git tag v0.1.10
   git push origin v0.1.10
   ```

4. `Release` runs. If the tag and `pubspec.yaml` disagree, the job fails before building — fix the
   version or retag rather than editing the workflow.
5. The release page gets `karoto-<version>-arm64-v8a.apk`, `-armeabi-v7a.apk`, `-x86_64.apk`, and
   `SHA256SUMS.txt`. Users on modern phones want the `arm64-v8a` build.

To rehearse without publishing, run `Release` manually from the Actions tab with `dry_run: true`
(default). It builds and verifies the APKs and uploads them as a workflow artifact only.

## Required repository secrets

`release.yml` fails fast with a list of what is missing. Add these under
**Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 android/keystore/karoto-release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | `storePassword` from `android/key.properties` |
| `ANDROID_KEY_ALIAS` | `keyAlias` from `android/key.properties` (currently `karoto`) |
| `ANDROID_KEY_PASSWORD` | `keyPassword` from `android/key.properties` |

The keystore and `key.properties` are gitignored on purpose. Keep an offline backup: losing the
key means you can never update an already-published app (RuStore, Play, or sideloaded installs)
under the same identity.

### Current signing identity

| | |
| --- | --- |
| Keystore | `android/keystore/karoto-release.jks`, alias `karoto`, RSA 4096, SHA384withRSA |
| SHA-256 | `52:83:AC:72:92:7B:2E:A2:40:79:B9:3E:9E:31:5B:D6:3B:23:63:D2:CD:0A:DC:65:C9:FA:08:9B:FD:1A:A0:61` |
| Created | 2026-12-11 |
| Superseded | `86:D0:63:8D:…:67` (2026-11-10, used for 0.1.0–0.1.14) |

**Key rotation (2026-12-11).** The key was rotated, so builds from 0.1.15 onward cannot update an
install signed with the old key. Android rejects the install with `INSTALL_FAILED_UPDATE_INCOMPATIBLE`
until the old app is uninstalled. The previous keystore is archived offline as
`karoto-keystore-backup-20261211T154705Z`; keep it if you ever need to ship one more build to the
old-key install base.

After rotating, the four repository secrets below must be replaced with values from the new
keystore, or `release.yml` will sign releases with the retired key:

```bash
base64 -w0 android/keystore/karoto-release.jks   # -> ANDROID_KEYSTORE_BASE64
grep '^storePassword=' android/key.properties     # -> ANDROID_KEYSTORE_PASSWORD
grep '^keyPassword='   android/key.properties     # -> ANDROID_KEY_PASSWORD
# ANDROID_KEY_ALIAS stays `karoto`
```

## Notes and gotchas

- `ci.yml` builds a **debug** APK only. It needs no secrets, so it works on forks and PRs from
  anyone. Signed artifacts come exclusively from `release.yml`.
- The build pins Flutter `3.47.9` via `env.FLUTTER_VERSION` in both workflows. Bump it in both
  files together, or CI and releases will drift.
- `--split-per-ABI` adds `1000 * ABI_VERSION` to the version code automatically. Do not set a
  manual `versionCode` unless you also pass `-P force-version-code-ignoring-abi=true`.
- Release notes are generated from commits since the previous tag (`generate_release_notes: true`).
  Write commit subjects accordingly — `feat:`, `fix:`, `docs:` prefixes already in use read well.
- The `v[0-9]+.[0-9]+.[0-9]+` tag pattern is a glob, not a regex. `v1.2.3-rc1` will **not** match;
  add a pattern line if you want pre-releases.
- Workflows are plain GitHub Actions YAML with no third-party services beyond `subosito/flutter-action`
  and `softprops/action-gh-release`, so they also run unchanged under `ndh` (notdownhub).

## Running the same workflows locally

[notdownhub](https://github.com/davidtai/notdownhub) runs unmodified Actions YAML on your own
machine:

```bash
npx notdownhub run -W .github/workflows/ci.yml
```

Useful for checking a workflow edit before pushing. The release workflow needs the four secrets
above; pass them with `-s ANDROID_KEYSTORE_BASE64=...` etc., or expect it to stop at the
"Restore signing keystore" step.
