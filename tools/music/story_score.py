#!/usr/bin/env python3
"""KAVI story score: "Beneath the same sky" (0.8.45, PROVISIONAL), the music of
the Director's Cut opening. Original; rendered offline in code with the same
DSP as the rock score (rockdsp.py). 72 BPM, A major, about 130 s, synced to
the film's beats (scripts/story/film.gd):

  bars  0-5   (0-20 s)    music box alone: the goodnight motif
  bars  6-11  (20-40 s)   piano takes the theme (his goodnight, her heart)
  bars 12-15  (40-53 s)   playful pizzicato (the work schedule)
  bars 16-19  (53-67 s)   strings sing the theme (a hundred letters, five more minutes)
  bars 20-23  (67-80 s)   light and tender (prince charming, "silly robot")
  bars 24-27  (80-93 s)   the swell: strings an octave up, choir, timpani (falling in love)
  bars 28-31  (93-107 s)  the outage: the music stops; a hum, static, single piano notes
  bars 32-38  (107-130 s) the decision: an ostinato builds to a final chord and boom

Usage: uv run --with numpy python tools/music/story_score.py OUT.wav
"""
import sys
import wave

import numpy as np

import rockdsp as D

SR = D.SR
BPM = 72.0
BEAT = 60.0 / BPM
BAR = BEAT * 4
TOTAL = 39 * BAR + 4.0
N = int(TOTAL * SR)
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nm(s):
    v = NOTE[s[0]]
    i = 1
    while i < len(s) and s[i] in "#b":
        v += 1 if s[i] == "#" else -1
        i += 1
    return 12 * (int(s[i:]) + 1) + v


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def T(bar, beat=0.0):
    return bar * BAR + beat * BEAT


def put(buf, x, t0, gain=1.0, pan=0.0):
    if x.ndim == 1:
        x = D.pan(x, pan)
    i = int(t0 * SR)
    if i >= N:
        return
    L = min(x.shape[1], N - i)
    buf[:, i:i + L] += x[:, :L] * gain


# ------------------------------------------------------------------ voices
def piano(m, dur, vel=0.7, seed=0):
    """Hammered strings: slightly inharmonic partials, each decaying faster
    than the one below; a soft felt thump at the start."""
    f0 = mtof(m)
    n = int((dur + 2.5) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    B = 0.00035
    for k in range(1, 14):
        fk = k * f0 * np.sqrt(1 + B * k * k)
        if fk > 12000:
            break
        a = (1.0 / k ** 1.15) * (0.6 + 0.4 * vel) ** (k * 0.25)
        dec = 0.9 + 0.55 * k + f0 / 600.0
        y += a * np.sin(2 * np.pi * fk * t + k) * np.exp(-t * dec)
    # the key is let go: dampers
    rel = np.where(t > dur, np.exp(-(t - dur) / 0.25), 1.0)
    y *= rel * np.minimum(t / 0.004, 1.0)
    rng = np.random.default_rng(seed)
    thump = rng.standard_normal(int(0.02 * SR)) * np.exp(-np.arange(int(0.02 * SR)) / (0.004 * SR)) * 0.08
    y[:thump.size] += thump
    return y * vel * 0.32


def musicbox(m, vel=0.6):
    """A music-box tine: a pure tone with a bright, quickly fading overtone."""
    f0 = mtof(m)
    n = int(3.0 * SR)
    t = np.arange(n) / SR
    y = (np.sin(2 * np.pi * f0 * t) * np.exp(-t / 1.4)
         + 0.35 * np.sin(2 * np.pi * f0 * 2.0 * t) * np.exp(-t / 0.5)
         + 0.22 * np.sin(2 * np.pi * f0 * 5.93 * t) * np.exp(-t / 0.12))
    return y * np.minimum(t / 0.002, 1.0) * vel * 0.25


def bowed(notes, gain=1.0, vib=0.18, bright=0.6, seed=0):
    """A section of bowed strings: a sawtooth-like tone with vibrato, a slow
    bow attack and a soft filter. notes: (t0, t1, midi)."""
    if not notes:
        return np.zeros((2, N))
    out = np.zeros((2, N))
    rng = np.random.default_rng(seed)
    t = np.arange(N) / SR
    env = np.zeros(N)
    for a, b, m in notes:
        i0, i1 = int(a * SR), min(N, int((b + 0.6) * SR))
        tt = t[i0:i1] - a
        e = np.minimum(tt / 0.22, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.3), 1.0)
        env[i0:i1] = np.maximum(env[i0:i1], e)
    for v in range(4):
        det = rng.uniform(-0.08, 0.08)
        f = D.pitch_track([(a, b, m + det) for a, b, m in notes], N, glide=0.08, vib_depth=vib, vib_rate=5.2 + v * 0.3, vib_delay=0.3)
        amps = [(1.0 / k) * (bright ** (k * 0.15)) for k in range(1, 24)]
        y = D.additive(f, amps, max_f=9000)
        out += D.pan(y * env, -0.5 + v / 3.0)
    out = D.eq(out, [("hp", 180, 0.7), ("pk", 1200, 1.0, 2.0), ("lp", 5200, 0.7)])
    return out * gain * 0.06


