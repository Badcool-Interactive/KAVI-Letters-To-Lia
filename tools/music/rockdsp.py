"""KAVI rock score: DSP and instruments (2026-11-29).

Everything here is synthesized from code: no recordings, samples, stock or AI audio.
Pure numpy (no scipy): linear filters are applied in the frequency domain from
their exact biquad responses; reverbs are FFT convolutions with impulse
responses that are themselves generated here.

Instruments:
  ks()            Karplus-Strong plucked string (guitars, bass, bouzouki), tuned
                  exactly by rendering at the loop's own pitch and resampling.
  amp_drive()     4x oversampled asymmetric valve-like clipping + cabinet curve.
  modal_strike()  struck-string model (cimbalom): detuned courses, inharmonic partials.
  reed(), flute() bagpipe chanter / drone (gaida) and breathy flutes (kaval, nai).
  lead_tone()     sustaining lead guitar voice with bends and vibrato.
  pad(), organ()  detuned saw ensemble; bright combo organ.
  drums           kick, snare, hats, toms, crash, ride, tambourine, shaker, frame drum.
"""
import numpy as np

SR = 44100
TAU = 2.0 * np.pi


def mtof(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69.0) / 12.0)


# ------------------------------------------------------------------ filters
def _coeffs(kind, f0, q=0.7071, g=0.0, sr=SR):
    A = 10.0 ** (g / 40.0)
    w0 = TAU * min(f0, sr * 0.49) / sr
    cw, sw = np.cos(w0), np.sin(w0)
    al = sw / (2.0 * q)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "bp":
        b = [al, 0.0, -al]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "pk":
        b = [1 + al * A, -2 * cw, 1 - al * A]; a = [1 + al / A, -2 * cw, 1 - al / A]
    elif kind == "notch":
        b = [1.0, -2 * cw, 1.0]; a = [1 + al, -2 * cw, 1 - al]
    elif kind in ("ls", "hs"):
        sA = 2 * np.sqrt(A) * al
        if kind == "ls":
            b = [A * ((A + 1) - (A - 1) * cw + sA), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - sA)]
            a = [(A + 1) + (A - 1) * cw + sA, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - sA]
        else:
            b = [A * ((A + 1) + (A - 1) * cw + sA), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - sA)]
            a = [(A + 1) - (A - 1) * cw + sA, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - sA]
    else:
        raise ValueError(kind)
    b = np.array(b) / a[0]
    a = np.array(a) / a[0]
    return b, a


def response(chain, n, sr=SR):
    """Complex response of a biquad chain on an rfft grid of size n."""
    w = TAU * np.fft.rfftfreq(n, 1.0 / sr) / sr
    z1 = np.exp(-1j * w)
    z2 = z1 * z1
    H = np.ones_like(z1)
    for st in chain:
        kind, f0 = st[0], st[1]
        q = st[2] if len(st) > 2 else 0.7071
        g = st[3] if len(st) > 3 else 0.0
        b, a = _coeffs(kind, f0, q, g, sr)
        H = H * (b[0] + b[1] * z1 + b[2] * z2) / (a[0] + a[1] * z1 + a[2] * z2)
    return H


def _nfft(n):
    return 1 << int(np.ceil(np.log2(max(n, 2))))


def eq(x, chain, tail=0.25, sr=SR):
    """Applies a biquad chain (list of (kind, f0, q, gain_db)) to mono or stereo x."""
    if not chain:
        return x
    x = np.asarray(x, dtype=float)
    n = x.shape[-1]
    nf = _nfft(n + int(tail * sr))
    H = response(chain, nf, sr)
    X = np.fft.rfft(x, nf, axis=-1)
    return np.fft.irfft(X * H, nf, axis=-1)[..., :n]


def smooth(x, hz, sr=SR):
    """Zero-phase gaussian smoothing (envelopes)."""
    n = x.shape[-1]
    nf = _nfft(n + int(sr / max(hz, 0.5)))
    f = np.fft.rfftfreq(nf, 1.0 / sr)
    G = np.exp(-0.5 * (f / hz) ** 2)
    return np.fft.irfft(np.fft.rfft(x, nf, axis=-1) * G, nf, axis=-1)[..., :n]


def conv(x, ir):
    """FFT convolution; x mono or stereo (2,N), ir mono or stereo -> stereo (2, N+len(ir)-1)."""
    x = np.atleast_2d(x)
    ir = np.atleast_2d(ir)
    n = x.shape[-1] + ir.shape[-1] - 1
    nf = _nfft(n)
    X = np.fft.rfft(x, nf, axis=-1)
    I = np.fft.rfft(ir, nf, axis=-1)
    y = np.fft.irfft(X * I, nf, axis=-1)[..., :n]
    if y.shape[0] == 1:
        y = np.vstack([y, y])
    return y


