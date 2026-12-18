#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [ -z "$sdk" ] || [ ! -d "$sdk/build-tools" ]; then
  for candidate in "$HOME/android-sdk" /home/user/android-sdk /opt/android-sdk "$HOME/Android/Sdk"; do
    if [ -d "$candidate/build-tools" ]; then
      sdk="$candidate"
      break
    fi
  done
fi
aapt="$( { find "${sdk:-/nonexistent}/build-tools" -name aapt -type f 2>/dev/null || true; } | sort | tail -n 1)"
if [ -z "$aapt" ]; then
  echo "aapt not found under $sdk/build-tools"
  exit 2
fi

apk="${1:-build/app/outputs/flutter-apk/app-release.apk}"
perms="$("$aapt" dump permissions "$apk")"

if grep -q "android.permission.INTERNET" <<<"$perms"; then
  echo "INTERNET requested"
  exit 1
fi
if grep -q "ACCESS_NETWORK_STATE" <<<"$perms"; then
  echo "ACCESS_NETWORK_STATE requested"
  exit 1
fi
if ! grep -q "READ_CONTACTS" <<<"$perms"; then
  echo "READ_CONTACTS missing"
  exit 1
fi
if ! grep -q "READ_CALL_LOG" <<<"$perms"; then
  echo "READ_CALL_LOG missing"
  exit 1
fi
if [ -f android/app/src/main/AndroidManifest.xml ] && grep -q "android.permission.INTERNET" android/app/src/main/AndroidManifest.xml; then
  echo "main manifest requests INTERNET"
  exit 1
fi

echo "permissions ok"
