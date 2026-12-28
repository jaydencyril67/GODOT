#!/usr/bin/env bash
set -euo pipefail

TEST_NAME="${TEST_NAME:?TEST_NAME is required}"
TEST_SCRIPT="${TEST_SCRIPT:?TEST_SCRIPT is required}"
PASS_MARKER="${PASS_MARKER:?PASS_MARKER is required}"
TEST_LOG="${TEST_LOG:-godot-smoke-test.log}"

echo "SMOKE TEST: $TEST_NAME"
godot --version

adb start-server
adb devices
echo "ADB daemon is running and accepting connections on 127.0.0.1:5037."

bash scripts/ci/prepare_boot_splash.sh

BACKUP="$RUNNER_TEMP/project.godot.before-smoke-import"
IMPORT_LOG="godot-smoke-import.log"
cp project.godot "$BACKUP"
restore_project() {
  if [ -f "$BACKUP" ]; then
    cp "$BACKUP" project.godot
    rm -f "$BACKUP"
  fi
}
trap restore_project EXIT
sed -i '/^theme\/custom=/d' project.godot

set +e
timeout --signal=TERM --kill-after=3s 180s godot --headless --editor --path . --import --quit 2>&1 | tee "$IMPORT_LOG"
import_status=${PIPESTATUS[0]}
set -e

if [ "$import_status" -ne 0 ]; then
  echo "::error::Godot import failed or timed out (exit code $import_status). The smoke test will not run."
  exit "$import_status"
fi
if grep -Eiq '(^|[[:space:]])(ERROR:|SCRIPT ERROR:|Parse Error:|Failed to load|Failed loading|Error importing|cannot connect to daemon at tcp:5037|Connection refused)' "$IMPORT_LOG"; then
  echo "::error::Godot emitted an import/ADB error. The smoke test will not run."
  exit 1
fi
restore_project
trap - EXIT
echo "IMPORT PASSED: no Godot or ADB errors detected."

adb start-server >/dev/null
adb devices >/dev/null
LOG="$RUNNER_TEMP/$TEST_LOG"
GODOT_TEST_ARGS=(--headless)
if [ "$TEST_SCRIPT" = "scripts/tests/company_campus_smoke.gd" ]; then
  GODOT_TEST_ARGS+=(--verbose)
fi

set +e
timeout --signal=TERM --kill-after=3s 180s godot "${GODOT_TEST_ARGS[@]}" --path . --script "$TEST_SCRIPT" 2>&1 | tee "$LOG"
test_status=${PIPESTATUS[0]}
set -e

if [ "$test_status" -ne 0 ]; then
  echo "::error::Smoke test failed or timed out (exit code $test_status): $TEST_SCRIPT"
  exit "$test_status"
fi
if grep -Eiq '(^|[[:space:]])(ERROR:|SCRIPT ERROR:|Parse Error:|Failed to load|Failed loading|cannot connect to daemon at tcp:5037|Connection refused)|SMOKE_TEST:.*(FAIL|ERROR)' "$LOG"; then
  echo "::error::Godot emitted an error during $TEST_SCRIPT. Failing this job."
  exit 1
fi
if ! grep -Fq "$PASS_MARKER" "$LOG"; then
  echo "::error::Required PASS marker was not printed by $TEST_SCRIPT."
  exit 1
fi
echo "SMOKE TEST PASSED: $TEST_SCRIPT"
