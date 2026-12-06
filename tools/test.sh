#!/usr/bin/env bash
# Runs every automated check with an isolated user-data directory (studio rule:
# tests never touch a player's save). Exit code 0 only if ALL of these pass:
#   1. import     - the project imports with no script or resource errors
#   2. suite      - tests/run_tests.gd (logic, saves, missions, music data...)
#   3. music live - the rock score chains its sections on time (~10 s)
#   4. smoke      - the real game boots to a live title screen with no script
#                   errors (it must print its "smoke:" marker; a crash or hang fails)
# Quick runs between small changes: tools/test.sh --only=test_save_recovery,test_missions
# Godot: $GODOT_BIN, else `godot` on PATH, else the studio's tools/bin/path/godot.
set -uo pipefail
cd "$(dirname "$0")/.."

find_godot() {
  if [[ -n "${GODOT_BIN:-}" ]]; then echo "$GODOT_BIN"; return; fi
  for c in godot godot4; do
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return; fi
  done
  for d in ../.. ../../../..; do
    if [[ -x "$d/tools/bin/path/godot" ]]; then (cd "$d" && echo "$PWD/tools/bin/path/godot"); return; fi
  done
  echo ""
}
GODOT="$(find_godot)"
if [[ -z "$GODOT" ]]; then
  echo "FAIL: Godot 4.7.2 not found. Set GODOT_BIN or put godot on PATH (see BUILDING.md)."; exit 2
fi
ONLY=""
for a in "$@"; do [[ "$a" == --only=* ]] && ONLY="$a"; done

ISO="$(mktemp -d /tmp/kavi-test-XXXXXX)"
trap 'rm -rf "$ISO"' EXIT
export XDG_DATA_HOME="$ISO" KAVI_TEST_ISOLATED="$ISO"
# Godot's error lines that mean the project itself is broken
BAD='SCRIPT ERROR|Parse Error|Failed to load script|Failed loading resource|Cannot open file|Invalid call|Invalid access'
rc=0

# 1. import
IMP="$("$GODOT" --headless --path . --import 2>&1)"; irc=$?
if [[ $irc -ne 0 ]] || grep -Eq "$BAD" <<< "$IMP"; then
  echo "IMPORT FAIL (exit $irc):"; grep -E -A2 "$BAD" <<< "$IMP" | head -20; rc=1
else
  echo "import: clean"
fi

# 2. suite
SUITE="$("$GODOT" --headless --path . --script res://tests/run_tests.gd ${ONLY:+-- $ONLY} 2>&1)"; src=$?
grep -E "^FAIL|checks:" <<< "$SUITE"
if [[ $src -ne 0 ]] || grep -Eq "$BAD" <<< "$SUITE" || ! grep -q "checks:" <<< "$SUITE"; then
  echo "SUITE FAIL (exit $src)"; grep -E -A2 "$BAD" <<< "$SUITE" | head -20; rc=1
fi
if [[ -n "$ONLY" ]]; then exit $rc; fi

# 3. live music check
LIVE="$("$GODOT" --headless --path . --script res://tests/score_live.gd 2>&1)"; lrc=$?
grep "score live\|\[music\]" <<< "$LIVE"
if [[ $lrc -ne 0 ]] || ! grep -q "score live: OK" <<< "$LIVE" || grep -Eq "$BAD" <<< "$LIVE"; then
  echo "MUSIC LIVE FAIL (exit $lrc)"; rc=1
fi

# 4. smoke: boot the real game (--quit-after is only a safety net against hangs)
SMOKE="$(timeout 180 "$GODOT" --headless --path . --quit-after 20000 -- --smoke 2>&1)"; mrc=$?
if [[ $mrc -ne 0 ]] || grep -Eq "$BAD" <<< "$SMOKE" || ! grep -q "smoke: title screen live" <<< "$SMOKE"; then
  echo "SMOKE FAIL (exit $mrc): the game did not boot cleanly to the title screen:"
  grep -E -A2 "$BAD" <<< "$SMOKE" | head -20; tail -5 <<< "$SMOKE"; rc=1
else
  grep "smoke: title screen live" <<< "$SMOKE"
fi

[[ $rc -eq 0 ]] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $rc
