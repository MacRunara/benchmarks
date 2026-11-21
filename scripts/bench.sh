#!/usr/bin/env bash
# =============================================================================
# bench.sh — reproducible build-timing harness for macOS CI runners.
#
# Usage:
#   scripts/bench.sh <project-key> [cold|incremental|test|all]
#
# Reads projects/<project-key>.env:
#   REPO_URL      git URL of the benchmark subject
#   REF           pinned commit/tag (never a moving branch)
#   KIND          xcode | spm | rn-bundle
#   PROJECT/WORKSPACE, SCHEME, DESTINATION   (KIND=xcode)
#   PREP_CMD      optional one-off prep after checkout (not timed)
#
# Environment (set by the workflow; harmless locally):
#   RUNNER_CLASS  e.g. macrunara-m4 | github-macos-14 | github-xlarge
#   RUN_URL       URL of the producing Actions run (written into the CSV)
#
# Output: appends one row per phase to results/benchmarks.csv.
# =============================================================================
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RESULTS_CSV="$ROOT/results/benchmarks.csv"
WORK_ROOT="${BENCH_WORK_ROOT:-$ROOT/.bench-work}"

PROJECT_KEY="${1:-}"
MODE="${2:-all}"
if [ -z "$PROJECT_KEY" ] || [ ! -f "$ROOT/projects/$PROJECT_KEY.env" ]; then
  echo "usage: bench.sh <project-key> [cold|incremental|test|all]" >&2
  echo "available projects:" >&2
  ls "$ROOT/projects" | sed 's/\.env$//' >&2
  exit 64
fi

# shellcheck disable=SC1090
source "$ROOT/projects/$PROJECT_KEY.env"
: "${REPO_URL:?missing in env file}" "${REF:?missing in env file}" "${KIND:?missing in env file}"
if [ "$REF" = "REPLACE_WITH_PINNED_COMMIT_SHA" ]; then
  echo "ERROR: pin an exact commit in projects/$PROJECT_KEY.env first (REF=...)." >&2
  exit 65
fi

RUNNER_CLASS="${RUNNER_CLASS:-local}"
RUN_URL="${RUN_URL:-local}"
APP_DIR="$WORK_ROOT/$PROJECT_KEY"

now_utc() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }

ensure_csv() {
  mkdir -p "$(dirname "$RESULTS_CSV")"
  if [ ! -f "$RESULTS_CSV" ]; then
    echo "recorded_at_utc,project,runner_class,runner_name,os_version,arch,toolchain,mode,duration_seconds,exit_code,run_url" > "$RESULTS_CSV"
  fi
}

record() { # record <mode> <seconds> <exit_code>
  ensure_csv
  local toolchain
  toolchain="$(xcodebuild -version 2>/dev/null | head -1 | awk '{print $2}')"
  echo "$(now_utc),$PROJECT_KEY,$RUNNER_CLASS,${RUNNER_NAME:-local},$(sw_vers -productVersion 2>/dev/null || uname -s),$(uname -m),${toolchain:-unknown},$1,$2,$3,$RUN_URL" >> "$RESULTS_CSV"
}

time_step() { # time_step <mode> <cmd...> — never aborts the script on failure
  local mode="$1"; shift
  local start end code=0
  echo "=== [$PROJECT_KEY][$RUNNER_CLASS] $mode → $*"
  start=$(date +%s)
  "$@" || code=$?
  end=$(date +%s)
  echo "=== $mode finished in $((end - start))s (exit $code)"
  record "$mode" "$((end - start))" "$code"
  return "$code"
}

checkout_project() {
  mkdir -p "$WORK_ROOT"
  if [ ! -d "$APP_DIR/.git" ]; then
    git clone --quiet "$REPO_URL" "$APP_DIR"
  fi
  git -C "$APP_DIR" fetch --quiet origin "$REF" || git -C "$APP_DIR" fetch --quiet origin
  git -C "$APP_DIR" checkout --quiet "$REF"
  git -C "$APP_DIR" submodule update --init --recursive --quiet || true
  if [ -n "${PREP_CMD:-}" ]; then
    (cd "$APP_DIR" && eval "$PREP_CMD")
  fi
}

# ---- build modes per KIND ---------------------------------------------------

do_cold() {
  case "$KIND" in
    xcode)
      rm -rf "$APP_DIR/build/DerivedData"
      (cd "$APP_DIR" && time_step cold xcodebuild \
        ${WORKSPACE:+-workspace "$WORKSPACE"} ${PROJECT:+-project "$PROJECT"} \
        -scheme "$SCHEME" -destination "$DESTINATION" \
        -derivedDataPath build/DerivedData \
        CODE_SIGNING_ALLOWED=NO build)
      ;;
    spm)
      rm -rf "$APP_DIR/.build"
      time_step cold swift build --package-path "$APP_DIR"
      ;;
    rn-bundle)
      rm -rf "$APP_DIR/node_modules" "$APP_DIR/dist"
      (cd "$APP_DIR" && time_step cold_install yarn install --frozen-lockfile)
      (cd "$APP_DIR" && time_step cold npx react-native bundle --entry-file index.js --platform ios --dev false --bundle-output dist/ios/main.jsbundle --assets-dest dist/ios)
      ;;
    *) echo "unknown KIND=$KIND" >&2; return 66 ;;
  esac
}

do_incremental() {
  case "$KIND" in
    xcode)
      (cd "$APP_DIR" && time_step incremental xcodebuild \
        ${WORKSPACE:+-workspace "$WORKSPACE"} ${PROJECT:+-project "$PROJECT"} \
        -scheme "$SCHEME" -destination "$DESTINATION" \
        -derivedDataPath build/DerivedData \
        CODE_SIGNING_ALLOWED=NO build)
      ;;
    spm)
      (cd "$APP_DIR" && time_step incremental swift build)
      ;;
    rn-bundle)
      (cd "$APP_DIR" && time_step incremental npx react-native bundle --entry-file index.js --platform ios --dev false --bundle-output dist/ios/main.jsbundle --assets-dest dist/ios)
      ;;
  esac
}

do_test() {
  case "$KIND" in
    xcode)
      (cd "$APP_DIR" && time_step test xcodebuild \
        ${WORKSPACE:+-workspace "$WORKSPACE"} ${PROJECT:+-project "$PROJECT"} \
        -scheme "$SCHEME" -destination "$DESTINATION" \
        -derivedDataPath build/DerivedData \
        CODE_SIGNING_ALLOWED=NO test)
      ;;
    spm)
      (cd "$APP_DIR" && time_step test swift test)
      ;;
    rn-bundle)
      (cd "$APP_DIR" && time_step test yarn test --ci)
      ;;
  esac
}

# ---- main -------------------------------------------------------------------

checkout_project
rc=0
case "$MODE" in
  cold)        do_cold || rc=$? ;;
  incremental) do_incremental || rc=$? ;;
  test)        do_test || rc=$? ;;
  all)
    do_cold || rc=$?
    # incremental/test only make sense if the cold build produced a tree
    do_incremental || rc=$?
    do_test || rc=$?
    ;;
  *) echo "unknown mode: $MODE" >&2; exit 64 ;;
esac
exit "$rc"
