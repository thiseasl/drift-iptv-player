#!/usr/bin/env bash
set -euo pipefail

adb wait-for-device

booted=0
for attempt in {1..12}; do
  booted="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
  if [[ "$booted" == "1" ]]; then
    break
  fi
  sleep 5
done

if [[ "$booted" != "1" ]]; then
  echo "Android emulator did not finish booting."
  exit 1
fi

for setting in package_verifier_enable verifier_verify_adb_installs package_verifier_user_consent; do
  value=0
  if [[ "$setting" == "package_verifier_user_consent" ]]; then
    value=-1
  fi

  configured=false
  for attempt in {1..8}; do
    if adb shell settings put global "$setting" "$value"; then
      configured=true
      break
    fi
    sleep 3
  done

  if [[ "$configured" != "true" ]]; then
    echo "Could not configure Android setting: $setting"
    exit 1
  fi
done

./gradlew connectedMobileDebugAndroidTest
