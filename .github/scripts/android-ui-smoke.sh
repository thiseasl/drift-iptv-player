#!/usr/bin/env bash
set -euo pipefail

timeout 120s adb wait-for-device

booted=""
for attempt in {1..180}; do
  booted="$(timeout 5s adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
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
wait_for_package_manager() {
  local stable_checks=0
  local api_level boot_completed
  for attempt in {1..30}; do
    boot_completed="$(timeout 5s adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
    api_level="$(timeout 5s adb shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r' || true)"
    if [[ "$boot_completed" == "1" && "$api_level" == "35" ]] \
      && timeout 5s adb shell pm path android 2>/dev/null | grep -q '^package:' \
      && timeout 5s adb shell cmd package list packages --user 0 2>/dev/null | grep -q '^package:'; then
      stable_checks=$((stable_checks + 1))
      if (( stable_checks >= 3 )); then
        return 0
      fi
    else
      stable_checks=0
    fi

    echo "Waiting for Android 35 package manager (attempt $attempt/30)..."
    # Hosted emulators can briefly lose ADB while system_server is starting.
    if (( attempt % 10 == 0 )); then
      timeout 10s adb reconnect offline || true
      timeout 120s adb wait-for-device || true
    fi
    sleep 2
  done

  echo "Android 35 package manager did not become responsive after 30 attempts."
  timeout 10s adb shell getprop sys.boot_completed || true
  timeout 10s adb shell service list || true
  return 1
}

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

# Build the test APK before the final readiness check so the package manager
# does not have to initialize while instrumentation installation is underway.
./gradlew --console=plain :app:assembleMobileDebugAndroidTest
wait_for_package_manager

timeout --signal=TERM --kill-after=60s 30m ./gradlew --console=plain --stacktrace connectedMobileDebugAndroidTest
