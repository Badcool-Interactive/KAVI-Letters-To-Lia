#!/usr/bin/env python3
"""Collect the English text the player can see (0.8.46 languages).

Writes tools/i18n/en.tsv: one line per text, `text<TAB>file:line`. The text
is the literal exactly as written in the GDScript source (escapes such as \\n
stay escaped), because that is the key the game looks up.

Heuristic: a string literal with at least two letters that reads like words
(a space, or a capital letter first), outside debug prints, paths, command-
line flags and dictionary keys. SKIP removes the few that slip through.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "scripts"
OUT = Path(__file__).resolve().parent / "en.tsv"

# whole files that never show text to players (or aren't on yet)
SKIP_FILES = {"i18n.gd", "i18n_data.gd", "painter.gd", "score_data.gd", "save.gd", "synth.gd", "portal_sdk.gd"}
SKIP_DIRS = {"story"}
LINE_SKIP = re.compile(r'\b(print|printerr|prints|push_warning|push_error|assert|print_rich)\(|get_cmdline|font_names')
# a literal right after one of these calls is code, not text
ARG_SKIP = re.compile(r'(has_feature|begins_with|ends_with|load|preload|get_meta|set_meta|has_meta|is_action_pressed|is_action_just_pressed|is_action|get_node|find_child|has_method|call|connect|emit_signal)\(\s*$')
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
IDENT = re.compile(r'^[a-z0-9_./:-]+$')

SKIP = {
    "KAVI", "BADCOOL", "BADCOOL INTERACTIVE", "Swap ", "LETTERS TO LIA", "VOLT-RUN", "OG",
}
# single lowercase words that are shown (stat labels)
INCLUDE = {"distance"}


def candidates(path: Path):
    rel = path.relative_to(ROOT)
    for no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        code = line.strip()
        if code.startswith("#") or code.startswith("##"):
            continue
        if LINE_SKIP.search(line):
            continue
        for m in LIT.finditer(line):
            s = m.group(1)
            if ARG_SKIP.search(line[:m.start()]) or s.startswith("--"):
                continue
            after = line[m.end():m.end() + 2]
            if after.startswith(":") and not after.startswith(": "):
                pass
            if after.lstrip().startswith(":") and line[m.end():].lstrip().startswith(":"):
                # a dictionary key ("pose": ...) or a match label
                continue
            if sum(ch.isalpha() for ch in s) < 2:
                continue
            # glyph lists (warm-up letters), not sentences
            if not any("a" <= ch.lower() <= "z" for ch in s) or (len(s) > 40 and " " not in s.strip()):
                continue
            if IDENT.match(s) and s not in INCLUDE:
                continue
            if s.startswith(("res://", "user://", "http", "#")) or re.search(r'\.(png|ogg|wav|json|gd|tscn|tres|ttf|svg|jpg|txt|cfg)$', s):
                continue
            if not (" " in s or s[0].isupper() or s[0] in "¡¿«\"'" or s in INCLUDE):
                continue
            if s in SKIP:
                continue
            # code-like constants (KEY_NAME)
            if "_" in s and re.match(r'^[A-Z0-9_]+$', s):
                continue
            yield s, f"{rel}:{no}"


def main() -> int:
    seen = {}
    for p in sorted(SCRIPTS.rglob("*.gd")):
        if p.name in SKIP_FILES or any(d in p.parts for d in SKIP_DIRS):
            continue
        for s, where in candidates(p):
            seen.setdefault(s, where)
    with OUT.open("w", encoding="utf-8") as f:
        for s, where in seen.items():
            f.write(f"{s}\t{where}\n")
    print(f"{len(seen)} texts -> {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
