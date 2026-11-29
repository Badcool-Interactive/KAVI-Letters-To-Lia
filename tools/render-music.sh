#!/usr/bin/env bash
# Renders KAVI's adaptive rock score (tools/music/rock_score.py: pure numpy
# synthesis, no samples) and encodes it into assets/music/rock (desktop,
# Android) and assets/music/rock_lite (web, portal), then writes
# scripts/score_data.gd and docs/music-analysis.json. Deterministic: the same
# code gives the same music. Needs uv (studio tools/bin/path) with numpy, and
# oggenc (vorbis-tools). About 4 minutes.
#   KAVI_KEEP_WAV=dir  keeps the rendered WAV stems there (for previews).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(cd ../.. && pwd)"
export PATH="$ROOT/tools/bin/path:$PATH"
TMP="${KAVI_KEEP_WAV:-$(mktemp -d /tmp/kavi-music-XXXXXX)}"
[ -z "${KAVI_KEEP_WAV:-}" ] && trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP"
uv run --with numpy python tools/music/rock_score.py "$TMP"
uv run --with numpy python tools/music/build_score.py "$TMP"
du -sh assets/music/rock assets/music/rock_lite
