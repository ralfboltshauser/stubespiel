#!/bin/sh
set -eu
cd "$(dirname "$0")"
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$engine" ]; then
  echo "Install Godot 4.6 in Applications, or set GODOT to the executable."
  exit 1
fi
if [ ! -f godot/.godot/global_script_class_cache.cfg ]; then
  "$engine" --headless --path godot --import
fi
exec "$engine" --path godot --fullscreen "$@"
