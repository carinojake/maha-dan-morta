#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:${PATH}"

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="${PROJECT_DIR}/.godot/qa_logs"
mkdir -p "${LOG_DIR}"

# 1. Locate Godot binary
GODOT_CMD="${GODOT_BIN:-}"
if [[ -z "${GODOT_CMD}" ]]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_CMD="godot"
  elif command -v godot4 >/dev/null 2>&1; then
    GODOT_CMD="godot4"
  else
    for candidate in /Applications/Godot*.app/Contents/MacOS/Godot*; do
      if [[ -x "${candidate}" ]]; then
        GODOT_CMD="${candidate}"
        break
      fi
    done
  fi
fi

if [[ -z "${GODOT_CMD}" ]]; then
  echo "ERROR: Godot binary not found. Set GODOT_BIN or add 'godot' to PATH." >&2
  exit 2
fi

echo "Using Godot: ${GODOT_CMD}"
echo "Project dir: ${PROJECT_DIR}"

# 2. Import project so class_name and resources are cached
echo "==> Importing project..."
"${GODOT_CMD}" --headless --path "${PROJECT_DIR}" --import > "${LOG_DIR}/import.log" 2>&1 || {
  cat "${LOG_DIR}/import.log"
  echo "FAIL: Project import failed." >&2
  exit 1
}

# 3. Run all res://tests/test_*.gd headless tests
TESTS=(
  "res://tests/test_dark_jade_e2e.gd"
  "res://tests/test_100_floors_e2e.gd"
  "res://tests/test_7heroes_costumes_e2e.gd"
  "res://tests/test_ch3_and_meta_e2e.gd"
  "res://tests/test_q_ch09_sunless_gate.gd"
)

FAILED=0
PASSED=0

for test_script in "${TESTS[@]}"; do
  name="$(basename "${test_script}" .gd)"
  log_file="${LOG_DIR}/${name}.log"
  echo "==> Running ${test_script}..."

  set +e
  if command -v timeout >/dev/null 2>&1; then
    timeout 60 "${GODOT_CMD}" --headless --path "${PROJECT_DIR}" --script "${test_script}" > "${log_file}" 2>&1
    rc=$?
  else
    "${GODOT_CMD}" --headless --path "${PROJECT_DIR}" --script "${test_script}" > "${log_file}" 2>&1
    rc=$?
  fi
  set -e

  if [[ ${rc} -ne 0 ]]; then
    echo "FAIL [${name}]: exited with status ${rc}"
    cat "${log_file}"
    FAILED=$((FAILED + 1))
    continue
  fi

  if grep -nE "SCRIPT ERROR|^ERROR:" "${log_file}" >/dev/null 2>&1; then
    echo "FAIL [${name}]: runtime errors found in log:"
    grep -nE "SCRIPT ERROR|^ERROR:" "${log_file}"
    FAILED=$((FAILED + 1))
    continue
  fi

  echo "PASS [${name}]"
  PASSED=$((PASSED + 1))
done

echo "========================================"
echo "QA Summary: ${PASSED} passed, ${FAILED} failed"
if [[ ${FAILED} -gt 0 ]]; then
  exit 1
fi