def fit(x, n):
    """Pads or cuts the last axis to n samples."""
    m = x.shape[-1]
    if m >= n:
        return x[..., :n]
    pad = [(0, 0)] * (x.ndim - 1) + [(0, n - m)]
    return np.pad(x, pad)


def pan(mono, p):
    """Constant-power pan, p in -1..1 -> (2, N)."""
    a = (p + 1.0) * np.pi / 4.0
    return np.vstack([mono * np.cos(a), mono * np.sin(a)])


def resample_fft(x, factor):
    """Integer up-sampling by zero-padding the spectrum."""
    n = x.shape[-1]
    X = np.fft.rfft(x)
    Y = np.zeros(n * factor // 2 + 1, dtype=complex)
    Y[: X.shape[0]] = X
    return np.fft.irfft(Y, n * factor) * factor


def decimate_fft(y, factor):
    n = y.shape[-1] // factor
    Y = np.fft.rfft(y)
    return np.fft.irfft(Y[: n // 2 + 1], n) / factor


# ------------------------------------------------------------------ reverbs, delays
def hall_ir(rt60=1.8, predelay=0.018, bright=0.6, seed=1, er=0.35, sr=SR):
    rng = np.random.default_rng(seed)
    n = int(sr * (rt60 * 1.05 + predelay + 0.05))
    t = np.arange(n) / sr
    out = np.zeros((2, n))
    nf = _nfft(n)
    f = np.fft.rfftfreq(nf, 1.0 / sr)
    # frequency-dependent decay: lows a bit longer, highs much shorter
    edges = [0, 200, 800, 2500, 6000, 12000, sr / 2]
    facs = [1.2, 1.05, 0.9, 0.65 * (0.5 + bright), 0.45 * (0.4 + bright), 0.3 * (0.3 + bright)]
    for ch in range(2):
        N = np.fft.rfft(rng.standard_normal(nf))
        tail = np.zeros(n)
        for i in range(len(facs)):
            lo, hi = edges[i], edges[i + 1]
            m = np.clip((f - lo * 0.85) / (lo * 0.3 + 1e-9), 0, 1) if lo > 0 else np.ones_like(f)
            m = m * np.clip((hi * 1.15 - f) / (hi * 0.3), 0, 1)
            band = np.fft.irfft(N * m, nf)[:n]
            tail += band * np.exp(-6.91 * t / (rt60 * facs[i]))
        tail *= np.clip((t - predelay) / 0.025, 0, 1)
        for k in range(10):   # early reflections, different per side
            d = predelay * 0.4 + rng.uniform(0.004, 0.07)
            i0 = int(d * sr)
            if i0 < n:
                tail[i0] += er * rng.uniform(0.3, 1.0) * (1.0 - k / 12.0) * rng.choice([-1, 1]) * 6.0
        out[ch] = tail
    out /= np.sqrt(np.mean(np.sum(out ** 2, axis=1))) + 1e-12
    return out


def spring_ir(decay=2.4, seed=3, sr=SR):
    """Surf-style spring tank: repeating dispersive chirps ('drip') + diffuse tail."""
    rng = np.random.default_rng(seed)
    n = int(sr * decay)
    t = np.arange(n) / sr
    out = np.zeros((2, n))
    L = int(0.022 * sr)
    tt = np.arange(L) / sr
    for ch, period in enumerate((0.0307, 0.0371)):
        ir = np.zeros(n)
        k = 0
        while k * period < decay:
            f_hi = 4200.0 * (0.94 ** k)
            f_lo = 180.0
            ph = TAU * (f_hi * 0.022 / np.log(f_hi / f_lo)) * (1 - (f_lo / f_hi) ** (tt / 0.022))
            sig = np.sin(ph) * np.hanning(L)
            g = 10 ** (-3.0 * k * period / decay)
            i0 = int((0.006 + k * period) * sr)
            if i0 + L < n:
                ir[i0:i0 + L] += sig * g * (1.0 if k % 2 == 0 else -0.8)
            k += 1
        diffuse = rng.standard_normal(n) * np.exp(-6.91 * t / (decay * 0.8))
        diffuse = eq(diffuse, [("lp", 3800, 0.7), ("hp", 250, 0.7)])
        out[ch] = ir + diffuse * 0.35
    out /= np.sqrt(np.mean(np.sum(out ** 2, axis=1))) + 1e-12
    return out


def pingpong(x, delay_s, fb=0.45, repeats=6, lp=3800, hp=250, sr=SR):
    """Ping-pong echoes of a mono or stereo signal; returns only the wet (2, N + tail)."""
    m = x if x.ndim == 1 else x.mean(axis=0)
    n = m.shape[0]
    d = int(delay_s * sr)
    out = np.zeros((2, n + d * repeats))
    e = eq(m, [("hp", hp, 0.7)])
    for i in range(1, repeats + 1):
        e = eq(e, [("lp", lp, 0.6)]) * fb
        out[(i + 1) % 2, i * d:i * d + n] += e
    return out


# ------------------------------------------------------------------ dynamics
def compress(x, thr_db=-18, ratio=3.0, att_hz=40.0, makeup_db=0.0, knee=6.0):
    """Feed-forward compressor; the detector is zero-phase smoothed (look-ahead)."""
    mono = np.abs(x).max(axis=0) if x.ndim == 2 else np.abs(x)
    env = np.maximum(smooth(mono, att_hz), 1e-6)
    lvl = 20 * np.log10(env)
    over = lvl - thr_db
    gr = np.where(over > knee / 2, over, np.where(over > -knee / 2, (over + knee / 2) ** 2 / (2 * knee), 0.0))
    gain_db = -gr * (1 - 1 / ratio) + makeup_db
    return x * 10 ** (gain_db / 20)


def limiter_gain(x, ceiling_db=-1.0, hz=12.0):
    """Gain curve (N,) that keeps |x| (mono or stereo) under the ceiling, with look-ahead."""
    mono = np.abs(x).max(axis=0) if x.ndim == 2 else np.abs(x)
    c = 10 ** (ceiling_db / 20)
    red = 1.0 - np.minimum(1.0, c / np.maximum(mono, 1e-9))
    k = int(SR / hz / 2)
    m = red.copy()
    span = 1
    while span < k:   # running max over +-k samples (window doubling)
        sh = min(span, k - span)
        m = np.maximum(m, np.concatenate([m[sh:], np.zeros(sh)]))
        m = np.maximum(m, np.concatenate([np.zeros(sh), m[:-sh]]))
        span += sh
    g = 1.0 - smooth(m, hz) * 1.08
    return np.clip(np.minimum(g, 1.0), 0.05, 1.0)


# ------------------------------------------------------------------ strings
def ks(freq, dur, vel=1.0, bright=0.55, t60=2.5, pick=0.18, pickup=0.0, seed=0,
       damp=None, damp_t=0.04, sr=SR):
    """Karplus-Strong string. bright 0..1 shapes the excitation and the loop filter.
    damp: time (s) where the string is muted (palm/hand), damp_t: mute time constant."""
    rng = np.random.default_rng(seed)
    s = 0.5 + 0.45 * bright          # loop filter: 0.5 dark .. ~0.95 bright
    N = max(4, int(sr / freq - (1.0 - s)))
    f_act = sr / (N + 1.0 - s)
    ratio = freq / f_act             # resample so the pitch is exact
    total = int(dur * sr / ratio) + N + 4
    exc = rng.uniform(-1, 1, N)
    lp_n = max(1, int((1.0 - bright) * 6 + (1.0 - vel) * 4))   # softer picks -> darker
    if lp_n > 1:
        exc = np.convolve(exc, np.ones(lp_n) / lp_n, mode="same")
    pk = int(pick * N)
    if pk > 0:
        exc = exc - np.roll(exc, pk)
    exc -= exc.mean()
    exc /= np.abs(exc).max() + 1e-9
    rho = 10 ** (-3.0 / (max(t60, 0.02) * f_act))
    y = np.zeros(total)
    y[1:N + 1] = exc * vel
    n = N + 1
    while n < total:
        m = min(N, total - n)
        y[n:n + m] = rho * (s * y[n - N:n - N + m] + (1 - s) * y[n - N - 1:n - N - 1 + m])
        n += m
    y = y[1:]
    if pickup > 0:
        d = max(1, int(pickup * N))
        y = y - 0.7 * np.concatenate([np.zeros(d), y[:-d]])
    n_out = int(dur * sr)
    pos = np.arange(n_out) * ratio
    pos = pos[pos < y.shape[0] - 1]
    out = fit(np.interp(pos, np.arange(y.shape[0]), y), n_out)
    t = np.arange(n_out) / sr
    if damp is not None and damp < dur:
        out *= np.where(t < damp, 1.0, np.exp(-(t - damp) / damp_t))
    cl = min(n_out, int(0.002 * sr))
    out[:cl] += rng.uniform(-1, 1, cl) * 0.15 * vel * bright * np.linspace(1, 0, cl)
    f = min(n_out, int(0.003 * sr))
    out[-f:] *= np.linspace(1, 0, f)
    return out


CAB = [("hp", 85, 0.8), ("pk", 120, 1.2, 2.5), ("pk", 420, 1.0, -2.5), ("pk", 2300, 1.3, 3.5),
       ("lp", 5200, 0.75), ("lp", 6200, 0.6), ("notch", 7800, 2.0)]


def amp_drive(x, gain=8.0, asym=0.25, tone=0.5, cab=True, level=0.5):
    """Valve-ish overdrive: pre-emphasis, 4x oversampled asymmetric tanh, cabinet."""
    x = eq(x, [("hp", 110, 0.7), ("pk", 750, 0.9, 5.0 + 3 * tone), ("lp", 7000, 0.7)])
    up = resample_fft(x, 4)
    bias = asym * 0.5
    y = np.tanh(gain * up + bias) - np.tanh(bias)
    y = 0.85 * y + 0.15 * np.tanh(3.0 * y)
    y = fit(decimate_fft(y, 4), x.shape[-1])
    if cab:
        y = eq(y, CAB + [("pk", 3500, 1.0, (tone - 0.5) * 6)])
    return y * level


# ------------------------------------------------------------------ other voices
def _phase(freq_t, sr=SR):
    return TAU * np.cumsum(freq_t) / sr


def additive(freq_t, amps, sr=SR, max_f=None):
    """Sum of harmonics k=1..len(amps) following a pitch trajectory."""
    ph = _phase(freq_t, sr)
    fmax = float(np.max(freq_t))
    lim = (max_f or sr * 0.45)
    y = np.zeros_like(ph)
    for k, a in enumerate(amps, start=1):
        if a == 0 or k * fmax > lim:
            continue
        y += a * np.sin(k * ph)
    return y


def pitch_track(notes, n, sr=SR, glide=0.03, vib_rate=5.5, vib_depth=0.0, vib_delay=0.25):
    """notes: list of (t0, t1, midi). Per-sample frequency with glides and vibrato."""
    f = np.zeros(n)
    t = np.arange(n) / sr
    last = notes[0][2]
    for i, (a, b, m) in enumerate(notes):
        i0 = int(a * sr)
        i1 = n if i + 1 == len(notes) else min(n, int(notes[i + 1][0] * sr))
        if i == 0:
            i0 = 0
        seg_t = t[i0:i1] - a
        g = np.clip(seg_t / glide, 0, 1) if glide > 0 else 1.0
        mm = last + (m - last) * (g if i > 0 else 1.0)
        if vib_depth > 0:
            on = np.clip((seg_t - vib_delay) / 0.3, 0, 1)
            mm = mm + vib_depth * on * np.sin(TAU * vib_rate * seg_t)
        f[i0:i1] = mtof(mm)
        last = m
    return f


def lead_tone(notes, n, gain=6.0, vib=0.22, bright=0.6, sr=SR, seed=0):
    """Singing lead guitar: a sustained oscillator through the amp.
    notes: (t0, t1, midi[, bend_semitones]); bends rise over the first 40 % of the note."""
    rng = np.random.default_rng(seed)
    base = [(a, b, m) for a, b, m, *_ in notes]
    f = pitch_track(base, n, glide=0.035, vib_depth=vib, vib_rate=5.6, vib_delay=0.22)
    t = np.arange(n) / sr
    for nt in notes:
        if len(nt) > 3 and nt[3]:
            a, b, m, bd = nt
            i0, i1 = int(a * sr), min(n, int(b * sr))
            k = np.clip((t[i0:i1] - a) / max((b - a) * 0.4, 0.05), 0, 1)
            f[i0:i1] *= 2 ** (bd * (0.5 - 0.5 * np.cos(np.pi * k)) / 12)
    amps = [1.0 / k ** 1.05 * (1.0 if k % 2 else 0.8) for k in range(1, 40)]
    y = additive(f, amps)
    env = np.zeros(n)
    for a, b, *_ in notes:
        i0, i1 = int(a * sr), min(n, int((b + 0.12) * sr))
        tt = t[i0:i1] - a
        e = np.minimum(tt / 0.006, 1.0) * (0.75 + 0.25 * np.exp(-tt / 0.15))
        e *= np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.04), 1.0)
        env[i0:i1] = np.maximum(env[i0:i1], e)
        cl = min(int(0.004 * sr), i1 - i0)
        y[i0:i0 + cl] += rng.uniform(-1, 1, cl) * 0.4   # pick noise
    out = amp_drive(y * env * 0.5, gain=gain, asym=0.3, tone=bright, level=0.6)
    return out * smooth(env, 30)


def pad(chords, n, sr=SR, seed=0, cutoff=2400, voices=5, detune=0.12, attack=0.35):
    """chords: list of (t0, t1, [midi...]). Stereo detuned saw ensemble."""
    rng = np.random.default_rng(seed)
    out = np.zeros((2, n))
    t = np.arange(n) / sr
    for a, b, notes in chords:
        i0 = int(a * sr)
        i1 = min(n, int((b + 0.8) * sr))
        tt = t[i0:i1] - a
        env = np.minimum(tt / attack, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.35), 1.0)
        for m in notes:
            f0 = float(mtof(m))
            nh = int(min(30, 5000 / f0))
            for v in range(voices):
                c = (v - (voices - 1) / 2) / max(1, (voices - 1) / 2)
                ph = TAU * f0 * 2 ** (c * detune / 12) * tt + rng.uniform(0, TAU)
                y = np.zeros_like(ph)
                for k in range(1, nh + 1):
                    y += np.sin(k * ph) / k
                out[:, i0:i1] += pan(y * env, c * 0.7) / voices
    return eq(out, [("lp", cutoff, 0.6), ("hp", 90, 0.7), ("pk", 300, 1.0, -2.0)])


