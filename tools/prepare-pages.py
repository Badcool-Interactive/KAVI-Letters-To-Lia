#!/usr/bin/env python3
"""Prepare the hosted Godot export and its KAVI loading screen."""

import json
from pathlib import Path
import re
import shutil
import sys


LOADING_STYLE = """
<style>
#status {
    background: radial-gradient(ellipse at 50% 30%, #26384b 0%, #131c2a 52%, #0c111a 100%);
    color: #fff3da;
    font-family: system-ui, sans-serif;
}
.kavi-loading {
    display: none;
    order: -1;
    text-align: center;
    padding: 1rem;
}
#status-progress[style*="block"] + .kavi-loading {
    display: block;
}
.kavi-loading h1 {
    margin: 0;
    padding-left: .14em;
    font-size: clamp(2.75rem, 11vw, 6.5rem);
    letter-spacing: .14em;
    line-height: 1;
}
.kavi-loading .kavi-subtitle {
    margin: .55rem 0 2.5rem;
    font-size: clamp(.78rem, 2.5vw, 1.15rem);
    font-weight: 650;
    letter-spacing: .27em;
    text-transform: uppercase;
}
.kavi-loading .kavi-loading-label {
    margin: 0;
    color: #e5cda8;
    font-size: .875rem;
}
#status-progress {
    position: static;
    width: min(74vw, 23rem);
    max-width: none;
    height: 6px;
    margin: 0;
    background: #394251;
    accent-color: #efb668;
}
#status-progress::-webkit-progress-bar { background: #394251; }
#status-progress::-webkit-progress-value {
    background: linear-gradient(90deg, #c9804b, #ffdb9c);
}
#status-progress::-moz-progress-bar {
    background: linear-gradient(90deg, #c9804b, #ffdb9c);
}
#status-progress:indeterminate {
    background: linear-gradient(90deg, #394251 25%, #c9804b 50%, #394251 75%);
}
#status-progress:indeterminate::-webkit-progress-bar { background: transparent; }
@media (max-height: 360px) {
    .kavi-loading .kavi-subtitle { margin-bottom: .95rem; }
}
</style>
"""

LOADING_MARKUP = """
<progress id="status-progress" aria-label="Game download progress"></progress>
<div class="kavi-loading">
    <h1>KAVI</h1>
    <p class="kavi-subtitle">Letters to Lia</p>
    <p class="kavi-loading-label">Loading the game…</p>
</div>
""".strip()


def add_loading_screen(page):
    head_end = "</head>"
    progress = '<progress id="status-progress"></progress>'
    if page.count(head_end) != 1 or page.count(progress) != 1:
        raise SystemExit("Could not find the Godot loading screen in the Web export")
    return page.replace(head_end, LOADING_STYLE.lstrip() + head_end).replace(progress, LOADING_MARKUP)


export = Path(sys.argv[1])
project = Path(sys.argv[2])
# 0.8.44.2: a fourth number is a quiet build; the site's version.json only
# carries the first three, so web players are told about real updates only.
version = re.search(r'^config/version="([0-9]+\.[0-9]+\.[0-9]+)((?:\.[0-9]+)?)"$', project.read_text(), re.M)
if version is None:
    raise SystemExit("Could not find the KAVI version in project.godot")

html = export / "index.html"
page = html.read_text()
match = re.search(r"const GODOT_CONFIG = (\{[^\n]+\});", page)
if match is None:
    raise SystemExit("Could not find GODOT_CONFIG in the Web export")

config = json.loads(match.group(1))
pack = "index.pck"
versioned_pack = f"index-v{version[1]}{version[2]}.pck"   # full version: fresh cache per build
config["mainPack"] = versioned_pack
config["fileSizes"][versioned_pack] = (export / pack).stat().st_size
shutil.copyfile(export / pack, export / versioned_pack)
page = page[:match.start(1)] + json.dumps(config, separators=(",", ":")) + page[match.end(1):]
html.write_text(add_loading_screen(page), encoding="utf-8")
(export / "version.json").write_text(json.dumps({"version": version[1]}) + "\n")
