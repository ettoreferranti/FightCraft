#!/bin/sh
# Packs the game as an app for other Macs: build/mac/FightCraft.zip (macOS 13 or newer)
# and build/mac/FightCraft-Intel.zip (Intel Macs from macOS 11).
# Not notarized by Apple: the first time, whoever gets it has to allow it under
# System Settings > Privacy & Security > Open Anyway.
set -e
cd "$(dirname "$0")/.."
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p build/mac
"$GODOT" --headless --path . --import >/dev/null 2>&1
pack() {
	"$GODOT" --headless --path . --export-release "$1" "build/mac/$2.zip" >"build/mac/$2.log" 2>&1 || { tail -20 "build/mac/$2.log"; exit 1; }
}
pack "Mac" FightCraft
pack "Mac Intel" FightCraft-Intel
ls -lh build/mac/*.zip
