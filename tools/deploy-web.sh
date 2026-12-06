#!/usr/bin/env bash
# Builds the Web export and publishes it to GitHub Pages (gh-pages branch).
# Live at https://badcool-interactive.github.io/KAVI-Letters-To-Lia/
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/find-tools.sh
GODOT="$(find_godot)"; need "$GODOT" "Godot 4.7.2"
mkdir -p build/web
# On the studio machine the export templates live in the studio sandbox config.
S="$(cd ../.. && pwd)/sandbox/godot-userdata"
if [[ -d "$S/android-export-config" ]]; then
  export XDG_DATA_HOME="$S/android-export" XDG_CONFIG_HOME="$S/android-export-config"
fi
"$GODOT" --headless --path . --export-release "Web" "$PWD/build/web/index.html"
D="$(mktemp -d)"; trap 'rm -rf "$D"' EXIT
cp -r build/web/. "$D/"
touch "$D/.nojekyll"
python3 tools/prepare-pages.py "$D" project.godot
# Page title and link previews say KAVI.
URL="https://badcool-interactive.github.io/KAVI-Letters-To-Lia/"
sed -i "s|<title>[^<]*</title>|<title>KAVI: Letters to Lia</title><meta name=\"description\" content=\"A cozy 2D runner: Kavi, a little courier robot, carries letters across Europe to his friend Lia. Play free in your browser.\"><meta property=\"og:title\" content=\"KAVI: Letters to Lia\"><meta property=\"og:description\" content=\"A cozy 2D runner. Play free in your browser.\"><meta property=\"og:image\" content=\"${URL}index.png\"><meta property=\"og:url\" content=\"${URL}\">|" "$D/index.html"
cd "$D" && git init -q -b gh-pages && git add -A && git commit -qm "Web build $(date -u +%F)"
git push -q -f https://github.com/Badcool-Interactive/KAVI-Letters-To-Lia.git gh-pages
echo "Deployed: https://badcool-interactive.github.io/KAVI-Letters-To-Lia/"
