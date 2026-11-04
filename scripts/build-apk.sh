#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

export JAVA_HOME="${JAVA_HOME:-$HOME/tools/jdk}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/android-sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/fluttersdk-config}"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$HOME/tools/flutter/bin:$PATH"

flutter pub get
flutter build apk --release "$@"
echo "APK: $(pwd)/build/app/outputs/flutter-apk/app-release.apk"
