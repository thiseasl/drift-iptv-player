#!/usr/bin/env bash
set -euo pipefail

adb wait-for-device

booted=""
for attempt in {1..180}; do
  booted="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
  if [[ "$booted" == "1" ]]; then
    break
  fi
  sleep 5
done

if [[ "$booted" != "1" ]]; then
  echo "Android emulator did not finish booting within 15 minutes."
  exit 1
fi

# sys.boot_completed can become 1 before system_server has finished
# publishing all services. Do not mutate global package-verifier settings:
# those writes are unnecessary for instrumentation installs and have caused
# transient settings/package service failures on CI emulators.
package_manager_ready=false
for attempt in {1..60}; do
  if adb shell pm path android 2>/dev/null | grep -q '^package:'; then
    package_manager_ready=true
    break
  fi
  echo "Waiting for Android package manager (attempt $attempt/60)..."
  # Hosted emulators can briefly lose ADB while system_server is starting.
  if (( attempt % 10 == 0 )); then
    adb reconnect offline || true
    adb wait-for-device || true
  fi
  sleep 2
done

if [[ "$package_manager_ready" != "true" ]]; then
  echo "Android package manager did not become responsive after boot."
  adb shell getprop sys.boot_completed || true
  adb shell service list || true
  exit 1
fi

# Bound instrumentation and retain emulator diagnostics when it fails or times out.
on_failure() {
  status=$?
  if [[ "$status" -ne 0 ]]; then
    echo "Android instrumentation smoke tests failed (exit $status). Recent emulator log:"
    timeout 15s adb logcat -d -t 500 || true
    timeout 15s adb shell dumpsys activity activities || true
  fi
  exit "$status"
}
trap on_failure ERR

timeout --signal=TERM --kill-after=60s 30m ./gradlew --console=plain --stacktrace connectedMobileDebugAndroidTest