def pizz(m, vel=0.7, seed=0):
    return D.ks(mtof(m), 1.2, vel=vel, bright=0.35, t60=0.5, seed=seed) * 0.5


def hum(t0, t1, gain=1.0):
    n = int((t1 - t0) * SR)
    t = np.arange(n) / SR
    env = np.minimum(t / 1.5, 1.0) * np.minimum((t1 - t0 - t) / 1.5, 1.0)
    y = (np.sin(2 * np.pi * 55 * t) + 0.4 * np.sin(2 * np.pi * 110.3 * t) + 0.15 * np.sin(2 * np.pi * 165.1 * t)) * env
    return y * gain * 0.055


def static_burst(dur, seed=0):
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    x = rng.standard_normal(n)
    gate = (rng.random(n // 400 + 1) > 0.45).repeat(400)[:n]
    y = D.eq(x * gate, [("hp", 1200, 0.7), ("lp", 6000, 0.7)])
    return y * np.minimum(np.arange(n) / (0.01 * SR), 1.0) * np.exp(-np.arange(n) / (dur * 0.6 * SR)) * 0.13


# ------------------------------------------------------------------ the music
# chords per bar (root position voicings handled by the parts)
CHORDS = {
    0: "A", 1: "E", 2: "F#m", 3: "D", 4: "A", 5: "E",
    6: "A", 7: "E", 8: "F#m", 9: "D", 10: "E", 11: "A",
    12: "D", 13: "A", 14: "E", 15: "A",
    16: "F#m", 17: "D", 18: "A", 19: "E",
    20: "D", 21: "E", 22: "C#m", 23: "F#m",
    24: "A", 25: "E", 26: "F#m", 27: "D",
    32: "F#m", 33: "D", 34: "A", 35: "E", 36: "F#m", 37: "D", 38: "A",
}
TRIAD = {"A": [57, 61, 64], "E": [52, 56, 59], "F#m": [54, 57, 61], "D": [50, 54, 57], "C#m": [49, 52, 56]}
# the goodnight motif (beats): E C# B A | B C# E | F# E C# B | A
MOTIF = [(64, 1), (61, 1), (59, 1), (57, 1), (59, 1.5), (61, 0.5), (64, 2), (66, 1), (64, 1), (61, 1), (59, 1), (57, 3), (None, 1)]


def motif_at(bar, shift=0, stretch=1.0):
    out = []
    t = T(bar)
    for m, d in MOTIF:
        if m is not None:
            out.append((t, t + d * BEAT * stretch * 0.98, m + shift))
        t += d * BEAT * stretch
    return out


def render():
    mbox = np.zeros((2, N))
    pno = np.zeros((2, N))
    strings = np.zeros((2, N))
    pz = np.zeros((2, N))
    perc = np.zeros((2, N))
    fx = np.zeros((2, N))
    # I. music box alone: the motif, then a little rising answer
    for a, _, m in motif_at(0, 12):
        put(mbox, musicbox(m, 0.55), a, 1.0, 0.15)
    for i, m in enumerate([nm("C#6"), nm("D6"), nm("E6")]):
        put(mbox, musicbox(m, 0.45), T(4, i * 0.75), 1.0, 0.25)
    put(mbox, musicbox(nm("A6"), 0.5), T(5), 1.0, 0.2)
    pad_ch = [(T(b), T(b + 1) + 0.2, [n + 12 for n in TRIAD[CHORDS[b]]]) for b in range(2, 6)]
    strings += D.pad(pad_ch, N, cutoff=1500, voices=5, attack=1.6) * 0.035
    # II. the piano takes the theme; the music box sparkles above
    for a, b, m in motif_at(6) + motif_at(9, 0, 0.75):
        put(pno, piano(m + 12, b - a, 0.62), a, 1.0, 0.1)
    for b in range(6, 12):
        tri = TRIAD[CHORDS[b]]
        arp = [tri[0] - 12, tri[1], tri[2], tri[0] + 12, tri[2], tri[1], tri[0], tri[1]]
        for k, m in enumerate(arp):
            put(pno, piano(m, BEAT * 0.5, 0.38, seed=b * 8 + k), T(b, k * 0.5), 1.0, -0.15)
    for b in (7, 9, 11):
        put(mbox, musicbox(TRIAD[CHORDS[b]][2] + 24, 0.35), T(b, 2.5), 1.0, 0.3)
    strings += D.pad([(T(b), T(b + 1) + 0.2, [n + 12 for n in TRIAD[CHORDS[b]]]) for b in range(6, 12)], N, cutoff=1800, voices=5, attack=1.2) * 0.04
    # III. playful pizzicato (the work schedule)
    for b in range(12, 16):
        tri = TRIAD[CHORDS[b]]
        pat = [tri[0], None, tri[2], tri[1], tri[0] + 12, None, tri[2], tri[1]]
        for k, m in enumerate(pat):
            if m is not None:
                put(pz, pizz(m + 12, 0.7, seed=b * 8 + k), T(b, k * 0.5), 1.0, -0.3 + 0.6 * (k % 2))
        put(pno, piano(tri[0] - 12, BEAT * 1.6, 0.4), T(b), 1.0, -0.1)
    for k, m in enumerate([nm("E6"), nm("F#6"), nm("A6"), nm("E6"), nm("C#6"), nm("E6")]):
        put(mbox, musicbox(m, 0.32), T(13, 2 + k * 0.5), 1.0, 0.35)
    # IV. strings sing the theme (a hundred letters, five more minutes)
    strings += bowed(motif_at(16, 12), gain=1.0, seed=1)
    strings += D.pad([(T(b), T(b + 1) + 0.2, TRIAD[CHORDS[b]]) for b in range(16, 20)], N, cutoff=2000, voices=6, attack=0.9) * 0.05
    for b in range(16, 20):
        tri = TRIAD[CHORDS[b]]
        for k, m in enumerate([tri[0] - 12, tri[2], tri[1] + 12, tri[2]] * 2):
            put(pno, piano(m, BEAT * 0.5, 0.3, seed=200 + b * 8 + k), T(b, k * 0.5), 1.0, -0.2)
    # V. light and tender (prince charming, "silly robot")
    for b in range(20, 24):
        tri = TRIAD[CHORDS[b]]
        put(pno, piano(tri[0] + 12, BEAT * 1.0, 0.45), T(b), 1.0, 0.0)
        put(pno, piano(tri[2] + 12, BEAT * 1.0, 0.38), T(b, 1.5), 1.0, 0.1)
        put(pz, pizz(tri[1] + 12, 0.5, seed=300 + b), T(b, 3.0), 1.0, 0.3)
    put(mbox, musicbox(nm("E6"), 0.4), T(22, 1.0), 1.0, 0.2)
    put(mbox, musicbox(nm("C#6"), 0.4), T(22, 1.5), 1.0, 0.2)
    strings += D.pad([(T(b), T(b + 1) + 0.2, [n + 12 for n in TRIAD[CHORDS[b]]]) for b in range(20, 24)], N, cutoff=1600, voices=5, attack=1.5) * 0.035
    # VI. the swell: falling in love
    put(fx, D.riser(BAR, seed=4), T(23), 0.5, 0.0)
    put(perc, D.cymbal(0.7, seed=3, kind="crash"), T(24), 0.4, 0.3)
    put(perc, D.boom(), T(24), 0.35, 0.0)
    strings += bowed(motif_at(24, 24), gain=1.25, vib=0.22, seed=2)
    strings += bowed(motif_at(24, 12), gain=0.9, vib=0.2, seed=3)
    choir_notes = [(T(b), T(b + 1) - 0.05, n + 12) for b in range(24, 28) for n in TRIAD[CHORDS[b]][:2]]
    strings += D.choir(choir_notes, N, voices=6, seed=5) * 0.9
    strings += D.pad([(T(b), T(b + 1) + 0.4, [n - 12 for n in TRIAD[CHORDS[b]]] + TRIAD[CHORDS[b]]) for b in range(24, 28)], N, cutoff=2400, voices=6, attack=0.6) * 0.06
    for b in range(24, 28):
        for k in range(4):
            put(perc, D.tom(mtof(TRIAD[CHORDS[b]][0] - 24), 0.55 if k == 0 else 0.3, seed=b * 4 + k), T(b, k), 0.5, 0.0)
        tri = TRIAD[CHORDS[b]]
        for k, m in enumerate([tri[0], tri[1] + 12, tri[2] + 12, tri[0] + 24]):
            put(pno, piano(m, BEAT, 0.5, seed=400 + b * 4 + k), T(b, k), 1.0, 0.0)
    # VII. the outage: everything stops. A hum, static, single piano notes.
    put(fx, hum(T(28), T(32)), T(28), 1.0, 0.0)
    for i, (tt, d) in enumerate([(T(28, 2.2), 0.6), (T(28, 3.0), 0.4), (T(29, 1.0), 1.2), (T(29, 3.3), 0.5)]):
        put(fx, static_burst(d, seed=10 + i), tt, 1.0, 0.0)
    for b, m in ((29, nm("E5")), (30, nm("C#5")), (31, nm("A4"))):
        put(pno, piano(m, BEAT * 3.5, 0.42, seed=500 + b), T(b, 0.5), 1.0, 0.0)
    # VIII. the decision: an ostinato builds; the theme returns; a final chord
    for b in range(32, 38):
        tri = TRIAD[CHORDS[b]]
        k_vel = 0.3 + 0.07 * (b - 32)
        for k in range(8):
            m = [tri[0], tri[2], tri[1] + 12, tri[2]][k % 4]
            put(pno, piano(m, BEAT * 0.5, k_vel, seed=600 + b * 8 + k), T(b, k * 0.5), 1.0, -0.15)
        if b >= 34:
            for k in range(4):
                put(perc, D.tom(mtof(tri[0] - 24), 0.4 + 0.05 * (b - 34), seed=700 + b * 4 + k), T(b, k), 0.55, 0.0)
                if k % 2 == 1:
                    put(perc, D.kick(0.6, seed=800 + b * 4 + k), T(b, k), 0.35, 0.0)
    strings += D.pad([(T(b), T(b + 1) + 0.3, TRIAD[CHORDS[b]] + [TRIAD[CHORDS[b]][0] + 12]) for b in range(32, 38)], N, cutoff=1800 + 0, voices=6, attack=1.0) * 0.05
    strings += bowed(motif_at(34, 12), gain=1.1, vib=0.2, seed=6)
    put(fx, D.riser(BAR * 0.5 + 0.2, seed=8), T(37, 2), 0.6, 0.0)
    # the final chord on the title: A major, everyone, a boom and a crash
    hit = T(37, 2)
    for m in [45, 57, 61, 64, 69, 73, 76]:
        put(pno, piano(m, 3.5, 0.6, seed=900 + m), hit, 1.0, 0.0)
    strings += bowed([(hit, hit + 3.6, m) for m in (69, 73, 76)], gain=1.0, vib=0.2, seed=9)
    strings += D.choir([(hit, hit + 3.4, m) for m in (69, 73)], N, voices=6, seed=7) * 0.9
    put(perc, D.boom(), hit, 0.5, 0.0)
    put(perc, D.cymbal(0.8, seed=11, kind="crash"), hit, 0.5, -0.2)
    put(mbox, musicbox(nm("A6"), 0.5), hit + BEAT * 1.0, 1.0, 0.2)
    # the room: one warm hall for everything (the music box a little drier)
    hall = D.hall_ir(2.8, 0.03, 0.5, seed=21)
    mix = pno + strings + pz + perc + fx
    mix = mix + D.fit(D.conv(mix, hall), N) * 0.35
    mix += mbox + D.fit(D.conv(mbox, hall), N) * 0.25
    mix = D.eq(mix, [("hp", 32, 0.7)])
    # master: -18 LUFS (calmer than gameplay), peaks under -2 dBFS
    mix = D.compress(mix, thr_db=-22, ratio=2.2, att_hz=20)
    for _ in range(3):
        lu = D.lufs(mix)
        mix *= 10 ** ((-18.0 - lu) / 20)
        g = D.limiter_gain(mix, ceiling_db=-2.0)
        mix = mix * g
    f = int(2.5 * SR)
    mix[:, -f:] *= np.linspace(1, 0, f)
    return mix


def main():
    out = sys.argv[1]
    x = render()
    print(f"length {x.shape[1] / SR:.1f} s, {D.lufs(x):.1f} LUFS, peak {20 * np.log10(np.abs(x).max()):.1f} dBFS")
    with wave.open(out, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(np.round(np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    main()
