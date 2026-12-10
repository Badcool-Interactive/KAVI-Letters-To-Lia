#!/usr/bin/env python3
"""KAVI: Letters to Lia, the story score (0.8.46). Original; rendered offline in
code with rockdsp.py. One leitmotif, the "goodnight" phrase (A major, 72 BPM):

    part A (2 bars):  E C# B A | B(1.5) C#(.5) E(2)      -> rising, open on E
    part B (2 bars):  F# E C# B | A(3)                   -> falls home to A

  The phrase is only fully resolved (part B landing on A) in st_ending and
  st_end. Every other cue states it "open": part B lifts to C# (or E) instead.

Cues (all stereo, 44.1 kHz, ~ -18 LUFS, peak <= -1 dBFS):

  st_tender   LOOP 8 bars  A major  Romance, the goodnights. Music box states the
              motif, warm felt piano arpeggios, soft string pad. Gentle, intimate.
  st_playful  LOOP 8 bars  A major  Practical, clumsy Kavi. Pizzicato, staccato
              piano on the off-beats, a clarinet-like answer (with little
              stumbling grace notes), the motif played bouncily.
  st_silent   LOOP 8 bars  F# minor  The network falls silent. Low hum and pad,
              very sparse single piano notes, a music-box fragment that breaks
              off. Lonely, not scary (quiet by ~3 dB).
  st_courage  LOOP 8 bars  A major  Kavi decides to go. Plucked/piano ostinato,
              strings rising stepwise, soft frame-drum heartbeat, the motif in a
              brave major form ending on the high E. Setting off at dawn.
  st_tower    LOOP 8 bars  A major  A tower comes back online. Celesta/bell
              strikes in call and answer, strings carry the motif, bright, wonder.
  st_ending   LOOP 16 bars A major  The reunion in person. Piano, music box and
              strings build; strings, choir, bells and a gentle timpani give the
              complete motif with its resolution; the coda rings on.
  st_end      ONE-SHOT ~13 s A major  Final cadence for "The End": the last phrase
              (F# E C# B A), a big warm A major chord, bells, ringing out to silence.

Loops are rendered with their reverb tail, the tail is folded (wrapped) onto the
start and cut to exactly N bars (N*4*60/72 s, to the sample); the master is
processed on a 3x tiled copy, so the seam is continuous.

Usage (from the repo root):
  uv run --with numpy python tools/music/story_suite.py [OUT_DIR] [cue ...]
Default OUT_DIR = assets/music/story. Needs ffmpeg (libvorbis) on PATH.
Deterministic (fixed seeds).
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rockdsp as D  # noqa: E402

SR = D.SR
BPM = 72.0
BEAT = 60.0 / BPM
BAR = BEAT * 4
TAIL = 6.0
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nm(s):
    v = NOTE[s[0]]
    i = 1
    while i < len(s) and s[i] in "#b":
        v += 1 if s[i] == "#" else -1
        i += 1
    return 12 * (int(s[i:]) + 1) + v


mtof = D.mtof
TRI = {"A": [57, 61, 64], "E": [52, 56, 59], "F#m": [54, 57, 61], "D": [50, 54, 57],
       "C#m": [49, 52, 56], "Bm": [47, 50, 54]}

# the goodnight motif, base octave E4 (shift +12 for E5)
MA = [(64, 1), (61, 1), (59, 1), (57, 1), (59, 1.5), (61, 0.5), (64, 2)]
MB = [(66, 1), (64, 1), (61, 1), (59, 1), (57, 3), (None, 1)]          # resolved
MB_OPEN = [(66, 1), (64, 1), (61, 1), (59, 1), (61, 3), (None, 1)]     # lifts to C#
MB_BRAVE = [(66, 1), (64, 1), (61, 1), (59, 1), (64, 3), (None, 1)]    # lands on E


class Cue:
    def __init__(self, bars, loop=True, seconds=None):
        self.bars = bars
        self.loop = loop
        self.L = int(round(bars * BAR * SR)) if loop else int(seconds * SR)
        self.N = self.L + (int(TAIL * SR) if loop else 0)
        self.layers = {}
        self.wet = {}

    def T(self, bar, beat=0.0):
        return bar * BAR + beat * BEAT

    def layer(self, name, wet):
        if name not in self.layers:
            self.layers[name] = np.zeros((2, self.N))
            self.wet[name] = wet
        return self.layers[name]

    def put(self, name, x, t0, gain=1.0, p=0.0, wet=0.3):
        buf = self.layer(name, wet)
        if x.ndim == 1:
            x = D.pan(x, p)
        i = int(round(t0 * SR))
        if i >= self.N:
            return
        n = min(x.shape[1], self.N - i)
        buf[:, i:i + n] += x[:, :n] * gain

    def add(self, name, x, gain=1.0, wet=0.3):
        self.layer(name, wet)[:] += x[:, :self.N] * gain

    def phrase(self, bar, notes, shift=0, stretch=1.0, shorten=0.98):
        out, t = [], self.T(bar)
        for m, d in notes:
            if m is not None:
                out.append((t, t + d * BEAT * stretch * shorten, m + shift))
            t += d * BEAT * stretch
        return out


# ------------------------------------------------------------------ voices
def piano(m, dur, vel=0.7, seed=0):
    f0 = mtof(m)
    n = int((dur + 2.5) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(1, 14):
        fk = k * f0 * np.sqrt(1 + 0.00035 * k * k)
        if fk > 9000:
            break
        a = (1.0 / k ** 1.25) * (0.6 + 0.4 * vel) ** (k * 0.25)
        y += a * np.sin(2 * np.pi * fk * t + k) * np.exp(-t * (0.9 + 0.55 * k + f0 / 600.0))
    y *= np.where(t > dur, np.exp(-(t - dur) / 0.25), 1.0) * np.minimum(t / 0.006, 1.0)
    rng = np.random.default_rng(seed)
    nt = int(0.02 * SR)
    y[:nt] += rng.standard_normal(nt) * np.exp(-np.arange(nt) / (0.004 * SR)) * 0.05
    return y * vel * 0.32


def musicbox(m, vel=0.6):
    f0 = mtof(m)
    t = np.arange(int(3.2 * SR)) / SR
    y = (np.sin(2 * np.pi * f0 * t) * np.exp(-t / 1.4)
         + 0.35 * np.sin(2 * np.pi * f0 * 2.0 * t) * np.exp(-t / 0.5)
         + 0.18 * np.sin(2 * np.pi * f0 * 5.93 * t) * np.exp(-t / 0.12))
    return y * np.minimum(t / 0.002, 1.0) * vel * 0.25


def bell(m, vel=0.6, t60=4.0):
    """Soft tubular bell: inharmonic partials, gentle attack."""
    f0 = mtof(m)
    t = np.arange(int(t60 * SR)) / SR
    y = np.zeros(t.size)
    for r, a, d in ((1.0, 1.0, 1.0), (2.0, 0.5, 0.7), (2.76, 0.35, 0.45), (5.4, 0.15, 0.25), (8.9, 0.06, 0.12)):
        if f0 * r < 12000:
            y += a * np.sin(2 * np.pi * f0 * r * t) * np.exp(-t / (t60 / 6.9 * d * 1.6))
    return y * np.minimum(t / 0.004, 1.0) * vel * 0.18


def celesta(m, vel=0.6):
    return D.modal_strike(mtof(m + 12), 3.0, vel=vel * 0.5, seed=m, strings=2, hard=0.85, t60=2.4)


def pizz(m, vel=0.7, seed=0):
    return D.ks(mtof(m), 1.0, vel=vel, bright=0.35, t60=0.5, seed=seed) * 0.5


def bowed(notes, n, gain=1.0, vib=0.18, bright=0.6, seed=0):
    """Bowed string section. notes: (t0, t1, midi)."""
    out = np.zeros((2, n))
    if not notes:
        return out
    rng = np.random.default_rng(seed)
    t = np.arange(n) / SR
    env = np.zeros(n)
    for a, b, m in notes:
        i0, i1 = int(a * SR), min(n, int((b + 0.6) * SR))
        if i0 >= n:
            continue
        tt = t[i0:i1] - a
        e = np.minimum(tt / 0.2, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.3), 1.0)
        env[i0:i1] = np.maximum(env[i0:i1], e)
    for v in range(4):
        det = rng.uniform(-0.08, 0.08)
        f = D.pitch_track([(a, b, m + det) for a, b, m in notes], n, glide=0.08, vib_depth=vib,
                          vib_rate=5.2 + v * 0.3, vib_delay=0.3)
        amps = [(1.0 / k) * (bright ** (k * 0.15)) for k in range(1, 24)]
        out += D.pan(D.additive(f, amps, max_f=7500) * env, -0.5 + v / 3.0)
    out = D.eq(out, [("hp", 180, 0.7), ("pk", 1200, 1.0, 2.0), ("lp", 4800, 0.7)])
    return out * gain * 0.06


def clarinet(notes, n, gain=1.0, seed=0):
    """Woody clarinet-like reed: odd harmonics, soft breath, tiny vibrato late in each note."""
    rng = np.random.default_rng(seed)
    t = np.arange(n) / SR
    env = np.zeros(n)
    for a, b, m in notes:
        i0, i1 = int(a * SR), min(n, int((b + 0.12) * SR))
        if i0 >= n:
            continue
        tt = t[i0:i1] - a
        e = np.minimum(tt / 0.03, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.05), 1.0)
        env[i0:i1] = np.maximum(env[i0:i1], e)
    f = D.pitch_track(notes, n, glide=0.012, vib_depth=0.05, vib_rate=5.0, vib_delay=0.5)
    amps = [1.0, 0, 0.45, 0, 0.22, 0, 0.12, 0, 0.06, 0, 0.03]
    y = D.additive(f, amps, max_f=6000) + 0.02 * rng.standard_normal(n)
    y = D.eq(y * env, [("hp", 140, 0.7), ("lp", 3200, 0.7)])
    return D.pan(y, 0.35) * gain * 0.11


def hum_tone(n, f0, gain, lfo_cycles, L):
    """Low hum; the slow swell completes whole cycles per loop so it is seamless."""
    t = np.arange(n) / SR
    lfo = 0.75 + 0.25 * np.sin(2 * np.pi * lfo_cycles * t / (L / SR))
    y = (np.sin(2 * np.pi * f0 * t) + 0.35 * np.sin(2 * np.pi * f0 * 2.0 * t + 1)
         + 0.12 * np.sin(2 * np.pi * f0 * 3.0 * t + 2)) * lfo
    return D.pan(y * gain, 0.0)


def strpad(cue, chords, cutoff=1800, voices=5, attack=1.2, gain=0.04, seed=0, octave=12):
    """chords: list of (bar0, bar1, notes). Slight overlap so the swell never dips."""
    ch = [(cue.T(a), cue.T(b) + 0.6, [x + octave for x in notes]) for a, b, notes in chords]
    cue.add("str", D.pad(ch, cue.N, cutoff=cutoff, voices=voices, attack=attack, seed=seed), gain, wet=0.4)


# ------------------------------------------------------------------ mastering
def fold(x, L):
    y = np.zeros((2, L))
    for i in range(0, x.shape[1], L):
        seg = x[:, i:i + L]
        y[:, :seg.shape[1]] += seg
    return y


def finish(cue, rt60=2.6, target=-18.0, seed=21, dark=0.5):
    hall = D.hall_ir(rt60, 0.03, dark, seed=seed)
    dry = sum(cue.layers.values())
    send = sum(buf * cue.wet[k] for k, buf in cue.layers.items())
    wet = D.conv(send, hall)
    total = max(dry.shape[1], wet.shape[1])
    mix = D.fit(dry, total) + D.fit(wet, total)
    if cue.loop:
        x = fold(mix, cue.L)
        x3 = np.tile(x, (1, 3))
    else:
        x3 = D.fit(mix, cue.L)
    x3 = D.eq(x3, [("hp", 32, 0.7)])
    x3 = D.compress(x3, thr_db=-24, ratio=2.0, att_hz=16)
    lo, hi = (cue.L, 2 * cue.L) if cue.loop else (0, cue.L)
    for _ in range(4):
        lu = D.lufs(x3[:, lo:hi])
        x3 = x3 * 10 ** ((target - lu) / 20)
        x3 = x3 * D.limiter_gain(x3, ceiling_db=-1.6)
    x = x3[:, lo:hi].copy()
    if not cue.loop:
        f = int(0.005 * SR)
        x[:, :f] *= np.linspace(0, 1, f)
        g = int(3.0 * SR)
        x[:, -g:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, g)))
    return x


# ------------------------------------------------------------------ the cues
def chords_of(names):
    return [(b, b + 1, TRI[c]) for b, c in enumerate(names)]


def arp(cue, names, pat, vel, seed, p=-0.15, bars=None, pcs="pno", lo=0):
    """Piano arpeggio, pat = indices into [root-12, 3rd, 5th, root+12, ...] per eighth."""
    for b, c in enumerate(names):
        if bars and b not in bars:
            continue
        tri = TRI[c]
        pool = [tri[0] - 12, tri[1], tri[2], tri[0] + 12, tri[1] + 12, tri[2] + 12]
        for k, i in enumerate(pat):
            if i is not None:
                cue.put(pcs, piano(pool[i], BEAT * 0.6, vel * (1.0 if k % 4 == 0 else 0.8), seed=seed + b * 16 + k),
                        cue.T(b, k * 0.5), 1.0, p, wet=0.35)


def tender():
    c = Cue(8)
    names = ["A", "E", "F#m", "D", "A", "E", "D", "E"]
    for t0, _, m in c.phrase(0, MA, 12):
        c.put("box", musicbox(m, 0.55), t0, 1.0, 0.15, wet=0.3)
    for t0, _, m in c.phrase(2, MB_OPEN, 12):
        c.put("box", musicbox(m, 0.5), t0, 1.0, 0.15, wet=0.3)
    for t0, d, m in c.phrase(4, MA, 0):
        c.put("pno", piano(m + 12, d - t0, 0.5, seed=int(t0 * 10)), t0, 1.0, 0.1, wet=0.35)
    for t0, d, m in c.phrase(6, MB_OPEN, 0):
        c.put("pno", piano(m + 12, d - t0, 0.48, seed=int(t0 * 10)), t0, 1.0, 0.1, wet=0.35)
    for t0, _, m in c.phrase(6, MB_OPEN, 12, 1.0):
        c.put("box", musicbox(m, 0.3), t0 + BEAT * 0.5, 1.0, 0.3, wet=0.4)
    arp(c, names, [0, 1, 2, 3, 2, 1, 2, 1], 0.32, 100)
    strpad(c, [(b, b + 1, TRI[n]) for b, n in enumerate(names)], cutoff=1700, attack=1.3, gain=0.045)
    c.add("str", bowed(c.phrase(4, MA, 12) + c.phrase(6, MB_OPEN, 12), c.N, gain=0.6, vib=0.16, seed=1), 1.0, wet=0.4)
    return finish(c, 2.8)


def playful():
    c = Cue(8)
    names = ["A", "D", "A", "E", "A", "D", "E", "E"]
    for b, n in enumerate(names):
        tri = TRI[n]
        pat = [tri[0], None, tri[2], None, tri[1], None, tri[2], None]
        if b % 2:
            pat = [tri[0], tri[2], None, tri[1], None, tri[2], tri[0] + 12, None]
        for k, m in enumerate(pat):
            if m is not None:
                c.put("pz", pizz(m, 0.75, seed=b * 8 + k), c.T(b, k * 0.5), 1.0, -0.3 + 0.6 * (k % 2), wet=0.2)
        for beat in (1.5, 3.5):
            for j, m in enumerate(tri):
                c.put("pno", piano(m + 12, BEAT * 0.25, 0.3, seed=200 + b * 8 + j), c.T(b, beat), 1.0, 0.1, wet=0.2)
        c.put("pno", piano(tri[0] - 12, BEAT * 0.6, 0.4, seed=b), c.T(b), 1.0, -0.1, wet=0.2)
    # the motif, bouncy: short staccato notes on the music box and pizzicato
    for t0, d, m in c.phrase(0, MA, 12, shorten=0.5):
        c.put("box", musicbox(m, 0.5), t0, 1.0, 0.2, wet=0.2)
        c.put("pz", pizz(m - 12, 0.8, seed=int(t0 * 7)), t0, 0.9, -0.2, wet=0.2)
    for t0, d, m in c.phrase(4, MA, 12, shorten=0.5):
        c.put("pno", piano(m, 0.3, 0.55, seed=int(t0 * 9)), t0, 1.0, 0.1, wet=0.2)
        c.put("box", musicbox(m + 12, 0.3), t0, 1.0, 0.3, wet=0.2)
    # the clarinet answers; small stumbling grace notes
    cl = []
    for bar in (2, 6):
        notes = c.phrase(bar, MB_OPEN, 12, shorten=0.8)
        for i, (a, b, m) in enumerate(notes):
            if i in (0, 4):
                cl.append((a - 0.09, a, m - 1))
            cl.append((a, b, m))
    c.add("cl", clarinet(cl, c.N, 1.0, seed=3), 1.0, wet=0.3)
    strpad(c, [(0, 4, TRI["A"]), (4, 8, TRI["D"])], cutoff=1300, attack=1.0, gain=0.02, octave=0)
    return finish(c, 2.0)


def silent():
    c = Cue(8)
    names = ["F#m", "F#m", "D", "D", "C#m", "C#m", "E", "F#m"]
    pads = [(0, 2, TRI["F#m"]), (2, 4, TRI["D"]), (4, 6, TRI["C#m"]), (6, 7, TRI["E"]), (7, 8, TRI["F#m"])]
    ch = [(c.T(a), c.T(b) + 1.0, [x - 12 for x in notes[:2]] + [notes[0]]) for a, b, notes in pads]
    c.add("str", D.pad(ch, c.N, cutoff=600, voices=4, attack=2.2, detune=0.06, seed=5), 0.05, wet=0.5)
    c.add("hum", hum_tone(c.N, mtof(nm("F#2")), 0.035, 2, c.L), 1.0, wet=0.4)
    c.add("hum", hum_tone(c.N, mtof(nm("C#3")) * 1.0015, 0.015, 1, c.L), 1.0, wet=0.4)
    # a music-box fragment that does not finish: E C# B ... then silence
    for i, (m, d) in enumerate([("E5", 0), ("C#5", 1.25), ("B4", 2.7)]):
        c.put("box", musicbox(nm(m), 0.38 - 0.06 * i), c.T(1, 0.5 + d), 1.0, 0.25, wet=0.6)
    for i, (m, d) in enumerate([("E5", 0), ("C#5", 1.5)]):
        c.put("box", musicbox(nm(m), 0.26 - 0.06 * i), c.T(5, 1.0 + d), 1.0, 0.25, wet=0.6)
    for bar, beat, m, v in ((0, 0.0, "F#3", 0.4), (2, 1.5, "A3", 0.3), (3, 3.0, "C#4", 0.28),
                            (5, 0.0, "E3", 0.3), (6, 2.0, "G#3", 0.26), (7, 1.0, "F#3", 0.3)):
        c.put("pno", piano(nm(m), BEAT * 3.0, v, seed=bar * 7), c.T(bar, beat), 1.0, 0.0, wet=0.5)
    return finish(c, 3.4, target=-21.0, dark=0.3)


def courage():
    c = Cue(8)
    names = ["A", "E", "F#m", "D", "A", "E", "D", "E"]
    # ostinato: plucks and piano interlock
    for b, n in enumerate(names):
        tri = TRI[n]
        seq = [tri[0], tri[2], tri[1] + 12, tri[2]] * 2
        for k, m in enumerate(seq):
            v = 0.34 + 0.02 * b
            c.put("pz", D.ks(mtof(m + 12), 0.8, vel=0.6, bright=0.5, t60=0.9, seed=b * 8 + k) * 0.45,
                  c.T(b, k * 0.5), 1.0, -0.35 + 0.1 * (k % 4), wet=0.25)
            if k % 2 == 0:
                c.put("pno", piano(m, BEAT * 0.7, v, seed=300 + b * 8 + k), c.T(b, k * 0.5), 1.0, 0.1, wet=0.3)
        c.put("pno", piano(tri[0] - 12, BEAT * 2, 0.4, seed=b), c.T(b), 1.0, 0.0, wet=0.3)
    # strings rise stepwise through the eight bars
    rise = [(0, 2, nm("A4")), (2, 4, nm("B4")), (4, 6, nm("C#5")), (6, 8, nm("E5"))]
    c.add("str", bowed([(c.T(a), c.T(b), m) for a, b, m in rise], c.N, gain=0.9, vib=0.2, seed=2), 1.0, wet=0.4)
    strpad(c, [(b, b + 1, TRI[n] + [TRI[n][0] + 12]) for b, n in enumerate(names)], cutoff=1500 + 0, attack=0.8, gain=0.04)
    # the motif, brave: strings, an octave up, landing high on E
    c.add("str", bowed(c.phrase(2, MA, 12) + c.phrase(4, MB_BRAVE, 12), c.N, gain=1.0, vib=0.22, seed=4), 1.0, wet=0.4)
    for t0, d, m in c.phrase(6, MA, 12):
        c.put("bell", bell(m + 12, 0.4, 3.0), t0, 1.0, 0.3, wet=0.5)
    # heartbeat: lub-dub on every beat, growing
    for b in range(8):
        for k in range(4):
            v = 0.35 + 0.04 * b
            c.put("perc", D.frame_drum(v, seed=b * 4 + k) * 0.5, c.T(b, k), 1.0, 0.0, wet=0.2)
            c.put("perc", D.frame_drum(v * 0.6, seed=b * 4 + k + 50) * 0.35, c.T(b, k + 0.34), 1.0, 0.0, wet=0.2)
    return finish(c, 2.6)


def tower():
    c = Cue(8)
    names = ["A", "D", "A", "E", "F#m", "D", "E", "E"]
    strpad(c, [(b, b + 1, TRI[n]) for b, n in enumerate(names)], cutoff=2200, attack=0.9, gain=0.05)
    c.add("str", bowed(c.phrase(0, MA, 12) + c.phrase(2, MB_OPEN, 12), c.N, gain=0.9, vib=0.2, seed=6), 1.0, wet=0.4)
    c.add("str", bowed(c.phrase(4, MA, 0) + c.phrase(6, MB_OPEN, 0), c.N, gain=0.5, vib=0.2, seed=7), 1.0, wet=0.4)
    # celesta arpeggios, a signal that keeps trying
    for b, n in enumerate(names):
        tri = TRI[n]
        pool = [tri[0] + 12, tri[1] + 12, tri[2] + 12, tri[0] + 24]
        for k, i in enumerate([0, 1, 2, 3, 2, 1, 2, 3]):
            v = 0.42 if k % 4 == 0 else 0.3
            c.put("bell", celesta(pool[i], v), c.T(b, k * 0.5), 1.0, -0.4 + 0.8 * (k % 2) * 0.5 + 0.1, wet=0.5)
        c.put("pno", piano(tri[0] - 12, BEAT * 2.5, 0.38, seed=40 + b), c.T(b), 1.0, 0.0, wet=0.3)
    # call and answer: the tower speaks (low bell), Kavi replies (high)
    for t0, _, m in c.phrase(4, MA[:4], 12):
        c.put("bell", bell(m + 12, 0.5), t0, 1.0, -0.3, wet=0.5)
    for t0, _, m in c.phrase(5, MA[:4], 24, 0.75):
        c.put("bell", bell(m, 0.4, 3.0), t0 + BEAT * 0.5, 1.0, 0.4, wet=0.5)
    for t0, _, m in c.phrase(6, MB_OPEN, 12):
        c.put("bell", bell(m + 12, 0.45), t0, 1.0, 0.0, wet=0.5)
    return finish(c, 2.6, dark=0.7)


def ending():
    c = Cue(16)
    names = ["A", "E", "F#m", "D", "A", "E", "D", "E", "A", "E", "F#m", "A", "D", "E", "A", "A"]
    # first half: piano and music box, strings arrive
    for t0, d, m in c.phrase(0, MA, 12):
        c.put("box", musicbox(m, 0.5), t0, 1.0, 0.15, wet=0.3)
    for t0, d, m in c.phrase(2, MB_OPEN, 12):
        c.put("box", musicbox(m, 0.45), t0, 1.0, 0.15, wet=0.3)
    arp(c, names, [0, 1, 2, 3, 2, 1, 2, 1], 0.34, 400, bars=range(0, 16))
    c.add("str", bowed(c.phrase(4, MA, 12) + c.phrase(6, MB_OPEN, 12), c.N, gain=0.85, vib=0.2, seed=11), 1.0, wet=0.4)
    for t0, d, m in c.phrase(4, MA, 0) + c.phrase(6, MB_OPEN, 0):
        c.put("pno", piano(m + 12, d - t0, 0.5, seed=int(t0 * 11)), t0, 1.0, 0.1, wet=0.35)
    # the full reprise: strings, piano, choir; the motif resolves to A on bar 11
    full = c.phrase(8, MA, 12) + c.phrase(10, MB, 12)
    c.add("str", bowed(full, c.N, gain=1.25, vib=0.24, seed=12), 1.0, wet=0.45)
    c.add("str", bowed(c.phrase(8, MA, 0) + c.phrase(10, MB, 0), c.N, gain=0.8, vib=0.22, seed=13), 1.0, wet=0.45)
    for t0, d, m in full:
        c.put("pno", piano(m, d - t0, 0.6, seed=int(t0 * 13)), t0, 1.0, 0.1, wet=0.35)
    for t0, d, m in c.phrase(8, MA, 24, 1.0) + c.phrase(10, MB, 24, 1.0):
        c.put("bell", bell(m, 0.28, 3.0), t0, 1.0, 0.3, wet=0.5)
    for part in (1, 2):
        ch = [(c.T(b), c.T(b + 1) + 0.15, TRI[names[b]][part] + 12) for b in range(8, 16)]
        c.add("str", D.choir(ch, c.N, voices=5, seed=15 + part), 0.6, wet=0.5)
    strpad(c, [(b, b + 1, TRI[n] + [TRI[n][0] - 12]) for b, n in enumerate(names)], cutoff=2000, attack=1.0, gain=0.05)
    strpad(c, [(8, 12, [x + 12 for x in TRI["A"]])], cutoff=2400, attack=0.9, gain=0.03, octave=0)
    # coda: the last notes echo in bells, a soft timpani underneath
    for i, m in enumerate(("C#6", "B5", "A5")):
        c.put("bell", bell(nm(m), 0.45, 5.0), c.T(13, 2 + i * 1.5), 1.0, 0.1 + 0.1 * i, wet=0.5)
    for bar, v in ((8, 0.28), (11, 0.34), (14, 0.3)):
        c.put("perc", D.boom() * 0.6, c.T(bar), v, 0.0, wet=0.3)
    c.put("bell", bell(nm("A6"), 0.4, 6.0), c.T(15, 0), 1.0, 0.0, wet=0.5)
    return finish(c, 3.0)


def the_end():
    secs = 13.0
    c = Cue(1, loop=False, seconds=secs)
    c.N = int(secs * SR)
    last = c.phrase(0, MB, 12, 1.0)[:4]
    for t0, d, m in last:
        c.put("pno", piano(m, 0.9, 0.5, seed=int(t0 * 3)), t0, 1.0, 0.1, wet=0.35)
        c.put("box", musicbox(m + 12, 0.4), t0, 1.0, 0.2, wet=0.35)
    c.add("str", bowed(last, c.N, gain=0.9, vib=0.2, seed=21), 1.0, wet=0.45)
    hit = c.T(1)
    c.add("str", bowed([(hit, hit + 6.5, m) for m in (57, 69, 73, 76)], c.N, gain=1.2, vib=0.22, seed=22), 1.0, wet=0.45)
    for m in (33, 45, 57, 61, 64, 69, 73, 76):
        c.put("pno", piano(m, 5.0, 0.55, seed=900 + m), hit + 0.02 * (m % 5), 1.0, 0.0, wet=0.4)
    for i, m in enumerate((69, 73, 76)):
        c.add("str", D.choir([(hit, hit + 5.5, m)], c.N, voices=5, seed=23 + i), 0.6, wet=0.5)
    c.add("str", D.pad([(hit, hit + 6.0, [45, 57, 61, 64, 69])], c.N, cutoff=2200, voices=6, attack=0.5, seed=24), 0.06, wet=0.5)
    c.put("perc", D.boom() * 0.7, hit, 0.35, 0.0, wet=0.3)
    for i, m in enumerate(("A5", "E6", "A6", "C#7")):
        c.put("bell", bell(nm(m), 0.5 - 0.06 * i, 7.0), hit + 0.12 * i, 1.0, -0.3 + 0.2 * i, wet=0.5)
    return finish(c, 3.2)


CUES = {"st_tender": (tender, 8), "st_playful": (playful, 8), "st_silent": (silent, 8),
        "st_courage": (courage, 8), "st_tower": (tower, 8), "st_ending": (ending, 16), "st_end": (the_end, 0)}


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(np.round(np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    args = sys.argv[1:]
    out_dir = "assets/music/story"
    if args and not args[0].startswith("st_"):
        out_dir = args.pop(0)
    names = args or list(CUES)
    os.makedirs(out_dir, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name in names:
            fn, bars = CUES[name]
            x = fn()
            if bars:
                assert x.shape[1] == int(round(bars * BAR * SR)), x.shape
            wav = os.path.join(tmp, name + ".wav")
            write_wav(wav, x)
            ogg = os.path.join(out_dir, name + ".ogg")
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                            "-ar", str(SR), "-ac", "2", ogg], check=True)
            print(f"{name}: {x.shape[1] / SR:.3f} s, {D.lufs(x):.1f} LUFS, peak "
                  f"{20 * np.log10(np.abs(x).max()):.2f} dBFS", flush=True)


if __name__ == "__main__":
    main()
