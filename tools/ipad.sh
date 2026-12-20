#!/bin/sh
# Builds FightCraft and installs it on the iPad plugged into this Mac.
# Needs: an Apple ID in Xcode, and the iPad trusted with Developer Mode on.
set -e
cd "$(dirname "$0")/.."
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
TEAM=${TEAM:-$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier | sed -nE 's/.*teamID = "?([A-Z0-9]+)"?;.*/\1/p' | head -1)}
[ -n "$TEAM" ] || { echo "No Apple ID found in Xcode (Settings > Accounts)."; exit 1; }
LIST=$(mktemp)
xcrun devicectl list devices --json-output "$LIST" >/dev/null
IPAD=$(python3 -c '
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    h = d.get("hardwareProperties", {})
    if h.get("deviceType") == "iPad" and h.get("reality") != "simulated" and h.get("udid"):
        print(h["udid"]); break' "$LIST")
[ -n "$IPAD" ] || { echo "No iPad found. Plug it in, unlock it and tap Trust."; exit 1; }
rm -rf build/ios && mkdir -p build/ios && touch build/.gdignore
"$GODOT" --headless --path . --export-debug iPad build/ios/FightCraft.ipa >build/export.log 2>&1 || { tail -20 build/export.log; exit 1; }
# Add mouse support to the app Godot generated.
cp tools/ipad_mouse.swift build/ios/FightCraft/dummy.swift
cat >>build/ios/FightCraft/dummy.cpp <<'C'

extern "C" void fightcraft_mouse_start();
__attribute__((constructor)) static void fightcraft_start() { fightcraft_mouse_start(); }
C
xcodebuild -project build/ios/FightCraft.xcodeproj -scheme FightCraft -configuration Debug \
	-destination "id=$IPAD" -derivedDataPath build/ios/dd -allowProvisioningUpdates \
	DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" \
	PROVISIONING_PROFILE_SPECIFIER="" build >build/xcode.log 2>&1 || { grep -E "error:" build/xcode.log | sort -u; exit 1; }
xcrun devicectl device install app --device "$IPAD" build/ios/dd/Build/Products/Debug-iphoneos/FightCraft.app
xcrun devicectl device process launch --device "$IPAD" com.fightcraft.xmas2026 || echo "Installed. Open it on the iPad (you may need to trust your Apple ID first)."
