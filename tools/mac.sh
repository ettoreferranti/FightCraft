#!/bin/sh
# Packs the game as an app for other Macs (Intel and Apple chips): build/mac/FightCraft.zip
# Not notarized by Apple: the first time, whoever gets it has to allow it under
# System Settings > Privacy & Security > Open Anyway.
set -e
cd "$(dirname "$0")/.."
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p build/mac
"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . --export-release Mac build/mac/FightCraft.zip >build/mac/export.log 2>&1 || { tail -20 build/mac/export.log; exit 1; }
ls -lh build/mac/FightCraft.zip
