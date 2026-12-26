#!/bin/bash
set -euo pipefail
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.."
run() {
  local log
  log=$(mktemp)
  "$engine" --headless --path godot "$@" 2>&1 | tee "$log"
  if grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR: [^0-9]' "$log"; then
    echo "Godot errors in $log" >&2
    return 1
  fi
  rm "$log"
}
case "${1:-}" in
  import) run --import ;;
  test)
    python3 tests/catalogs.py
    run --fixed-fps 30 -s ../tests/languages.gd -- --no-net --bots=2
    run --fixed-fps 30 -s ../tests/continue.gd -- --no-net --bots=3 --lang=fr
    run --fixed-fps 30 -s ../tests/polish.gd -- --no-net --bots=10 --lang=en
    run -s ../tests/updates.gd -- --no-net
    run -s ../tests/course.gd -- --no-net
    run -s ../tests/skating_demo.gd -- --no-net
    run --fixed-fps 30 -s ../tests/skating.gd -- --no-net --bots=3 --quit-after-game
    ;;
  *) echo 'Choose import or test.' >&2; exit 1 ;;
esac
