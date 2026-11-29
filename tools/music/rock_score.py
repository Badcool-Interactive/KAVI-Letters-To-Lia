#!/usr/bin/env python3
"""KAVI adaptive rock score (2026-11-29): composition, arrangement, mix and master.

Original music, written as code. No recordings, samples, stock or AI audio.
The identity of each country comes from scales, metres and timbres only; no
existing tune is quoted.

  b0 Greece   (Amber Shore)       sunny surf rock, 140 BPM 4/4, A Mixolydian (Dorian bridge);
                                  spring-reverb clean guitar, tremolo bouzouki, combo organ.
  b1 Bulgaria (Lanternwood)       7/8 (2+2+3) drive, D "Ukrainian Dorian" verse, Mixolydian chorus;
                                  gaida-like drone and chanter, kaval-like flute, tapan-like drum.
  b2 Danube   (Mirrorwater)       flowing 6/8, E major with a Lydian bridge;
                                  cimbalom-like arpeggios, wide ping-pong delay guitars.
  b3 Romania  (Starfall Heights)  free pan-flute (nai-like) intro into a power-chord anthem,
                                  A harmonic minor, 144 BPM 4/4.

Every country has the same sections (I intro, A verse, B chorus, C bridge, S scenic)
and four layers that always play in sync (the game switches them on bar lines):
  L0 pad + country instrument (menus, Scenic View)   L1 drums + bass (running)
  L2 rhythm guitars (speed / heat rising)            L3 lead hook (Tailwind x3)
plus two stingers (a new Endless Zone, a restored tower).

Usage:  uv run --with numpy python tools/music/rock_score.py OUT_DIR [--only 0,2] [--fast]
Writes OUT_DIR/b{i}_{SEC}_L{k}.wav, b{i}_st_{zone|tower}.wav, manifest.json, analysis.json.
tools/render-music.sh encodes them and writes scripts/score_data.gd.
"""
import json
import os
import sys
import time
import wave

import numpy as np

import rockdsp as D

SR = D.SR
TAIL = 2.5               # seconds rendered past the last bar (reverb / delay ring-out)
LAYERS = 4
DEBUG = '--debug' in sys.argv

# loudness targets (LUFS, integrated) -------------------------------------------
# Measured issue in 0.8.44: the lead layer was ~6 LU louder than the drums layer.
# Here every layer is normalized on its own, so the lead sits *below* drums+bass.
T_LAYER = {0: -22.0, 1: -18.5, 2: -21.0, 3: -21.0}
T_FULL = -16.0           # all four layers together (A + B + C), per country
T_SCENIC = -18.5         # the Scenic View arrangement (L0 only)
T_STINGER = -15.5
CEILING = -1.0           # dBFS sample peak after the shared limiter

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUAL = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "sus": [0, 5, 7],
        "sus2": [0, 2, 7], "dim": [0, 3, 6], "5": [0, 7], "add9": [0, 4, 7, 14]}


def nm(s):
    """'C#5' -> MIDI number."""
    s = s.strip()
    v = NOTE[s[0].upper()]
    i = 1
    while i < len(s) and s[i] in "#b":
        v += 1 if s[i] == "#" else -1
        i += 1
    return 12 * (int(s[i:]) + 1) + v


def pc_of(s):
    v = NOTE[s[0].upper()]
    for ch in s[1:]:
        v += 1 if ch == "#" else (-1 if ch == "b" else 0)
    return v % 12


def chord(sym):
    """'F#m', 'E7', 'B/D#', 'Esus', 'Bb' -> {root, iv, bass} (pitch classes)."""
    bass = None
    if "/" in sym:
        sym, bass = sym.split("/")
    i = 1
    while i < len(sym) and sym[i] in "#b":
        i += 1
    root = pc_of(sym[:i])
    return {"root": root, "iv": QUAL[sym[i:]], "bass": pc_of(bass) if bass else root}


def near(pc, lo):
    """Lowest MIDI note with pitch class pc that is >= lo."""
    return lo + ((pc - lo) % 12)


def mel(text):
    out = []
    for tok in text.replace("|", " ").split():
        p, d = tok.split(":")
        out.append((None if p == "r" else nm(p), float(d)))
    return out