def organ(chords, n, sr=SR, cutoff=3500):
    """Bright combo organ (sunny surf colour): drawbar sines and a soft rotary wobble."""
    out = np.zeros((2, n))
    t = np.arange(n) / sr
    for a, b, notes in chords:
        i0, i1 = int(a * sr), min(n, int((b + 0.1) * sr))
        tt = t[i0:i1] - a
        env = np.minimum(tt / 0.01, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.05), 1.0)
        for m in notes:
            f0 = float(mtof(m))
            ph = TAU * f0 * tt + 0.003 * f0 / 6.2 * -np.cos(TAU * 6.2 * tt)
            y = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.25 * np.sin(4 * ph) + 0.12 * np.sin(6 * ph)
            w = 0.5 + 0.5 * np.sin(TAU * 6.2 * tt + m)
            out[0, i0:i1] += y * env * (0.6 + 0.4 * w)
            out[1, i0:i1] += y * env * (1.0 - 0.4 * w)
    return eq(out, [("lp", cutoff, 0.7), ("hp", 120, 0.7)])


def modal_strike(freq, dur, vel=1.0, seed=0, strings=3, hard=0.6, t60=3.2, sr=SR):
    """Hammered dulcimer / cimbalom note: detuned courses, slightly inharmonic partials."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    t = np.arange(n) / sr
    y = np.zeros(n)
    B = 0.00025
    for s in range(strings):
        det = 2 ** (rng.uniform(-3.5, 3.5) / 1200)
        for k in range(1, 18):
            fk = freq * det * k * np.sqrt(1 + B * k * k)
            if fk > sr * 0.45:
                break
            amp = (1.0 / k) * np.exp(-(k - 1) * (1.0 - hard) * 0.45) * abs(np.sin(k * np.pi * 0.12)) * 3.0
            tau = t60 / 6.91 / (1 + 0.22 * (k - 1) ** 1.3)
            y += amp * np.sin(TAU * fk * t + rng.uniform(0, TAU)) * np.exp(-t / tau)
    y /= strings
    cl = min(n, int(0.006 * sr))
    y[:cl] += rng.uniform(-1, 1, cl) * np.linspace(1, 0, cl) * 0.5 * hard   # hammer
    y *= np.minimum(t / 0.0015, 1.0) * vel
    f = min(n, int(0.01 * sr))
    y[-f:] *= np.linspace(1, 0, f)
    return eq(y, [("hp", 140, 0.7), ("pk", 2800, 1.0, 2.0)])


def reed(notes, n, sr=SR, nasal=1.0, seed=0, vib=0.0, buzz=0.4):
    """Bagpipe chanter / drone (gaida): continuous and nasal. notes: (t0, t1, midi)."""
    rng = np.random.default_rng(seed)
    f = pitch_track(notes, n, glide=0.006, vib_depth=vib, vib_rate=6.0)
    f *= 1 + 0.0015 * smooth(rng.standard_normal(n), 3)
    ph = _phase(f)
    fm = float(np.median(f))
    y = np.zeros(n)
    for k in range(1, 26):
        fk = k * fm
        if fk > sr * 0.42:
            break
        form = 1.0 + nasal * (2.4 * np.exp(-((fk - 1150) / 380) ** 2) + 1.6 * np.exp(-((fk - 2700) / 600) ** 2))
        y += form / k ** 0.75 * (1.0 if k % 2 else 0.55) * np.sin(k * ph)
    y += buzz * 0.05 * rng.standard_normal(n)
    return eq(y, [("hp", 160, 0.7), ("lp", 5500, 0.7)])


def flute(notes, n, sr=SR, breath=0.35, seed=0, vib=0.18, harm=(1.0, 0.22, 0.12, 0.05),
          chiff=0.6, att=0.05, noise_q=0.8):
    """Breathy flute (kaval, nai). notes: (t0, t1, midi[, slide_from_semitones])."""
    rng = np.random.default_rng(seed)
    out = np.zeros(n)
    t = np.arange(n) / sr
    for nt in notes:
        a, b, m = nt[0], nt[1], nt[2]
        slide = nt[3] if len(nt) > 3 else 0.0
        i0, i1 = int(a * sr), min(n, int((b + 0.25) * sr))
        L = i1 - i0
        if L <= 8:
            continue
        tt = t[i0:i1] - a
        mm = m + slide * np.exp(-tt / 0.09)
        on = np.clip((tt - 0.28) / 0.35, 0, 1)
        mm = mm + vib * on * np.sin(TAU * 5.2 * tt + rng.uniform(0, TAU))
        fr = mtof(mm)
        ph = _phase(fr)
        y = np.zeros(L)
        for k, h in enumerate(harm, start=1):
            y += h * np.sin(k * ph)
        env = np.minimum(tt / att, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.07), 1.0)
        env *= 1 + 0.06 * np.sin(TAU * 1.3 * tt)
        noise = eq(rng.standard_normal(L), [("bp", float(fr.mean()) * 1.8, noise_q)]) * breath
        ch = eq(chiff * np.exp(-tt / 0.03) * rng.standard_normal(L), [("hp", 1500, 0.7)])
        out[i0:i1] += (y + noise) * env + ch * 0.15
    return eq(out, [("hp", 180, 0.7), ("lp", 9000, 0.7)])


# ------------------------------------------------------------------ drums
def _noise(n, rng):
    return rng.uniform(-1, 1, n)


def kick(vel=1.0, seed=0, tight=1.0, sr=SR):
    rng = np.random.default_rng(seed)
    n = int(0.55 * sr)
    t = np.arange(n) / sr
    f = 52 + 120 * np.exp(-t / (0.028 * tight)) + 30 * np.exp(-t / 0.004)
    body = np.tanh(np.sin(_phase(f)) * np.exp(-t / (0.24 * tight)) * 1.6)
    click = eq(_noise(n, rng) * np.exp(-t / 0.0035), [("bp", 3200, 0.9)]) * 0.55
    knock = np.sin(TAU * 520 * t) * np.exp(-t / 0.012) * 0.18
    return (body + click + knock) * vel * np.minimum(t / 0.0006, 1.0)


def snare(vel=1.0, seed=0, sr=SR, tone=1.0, wires=1.0):
    rng = np.random.default_rng(seed)
    n = int(0.6 * sr)
    t = np.arange(n) / sr
    shells = (np.sin(TAU * (182 + 25 * np.exp(-t / 0.01)) * t)
              + np.sin(TAU * 331 * t) * 0.55 + np.sin(TAU * 468 * t) * 0.25) * np.exp(-t / 0.075) * tone
    w = eq(_noise(n, rng), [("hp", 1400, 0.7), ("pk", 4800, 0.8, 4), ("lp", 11000, 0.7)])
    w *= (np.exp(-t / 0.16) * 0.8 + 0.2 * np.exp(-t / 0.02)) * wires * (0.6 + 0.4 * vel)
    crack = eq(_noise(n, rng) * np.exp(-t / 0.004), [("bp", 2400, 0.8)]) * 0.9
    y = (shells * 0.8 + w * 0.9 + crack) * vel
    return np.tanh(y * 1.3) * np.minimum(t / 0.0004, 1.0)


def _metal(n, rng, lo, hi, count, decays, sr=SR):
    t = np.arange(n) / sr
    y = np.zeros(n)
    for fq in np.exp(rng.uniform(np.log(lo), np.log(hi), count)):
        tau = decays[0] + (decays[1] - decays[0]) * rng.uniform()
        y += np.sin(TAU * fq * t + rng.uniform(0, TAU)) * np.exp(-t / tau) * rng.uniform(0.3, 1.0)
    return y / np.sqrt(count)


def hat(vel=1.0, seed=0, open_=0.0, sr=SR):
    rng = np.random.default_rng(seed)
    dec = 0.045 + open_ * 0.42
    n = int((dec * 5 + 0.02) * sr)
    t = np.arange(n) / sr
    m = _metal(n, rng, 3500, 15000, 40, (dec * 0.6, dec * 1.3))
    nz = eq(_noise(n, rng), [("hp", 7000, 0.7)]) * np.exp(-t / dec)
    y = eq(m * 0.8 + nz * 0.7, [("hp", 5200, 0.7), ("pk", 9500, 1.0, 3)])
    return y * vel * np.minimum(t / 0.0005, 1.0)


def cymbal(vel=1.0, seed=0, kind="crash", sr=SR):
    rng = np.random.default_rng(seed)
    dur = 2.6 if kind == "crash" else 1.6
    n = int(dur * sr)
    t = np.arange(n) / sr
    if kind == "crash":
        m = _metal(n, rng, 1800, 14000, 140, (0.5, 1.4))
        nz = eq(_noise(n, rng), [("hp", 3000, 0.7), ("lp", 13000, 0.7)]) * (np.exp(-t / 0.8) * 0.6 + np.exp(-t / 0.05))
        y = (m + nz * 0.8) * np.minimum(t / 0.003, 1.0)
    else:  # ride: ping + wash
        m = _metal(n, rng, 2500, 12000, 70, (0.4, 1.0)) * 0.5
        ping = (np.sin(TAU * 3170 * t) + 0.6 * np.sin(TAU * 4820 * t) + 0.4 * np.sin(TAU * 6300 * t)) * np.exp(-t / 0.35) * 0.5
        tick = eq(_noise(n, rng) * np.exp(-t / 0.006), [("hp", 4000, 0.7)])
        y = m + ping + tick * 0.6
    return eq(y, [("hp", 500, 0.7)]) * vel


def tom(freq, vel=1.0, seed=0, sr=SR):
    rng = np.random.default_rng(seed)
    n = int(0.9 * sr)
    t = np.arange(n) / sr
    f = freq * (1 + 0.35 * np.exp(-t / 0.05))
    y = np.sin(_phase(f)) * np.exp(-t / (0.22 + 40 / freq)) + 0.3 * np.sin(_phase(f * 1.58)) * np.exp(-t / 0.08)
    y += eq(_noise(n, rng) * np.exp(-t / 0.01), [("bp", 1800, 0.8)]) * 0.3
    return np.tanh(y * vel * 1.2)


def tambourine(vel=1.0, seed=0, sr=SR):
    rng = np.random.default_rng(seed)
    n = int(0.35 * sr)
    t = np.arange(n) / sr
    jingles = _metal(n, rng, 6000, 13000, 30, (0.06, 0.16))
    hits = np.zeros(n)
    for k in range(4):   # several jingles land a few ms apart
        i = int(rng.uniform(0, 0.012) * sr)
        hits[i:] += np.exp(-t[: n - i] / 0.05)
    return eq(jingles * hits, [("hp", 4500, 0.7)]) * vel * 0.8


def shaker(vel=1.0, seed=0, sr=SR):
    rng = np.random.default_rng(seed)
    n = int(0.12 * sr)
    t = np.arange(n) / sr
    env = np.minimum(t / 0.018, 1) * np.exp(-t / 0.03)
    return eq(_noise(n, rng) * env, [("bp", 7500, 1.0)]) * vel


def frame_drum(vel=1.0, seed=0, low=True, sr=SR):
    """Tapan-like: a low mallet boom, or the thin switch stick on the other head."""
    rng = np.random.default_rng(seed)
    n = int(0.7 * sr)
    t = np.arange(n) / sr
    if low:
        f = 70 + 40 * np.exp(-t / 0.03)
        y = np.sin(_phase(f)) * np.exp(-t / 0.25) + eq(_noise(n, rng) * np.exp(-t / 0.02), [("lp", 900, 0.7)]) * 0.5
    else:
        y = eq(_noise(n, rng) * np.exp(-t / 0.018), [("bp", 3000, 1.2)]) + np.sin(TAU * 420 * t) * np.exp(-t / 0.03) * 0.3
    return np.tanh(y * vel * 1.3)


# ------------------------------------------------------------------ loudness (BS.1770-4)
def lufs(x, sr=SR):
    """Integrated loudness (gated, K-weighted) of mono or stereo x."""
    x = np.atleast_2d(x)
    y = eq(x, [("hs", 1500.0, 0.70711, 4.0), ("hp", 38.0, 0.5)], sr=sr)
    blk = int(0.4 * sr)
    hop = int(0.1 * sr)
    if y.shape[-1] < blk:
        return -70.0
    idx = np.arange(0, y.shape[-1] - blk + 1, hop)
    p = np.zeros(len(idx))
    for c in range(y.shape[0]):
        sq = np.concatenate([[0.0], np.cumsum(y[c] ** 2)])
        p += (sq[idx + blk] - sq[idx]) / blk
    l = -0.691 + 10 * np.log10(p + 1e-12)
    g = p[l > -70]
    if g.size == 0:
        return -70.0
    rel = -0.691 + 10 * np.log10(g.mean()) - 10
    g2 = p[(l > -70) & (l > rel)]
    return float(-0.691 + 10 * np.log10(g2.mean() + 1e-12))


# ------------------------------------------------------------------ 0.8.45 polish: choir, riser, boom
def choir(notes, n, voices=6, formants=((450, 1.0), (800, 0.7), (2830, 0.25)), seed=0, sr=SR):
    """A sing-along "oh" gang: detuned voices with a vowel (formant) spectrum.
    notes: (t0, t1, midi). Returns stereo (2, n)."""
    if not notes:
        return np.zeros((2, n))
    rng = np.random.default_rng(seed)
    t = np.arange(n) / sr
    env = np.zeros(n)
    for a, b, m in notes:
        i0, i1 = int(a * sr), min(n, int((b + 0.25) * sr))
        tt = t[i0:i1] - a
        e = np.minimum(tt / 0.07, 1.0) * np.where(tt > b - a, np.exp(-(tt - (b - a)) / 0.09), 1.0)
        env[i0:i1] = np.maximum(env[i0:i1], e)
    f0 = float(np.median([mtof(m) for _, _, m in notes]))
    amps = []
    for k in range(1, 40):
        fk = k * f0
        a = sum(g * np.exp(-0.5 * ((fk - fc) / (fc * 0.12)) ** 2) for fc, g in formants)
        amps.append((0.25 + a) / k ** 0.6)
    out = np.zeros((2, n))
    for v in range(voices):
        det = rng.uniform(-14, 14) / 100.0
        shift = int(rng.uniform(0, 0.018) * sr)
        nts = [(a, b, m + det) for a, b, m in notes]
        f = pitch_track(nts, n, glide=0.05, vib_depth=0.12, vib_rate=rng.uniform(4.6, 5.6), vib_delay=0.15)
        y = additive(f, amps, max_f=9000)
        y = np.concatenate([np.zeros(shift), y[:n - shift]]) * np.concatenate([np.zeros(shift), env[:n - shift]])
        out += pan(y, -0.7 + 1.4 * v / max(voices - 1, 1))
    out = eq(out, [("hp", 160, 0.7), ("pk", 3000, 1.0, 2.0), ("lp", 8000, 0.7)])
    return out / voices


def riser(dur, sr=SR, seed=0):
    """Noise sweeping up (300 Hz -> 9 kHz) with a crescendo: the build into a chorus."""
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    x = rng.standard_normal(n)
    u = np.linspace(0, 1, n)
    fc = 300.0 * (30.0 ** u)
    a = 1.0 - np.exp(-TAU * fc / sr)
    y = np.zeros(n)
    s = 0.0
    for i in range(n):
        s += a[i] * (x[i] - s)
        y[i] = s
    y = y - np.concatenate([[0.0], y[:-1]]) * 0.6
    return y * u ** 2.2 * 0.6


def boom(sr=SR, dur=1.4):
    """A deep impact on the chorus downbeat: a falling sine plus a soft thump."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    f = 35.0 + 45.0 * np.exp(-t / 0.12)
    y = np.sin(TAU * np.cumsum(f) / sr) * np.exp(-t / 0.55)
    y += np.random.default_rng(7).standard_normal(n) * np.exp(-t / 0.02) * 0.25
    return y * 0.9
