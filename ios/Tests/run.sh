#!/bin/bash
# Compiles and runs every check in this folder against the app's real source.
#   ios/Tests/run.sh            all checks except the Live Activity one, on the Mac
#   ios/Tests/run.sh UDID       the Live Activity check, in that simulator
# A new *Check.swift file is picked up by itself; it is built with Models.swift.
set -euo pipefail
cd "$(dirname "$0")/../.."
app=ios/WorkoutPlanner
export app out
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

if [ $# -gt 0 ]; then
  # ActivityKit exists only on iOS. Build first: a running simulator slows the Mac.
  xcrun --sdk iphonesimulator swiftc -swift-version 5 -target "$(uname -m)-apple-ios17.0-simulator" \
    ios/Shared/WorkoutLiveActivityAttributes.swift ios/Tests/LiveActivityPauseCheck.swift -o "$out/live"
  xcrun simctl bootstatus "$1" -b
  xcrun simctl spawn "$1" "$out/live"
  exit
fi

run_check() {
  local file=$1 name sources args=()
  name=$(basename "$file" .swift)
  sources=("$app/Support/Models.swift")
  case "$name" in
    AccountOfflineSyncCheck) sources+=("$app/Services/WorkoutAPI.swift" "$app/Services/WorkoutStore.swift") ;;
    DuplicateRoutineCheck) args=(test-fixtures/duplicate-routine.json) ;;
  esac
  if xcrun --sdk macosx swiftc -swift-version 5 "${sources[@]}" "$file" -o "$out/$name" >"$out/$name.log" 2>&1 &&
     "$out/$name" ${args[@]+"${args[@]}"} >>"$out/$name.log" 2>&1; then
    echo "ok      $name"
  else
    echo "FAILED  $name"
    grep -v 'warning:' "$out/$name.log" | tail -40
    return 1
  fi
}
export -f run_check

ls ios/Tests/*Check.swift | grep -v LiveActivityPauseCheck |
  xargs -P 3 -I{} bash -c 'set -euo pipefail; run_check "$1"' _ {}