def bars_of(spec, n):
    """Per-bar list from 'A | G | D,E' (',' splits a bar) or a single item for every bar."""
    if isinstance(spec, str):
        items = [s.strip() for s in spec.split("|")]
        if len(items) == 1:
            items = items * n
        return items
    if isinstance(spec, (list, tuple)):
        return list(spec) if len(spec) == n else list(spec) * (n // max(1, len(spec)))
    return [spec] * n


def events(pat):
    """'R.R-5_' -> [(step, length_in_steps, char)]; length runs to the next event ('_' = mute)."""
    ev = [(i, ch) for i, ch in enumerate(pat) if ch not in ".-"]
    out = []
    for j, (i, ch) in enumerate(ev):
        nxt = ev[j + 1][0] if j + 1 < len(ev) else len(pat)
        if ch != "_":
            out.append((i, nxt - i, ch))
    return out


# ------------------------------------------------------------------ section buffer
class Sec:
    def __init__(self, song, name, seed):
        self.song = song
        self.name = name
        self.bars = song.sections[name]
        self.len = self.bars * song.bar
        self.n = int(round((self.len + TAIL) * SR))
        self.rng = np.random.default_rng(seed)
        self.bus = {}

    def T(self, bar, beat=0.0):
        return bar * self.song.bar + beat * self.song.beat

    def S(self, bar, step):
        return bar * self.song.bar + step * self.song.step

    def put(self, bus, x, t, gain=1.0, pan=0.0):
        if x.ndim == 1:
            x = D.pan(x, pan)
        i = int(round(t * SR))
        b = self.bus.setdefault(bus, np.zeros((2, self.n)))
        if i < 0:
            x = x[:, -i:]
            i = 0
        L = min(x.shape[1], self.n - i)
        if L > 0:
            b[:, i:i + L] += x[:, :L] * gain

    def mono(self, bus, x, t, gain=1.0):
        """Adds into channel 0 only (a mono DI bus processed later)."""
        self.put(bus, np.vstack([x, np.zeros_like(x)]), t, gain)

    def get(self, bus):
        return self.bus.get(bus, np.zeros((2, self.n)))

    def timed(self, m, bar0=0, beat0=0.0, legato=0.96):
        t = self.T(bar0, beat0)
        out = []
        for p, d in m:
            dur = d * self.song.beat
            if p is not None:
                out.append((t, t + dur * legato, p))
            t += dur
        return out


# ------------------------------------------------------------------ drum kit
PIECES = {
    # piece: (bus, pan, gain)
    "k": ("kick", 0.0, 1.0), "s": ("snare", 0.04, 1.1), "rim": ("snare", 0.04, 0.5),
    "h": ("hats", 0.35, 0.55), "oh": ("hats", 0.35, 0.45), "r": ("cym", -0.45, 0.42),
    "c": ("cym", 0.55, 0.38), "c2": ("cym", -0.55, 0.36),
    "t1": ("toms", 0.32, 0.36), "t2": ("toms", 0.0, 0.38), "t3": ("toms", -0.38, 0.4),
    "tb": ("perc", 0.62, 0.22), "sh": ("perc", -0.55, 0.2),
    "fl": ("perc", -0.18, 0.55), "fh": ("perc", 0.25, 0.3),
}
VEL = {"X": 1.0, "x": 0.8, "o": 0.58, "g": 0.3}


class Kit:
    def __init__(self, seed, tight=1.0):
        self.seed = seed
        self.tight = tight
        self.cache = {}

    def one(self, piece, vb, var):
        key = (piece, vb, var)
        if key not in self.cache:
            sd = self.seed * 1000 + var * 37 + int(vb * 10) + sum(map(ord, piece)) % 97
            g = {
                "k": lambda: D.kick(vb, sd, self.tight),
                "s": lambda: D.snare(vb, sd),
                "rim": lambda: D.snare(vb, sd, tone=1.4, wires=0.15),
                "h": lambda: D.hat(vb, sd, 0.0),
                "oh": lambda: D.hat(vb, sd, 1.0),
                "r": lambda: D.cymbal(vb, sd, "ride"),
                "c": lambda: D.cymbal(vb, sd, "crash"),
                "c2": lambda: D.cymbal(vb, sd + 5, "crash"),
                "t1": lambda: D.tom(190, vb, sd),
                "t2": lambda: D.tom(140, vb, sd),
                "t3": lambda: D.tom(95, vb, sd),
                "tb": lambda: D.tambourine(vb, sd),
                "sh": lambda: D.shaker(vb, sd),
                "fl": lambda: D.frame_drum(vb, sd, True),
                "fh": lambda: D.frame_drum(vb, sd, False),
            }[piece]
            self.cache[key] = g()
        return self.cache[key]

    def hit(self, sec, piece, t, vel, bus_prefix=""):
        vb = 0.35 if vel < 0.45 else (0.7 if vel < 0.9 else 1.0)
        var = int(sec.rng.integers(0, 3))
        v = vel * (1.0 + sec.rng.normal(0, 0.05))
        x = self.one(piece, vb, var) * (v / vb)
        bus, p, g = PIECES[piece]
        sec.put(bus_prefix + bus, x, t + sec.rng.normal(0, 0.0025), g, p)


def drums(sec, kit, bar, pat, prefix=""):
    for piece, s in pat.items():
        for i, ch in enumerate(s):
            if ch in VEL:
                kit.hit(sec, piece, sec.S(bar, i), VEL[ch], prefix)


def drum_part(sec, kit, spec, prefix=""):
    """spec: {'groove': {piece: str} or [per-bar dicts], 'fill': {piece: str} (last bar), 'bars': {i: dict}}"""
    groove = spec.get("groove", {})
    for b in range(sec.bars):
        pat = dict(groove[b % len(groove)] if isinstance(groove, list) else groove)
        if b == sec.bars - 1 and "fill" in spec:
            pat.update(spec["fill"])
        if b in spec.get("bars", {}):
            pat.update(spec["bars"][b])
        drums(sec, kit, b, pat, prefix)


# ------------------------------------------------------------------ bass and guitars
BASS_IV = {"R": 0, "5": 7, "O": 12, "7": 10, "6": 9, "4": 5, "2": 2, "r": 0}


def bass_part(sec, chords, pat, lo=28, bright=0.32, vel=0.9):
    cs = bars_of(chords, sec.bars)
    ps = bars_of(pat, sec.bars)
    for b in range(sec.bars):
        parts = [p.strip() for p in cs[b].split(",")]
        for (i, L, ch) in events(ps[b]):
            part = parts[min(len(parts) - 1, int(i * len(parts) / sec.song.steps))]
            c = chord(part)
            root = near(c["bass"], lo)
            if ch == "3":
                iv = c["iv"][1] - (c["root"] - c["bass"]) % 12
            else:
                iv = BASS_IV.get(ch, 0)
            m = root + iv
            dur = L * sec.song.step * 0.95
            v = vel * (0.55 if ch == "r" else 1.0) * (1.06 if i == 0 else 1.0)
            f = float(D.mtof(m))
            x = D.ks(f, dur + 0.25, v, bright, t60=2.2, pick=0.22, pickup=0.18,
                     seed=int(sec.rng.integers(1 << 30)), damp=dur, damp_t=0.035)
            t = np.arange(x.shape[0]) / SR
            sub = np.sin(D.TAU * f * t) * np.minimum(t / 0.004, 1) * np.where(t < dur, np.exp(-t / 1.6), np.exp(-dur / 1.6) * np.exp(-(t - dur) / 0.03))
            sec.put("bass", (x * 0.9 + sub * 0.3 * v) * 0.7, sec.S(b, i) + sec.rng.normal(0, 0.002))


GTR_V = {"X": 1.0, "x": 0.85, "m": 0.78, "u": 0.62, "c": 0.8}


def power_notes(c, lo=40):
    r = near(c["root"], lo)
    return [r, r + 7, r + 12]


def open_notes(c, lo=52, hi=76):
    """Triad voicing in the middle of the guitar."""
    r = near(c["root"], lo)
    notes = sorted({r + iv for iv in c["iv"]} | {r + 12})
    return [n for n in notes if n <= hi]


def rhythm_part(sec, chords, pat, side, power=True, bus="gdi"):
    """One take of the rhythm guitar (DI, mono) into bus+side; double-track by calling twice."""
    cs = bars_of(chords, sec.bars)
    ps = bars_of(pat, sec.bars)
    det = 2 ** ((3.0 if side == "R" else -3.0) / 1200)
    for b in range(sec.bars):
        parts = [p.strip() for p in cs[b].split(",")]
        for (i, L, ch) in events(ps[b]):
            part = parts[min(len(parts) - 1, int(i * len(parts) / sec.song.steps))]
            c = chord(part)
            notes = power_notes(c) if power else open_notes(c)
            mute = ch == "m"
            dur = L * sec.song.step * (0.97 if not mute else 1.0)
            v = GTR_V.get(ch, 0.8) * (1.0 + sec.rng.normal(0, 0.04))
            order = notes if ch != "u" else notes[::-1]
            t0 = sec.S(b, i) + sec.rng.normal(0, 0.004) + (0.004 if side == "R" else 0.0)
            for k, m in enumerate(order):
                x = D.ks(float(D.mtof(m)) * det, (0.16 if mute else dur + 0.2), v * (0.92 if k else 1.0),
                         bright=0.38 if mute else 0.6, t60=3.0, pick=0.14, pickup=0.11,
                         seed=int(sec.rng.integers(1 << 30)), damp=(0.085 if mute else dur), damp_t=(0.025 if mute else 0.05))
                sec.mono(bus + side, x, t0 + k * (0.006 if ch != "u" else 0.004))


def pluck_line(sec, notes, bus, bright=0.7, t60=1.8, vel=0.8, pickup=0.1, courses=1, octave=False,
               tremolo=None, gain=1.0, pan=0.0, ring=0.25):
    """Plucked melody (bouzouki, clean guitar). tremolo: repeat interval (s) for long notes."""
    for (a, b, m) in notes:
        starts = [a]
        if tremolo and b - a > tremolo * 2.5:
            starts = list(np.arange(a, b - tremolo * 0.5, tremolo))
        for j, s in enumerate(starts):
            last = j == len(starts) - 1
            d = (b - s) if last else tremolo
            v = vel * (1.0 if j == 0 else 0.62 + 0.18 * ((j % 2) == 0))
            for c in range(courses):
                cents = (c - (courses - 1) / 2) * 5.0
                f = float(D.mtof(m)) * 2 ** (cents / 1200)
                x = D.ks(f, d + ring, v, bright, t60=t60, pick=0.12, pickup=pickup,
                         seed=int(sec.rng.integers(1 << 30)), damp=d + (ring * 0.6 if last else 0.01), damp_t=0.06)
                sec.put(bus, x / courses, s + c * 0.0015 + sec.rng.normal(0, 0.002), gain, pan)
                if octave and m < 72:
                    x2 = D.ks(f * 2, d + ring, v * 0.5, bright, t60=t60 * 0.8, pick=0.1,
                              seed=int(sec.rng.integers(1 << 30)), damp=d + 0.01, damp_t=0.05)
                    sec.put(bus, x2 / courses, s + 0.003, gain, pan)


def arp_part(sec, chords, idx_pat, bus, lo=52, vel=0.7, bright=0.72, t60=2.6, step_mul=1, gain=1.0, pan=0.0,
             strike=False, top=None):
    """Broken chords: idx_pat lists chord-tone indexes per step (None = rest)."""
    cs = bars_of(chords, sec.bars)
    st = sec.song.step * step_mul
    per_bar = int(round(sec.song.bar / st))
    cache = {}
    for b in range(sec.bars):
        parts = [p.strip() for p in cs[b].split(",")]
        for i in range(per_bar):
            k = idx_pat[i % len(idx_pat)]
            if k is None:
                continue
            part = parts[min(len(parts) - 1, int(i * len(parts) / per_bar))]
            c = chord(part)
            r = near(c["root"], lo)
            tones = []
            o = 0
            while len(tones) < 9:
                for iv in c["iv"]:
                    if iv < 12:
                        tones.append(r + iv + o)
                o += 12
            m = tones[k]
            if top is not None:
                while m > top:
                    m -= 12
            acc = 1.0 if i % (per_bar // 2 if per_bar >= 4 else 1) == 0 else 0.78
            v = vel * acc * (1 + sec.rng.normal(0, 0.05))
            t = sec.S(b, 0) + i * st + sec.rng.normal(0, 0.002)
            if strike:
                vb = round(v * 3) / 3
                key = (m, vb, int(sec.rng.integers(0, 2)))
                if key not in cache:
                    cache[key] = D.modal_strike(float(D.mtof(m)), 2.6, max(vb, 0.3), seed=key[0] * 1000 + int(key[1] * 30) + key[2] * 7, hard=0.65)
                sec.put(bus, cache[key] * (v / max(vb, 0.3)), t, gain, pan + 0.25 * np.sin(m * 0.9))
            else:
                x = D.ks(float(D.mtof(m)), st * 3 + 0.6, v, bright, t60=t60, pick=0.13, pickup=0.09,
                         seed=int(sec.rng.integers(1 << 30)))
                sec.put(bus, x, t, gain, pan)


def pad_part(sec, chords, bus="pad", lo=52, cutoff=2200, gain=1.0, attack=0.3, organ=False, voices=4):
    cs = bars_of(chords, sec.bars)
    spans = []
    for b in range(sec.bars):
        parts = [p.strip() for p in cs[b].split(",")]
        for j, part in enumerate(parts):
            a = sec.T(b) + j * sec.song.bar / len(parts)
            e = a + sec.song.bar / len(parts)
            notes = open_notes(chord(part), lo, lo + 22)
            if spans and spans[-1][2] == notes:
                spans[-1] = (spans[-1][0], e, notes)
            else:
                spans.append((a, e, notes))
    # release everything at the end of the section (the next section re-attacks)
    spans = [(a, min(e, sec.len) - 0.02, n) for a, e, n in spans]
    if organ:
        x = D.organ(spans, sec.n, cutoff=cutoff) * 0.08
    else:
        x = D.pad(spans, sec.n, seed=sec.bars * 7 + len(sec.name), cutoff=cutoff, voices=voices, attack=attack) * 0.12
    sec.put(bus, x, 0.0, gain)


def harmonize(m, scale_pcs, steps=-2):
    """Diatonic harmony a number of scale steps away (e.g. -2 = a third below)."""
    out = []
    sc = sorted(scale_pcs)
    for p, d in m:
        if p is None:
            out.append((p, d))
            continue
        pcs = [(p // 12) * 12 + s for s in sc]
        allp = sorted(set([x - 12 for x in pcs] + pcs + [x + 12 for x in pcs]))
        if p not in allp:
            out.append((p, d))
            continue
        i = allp.index(p) + steps
        out.append((allp[i], d))
    return out


# ------------------------------------------------------------------ mixing
def reverb(x, ir, wet, hp=200, lp=None):
    src = x if x.ndim == 1 else x
    chain = [("hp", hp, 0.7)] + ([("lp", lp, 0.7)] if lp else [])
    w = D.conv(D.eq(src.mean(axis=0) if src.ndim == 2 else src, chain), ir)
    return D.fit(w, x.shape[-1]) * wet


HOOKS = {}   # filled after the hook constants: song idx -> hook melody


def polish(sec):
    """0.8.45: the build into each chorus and the sing-along gang on it."""
    song = sec.song
    if sec.name == "A":
        # a riser and a snare build across the last bar: the chorus is coming
        r = D.riser(song.bar, seed=song.idx)
        sec.put("fxr", r, sec.T(sec.bars - 1), 0.55, 0.0)
    if sec.name == "B":
        sec.put("kick", D.boom(), 0.0, 0.9, 0.0)
        hook = HOOKS[song.idx]
        low = [(p - 12 if p else p, d) for p, d in hook]
        sec.put("choir", D.choir(sec.timed(low, legato=0.97), sec.n, seed=90 + song.idx), 0.0, 1.0)
        sec.put("choir", D.choir(sec.timed(hook, legato=0.97), sec.n, voices=4, seed=95 + song.idx), 0.0, 0.45)


def fade_tail(x, sec, keep=None):
    """Gentle fade over the last 0.6 s of the rendered tail."""
    n = x.shape[-1]
    f = int(0.6 * SR)
    x[..., n - f:] *= np.linspace(1, 0, f) ** 2
    return x


class Song:
    def __init__(self, idx, key, title, bpm, bpb, steps, sections, forms, fx, compose):
        self.idx = idx
        self.key = key
        self.title = title
        self.bpm = bpm
        self.bpb = bpb
        self.steps = steps
        self.beat = 60.0 / bpm
        self.bar = bpb * self.beat
        self.step = self.bar / steps
        self.sections = sections
        self.forms = forms
        self.fx = fx
        self.compose = compose


def mix(song, sec):
    """Bus processing -> four stereo layer stems for one section."""
    fx = song.fx
    n = sec.n
    L = [np.zeros((2, n)) for _ in range(LAYERS)]
    if DEBUG:
        sec.debug = {b: round(D.lufs(x), 1) for b, x in sorted(sec.bus.items()) if np.abs(x).max() > 1e-5}
    # ---- L1: drums + bass
    kick = D.eq(sec.get("kick"), [("hp", 40, 0.7), ("pk", 64, 1.0, 1.0), ("pk", 380, 1.1, -5.0), ("pk", 3800, 1.0, 3.0)])
    snare = D.eq(sec.get("snare"), [("hp", 95, 0.7), ("pk", 210, 1.0, 1.5), ("pk", 850, 1.0, -2.5), ("hs", 6000, 0.7, 2.0)])
    hats = D.eq(sec.get("hats"), [("hp", 400, 0.7), ("hs", 9000, 0.7, 1.5)])
    cym = D.eq(sec.get("cym"), [("hp", 350, 0.7)])
    toms = D.eq(sec.get("toms"), [("hp", 60, 0.7), ("pk", 500, 1.0, -3.0), ("pk", 4000, 1.0, 2.0)])
    perc = D.eq(sec.get("perc"), [("hp", 80, 0.7)])
    kit = kick + snare + hats + cym + toms + perc
    if np.abs(kit).max() > 1e-6:
        room = reverb(snare + toms * 0.8 + hats * 0.3 + perc * 0.5, fx["room"], fx.get("room_wet", 0.22), hp=180)
        kit = D.compress(kit + room, thr_db=-14, ratio=2.5, att_hz=35)
        kit = kit + 0.25 * np.tanh(kit * 2.5) / 2.5   # parallel saturation for weight
    bass = sec.get("bass")
    if np.abs(bass).max() > 1e-6:
        bass = D.eq(bass, [("hp", 42, 0.7), ("pk", 100, 1.0, 1.5), ("pk", 700, 1.0, 1.5), ("lp", 4200, 0.7)])
        bass = D.compress(bass, thr_db=-16, ratio=3.5, att_hz=30)
        bass = np.tanh(bass * 1.4) / 1.4
    fxr = sec.get("fxr")
    if np.abs(fxr).max() > 1e-6:
        kit = kit + D.eq(fxr, [("hp", 250, 0.7)]) + reverb(fxr, fx["hall"], 0.4, hp=300)
    L[1] = kit + bass
    # ---- L2: rhythm guitars (double-tracked, hard L/R) + clean parts
    for side, p in (("L", -0.82), ("R", 0.82)):
        di = sec.get("gdi" + side)[0]
        if np.abs(di).max() > 1e-6:
            g = D.amp_drive(di, gain=fx["gain"], asym=0.25, tone=fx.get("tone", 0.5), level=0.5)
            L[2] += D.pan(g, p)
    cl = sec.get("gclean")
    if np.abs(cl).max() > 1e-6:
        cl = D.eq(cl, [("hp", 120, 0.7), ("pk", 3000, 1.0, 2.0), ("lp", 9000, 0.7)])
        if fx.get("clean_delay"):
            cl = cl + D.fit(D.pingpong(cl, fx["clean_delay"], fb=0.5, repeats=6), n) * 0.55
        L[2] += cl
    if np.abs(L[2]).max() > 1e-6:
        L[2] = L[2] + reverb(L[2], fx["l2_ir"], fx.get("l2_wet", 0.25), hp=250, lp=6000)
    ch = sec.get("choir")
    if np.abs(ch).max() > 1e-6:
        # the sing-along gang rides with the guitars (speed / heat), so it is heard often
        L[2] = L[2] + ch * 0.9 + reverb(ch, fx["hall"], 0.45, hp=250)
    # ---- L3: lead
    lead = sec.get("lead") + sec.get("lead2")
    if np.abs(lead).max() > 1e-6:
        dly = D.fit(D.pingpong(lead, fx["delay"], fb=0.38, repeats=5, lp=3200), n) * fx.get("delay_wet", 0.35)
        L[3] = lead + dly + reverb(lead, fx["l3_ir"], fx.get("l3_wet", 0.4), hp=300)
    # ---- L0: pad + country instruments (+ the scenic arrangement)
    l0 = sec.get("pad") + sec.get("ctry") + sec.get("ctry2") + sec.get("scen") + sec.get("perc0")
    if np.abs(l0).max() > 1e-6:
        l0 = l0 + reverb(l0, fx["hall"], fx.get("hall_wet", 0.5), hp=200)
        # scenic drums, if any, go through their own small room
        L[0] = l0
    sk = sec.get("s_kick") + sec.get("s_toms") + sec.get("s_perc") + sec.get("s_snare") + sec.get("s_cym") + sec.get("s_hats")
    if np.abs(sk).max() > 1e-6:
        L[0] = L[0] + sk + reverb(sk, fx["room"], 0.3, hp=150)
    # the pump: pads and guitars breathe with the kick (polish, 0.8.45)
    kk = sec.get("kick")
    if np.abs(kk).max() > 1e-6:
        env = D.smooth(np.abs(kk[0] + kk[1]), 18)
        env = env / (np.percentile(env, 99.5) + 1e-9)
        duck = 1.0 - 0.28 * np.clip(env, 0.0, 1.0)
        L[0] = L[0] * (1.0 - (1.0 - duck) * 0.8)
        L[2] = L[2] * duck
    for k in range(LAYERS):
        L[k] = fade_tail(L[k], sec)
    return L


# ================================================================== the four songs
def scale_pcs(root_pc, mode):
    modes = {"mix": [0, 2, 4, 5, 7, 9, 10], "dor": [0, 2, 3, 5, 7, 9, 10], "ukr": [0, 2, 3, 6, 7, 9, 10],
             "maj": [0, 2, 4, 5, 7, 9, 11], "lyd": [0, 2, 4, 6, 7, 9, 11], "hmin": [0, 2, 3, 5, 7, 8, 11]}
    return [(root_pc + s) % 12 for s in modes[mode]]


# ------------------------------------------------------------- b0 GREECE: surf rock
GR_CH = {
    "I": "A | A | A | A",
    "A": "A | G | D | A | A | G | D | E",
    "B": "D | A | G | A | D | A | E | E",
    "C": "F#m | D | G | E | F#m | D | C | E",
    "S": "A | G | D | A | F#m | G | D | E",
}
GR_VERSE = mel("A4:1 C#5:1 E5:2 | D5:1.5 C#5:.5 B4:2 | A4:1 B4:1 D5:1 F#5:1 | E5:4 |"
               "A4:1 C#5:1 E5:1 G5:1 | F#5:1 E5:.5 D5:.5 B4:2 | A4:1 F#4:1 A4:1 D5:1 | E5:2 B4:1 G#4:1")
# 0.8.45 (owner: "make it ADDICTIVE"): an earworm hook -- a short syncopated motif,
# answered, lifted a step (sequence), then lifted again into the turnaround
GR_HOOK = mel("F#5:.5 F#5:.5 A5:.75 F#5:.75 E5:.5 D5:1 | E5:.5 E5:.5 C#5:.5 A4:.5 r:1 E5:.5 F#5:.5 |"
              "G5:.5 G5:.5 B5:.75 G5:.75 F#5:.5 E5:1 | E5:.5 C#5:.5 E5:1 r:1 E5:.5 F#5:.5 |"
              "F#5:.5 F#5:.5 A5:.75 F#5:.75 E5:.5 D5:1 | E5:.5 E5:.5 C#5:.5 A4:.5 r:1 E5:.5 G#5:.5 |"
              "B5:.5 B5:.5 B5:.75 G#5:.75 E5:.5 B5:1 | B5:1.5 A5:.5 G#5:1 E5:1")
GR_ANSWER = mel("r:4 | r:2 E5:.5 D5:.5 B4:1 | r:4 | r:2 A4:.5 B4:.5 C#5:1 |"
                "r:4 | r:2 G5:.5 F#5:.5 E5:1 | r:4 | r:2 G#4:1 B4:1")
GR_SOLO = mel("C#5:1 E5:1 F#5:2 | A5:1.5 F#5:.5 E5:1 D5:1 | B4:1 D5:1 G5:2 | G#5:2 E5:1 B4:1 |"
              "F#5:1 A5:1 C#6:2 | B5:1 A5:1 F#5:1 D5:1 | E5:1 G5:1 C6:2 | B5:2 G#5:1 E5:1")
GR_BRIDGE_BZ = mel("F#4:4 | A4:4 | B4:4 | G#4:4 | F#4:4 | A4:4 | G4:4 | G#4:2 B4:2")


def compose_greece(sec):
    s = sec.name
    song = sec.song
    kit = song.kit
    ch = GR_CH[s]
    if s == "I":
        pad_part(sec, ch, cutoff=1800, attack=2.5, gain=0.9)
        pluck_line(sec, sec.timed(mel("A5:4 | A5:4 | C#6:4 | E6:4")), "ctry", bright=0.8, t60=1.4,
                   courses=2, tremolo=song.beat / 3, vel=0.55, gain=0.55, pan=0.2)
        drum_part(sec, kit, {"groove": [{"t3": "o...o...o...o..."}, {"t3": "o.o.o.o.x.x.x.x."},
                                        {"s": "gggggggggooooooo", "k": "x...x...x...x..."},
                                        {"s": "oooooooxxxxxXXXX", "k": "x...x...x...xxxx", "t1": "............x...", "t2": ".............x.."}]})
        bass_part(sec, ch, ["_" * 16, "_" * 16, "R---------------", "R.R.R.R.R.R.R.R."])
        for side in "LR":
            rhythm_part(sec, ch, ["_" * 16, "_" * 16, "m.m.m.m.m.m.m.m.", "mmmmmmmmX-------"], side)
        return
    if s == "S":
        # Scenic View: a gentle, sunny arrangement (L0 only)
        pad_part(sec, ch, cutoff=1900, attack=0.8, gain=0.8)
        pluck_line(sec, sec.timed(GR_VERSE), "ctry", bright=0.75, t60=1.6, courses=2, vel=0.7, gain=0.8, pan=-0.15)
        arp_part(sec, ch, [0, 1, 2, 3, 2, 1, 2, 1], "scen", lo=52, vel=0.45, bright=0.6, step_mul=2, gain=0.6, pan=0.35)
        for b in range(sec.bars):
            drums(sec, kit, b, {"tb": "....o.......o...", "sh": "o.g.o.g.o.g.o.g."}, prefix="s_")
        return
    # running sections
    organ = s in ("B", "C")
    pad_part(sec, ch, cutoff=3000 if organ else 2000, gain=0.42 if organ else 0.8, organ=organ, lo=55)
    if s == "A":
        pluck_line(sec, sec.timed(GR_VERSE), "ctry", bright=0.78, t60=1.5, courses=2, tremolo=song.beat / 4,
                   vel=0.75, gain=0.85, pan=-0.2)
        pluck_line(sec, sec.timed(GR_ANSWER), "lead", bright=0.85, t60=1.6, tremolo=song.beat / 4, vel=0.7, gain=0.8)
        drum_part(sec, kit, {"groove": {"k": "x.......x.x.....", "s": "....x.......x...", "h": "x.o.x.o.x.o.x.o.",
                                        "tb": "....x.......x..."},
                             "bars": {0: {"c": "x..............."}},
                             "fill": {"s": "....x.......xoxo", "t1": "............x...", "t3": "..............xx", "h": "x.o.x.o.x.o....."}})
        bass_part(sec, ch, "R.R.5.O.R.R.5.O.")
        for side in "LR":
            rhythm_part(sec, ch, "m.m.x.m.m.m.x.m.", side)
    elif s == "B":
        pluck_line(sec, sec.timed(mel("A5:4 | E5:4 | D5:4 | C#5:4 | A5:4 | E5:4 | G#5:4 | B5:4")), "ctry",
                   bright=0.8, t60=1.4, courses=2, tremolo=song.beat / 4, vel=0.6, gain=0.55, pan=-0.3)
        pluck_line(sec, sec.timed(GR_HOOK), "lead", bright=0.85, t60=1.8, tremolo=song.beat / 4, vel=0.85, gain=0.9)
        drum_part(sec, kit, {"groove": {"k": "x.....x.x.....x.", "s": "....x..g....x..g", "r": "x.x.x.x.x.x.x.x.",
                                        "tb": "x.x.x.x.x.x.x.x.", "oh": "..............o."},
                             "bars": {0: {"c": "x..............."}, 4: {"c2": "x..............."}},
                             "fill": {"s": "....x...xxoxXxXx", "t1": "........x.x.....", "t2": "...........x....", "t3": "..............x.", "r": "x.x.x.x........."}})
        bass_part(sec, ch, "R.R.R.R.R.R.5.O.")
        for side in "LR":
            rhythm_part(sec, ch, "X.x.x.x.X.x.x.u.", side)
    elif s == "C":
        pluck_line(sec, sec.timed(GR_BRIDGE_BZ), "ctry", bright=0.8, t60=1.5, courses=2, tremolo=song.beat / 4,
                   vel=0.55, gain=0.6, pan=0.25)
        pluck_line(sec, sec.timed(GR_SOLO), "lead", bright=0.85, t60=1.8, tremolo=song.beat / 4, vel=0.85, gain=0.9)
        drum_part(sec, kit, {"groove": {"k": "x...x...x...x...", "s": "........x.......", "t3": "x.x.x.x.x.x.x.x.",
                                        "r": "x...x...x...x..."},
                             "bars": {0: {"c": "x..............."}},
                             "fill": {"s": "ggggooooxxxxXXXX", "t3": "x.x.x.x.........", "k": "x...x...x...x.x."}})
        bass_part(sec, ch, ["R-------5-------"] * 7 + ["R.R.R.R.5.5.O.O."])
        for side in "LR":
            rhythm_part(sec, ch, ["X-------x-------"] * 7 + ["x.x.x.x.X.X.X.X."], side)


# ------------------------------------------------------------- b1 BULGARIA: 7/8 drive
BG_CH = {
    "I": "Dm | Dm | Dm | Dm",
    "A": "Dm | Dm | C | Dm | Dm | Bb | C | Dm",
    "B": "D | C | G | D | D | C | G | A",
    "C": "Gm | Dm | Gm | A | Gm | Dm | Bb | A",
    "S": "Dm | C | Dm | Dm | Bb | C | Dm | Dm",
}
BG_KAVAL_A = mel("D5:2 E5:2 F5:3 | G#5:1 F5:1 E5:2 D5:3 | E5:2 G5:2 E5:3 | D5:7 |"
                 "A5:2 G#5:2 F5:3 | D5:2 F5:2 D5:3 | E5:2 C5:2 E5:3 | D5:4 r:3")
# 0.8.45 earworm in 7/8 (2+2+3): short-short-long, then the same shape a step up
BG_HOOK = mel("D5:1 F#5:1 A5:1 F#5:1 E5:1 D5:2 | E5:1 G5:1 E5:1 C5:1 D5:3 |"
              "D5:1 G5:1 B5:1 G5:1 F#5:1 E5:2 | F#5:2 E5:2 D5:3 |"
              "D5:1 F#5:1 A5:1 F#5:1 E5:1 D5:2 | E5:1 G5:1 E5:1 C5:1 D5:3 |"
              "B5:1 B5:1 A5:1 G5:1 F#5:1 G5:2 | A5:2 E5:2 C#5:3")
BG_ANSWER = mel("r:7 | r:7 | r:7 | r:3 D5:1 E5:1 F5:2 | r:7 | r:7 | r:7 | r:3 A5:1 G#5:1 F5:2")
BG_SOLO = mel("G4:2 Bb4:2 D5:3 | F5:4 E5:1 D5:2 | G5:5 F5:2 | E5:2 C#5:2 A4:3 |"
              "D5:2 G5:2 Bb5:3 | A5:4 F5:3 | F5:2 D5:2 Bb4:3 | C#5:3 E5:2 A5:2")
BG_KAVAL_B = mel("F#5:7 | E5:7 | D5:7 | A4:7 | F#5:7 | G5:7 | B5:7 | C#6:7")
BG_KAVAL_C = mel("D5:7 | F5:7 | G5:4 A5:3 | E5:7 | D5:7 | A5:7 | F5:4 D5:3 | E5:7")
BG_KAVAL_S = mel("D5:4 E5:3 | F5:7 | E5:3 D5:4 | A4:7 | D5:2 F5:2 A5:3 | G5:4 E5:3 | F5:2 E5:2 D5:3 | D5:7")


def gaida(sec, notes, bus, gain=1.0, pan=0.0, grace=True):
    """Chanter line with quick upper grace notes, as continuous as a bagpipe."""
    if not notes:
        return
    out = []
    for (a, b, m) in notes:
        if grace and b - a > 0.18:
            out.append((a, a + 0.032, m + 2))
            out.append((a + 0.032, b, m))
        else:
            out.append((a, b, m))
    t0 = max(0.0, out[0][0] - 0.02)
    end = min(out[-1][1] + 0.08, sec.n / SR)
    n = int((end - t0) * SR) + 1
    rel = [(a - t0, b - t0, m) for a, b, m in out]
    y = D.reed(rel, n, nasal=1.2, seed=int(sec.rng.integers(1 << 20)), vib=0.0, buzz=0.5)
    # bagpipe air: no gaps inside a phrase, short fades at the phrase edges
    env = np.ones(n)
    f = int(0.02 * SR)
    env[:f] = np.linspace(0, 1, f)
    env[-f * 3:] = np.linspace(1, 0, f * 3)
    # silence the rests (gaps longer than 0.3 s between notes)
    for j in range(len(rel) - 1):
        if rel[j + 1][0] - rel[j][1] > 0.3:
            i0, i1 = int((rel[j][1] + 0.05) * SR), int((rel[j + 1][0] - 0.02) * SR)
            env[i0:i1] = 0
    env = D.smooth(env, 40)
    sec.put(bus, y * env * 0.18, t0, gain, pan)


def drone(sec, midi, bus, gain=1.0, pan=0.0):
    n = int(sec.len * SR)
    y = D.reed([(0.0, sec.len, midi)], n, nasal=0.55, seed=11 + midi, buzz=0.3)
    env = np.ones(n)
    f = int(0.03 * SR)
    env[:f] = np.linspace(0, 1, f)
    env[-f:] = np.linspace(1, 0, f)
    sec.put(bus, y * env * 0.06, 0.0, gain, pan)


def kaval(sec, notes, bus, gain=1.0, pan=0.0):
    if not notes:
        return
    y = D.flute(notes, sec.n, breath=0.55, vib=0.22, harm=(1.0, 0.38, 0.26, 0.12, 0.06), chiff=0.5, att=0.06,
                seed=int(sec.rng.integers(1 << 20)), noise_q=0.6)
    sec.put(bus, y * 0.3, 0.0, gain, pan)


def compose_bulgaria(sec):
    s = sec.name
    song = sec.song
    kit = song.kit
    ch = BG_CH[s]
    drone(sec, 50, "ctry2", gain=1.0, pan=0.1)
    if s == "I":
        pad_part(sec, ch, cutoff=1500, attack=2.0, gain=0.7, lo=50)
        kaval(sec, sec.timed(mel("A4:7 | D5:4 E5:3 | F5:3 E5:2 D5:2 | D5:7")), "ctry", gain=0.9, pan=-0.2)
        drum_part(sec, kit, {"groove": [{"fl": "o.......o....."}, {"fl": "o...o...o....."},
                                        {"fl": "x...x...x...x.", "s": "gggggggggggggg"},
                                        {"fl": "x...x...x.x.x.", "s": "ooooooooxxXXXX", "k": "x...x...x.x.xx"}]})
        bass_part(sec, ch, ["_" * 14, "_" * 14, "R-------------", "R.R.R.R.R.R.R."], lo=26)
        for side in "LR":
            rhythm_part(sec, ch, ["_" * 14, "_" * 14, "m.m.m.m.m.m.m.", "m.m.m.m.X-----"], side)
        return
    if s == "S":
        pad_part(sec, ch, cutoff=1600, attack=1.0, gain=0.7, lo=50)
        kaval(sec, sec.timed(BG_KAVAL_S), "ctry", gain=1.0, pan=-0.15)
        arp_part(sec, ch, [0, None, 2, None, 4, None, 3, 2, None, 1, None, 0, None, None], "scen", lo=50, vel=0.45,
                 bright=0.65, gain=0.55, pan=0.3)
        for b in range(sec.bars):
            drums(sec, kit, b, {"fl": "o.......o.....", "fh": "....g.......g."}, prefix="s_")
        return
    pad_part(sec, ch, cutoff=1700, gain=0.55, lo=50)
    if s == "A":
        kaval(sec, sec.timed(BG_KAVAL_A), "ctry", gain=1.0, pan=-0.2)
        gaida(sec, sec.timed(BG_ANSWER), "lead", gain=0.9)
        drum_part(sec, kit, {"groove": {"k": "x.......x.....", "s": "....x.......g.", "h": "x.o.x.o.x.o.o.",
                                        "fl": "x.......x....."},
                             "bars": {0: {"c": "x............."}},
                             "fill": {"s": "....x...xoxoxx", "t2": "........x.....", "t3": "..........x.x."}})
        bass_part(sec, ch, "R.R.R.R.R.R.5.", lo=26)
        for side in "LR":
            rhythm_part(sec, ch, "m.m.m.m.x.m.m.", side)
    elif s == "B":
        kaval(sec, sec.timed(BG_KAVAL_B), "ctry", gain=0.6, pan=-0.3)
        gaida(sec, sec.timed(BG_HOOK), "lead", gain=1.0, pan=-0.12)
        # the lead guitar doubles the chanter an octave below
        sec.put("lead2", D.lead_tone([(a, b, m - 12) for a, b, m in sec.timed(BG_HOOK)], sec.n, gain=5.0, vib=0.2,
                                     seed=sec.bars), 0.0, 0.55, 0.15)
        drum_part(sec, kit, {"groove": {"k": "x.....x.x.....", "s": "....x.......x.", "r": "x.x.x.x.x.x.x.",
                                        "fl": "x...x...x....."},
                             "bars": {0: {"c": "x............."}, 4: {"c2": "x............."}},
                             "fill": {"s": "....x...xxxxXX", "t1": "........x.....", "t3": "..........x.x.", "r": "x.x.x.x......."}})
        bass_part(sec, ch, "R---R---R---5-", lo=26)
        for side in "LR":
            rhythm_part(sec, ch, "X---X---X---x.", side)
    elif s == "C":
        kaval(sec, sec.timed(BG_KAVAL_C), "ctry", gain=0.8, pan=0.25)
        sec.put("lead", D.lead_tone(sec.timed(BG_SOLO, legato=0.99), sec.n, gain=6.0, vib=0.25, seed=5), 0.0, 0.9, 0.05)
        drum_part(sec, kit, {"groove": {"k": "x.......x.....", "s": "........x.....", "t3": "x...x...x.x.x.",
                                        "fl": "x.......x.....", "r": "x...x...x....."},
                             "bars": {0: {"c": "x............."}},
                             "fill": {"s": "ggggooooxxxXXX", "k": "x...x...x.x.x."}})
        bass_part(sec, ch, ["R-------------"] * 7 + ["R.R.R.R.5.5.O."], lo=26)
        for side in "LR":
            rhythm_part(sec, ch, ["X-------------"] * 7 + ["x.x.x.x.X.X.X."], side)


# ------------------------------------------------------------- b2 DANUBE: flowing 6/8
DN_CH = {
    "I": "E | Esus | E | B",
    "A": "E | B/D# | C#m | A | E | B/D# | A | B",
    "B": "A | E | B | C#m | A | E | B | B",
    "C": "C#m | A | E | F# | C#m | A | F# | B",
    "S": "E | A | E | B | C#m | A | F# | B",
}
DN_TOP = mel("G#5:3 F#5:1 E5:2 | D#5:3 B4:3 | E5:2 G#5:2 C#6:2 | C#6:6 |"
             "G#5:3 F#5:1 E5:2 | F#5:3 D#5:3 | E5:2 C#5:2 A4:2 | B4:6")
# 0.8.45 earworm in 6/8: a swinging leap answered by a fall, sequenced up a step
DN_HOOK = mel("C#5:2 E5:1 A5:2 G#5:1 | G#5:3 E5:2 B4:1 |"
              "D#5:2 F#5:1 B5:2 A5:1 | G#5:3 E5:3 |"
              "C#5:2 E5:1 A5:2 G#5:1 | G#5:3 E5:2 B4:1 |"
              "F#5:2 A5:1 B5:2 A5:1 | G#5:1 F#5:1 D#5:1 F#5:3")
DN_SOLO = mel("E5:3 G#5:3 | C#6:4 B5:2 | B5:3 G#5:3 | A#5:6 |"
              "G#5:2 B5:2 C#6:2 | E6:4 C#6:2 | A#5:3 C#6:3 | D#6:4 B5:2")
ARP6 = [0, 1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1]


def cimbalom_tremolo(sec, notes, bus, gain=1.0, pan=0.0):
    rate = sec.song.step * 0.5
    cache = {}
    for (a, b, m) in notes:
        ts = np.arange(a, b, rate)
        for j, t in enumerate(ts):
            v = 0.55 + 0.25 * (j == 0) + 0.08 * (j % 2 == 0)
            key = (m, j == 0)
            if key not in cache:
                cache[key] = D.modal_strike(float(D.mtof(m)), 1.6, 0.8 if j == 0 else 0.6, seed=m * 3 + (j == 0), hard=0.6, t60=2.0)
            sec.put(bus, cache[key] * v, t + sec.rng.normal(0, 0.0015), gain, pan + (0.06 if j % 2 else -0.06))


def compose_danube(sec):
    s = sec.name
    song = sec.song
    kit = song.kit
    ch = DN_CH[s]
    cim_gain = {"I": 0.55, "A": 0.5, "B": 0.42, "C": 0.5, "S": 0.65}[s]
    arp_part(sec, ch, ARP6, "ctry", lo=52, vel=0.75, strike=True, gain=cim_gain, top=88)
    if s == "I":
        pad_part(sec, ch, cutoff=1800, attack=2.0, gain=0.7, lo=52)
        drum_part(sec, kit, {"groove": [{"r": "o.....o....."}, {"r": "o.....o.....", "t3": "o.....o....."},
                                        {"t3": "o.o.o.o.o.o.", "k": "x.....x....."},
                                        {"t3": "x.x.x.x.....", "s": "........xxXX", "k": "x.....x...xx"}]})
        bass_part(sec, ch, ["_" * 12, "_" * 12, "R-----------", "R.R.R.R.R.R."], lo=28)
        arp_part(sec, ch, [0, None, 1, None, 2, None, 3, None, 2, None, 1, None], "gclean", lo=59, vel=0.5, bright=0.75, gain=1.2)
        return
    if s == "S":
        pad_part(sec, ch, cutoff=1700, attack=1.0, gain=0.75, lo=52)
        cimbalom_tremolo(sec, sec.timed(mel("B5:6 | C#6:6 | B5:6 | F#5:6 | G#5:6 | A5:6 | A#5:6 | B5:6")), "ctry2", gain=0.35, pan=0.2)
        arp_part(sec, ch, [0, None, 2, None, 1, None, 3, None, 2, None, 1, None], "scen", lo=59, vel=0.4, bright=0.7, gain=0.45, pan=-0.3)
        for b in range(sec.bars):
            drums(sec, kit, b, {"sh": "o.g.g.o.g.g.", "t3": "o..........." if b % 2 == 0 else "............"}, prefix="s_")
        return
    pad_part(sec, ch, cutoff=1900, gain=0.6, lo=52)
    if s == "A":
        cimbalom_tremolo(sec, sec.timed(DN_TOP), "ctry2", gain=0.3, pan=-0.15)
        arp_part(sec, ch, [0, None, 1, None, 2, None, 3, None, 2, None, 1, None], "gclean", lo=59, vel=0.6, bright=0.75, gain=2.4)
        arp_part(sec, ch, [None, None, None, 4, None, None, None, None, None, 5, None, None], "gclean", lo=59, vel=0.5, bright=0.8, gain=1.6)
        drum_part(sec, kit, {"groove": {"k": "x.......x...", "s": "......x.....", "h": "x.o.o.x.o.o.", "sh": "o.o.o.o.o.o."},
                             "bars": {0: {"c": "x..........."}},
                             "fill": {"s": "......x.xoXx", "t2": "........x...", "t3": "..........x."}})
        bass_part(sec, ch, "R-----5-----", lo=28)
    elif s == "B":
        sec.put("lead", D.lead_tone(sec.timed(DN_HOOK, legato=0.99), sec.n, gain=5.0, vib=0.2, bright=0.55, seed=21), 0.0, 0.9, 0.08)
        arp_part(sec, ch, [0, None, 1, None, 2, None, 3, None, 2, None, 1, None], "gclean", lo=59, vel=0.5, bright=0.75, gain=0.9)
        drum_part(sec, kit, {"groove": {"k": "x...x.x.....", "s": "......x.....", "r": "x.x.x.x.x.x.", "sh": "o.o.o.o.o.o."},
                             "bars": {0: {"c": "x..........."}, 4: {"c2": "x..........."}},
                             "fill": {"s": "......x.xxXX", "t1": "......x.....", "t3": "........x.x.", "r": "x.x.x......."}})
        bass_part(sec, ch, "R.R.R.5.5.5.", lo=28)
        for side in "LR":
            rhythm_part(sec, ch, "X-----x---x-", side)
    elif s == "C":
        sec.put("lead", D.lead_tone(sec.timed(DN_SOLO, legato=0.99), sec.n, gain=5.5, vib=0.25, bright=0.6, seed=22), 0.0, 0.85, -0.05)
        arp_part(sec, ch, [0, None, 2, None, 1, None, 3, None, 2, None, 4, None], "gclean", lo=59, vel=0.5, bright=0.75, gain=0.9)
        drum_part(sec, kit, {"groove": {"k": "x.....x.....", "t3": "x.x.x.x.x.x.", "t2": "......o.....", "r": "x.....x....."},
                             "bars": {0: {"c": "x..........."}},
                             "fill": {"s": "ggooooxxxxXX", "k": "x.....x.x.x."}})
        bass_part(sec, ch, ["R-----------"] * 7 + ["R.R.R.5.5.O."], lo=28)
        for side in "LR":
            rhythm_part(sec, ch, ["X-----------"] * 7 + ["x.x.x.X.X.X."], side)


# ------------------------------------------------------------- b3 ROMANIA: pan flute -> anthem
# Romania (0.8.45, owner: "yes try Romania first"): a rock arrangement of the
# public-domain folk song "Am un leu si vreau sa-l beau" as it opens George
# Enescu's Romanian Rhapsody No. 1 (1901; Enescu died 1955: public domain in
# the EU since 2026 and in the US). Notes read from the 1909 Enoch full score
# (IMSLP #17444, clarinet in A, sounding a minor third lower), in A major.
# The arrangement, harmony, rhythm and parts are our own.
RO_CH = {
    "I": "A | A | A | A | D | E",
    "A": "D | A | F#m | E | D | A | Bm,E | A",
    "B": "D | A | F#m,E | A | D | A | Bm,E | A",
    "C": "A | A | D | E | A | A | D | E",
    "S": "A | D | A | E | A | D | E | A",
}
# the call: E | A A C# C# E E D (held) -- the clarinet's opening phrase
RO_CALL = mel("r:3.5 E4:.5 | A4:.5 A4:.5 C#5:.5 C#5:.5 E5:.5 E5:.5 D5:1 | D5:3 r:.5 E4:.5 |"
              "A4:.5 A4:.5 C#5:.5 C#5:.5 E5:.5 E5:.5 D5:1 | D5:4 |"
              "A4:.5 A4:.5 C#5:.5 C#5:.5 E5:.5 E5:.5 D5:1 | D5:2 C#5:1 B4:1 | A4:4 | E4:4")
# the song ("gai, plus vite"): D F# F# F# F# E E | E D D C# B A A | F# G# A A G# A B C# C# | B A ...
RO_SONG4 = ("D5:.5 F#5:.5 F#5:.5 F#5:.5 F#5:.5 E5:.5 E5:1 | E5:.5 D5:.5 D5:.5 C#5:.5 B4:.5 A4:.5 A4:1 |"
            "F#4:.25 G#4:.25 A4:.5 A4:1 G#4:.25 A4:.25 B4:.25 C#5:.25 C#5:1 | B4:.5 A4:.5 C#5:.5 B4:.5 A4:2 |")
RO_SONG = mel(RO_SONG4 + RO_SONG4)
RO_SONG_HI = [(p + 12 if p else p, d) for p, d in RO_SONG]
# 0.8.45 chorus hook (original): the verse keeps the folk song, the chorus gets an earworm
RO_HOOK = mel("F#5:.5 A5:.5 A5:.5 F#5:.5 A5:.75 B5:.75 A5:.5 | E5:.5 E5:.5 C#5:.5 E5:.5 A4:2 |"
              "F#5:.5 A5:.5 A5:.5 F#5:.5 G#5:.75 B5:.75 G#5:.5 | A5:1 E5:.5 C#5:.5 A4:1 r:1 |"
              "F#5:.5 A5:.5 A5:.5 F#5:.5 A5:.75 B5:.75 A5:.5 | E5:.5 E5:.5 C#5:.5 E5:.5 A4:2 |"
              "D5:.5 F#5:.5 F#5:.5 D5:.5 E5:.75 G#5:.75 B5:.5 | A5:3 r:1")
RO_NAI_S = mel("D5:2 F#5:2 | E5:2 A4:2 | F#4:1 A4:1 C#5:2 | B4:2 A4:2 | D5:2 F#5:2 | E5:2 C#5:2 | B4:2 G#4:2 | A4:4")
HOOKS.update({0: GR_HOOK, 1: BG_HOOK, 2: DN_HOOK, 3: RO_HOOK})
# the free intro: the call, rubato on the pan flute (seconds, seconds, midi, slide_from)
RO_FREE = [(0.3, 0.6, nm("E4"), -1.0), (0.62, 0.95, nm("A4"), 0), (0.97, 1.3, nm("A4"), 0), (1.32, 1.62, nm("C#5"), 0),
           (1.64, 1.95, nm("C#5"), 0), (1.98, 2.3, nm("E5"), 0), (2.32, 2.62, nm("E5"), 0), (2.66, 4.6, nm("D5"), -1.0),
           (4.9, 5.15, nm("E4"), 0), (5.18, 5.42, nm("A4"), 0), (5.45, 5.7, nm("A4"), 0), (5.73, 5.98, nm("C#5"), 0),
           (6.0, 6.25, nm("C#5"), 0), (6.28, 6.55, nm("E5"), 0), (6.58, 6.85, nm("E5"), 0), (6.9, 7.6, nm("D5"), 0),
           (7.62, 7.95, nm("C#5"), 0), (7.98, 8.3, nm("B4"), 0), (8.35, 9.7, nm("A4"), -1.0)]


def nai(sec, notes, bus, gain=1.0, pan=0.0, breath=0.5):
    if not notes:
        return
    y = D.flute(notes, sec.n, breath=breath, vib=0.28, harm=(1.0, 0.14, 0.07, 0.02), chiff=0.9, att=0.035,
                seed=int(sec.rng.integers(1 << 20)), noise_q=1.1)
    sec.put(bus, y * 0.32, 0.0, gain, pan)


def compose_romania(sec):
    s = sec.name
    song = sec.song
    kit = song.kit
    ch = RO_CH[s]
    if s == "I":
        pad_part(sec, ch, cutoff=1400, attack=3.0, gain=0.8, lo=48)
        nai(sec, RO_FREE, "ctry", gain=1.1, pan=-0.1)
        drum_part(sec, kit, {"groove": [{}, {}, {}, {"c": "..............o."},
                                        {"t3": "o.o.o.o.x.x.x.x.", "k": "x.......x......."},
                                        {"t3": "x.x.x.x.xxxxXXXX", "s": "........ooxxxXXX", "k": "x...x...x...x.xx"}]})
        bass_part(sec, ch, ["_" * 16] * 4 + ["R---------------", "R.R.R.R.R.R.R.R."], lo=28)
        for side in "LR":
            rhythm_part(sec, ch, ["_" * 16] * 4 + ["m.m.m.m.m.m.m.m.", "m.m.m.m.mmmmX---"], side)
        return
    if s == "S":
        pad_part(sec, ch, cutoff=1500, attack=1.0, gain=0.75, lo=50)
        nai(sec, sec.timed(RO_NAI_S), "ctry", gain=1.0, pan=-0.15)
        arp_part(sec, ch, [0, None, 1, None, 2, None, 3, None, 4, None, 3, None, 2, None, 1, None], "scen", lo=52,
                 vel=0.42, bright=0.6, gain=0.5, pan=0.3)
        for b in range(sec.bars):
            drums(sec, kit, b, {"t3": "o.......o.......", "sh": "..g...g...g...g."}, prefix="s_")
        return
    pad_part(sec, ch, cutoff=1800, gain=0.6, lo=50)
    if s == "A":
        # verse: the song on the pan flute over the band
        nai(sec, sec.timed(RO_SONG), "ctry", gain=1.0, pan=-0.2)
        drum_part(sec, kit, {"groove": {"k": "x......xx.......", "s": "........x.......", "h": "x.o.x.o.x.o.x.o."},
                             "bars": {0: {"c": "x..............."}},
                             "fill": {"s": "........x.xxXxXX", "t2": "............x...", "t3": "..............x."}})
        bass_part(sec, ch, "R.R.R.R.R.R.R.R.", lo=28)
        for side in "LR":
            rhythm_part(sec, ch, "m.m.m.m.m.m.x---", side)
    elif s == "B":
        # chorus: the song an octave up on twin lead guitars (in thirds), the pan flute on top
        nai(sec, sec.timed(RO_HOOK), "ctry", gain=0.7, pan=-0.25, breath=0.4)
        sec.put("lead", D.lead_tone(sec.timed(RO_HOOK, legato=0.97), sec.n, gain=6.5, vib=0.25, seed=31), 0.0, 0.9, -0.12)
        harm = sec.timed(harmonize(RO_HOOK, scale_pcs(9, "maj"), -2), legato=0.97)
        sec.put("lead2", D.lead_tone(harm, sec.n, gain=6.5, vib=0.22, seed=34), 0.0, 0.55, 0.22)
        drum_part(sec, kit, {"groove": {"k": "x.....x.x.....x.", "s": "....x.......x...", "r": "x.x.x.x.x.x.x.x."},
                             "bars": {0: {"c": "x..............."}, 4: {"c2": "x..............."}, 6: {"c": "........x......."}},
                             "fill": {}})
        bass_part(sec, ch, "R.R.O.R.R.R.O.R.", lo=28)
        for side in "LR":
            rhythm_part(sec, ch, "X-------x---x-x-", side)
    elif s == "C":
        # bridge: the call as a huge half-time anthem, low lead + harmony, toms
        nai(sec, sec.timed(mel("A5:4 | A5:4 | F#5:4 | G#5:4 | A5:4 | A5:4 | F#5:4 | E5:4")), "ctry", gain=0.45, pan=0.3)
        sec.put("lead", D.lead_tone(sec.timed(RO_CALL, legato=0.99), sec.n, gain=6.5, vib=0.25, seed=32), 0.0, 0.85, -0.2)
        harm = sec.timed(harmonize(RO_CALL, scale_pcs(9, "maj"), -2), legato=0.99)
        sec.put("lead2", D.lead_tone(harm, sec.n, gain=6.5, vib=0.22, seed=33), 0.0, 0.55, 0.3)
        drum_part(sec, kit, {"groove": {"k": "x...x...x...x...", "s": "........x.......", "t3": "x..x..x.x..x..x.",
                                        "t2": "........o.......", "r": "x...x...x...x..."},
                             "bars": {0: {"c": "x..............."}},
                             "fill": {"s": "ggggooooxxxxXXXX", "t3": "x.x.x.x.........", "k": "x...x...x...x.x."}})
        bass_part(sec, ch, ["R-------R-------"] * 7 + ["R.R.R.R.R.R.R.R."], lo=28)
        for side in "LR":
            rhythm_part(sec, ch, ["X---------------"] * 7 + ["x.x.x.x.X.X.X.X."], side)


# ------------------------------------------------------------- stingers
def stinger(song, kind):
    """One bar + tail: a downbeat hit and a fill (zone) or a heroic two-chord rise (tower)."""
    song.sections["_st"] = 1
    sec = Sec(song, "_st", 9000 + song.idx * 10 + (kind == "tower"))
    kit = song.kit
    tonic = {0: "A", 1: "D", 2: "E", 3: "Am"}[song.idx]
    st = song.steps
    if kind == "zone":
        hit = "X" + "-" * (st - 1)
        drums(sec, kit, 0, {"c": "X" + "." * (st - 1), "k": "X" + "." * (st - 1), "s": "X" + "." * (st - 1)})
        tail = "." * (st // 2) + "xxoxXxXX"[: st - st // 2]
        drums(sec, kit, 0, {"t1": tail[:st], "t3": "." * (st - 2) + "XX"})
        chs = tonic
    else:
        pre = {0: "G", 1: "C", 2: "A", 3: "F"}[song.idx]
        chs = pre + "," + tonic
        hit = "X" + "-" * (st // 2 - 1) + "X" + "-" * (st - st // 2 - 1)
        drums(sec, kit, 0, {"c": "X" + "." * (st // 2 - 1) + "X" + "." * (st - st // 2 - 1),
                            "k": "X" + "." * (st // 2 - 1) + "X" + "." * (st - st // 2 - 1),
                            "s": "." * (st // 2 - 4) + "oxxX" + "." * (st - st // 2)})
    bass_part(sec, chs, hit, lo=28)
    for side in "LR":
        rhythm_part(sec, chs, hit, side)
    # country flourish: a quick run up the scale into the tonic
    root = {0: nm("A5"), 1: nm("D5"), 2: nm("E5"), 3: nm("A5")}[song.idx]
    mode = {0: "mix", 1: "mix", 2: "maj", 3: "maj"}[song.idx]
    sc = sorted({(root + s) % 12 for s in [0]} | set(scale_pcs(root % 12, mode)))
    run = []
    m = root - 12
    while len(run) < 7:
        m += 1
        if m % 12 in sc:
            run.append(m)
    t0 = sec.T(0) + song.bar * 0.5
    dt = song.bar * 0.5 / 8
    notes = [(t0 + i * dt, t0 + (i + 1) * dt * 0.95, p) for i, p in enumerate(run)] + [(t0 + 7 * dt, song.bar + 0.9, root)]
    if song.idx == 0:
        pluck_line(sec, notes, "lead", bright=0.85, t60=1.6, tremolo=song.beat / 4, vel=0.8)
    elif song.idx == 1:
        gaida(sec, notes, "lead", grace=False)
    elif song.idx == 2:
        for (a, b, p) in notes:
            sec.put("lead", D.modal_strike(float(D.mtof(p)), 2.0, 0.9, seed=p), a, 0.6)
    else:
        nai(sec, notes, "lead", gain=1.2)
    L = mix(song, sec)
    x = L[0] + L[1] + L[2] + L[3]
    del song.sections["_st"]
    return x


# ------------------------------------------------------------- the songs
def make_songs():
    hall = D.hall_ir(2.3, 0.022, 0.55, seed=1)
    hall_dark = D.hall_ir(2.8, 0.03, 0.4, seed=2)
    room = D.hall_ir(0.65, 0.006, 0.7, seed=3, er=0.6)
    plate = D.hall_ir(1.5, 0.012, 0.75, seed=4)
    spring = D.spring_ir(2.4)
    sections = lambda i_bars=4: {"I": i_bars, "A": 8, "B": 8, "C": 8, "S": 8}
    songs = [
        Song(0, "greece", "Amber Shore", 140.0, 4, 16, sections(),
             {"run": ["A", "A", "B", "B", "A", "A", "C", "B", "B"], "menu": ["A", "B", "A", "C"], "scenic": ["S", "A", "S", "B", "S", "C"]},
             {"gain": 3.2, "tone": 0.65, "room": room, "l2_ir": spring, "l2_wet": 0.3, "l3_ir": spring, "l3_wet": 0.42,
              "delay": 60 / 140 * 0.75, "delay_wet": 0.18, "hall": hall, "hall_wet": 0.35},
             compose_greece),
        Song(1, "bulgaria", "Lanternwood", 288.0, 7, 14, sections(),
             {"run": ["A", "A", "B", "B", "A", "A", "C", "C", "B", "B"], "menu": ["A", "B", "A", "C"], "scenic": ["S", "A", "S", "C", "S", "B"]},
             {"gain": 7.0, "tone": 0.5, "room": room, "l2_ir": plate, "l2_wet": 0.14, "l3_ir": hall, "l3_wet": 0.28,
              "delay": 60 / 288 * 2, "delay_wet": 0.22, "hall": hall_dark, "hall_wet": 0.35},
             compose_bulgaria),
        Song(2, "danube", "Mirrorwater", 252.0, 6, 12, sections(),
             {"run": ["A", "A", "B", "B", "A", "A", "C", "C", "B", "B"], "menu": ["A", "B", "A", "C"], "scenic": ["S", "A", "S", "C", "S", "B"]},
             {"gain": 4.5, "tone": 0.45, "room": room, "l2_ir": hall, "l2_wet": 0.25, "l3_ir": hall_dark, "l3_wet": 0.35,
              "delay": 60 / 252 * 1.5, "delay_wet": 0.42, "clean_delay": 60 / 252 * 1.5, "hall": hall_dark, "hall_wet": 0.4},
             compose_danube),
        Song(3, "romania", "Starfall Heights", 144.0, 4, 16, sections(6),
             {"run": ["A", "A", "B", "B", "A", "C", "B", "B", "B"], "menu": ["A", "B", "A", "C"], "scenic": ["S", "A", "S", "C", "S", "B"]},
             {"gain": 8.0, "tone": 0.5, "room": room, "l2_ir": plate, "l2_wet": 0.15, "l3_ir": hall, "l3_wet": 0.3,
              "delay": 60 / 144 * 0.75, "delay_wet": 0.25, "hall": hall_dark, "hall_wet": 0.4},
             compose_romania),
    ]
    for s in songs:
        s.kit = Kit(seed=s.idx + 1, tight=1.0 if s.idx != 3 else 1.15)
    return songs


# ------------------------------------------------------------- render, master, analyse
def width(x):
    m = (x[0] + x[1]) * 0.5
    s = (x[0] - x[1]) * 0.5
    em, es = np.sum(m ** 2), np.sum(s ** 2)
    corr = float(np.sum(x[0] * x[1]) / (np.sqrt(np.sum(x[0] ** 2) * np.sum(x[1] ** 2)) + 1e-12))
    return float(10 * np.log10((es + 1e-12) / (em + 1e-12))), corr


def bands(x):
    m = x.mean(axis=0)
    P = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(m.shape[0], 1.0 / SR)
    tot = P.sum() + 1e-12
    edges = [(0, 60), (60, 250), (250, 2000), (2000, 6000), (6000, 22050)]
    out = {f"{a}-{b}": round(float(P[(f >= a) & (f < b)].sum() / tot * 100), 1) for a, b in edges}
    out["centroid_hz"] = round(float((P * f).sum() / tot), 0)
    return out


def peak_db(x):
    return float(20 * np.log10(np.abs(x).max() + 1e-12))


def write_wav(path, x):
    x = np.clip(x, -1, 1)
    rng = np.random.default_rng(len(path))
    d = (rng.uniform(-0.5, 0.5, x.shape) + rng.uniform(-0.5, 0.5, x.shape)) / 32768.0
    pcm = np.round(np.clip(x + d, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.T.tobytes())


def render_song(song, out_dir, log):
    t0 = time.time()
    stems = {}
    for name in ["I", "A", "B", "C", "S"]:
        sec = Sec(song, name, seed=song.idx * 100 + ord(name))
        song.compose(sec)
        polish(sec)
        stems[name] = mix(song, sec)
        if DEBUG:
            log(f"    buses (LUFS, pre-fx): {sec.debug}")
        log(f"  {song.key} {name}: {sec.bars} bars, {sec.len:.1f} s  ({time.time() - t0:.0f} s)")
    run = ["A", "B", "C"]
    gains = {}
    for k in range(LAYERS):
        cat = np.concatenate([stems[s][k] for s in run + ["I"] if np.abs(stems[s][k]).max() > 1e-5], axis=1)
        lu = D.lufs(cat)
        gains[k] = 10 ** ((T_LAYER[k] - lu) / 20) if lu > -69 else 1.0
    for s in stems:
        if s == "S":
            continue
        for k in range(LAYERS):
            stems[s][k] = stems[s][k] * gains[k]
        # L0 is also the menu music: every section at the same loudness
        lu0 = D.lufs(stems[s][0])
        if lu0 > -69:
            stems[s][0] = stems[s][0] * 10 ** ((T_LAYER[0] - lu0) / 20)
    full = np.concatenate([sum(stems[s]) for s in run], axis=1)
    g_full = 10 ** ((T_FULL - D.lufs(full)) / 20)
    for s in stems:
        if s == "S":
            continue
        for k in range(LAYERS):
            stems[s][k] = stems[s][k] * g_full
    # scenic: its own target (L0 only, a complete arrangement)
    gs = 10 ** ((T_SCENIC - D.lufs(stems["S"][0])) / 20)
    stems["S"] = [stems["S"][0] * gs] + [np.zeros_like(stems["S"][0])] * 3
    # one limiter curve per section, shared by all its layers (the layers still sum to the limited mix)
    lim = {}
    for s in stems:
        g = D.limiter_gain(sum(stems[s]), CEILING)
        lim[s] = float(20 * np.log10(g.min()))
        stems[s] = [x * g for x in stems[s]]
    # stingers
    stings = {}
    for kind in ("zone", "tower"):
        x = stinger(song, kind)
        x = x * 10 ** ((T_STINGER - D.lufs(x)) / 20)
        x = x * D.limiter_gain(x, CEILING)
        stings[kind] = x
    # analysis + files
    an = {"title": song.title, "bpm": song.bpm, "bpb": song.bpb, "bar_s": song.bar, "layer_gain_db": {}, "sections": {}}
    for k in range(LAYERS):
        an["layer_gain_db"][k] = round(20 * np.log10(gains[k] * g_full), 2)
    present = {}
    for s, Ls in stems.items():
        row = {"limiter_min_db": round(lim[s], 2)}
        mixall = sum(Ls)
        row["full"] = {"lufs": round(D.lufs(mixall), 2), "peak_db": round(peak_db(mixall), 2),
                       "side_mid_db": round(width(mixall)[0], 2), "corr": round(width(mixall)[1], 3), "bands": bands(mixall)}
        present[s] = []
        for k in range(LAYERS):
            x = Ls[k]
            on = np.abs(x).max() > 10 ** (-60 / 20)
            present[s].append(bool(on))
            if not on:
                continue
            wdb, corr = width(x)
            row[f"L{k}"] = {"lufs": round(D.lufs(x), 2), "peak_db": round(peak_db(x), 2),
                            "side_mid_db": round(wdb, 2), "corr": round(corr, 3), "bands": bands(x)}
            write_wav(os.path.join(out_dir, f"b{song.idx}_{s}_L{k}.wav"), x)
        an["sections"][s] = row
    # run-state mixes (what the game plays): L0+L1, L0+L1+L2, all
    for label, ks_ in (("L0+L1", [0, 1]), ("L0+L1+L2", [0, 1, 2]), ("all", [0, 1, 2, 3])):
        cat = np.concatenate([sum(stems[s][k] for k in ks_) for s in run], axis=1)
        an.setdefault("run_mix_lufs", {})[label] = round(D.lufs(cat), 2)
    for s in run:
        if present[s][3] and present[s][1]:
            an.setdefault("lead_minus_drums_lu", {})[s] = round(D.lufs(stems[s][3]) - D.lufs(stems[s][1]), 2)
    an["stingers"] = {}
    for kind, x in stings.items():
        write_wav(os.path.join(out_dir, f"b{song.idx}_st_{kind}.wav"), x)
        an["stingers"][kind] = {"lufs": round(D.lufs(x), 2), "peak_db": round(peak_db(x), 2), "len_s": round(x.shape[1] / SR, 2)}
    # Scenic View alternates its own arrangement with the L0 of the other sections:
    # the player lifts those by this much so the level stays even (about +5 dB)
    l0 = np.concatenate([stems[s][0] for s in ("A", "B", "C")], axis=1)
    scenic_boost = round(T_SCENIC - D.lufs(l0), 2)
    an["scenic_boost_db"] = scenic_boost
    man = {"idx": song.idx, "key": song.key, "title": song.title, "bpm": song.bpm, "bpb": song.bpb,
           "bar_s": song.bar, "tail_s": TAIL, "scenic_boost_db": scenic_boost,
           "sections": {s: {"bars": song.sections[s], "layers": present[s]} for s in stems},
           "forms": song.forms, "stingers": list(stings.keys())}
    log(f"  {song.key}: done in {time.time() - t0:.0f} s")
    return man, an, stems, stings


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    only = None
    if "--only" in sys.argv:
        only = [int(v) for v in sys.argv[sys.argv.index("--only") + 1].split(",")]
    songs = make_songs()
    mans, ans = [], []
    for song in songs:
        if only is not None and song.idx not in only:
            continue
        print(f"rendering {song.idx} {song.key} ({song.title})", flush=True)
        man, an, _, _ = render_song(song, out, lambda m: print(m, flush=True))
        mans.append(man)
        ans.append(an)
    with open(os.path.join(out, "manifest.json"), "w") as f:
        json.dump(mans, f, indent=1)
    with open(os.path.join(out, "analysis.json"), "w") as f:
        json.dump(ans, f, indent=1)


if __name__ == "__main__":
    main()
