#!/usr/bin/env bash
# The owner's developer build: the release game plus the dev tools (Maintenance
# Lab, Story Lab, free Garage) and a "DEVELOPER BUILD" line on the title.
# It carries the "kavi_dev" export feature (preset "Linux-Dev"); release
# presets never do (see scripts/dev.gd and docs/RELEASE_CHECKLIST.md).
# It uses the same save as the release game. Never upload this build.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/find-tools.sh
GODOT="$(find_godot)"; need "$GODOT" "Godot 4.7.2"
mkdir -p build/linux-dev
"$GODOT" --headless --path . --export-release "Linux-Dev" "$PWD/build/linux-dev/Kavi-dev.x86_64" 2>&1 | grep -iE "error" || true
ls -la build/linux-dev/Kavi-dev.x86_64
echo "Run: \"$PWD/build/linux-dev/Kavi-dev.x86_64\""
