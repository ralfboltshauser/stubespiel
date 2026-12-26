#!/bin/bash
# From the repository root, run full rounds plus a changing roster on a real 3D scene.
set -eu
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
export LOGS=$(mktemp -d)
echo "Logs in $LOGS"
play() {
  local game=$1 seats=$2 mode=$3 log="$LOGS/$1-$2-$3.log"
  # The dummy renderer cannot release the borrowed village materials.
  # Exercise the party game's built-in headless stage instead.
  local world=--world
  if [ "$game" = spaltpilz ]; then world=; fi
  local args=(-- --no-net $world "--bots=$seats" "--autostart=$game" --quit-after-game)
  if [ "$mode" = reconnect ]; then
    args=(-s ../tests/reconnect.gd -- --no-net $world "--bots=$seats" "--game=$game")
  fi
  if nice -n 12 "$GODOT" --headless --path godot --fixed-fps 30 --quit-after 36000 "${args[@]}" >"$log" 2>&1 &&
     grep -qF "[main] finished $game " "$log" && ! grep -Eq 'SCRIPT ERROR|Parse Error|SHADER ERROR|^ERROR: [^0-9]' "$log"; then
    echo "OK $game $seats $mode"
  else
    echo "FAIL $log"
    return 1
  fi
}
export -f play
if [ "$#" = 0 ]; then
  set -- gratwanderung murmeli samichlaus schneeballschlacht schollenkampf spaltpilz tschutte wackelfloss schlitteln
fi
for game in "$@"; do
  for n in 3 5 10; do echo "$game $n full"; done
  echo "$game 5 reconnect"
done | xargs -n 3 -P 3 bash -c 'play "$@"' _
