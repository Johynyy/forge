#!/bin/bash
# Übersetzt die alte und die neue App-Logik fürs iPhone im Simulator und prüft die Umstellung.
# Aufruf: Tests/run.sh <Simulator-UDID> <Commit der alten Version>
set -euo pipefail
UDID=$1; OLD=$2
ROOT=$(cd "$(dirname "$0")/.." && pwd); OUT=$(mktemp -d)
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
build() { # Quellordner, Testdatei, Ziel
  mkdir -p "$OUT/$3"; cp "$2" "$OUT/$3/main.swift"
  local files; files=$(find "$1/Forge" "$1/Shared" "$1/LiveActivityShared" -name '*.swift' ! -name ForgeApp.swift)
  xcrun swiftc -swift-version 5 -Onone -sdk "$SDK" -target "$(uname -m)-apple-ios17.0-simulator" \
    -module-name ForgeTest -o "$OUT/$3/test" "$OUT/$3/main.swift" $files 2>&1 | grep -E "error:" || true
  test -x "$OUT/$3/test"
  cp "$1/Shared/Exercises.txt" "$OUT/$3/" 2>/dev/null || cp "$(find "$1" -name Exercises.txt | head -1)" "$OUT/$3/"
}
git -C "$ROOT" worktree add -f "$OUT/alt-src" "$OLD" >/dev/null
build "$OUT/alt-src" "$ROOT/Tests/altdaten.swift" alt
build "$ROOT" "$ROOT/Tests/pruefen.swift" neu
xcrun simctl spawn "$UDID" "$OUT/alt/test"
xcrun simctl spawn "$UDID" "$OUT/neu/test"
