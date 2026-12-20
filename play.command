#!/bin/sh
# Double-click on a Mac to play.
cd "$(dirname "$0")" || exit 1
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
[ -d .godot ] || "$GODOT" --headless --path . --import
exec "$GODOT" --path .
