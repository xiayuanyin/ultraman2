#!/bin/sh
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
godot_bin=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
if [ ! -d "$project_dir/.godot/imported" ]; then
  "$godot_bin" --path "$project_dir" --headless --editor --import
fi
exec "$godot_bin" --path "$project_dir" "$@"
