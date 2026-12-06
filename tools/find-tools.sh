# Sourced by the tools/*.sh scripts (0.8.46): finds the programs they need
# without assuming anyone's personal folders. Order for each tool:
#   1. an environment variable (GODOT_BIN, FFMPEG_BIN, ADB_BIN);
#   2. the program on PATH;
#   3. the studio's tools/bin/path folder, if this repo sits inside the studio.
# Prints the path, or nothing if not found.
_studio_bin() {  # walks up from the repo (also works from a worktree inside the studio)
  local d; d="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  for _ in 1 2 3 4 5 6; do
    d="$(dirname "$d")"
    if [[ -x "$d/tools/bin/path/$1" ]]; then echo "$d/tools/bin/path/$1"; return; fi
  done
}
find_tool() {  # find_tool <ENV_VAR> <name> [other names...]
  local var="$1"; shift
  if [[ -n "${!var:-}" ]]; then echo "${!var}"; return; fi
  for n in "$@"; do command -v "$n" >/dev/null 2>&1 && { command -v "$n"; return; }; done
  _studio_bin "$1"
}
find_godot() { find_tool GODOT_BIN godot godot4; }
need() {  # need <path> <what>: exit with a clear message if a tool is missing
  [[ -n "$1" ]] || { echo "FAIL: $2 not found (see BUILDING.md)"; exit 2; }
}
