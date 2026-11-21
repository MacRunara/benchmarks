#!/usr/bin/env bash
# capture-env.sh — hardware + toolchain fingerprint of the current machine.
# Usage: scripts/capture-env.sh results/env/<runner-class>.txt
set -uo pipefail

OUT="${1:?usage: capture-env.sh <output-file>}"
mkdir -p "$(dirname "$OUT")"

{
  echo "# Environment capture — $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "RUNNER_CLASS=${RUNNER_CLASS:-unknown}"
  echo "RUNNER_NAME=${RUNNER_NAME:-unknown}"
  echo "RUNNER_OS=${RUNNER_OS:-unknown} RUNNER_ARCH=${RUNNER_ARCH:-unknown}"
  echo
  echo "## uname"; uname -a
  echo; echo "## sw_vers"; sw_vers 2>/dev/null || true
  echo; echo "## hardware"
  sysctl -n machdep.cpu.brand_string 2>/dev/null || true
  echo "ncpu:    $(sysctl -n hw.ncpu 2>/dev/null || echo '?')"
  echo "memsize: $(sysctl -n hw.memsize 2>/dev/null || echo '?')"
  echo "model:   $(sysctl -n hw.model 2>/dev/null || echo '?')"
  echo; echo "## xcode"
  xcode-select -p 2>/dev/null || true
  xcodebuild -version 2>/dev/null || true
  echo; echo "## swift"; xcrun swift --version 2>/dev/null || true
  echo; echo "## node / yarn"
  node --version 2>/dev/null || echo "node: not installed"
  yarn --version 2>/dev/null || echo "yarn: not installed"
  echo; echo "## ruby"; ruby --version 2>/dev/null || echo "ruby: not installed"
  echo; echo "## disk"; df -h / 2>/dev/null || true
} > "$OUT"

echo "wrote $OUT"
