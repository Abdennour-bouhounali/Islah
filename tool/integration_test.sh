#!/usr/bin/env bash
# Runs integration_test/full_cycle_test.dart on an Android emulator against the
# Firebase emulators (real firestore.rules). The Firebase emulators must already
# be running:  firebase emulators:start --only auth,firestore --project demo-islah
#
#   tool/integration_test.sh [device-id]     # default: first emulator-* in `adb devices`
#
# Wipes the emulator data and seeds the first admin before the run.
set -euo pipefail
cd "$(dirname "$0")/.."

# The SDK's adb (the one flutter uses): a different adb on PATH restarts the
# adb server with another version and the device disappears mid-run.
SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}
ADB="$SDK/platform-tools/adb"
[[ -x "$ADB" ]] || ADB=adb
DEVICE=${1:-$("$ADB" devices | awk '/^emulator-[0-9]+\tdevice/{print $1; exit}')}
[[ -n "$DEVICE" ]] || { echo "no Android emulator attached" >&2; exit 1; }

export ADMIN_USERNAME=${ADMIN_USERNAME:-hamouda}
export ADMIN_PASSWORD=${ADMIN_PASSWORD:-hamouda-123}
tool/seed_emulator.sh --reset >/dev/null

exec flutter test integration_test/full_cycle_test.dart -d "$DEVICE" \
  --dart-define=USE_EMULATOR=true \
  --dart-define=ADMIN_USERNAME="$ADMIN_USERNAME" \
  --dart-define=ADMIN_PASSWORD="$ADMIN_PASSWORD"
