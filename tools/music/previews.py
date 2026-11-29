#!/usr/bin/env python3
"""Ear-check previews of the rock score: strings the section/layer stems together
the way scripts/score.gd plays them in the game (each section starts on the bar
line while the previous one rings out; layers enter on bar lines).

  <country>_run.wav     menu (L0) -> run intro -> verse (drums+bass) -> verse (+guitars)
                        -> chorus (+lead, Tailwind x3) -> Zone stinger + chorus -> bridge -> chorus
  <country>_scenic.wav  the Scenic View arrangement

Usage: python tools/music/previews.py STEMS_DIR OUT_DIR [suffix]
STEMS_DIR holds b{i}_{SEC}_L{k}.wav (44.1 kHz stereo) and manifest.json.
"""
import json
import os
import sys
import wave

import numpy as np

SR = 44100


def read(p):
    with wave.open(p) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").reshape(-1, w.getnchannels()).astype(np.float64) / 32768.0
        sr = w.getframerate()
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    if sr != SR:
        t = np.arange(int(x.shape[0] * SR / sr)) * sr / SR
        x = np.stack([np.interp(t, np.arange(x.shape[0]), x[:, c]) for c in range(2)], axis=1)
    return x


def write(p, x):
    x = np.clip(x, -1, 1)
    with wave.open(p, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(np.round(x * 32767).astype("<i2").tobytes())


def render(stems, c, plan, music_vol=1.0, scenic=False):
    """plan: list of (section, layers_on tuple, stinger or None)."""
    bar = c["bar_s"]
    total = sum(c["sections"][s]["bars"] * bar for s, _, _ in plan) + 4.0
    out = np.zeros((int(total * SR), 2))
    t = 0.0
    for s, on, st in plan:
        i0 = int(round(t * SR))
        for k in range(4):
            key = f"b{c['idx']}_{s}_L{k}"
            if on[k] and key in stems:
                x = stems[key]
                g = 10 ** (c.get("scenic_boost_db", 0.0) / 20) if scenic and s != "S" else 1.0
                out[i0:i0 + x.shape[0]] += x[: out.shape[0] - i0] * music_vol * g
        if st:
            x = stems[f"b{c['idx']}_st_{st}"]
            out[i0:i0 + x.shape[0]] += x[: out.shape[0] - i0] * music_vol
        t += c["sections"][s]["bars"] * bar
    end = int((t + 2.5) * SR)
    out = out[:end]
    f = int(1.5 * SR)
    out[-f:] *= np.linspace(1, 0, f)[:, None]
    return out


def main():
    src, dst = sys.argv[1], sys.argv[2]
    suffix = sys.argv[3] if len(sys.argv) > 3 else ""
    os.makedirs(dst, exist_ok=True)
    man = json.load(open(os.path.join(src, "manifest.json")))
    for c in man:
        stems = {}
        for f in os.listdir(src):
            if f.startswith(f"b{c['idx']}_") and f.endswith(".wav"):
                stems[f[:-4]] = read(os.path.join(src, f))
        L0, L01, L012, ALL = (1, 0, 0, 0), (1, 1, 0, 0), (1, 1, 1, 0), (1, 1, 1, 1)
        run = [("A", L0, None), ("I", (1, 1, 1, 0), None), ("A", L01, None), ("A", L012, None),
               ("B", ALL, None), ("B", ALL, "zone"), ("C", ALL, None), ("B", ALL, "tower")]
        scenic = [("S", L0, None), ("A", L0, None), ("S", L0, None), ("C", L0, None)]
        for name, plan in (("run", run), ("scenic", scenic)):
            x = render(stems, c, plan, scenic=(name == "scenic"))
            p = os.path.join(dst, f"{c['idx']}-{c['key']}_{name}{suffix}.wav")
            write(p, x)
            print(p, f"{x.shape[0] / SR:.0f} s", flush=True)


if __name__ == "__main__":
    main()
