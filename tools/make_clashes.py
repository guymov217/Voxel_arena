#!/usr/bin/env python3
"""The metal-on-metal sounds of the game (art/audio/clash/<key>_<take>.ogg): weapons striking weapons, a blade on a helmet, a mace on a plate, a hammer on an anvil. Made from nothing but
a model of the steel, no recording and no outside source (numpy and ffmpeg only). The first set rang like bells, and measured so (three 100 Hz bands of 1 to 6 kHz held 60% of the power,
and it took half a second to fall 20 dB): a bar struck once and left to ring IS a bell. A clash is two lumps of steel driven into each other, rattling and grinding for a few hundredths of a
second, with the hands, the guards and the pommels loose on them; what rings after is short and sits on a dense cloud of modes that is more fizz than tone.

What it does, in the frequency domain (each sound is the force of the touch times the transfer function of what was struck):
  * the structure: a few hundred damped modes (a blade's bending both ways, its twist and its length-wise ring, from its size and the steel; a plate's, a helmet's, an anvil's irregular combs;
    a cloud of small ones for what rattles on them), each with its own decay (the higher the sooner gone; the hand takes the low ones);
  * the touch: a hard first pulse (a half-sine of 50 to 600 microseconds), the rebounds, and a rattle of small random impacts that drives the modes for 50 ms: why it crashes and does not ting;
  * the air: the crack of the touch (3.5 to 17 kHz, a millisecond), the snap (1.5 to 6.5 kHz), the clunk of the mass behind (300 to 1200 Hz), steel's sparkle, a little saturation;
  * scrapes: noise through a sweeping band and a comb of resonances, with the stick and slip of metal on metal and a squeal or two.

  python3 tools/make_clashes.py [--out art/audio/clash] [--takes 3] [--wet DIR] [--wav DIR] [key ...]

Three takes of each of the keys ClashSound.KEYS names (scripts/fighter/clash_sound.gd decides which a touch is). Levels are set among the sounds (a light parry quieter than a full blow, an anvil the
loudest) and to the loudness of the clang the game made on the fly (-12.6 dBFS over the first 100 ms). `--wet` also writes a stereo copy with a short arena slap, for listening; `--wav` keeps the dry
WAVs. Needs numpy and ffmpeg (libvorbis)."""
import os
import sys
import wave

import numpy as np

SR = 48000
TWO_PI = 2.0 * np.pi
C_BAR = float(np.sqrt(200e9 / 7850.0))
C_SHEAR = float(np.sqrt(80e9 / 7850.0))
_BETA = [4.7300408, 7.8532046, 10.9956078, 14.1371655, 17.2787597, 20.4203522, 23.5619449, 26.7035376, 29.8451302, 32.9867229, 36.1283155, 39.2699082]


def beta(n):
    return _BETA[n] if n < len(_BETA) else (n + 1.5) * np.pi


def bar_shape(n, x):
    b = beta(n)
    em = np.exp(-b)
    sb, cb = np.sin(b), np.cos(b)
    d = 0.5 * (1.0 - em * em) - sb * em
    sig = (0.5 * (1.0 + em * em) - cb * em) / d
    hyp = 0.5 * (np.exp(-b * (1.0 - x)) * (cb - sb - em) + np.exp(-b * x) * (1.0 - em * (sb + cb))) / d
    tri = np.cos(b * x) - sig * np.sin(b * x)
    return 0.5 * (hyp + tri)


def pulse_spec(f, tp):
    f = np.asarray(f, dtype=float)
    u = 2.0 * f * tp
    den = 1.0 - u * u
    with np.errstate(divide="ignore", invalid="ignore"):
        s = np.where(np.abs(den) < 1e-6, np.pi / 4.0, np.cos(np.pi * f * tp) / den)
    return np.abs(s)


class Rng:
    def __init__(self, seed):
        self.r = np.random.default_rng(seed)

    def u(self, a, b):
        return float(self.r.uniform(a, b))

    def g(self, s=1.0):
        return float(self.r.normal(0.0, s))

    def noise(self, n):
        return self.r.standard_normal(n)


def bandnoise(rng, n, lo, hi, order=2):
    x = rng.noise(n)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = (1.0 / (1.0 + (lo / np.maximum(f, 1.0)) ** (2 * order))) * (1.0 / (1.0 + (f / hi) ** (2 * order)))
    y = np.fft.irfft(X * g, n)
    return y / (np.sqrt(np.mean(y * y)) + 1e-12)


def highpass(y, fc, order=2, pad=0.3):
    n = len(y)
    p = int(pad * SR)
    X = np.fft.rfft(np.concatenate([y, np.zeros(p)]))
    f = np.fft.rfftfreq(n + p, 1.0 / SR)
    return np.fft.irfft(X * (1.0 / (1.0 + (fc / np.maximum(f, 1.0)) ** (2 * order))), n + p)[:n]


# ------------------------------------------------------------------------------------------ structures

def tau_of(f, ring, low=0.07, slope=0.85):
    """Decay time of a mode at f: `ring` seconds at 2 kHz, the higher the sooner gone (constant Q: slope 1), and what the hand holds (below ~700 Hz) gone in `low` seconds at the most."""
    f = np.asarray(f, dtype=float)
    t = ring * (2000.0 / f) ** slope
    return np.minimum(t, low + (ring - low) * np.clip((f - 150.0) / 1500.0, 0.0, 1.0))


class Structure:
    """A struck thing: arrays f, a (amplitude), tau, ph (phase)."""

    def __init__(self):
        self.f = np.zeros(0)
        self.a = np.zeros(0)
        self.tau = np.zeros(0)
        self.ph = np.zeros(0)

    def add(self, f, a, tau, rng):
        f = np.atleast_1d(np.asarray(f, float))
        self.f = np.concatenate([self.f, f])
        self.a = np.concatenate([self.a, np.atleast_1d(np.asarray(a, float)) * np.ones(len(f))])
        self.tau = np.concatenate([self.tau, np.atleast_1d(np.asarray(tau, float)) * np.ones(len(f))])
        self.ph = np.concatenate([self.ph, np.array([rng.u(0, TWO_PI) for _ in f])])

    def cloud(self, rng, n, lo, hi, amp, tau_lo, tau_hi):
        """The small things that rattle on it: n modes log-spread between lo and hi, amplitude lognormal, decays tau_lo..tau_hi."""
        f = np.exp(np.array([rng.u(np.log(lo), np.log(hi)) for _ in range(n)]))
        a = amp * np.exp(np.array([rng.g(0.7) for _ in range(n)]))
        tau = np.exp(np.array([rng.u(np.log(tau_lo), np.log(tau_hi)) for _ in range(n)]))
        self.add(f, a, tau, rng)

    def clunk(self, rng, n, lo, hi, amp, tau_lo, tau_hi):
        self.cloud(rng, n, lo, hi, amp, tau_lo, tau_hi)

    def sparkle(self, rng, n, amp, tau_lo=0.006, tau_hi=0.03):
        self.cloud(rng, n, 5000.0, 11000.0, amp, tau_lo, tau_hi)


BLADES = {  # length, thickness, width (m)
    "arming": (0.80, 0.0050, 0.042),
    "long": (1.00, 0.0055, 0.038),
    "great": (1.35, 0.0070, 0.052),
    "rapier": (1.00, 0.0040, 0.022),
    "dagger": (0.22, 0.0045, 0.028),
    "falchion": (0.70, 0.0060, 0.060),
    "spearhead": (0.35, 0.0040, 0.045),
}


def blade(rng, kind, strike=0.78, edge=0.6, ecc=0.6, longi=0.1, ring=0.12, low=0.06, slope=0.85, fmin=120.0, fmax=20000.0, jit=0.015, clunk=1.0, cloud=26, spark=3, pitch=1.0):
    """A blade struck at `strike` (0 hilt .. 1 tip): its modes from its size and the steel, the cloud of what rattles on it, the clunk of its mass, steel's sparkle. `ring`: seconds a 2 kHz mode lasts."""
    L, h, w = BLADES[kind]
    L *= rng.u(0.97, 1.03)
    f_flat1 = 3.5608 * (h / np.sqrt(12.0)) * C_BAR / L ** 2 * pitch
    f_edge1 = f_flat1 * w / h
    c_t = 2.0 * C_SHEAR * h / float(np.hypot(w, h))
    f_t1 = c_t / (2.0 * L) * rng.u(0.9, 1.1) * pitch
    f_l1 = C_BAR / (2.0 * L) * pitch
    s = Structure()
    fw = float(np.sqrt(max(0.0, 1.0 - edge * edge)))
    for f1, wf, fg in ((f_flat1, fw, 1.0), (f_edge1, edge, 0.7)):
        for n in range(0, 90):
            f = f1 * (beta(n) / beta(0)) ** 2 * (1.0 + jit * rng.u(-1, 1))
            if f > fmax:
                break
            if f < fmin:
                continue
            a = fg * wf * abs(float(bar_shape(n, strike))) * (1.0 + 0.4 * rng.g())
            s.add(f, abs(a), tau_of(f, ring, low, slope) * float(np.clip(np.exp(rng.g(0.2)), 0.65, 1.4)), rng)
    for n in range(1, 80):
        f = n * f_t1 * (1.0 + 0.5 * jit * rng.u(-1, 1))
        if f > fmax:
            break
        s.add(f, 0.9 * ecc * abs(float(np.cos(n * np.pi * strike))) * abs(1.0 + 0.4 * rng.g()), tau_of(f, ring, low, slope) * float(np.clip(np.exp(rng.g(0.2)), 0.65, 1.4)), rng)
    for n in range(1, 10):
        f = n * f_l1 * (1.0 + 0.3 * jit * rng.u(-1, 1))
        if f > fmax:
            break
        s.add(f, 0.6 * longi * abs(float(np.cos(n * np.pi * strike))), tau_of(f, ring * 1.8, low, slope * 0.8), rng)
    if cloud:
        s.cloud(rng, cloud, 600.0, 9500.0, 0.34, 0.012, 0.10)
    if clunk:
        s.clunk(rng, 7, 280.0 * pitch, 1300.0 * pitch, 0.9 * clunk, 0.012, 0.05)
    if spark:
        s.sparkle(rng, spark, 0.5)
    s.a = np.abs(s.a)
    return s


def plate(rng, f0, spacing, ring, char_f, boost=2.2, low=0.05, slope=0.85, fmax=17000.0, clunk=1.0, cloud=18, spark=2, hum=0.0):
    """A plate, a shield, a helmet, a breastplate, an anvil, a mace head: an irregular comb (modes repel each other: Rayleigh spacing), a tone at `char_f`, a cloud, a clunk."""
    s = Structure()
    fs = []
    f = f0
    while f < fmax:
        fs.append(f)
        sp = float(np.sqrt(-4.0 * np.log(rng.u(1e-3, 1.0)) / np.pi))
        f += spacing * (1.0 + f / 9000.0) * max(sp, 0.15)
    fs = np.array(fs)
    bump = 1.0 + (boost - 1.0) * np.exp(-0.5 * (np.log2(fs / char_f) / 0.6) ** 2)
    amp = np.exp(np.array([rng.g(0.7) for _ in fs])) * bump * (fs / (fs + 500.0)) ** 1.2
    s.add(fs, amp, tau_of(fs, ring, low, slope) * np.clip(np.exp(np.array([rng.g(0.2) for _ in fs])), 0.65, 1.4), rng)
    if cloud:
        s.cloud(rng, cloud, 600.0, 9000.0, 0.3, 0.010, 0.07)
    if clunk:
        s.clunk(rng, 7, 150.0, 900.0, 1.0 * clunk, 0.012, 0.06)
    if spark:
        s.sparkle(rng, spark, 0.4)
    return s


# ------------------------------------------------------------------------------------------ the touch

def force_spectrum(rng, n, tp, rattle=1.0, grit=1.0, dur_rattle=0.05, first=1.0, rebounds=1.0):
    """E(f) on the rfft grid of n samples: the first hard pulse, the rebounds, and the rattle (small random impacts for `dur_rattle` s, thickest at the start)."""
    f = np.fft.rfftfreq(n, 1.0 / SR)
    E = np.zeros(len(f), complex)
    t = 0.0
    a = first
    k = 1 + int(min(5, rng.r.poisson(1.3 * rebounds)))
    for i in range(k):
        tpi = tp * (1.0 if i == 0 else rng.u(0.9, 1.8))
        E += a * pulse_spec(f, tpi) * np.exp(-1j * TWO_PI * f * (t + 0.5 * tpi))
        t += rng.u(0.0005, 0.0045)
        a *= rng.u(0.25, 0.75)
    if rattle > 0.0:
        m = int(dur_rattle * SR)
        tt = np.arange(m) / SR
        imp = np.zeros(n)
        cnt = int(rattle * 260.0 * dur_rattle * 8.0)
        for _ in range(cnt):
            u = rng.u(0.0, 1.0)
            at = int(-0.4 * dur_rattle * np.log(1.0 - u * 0.98) * SR)
            if at < m:
                imp[2 + at] += rng.g(1.0) * 0.11 * rattle * np.exp(-at / SR / (0.4 * dur_rattle)) * (1.0 if grit <= 0 else grit)
        E += np.fft.rfft(imp) * 0.9
    return E


def modal_h(s, n):
    f = np.fft.rfftfreq(n, 1.0 / SR)
    w = TWO_PI * f
    H = np.zeros(len(f), complex)
    for i in range(0, len(s.f), 24):
        sl = slice(i, i + 24)
        wk = (TWO_PI * s.f[sl])[:, None]
        sg = (1.0 / s.tau[sl])[:, None]
        c = (s.a[sl] * np.exp(1j * s.ph[sl]))[:, None]
        H += (0.5 * c / (sg + 1j * (w[None, :] - wk)) + 0.5 * np.conj(c) / (sg + 1j * (w[None, :] + wk))).sum(0)
    return H


def crack_layer(rng, n, tp, level=1.0, bright=1.0, long=1.0):
    """The air's share of the touch: crack (3.5 to 17 kHz, ~1 ms), snap (1.5 to 6.5 kHz, ~4 ms), body (0.5 to 2.5 kHz, ~10 ms)."""
    m = min(int(0.04 * SR), n)
    t = np.arange(m) / SR
    a = bandnoise(rng, m, 3500.0 * bright, 17000.0, 2) * np.exp(-t / (0.0012 * long))
    b = bandnoise(rng, m, 1500.0 * bright, 6500.0, 2) * np.exp(-t / (0.004 * long))
    c = bandnoise(rng, m, 450.0, 2500.0, 2) * np.exp(-t / (0.011 * long))
    y = np.zeros(n)
    y[:m] = level * (2.0 * a + 1.4 * b + 0.8 * c)
    return y


def clash_mono(rng, A, B, dur=1.6, tp=1.2e-4, rattle=1.0, grit=1.0, crack=1.0, bright=1.0, balance=1.0, rebounds=1.0, dur_rattle=0.05, sat=1.8, ring_trim=1.0, thump_f=0.0, thump=0.0, first=1.0):
    """Two structures struck by the same force: mono dry, `dur` s."""
    n = 1
    while n < int(dur * SR) + 4096:
        n *= 2
    E = force_spectrum(rng, n, tp, rattle, grit, dur_rattle, first, rebounds)
    ya = np.fft.irfft(E * modal_h(A, n), n)
    yb = np.fft.irfft(E * modal_h(B, n), n)
    w = int(0.12 * SR)
    ya = ya / (np.sqrt(np.mean(ya[:w] ** 2)) + 1e-12)
    yb = yb / (np.sqrt(np.mean(yb[:w] ** 2)) + 1e-12) * balance
    y = (ya + yb) * ring_trim
    y += crack_layer(rng, n, tp, level=1.3 * crack, bright=bright)
    if thump > 0.0:
        t = np.arange(n) / SR
        y += thump * np.minimum(1.0, t / 0.0015) * np.exp(-t / 0.03) * (np.sin(TWO_PI * thump_f * t) + 0.5 * np.sin(TWO_PI * thump_f * 2.07 * t + 1.0))
    pk = np.max(np.abs(y[:int(0.2 * SR)])) + 1e-12
    y = np.tanh(sat * y / pk) / sat * pk
    return y[:int(dur * SR)]


def mail_rattle(rng, n, level=1.0, dur=0.28, density=1800.0, tau_env=0.07):
    y = np.zeros(n)
    for _ in range(int(density * dur)):
        t0 = -tau_env * np.log(rng.u(np.exp(-dur / tau_env), 1.0))
        s0 = int(t0 * SR)
        dec = rng.u(0.002, 0.012)
        m = min(int(8.0 * dec * SR), n - s0)
        if m < 16:
            continue
        tt = np.arange(m) / SR
        a = np.exp(rng.g(0.6)) * np.exp(-0.5 * t0 / tau_env)
        y[s0:s0 + m] += a * np.exp(-tt / dec) * np.sin(TWO_PI * rng.u(2500.0, 9500.0) * tt + rng.u(0.0, 6.2832))
    return level * y / (np.sqrt(np.mean(y[:int(0.15 * SR)] ** 2)) + 1e-12)


def stft_filter(noise, gains, N=2048, hop=512):
    n = len(noise)
    win = np.hanning(N)
    f = np.fft.rfftfreq(N, 1.0 / SR)
    out = np.zeros(n + N)
    norm = np.zeros(n + N)
    for j in range((n - N) // hop + 1):
        s = j * hop
        G = gains(s / SR + 0.5 * N / SR, f)
        out[s:s + N] += np.fft.irfft(np.fft.rfft(noise[s:s + N] * win) * G, N) * win
        norm[s:s + N] += win * win
    return out[:n] / np.maximum(norm[:n], 1e-3)


def scrape(rng, dur, f_lo, f_hi, level=1.0, chatter=60.0, squeals=2, pressure=1.0, hiss=1.0, tone=0.5, curve=1.0):
    """Steel drawn along steel: noise through a band that sweeps from f_lo to f_hi (the place of contact running along the blade), a comb of resonances that comes and goes, the stick-slip, a squeal or two."""
    n = int(dur * SR)
    noise = rng.noise(n)
    res = np.exp(np.array([rng.u(np.log(900.0), np.log(7500.0)) for _ in range(34)]))
    wres = np.exp(np.array([rng.g(0.8) for _ in res]))

    def gains(t, fr):
        u = min(1.0, max(0.0, t / dur)) ** curve
        c = f_lo * (f_hi / f_lo) ** u
        band = 1.0 / (1.0 + (np.abs(np.log2(np.maximum(fr, 1.0) / c)) / 0.9) ** 2)
        comb = (wres[:, None] / (1.0 + ((fr[None, :] - res[:, None]) / (res[:, None] * 0.012 + 15.0)) ** 2)).sum(0)
        return band * (hiss + tone * comb * (0.6 + 0.4 * np.sin(5.0 * u + res[0])))

    y = stft_filter(noise, gains)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.012) * np.minimum(1.0, (dur - t) / 0.04)
    slip = np.zeros(n)
    for _ in range(int(chatter * dur)):
        c = int(rng.u(0, dur) * SR)
        w = int(rng.u(0.0008, 0.0045) * SR)
        lo, hi = max(0, c - w), min(n, c + w)
        slip[lo:hi] += rng.u(0.25, 1.0) * np.hanning(hi - lo)
    slip = 0.3 + 0.7 * np.clip(slip, 0.0, 1.3) * pressure
    y = y * env * slip
    y = y / (np.sqrt(np.mean(y * y)) + 1e-12)
    for _ in range(squeals):
        d = rng.u(0.04, 0.12)
        s0 = int(rng.u(0.05, max(0.06, dur - d - 0.03)) * SR)
        m = int(d * SR)
        if s0 + m > n:
            continue
        tt = np.arange(m) / SR
        f = rng.u(1500.0, 5000.0)
        y[s0:s0 + m] += 0.45 * np.hanning(m) * np.sin(TWO_PI * f * (1.0 + 0.004 * np.sin(TWO_PI * rng.u(20, 60) * tt)) * tt)
    return y * level


def place(y, at, n):
    out = np.zeros(n)
    s = int(at * SR)
    m = min(len(y), n - s)
    if m > 0:
        out[s:s + m] = y[:m]
    return out


def pan(y, p):
    a = float(np.sqrt(0.5 * (1.0 - p)))
    b = float(np.sqrt(0.5 * (1.0 + p)))
    dl = int(abs(p) * 0.0004 * SR)
    left, right = y * a, y * b
    if p > 0 and dl:
        left = np.concatenate([np.zeros(dl), left[:len(left) - dl]])
    elif p < 0 and dl:
        right = np.concatenate([np.zeros(dl), right[:len(right) - dl]])
    return left, right


def room(rng, y, wet=0.1, tail=0.5, first=0.011):
    """A short dark arena slap for listening (the game puts its own on the dry file): stereo from mono."""
    n = len(y)
    m = int((tail + 0.5) * SR)
    outs = []
    for ch in range(2):
        ir = np.zeros(m)
        k = 1.0 + 0.2 * rng.u(-1, 1)
        for d, g in zip((first, 0.019, 0.034, 0.052, 0.078, 0.11), (0.5, 0.34, 0.28, 0.2, 0.14, 0.09)):
            i = int(d * k * SR)
            if i < m - 50:
                ir[i:i + 36] += (1.0 if rng.u(0, 1) > 0.25 else -1.0) * g * np.hanning(36) * (1.0 + 0.2 * rng.noise(36))
        tt = np.arange(m) / SR
        late = rng.noise(m)
        L = np.fft.rfft(late)
        fr = np.fft.rfftfreq(m, 1.0 / SR)
        L *= 1.0 / (1.0 + (fr / 3000.0) ** 2) * (1.0 / (1.0 + (200.0 / np.maximum(fr, 1.0)) ** 2))
        late = np.fft.irfft(L, m)
        env = np.exp(-6.91 * tt / tail) * np.minimum(1.0, tt / 0.03)
        ir += 0.5 * late * env / (np.sqrt(np.mean((late * env) ** 2)) + 1e-12) * 0.1
        N = 1
        while N < n + m:
            N *= 2
        rev = np.fft.irfft(np.fft.rfft(y, N) * np.fft.rfft(ir, N), N)[:n + m]
        dry = np.zeros(n + m)
        dry[:n] = y
        outs.append(dry + wet * rev)
    return outs


def trim(y, floor_db=-60.0, fade_ms=100.0):
    w = int(0.02 * SR)
    env = np.array([np.max(np.abs(y[i:i + w])) for i in range(0, len(y), w)])
    last = int(np.max(np.nonzero(env > env.max() * 10 ** (floor_db / 20.0))[0]))
    end = min(len(y), (last + 1) * w + int(fade_ms * SR / 1000.0))
    y = y[:end].copy()
    m = int(fade_ms * SR / 1000.0)
    y[-m:] *= np.linspace(1.0, 0.0, m) ** 2
    return y


def write(path, chans, peak_db=-1.0):
    x = np.stack(chans, 1)
    pk = np.max(np.abs(x))
    if pk > 0 and peak_db is not None:
        x = x * (10 ** (peak_db / 20.0) / pk)
    elif pk > 0.9441:
        x = x * (0.9441 / pk)
    rng = np.random.default_rng(1)
    d = (rng.random(x.shape) - rng.random(x.shape)) / 32768.0
    q = np.clip(np.round((x + d) * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(q.tobytes())


# ------------------------------------------------------------------------------------------ the situations

def _p(rng, base, spread=0.12):
    """A parameter a little different at every take."""
    return base * float(np.exp(rng.g(spread)))


def situation(name, take):
    """The dry mono sound of one situation, take number `take` (0, 1, 2...): the structures and the touch of it, each take with its own dice and a little different pitch, hardness and ring."""
    r = Rng(7919 * (1 + take) + sum(ord(c) for c in name) * 31)
    k = 1.0 + 0.06 * (r.u(-1, 1))             # pitch of this take
    def B(kind, strike, edge, ecc, ring, low=0.05, **kw):
        return blade(r, kind, strike=min(0.98, max(0.1, strike + 0.05 * r.u(-1, 1))), edge=edge, ecc=ecc, ring=_p(r, ring), low=low, pitch=k, **kw)
    def P(f0, spacing, ring, char_f, boost=2.4, **kw):
        return plate(r, f0 * k, spacing, _p(r, ring), char_f * k, boost=boost, **kw)
    def run(a, b, dur=1.3, tp=1.2e-4, **kw):
        return clash_mono(r, a, b, dur=dur, tp=_p(r, tp, 0.1), **kw)
    n = name
    if n == "sword_sword":                      # two blades, a good clash
        return run(B("arming", .78, .6, .6, .075, cloud=40), B("long", .74, .55, .55, .075, cloud=40), 1.2, 1.0e-4, rattle=1.4, rebounds=1.2)
    if n == "sword_sword_hard":                 # a full-strength blow: shorter, harsher, more grit
        return run(B("arming", .68, .8, .8, .06, .035, cloud=40), B("arming", .64, .8, .8, .06, .035, cloud=40), 1.0, 6.5e-5, rattle=2.0, rebounds=2.0, crack=1.6, grit=1.4, thump=0.5, thump_f=140.0)
    if n == "parry_light":                      # a tap
        return run(B("rapier", .86, .4, .35, .09, cloud=30), B("arming", .82, .45, .4, .09, cloud=30), 1.0, 1.7e-4, rattle=0.7, crack=0.5, rebounds=0.4)
    if n == "sword_hilt":                       # the strong part, the hand taking it: a dull tock
        return run(B("arming", .2, .6, .5, .04, .025, cloud=36), B("arming", .26, .6, .5, .04, .025, cloud=36), 0.8, 2.2e-4, rattle=1.0, crack=0.8, bright=0.8, thump=0.6, thump_f=170.0)
    if n == "tips_ting":                        # tip to tip: thin and high, a little ring, never a bell
        return run(B("long", .97, .15, .2, .13, .06, longi=1.0, cloud=22), B("rapier", .96, .15, .2, .13, .06, longi=1.0, cloud=22), 1.3, 7.5e-5, rattle=0.8, crack=0.6, bright=1.1)
    if n == "flat_slap":                        # the broad faces slapped together
        return run(B("arming", .6, .0, .05, .05, .03, cloud=34), B("arming", .55, .0, .05, .05, .03, cloud=34), 0.9, 5.5e-4, rattle=0.8, crack=0.6, bright=0.6, thump=0.5, thump_f=110.0)
    if n == "great_great":                      # two-handers: low, slow, heavy
        return run(B("great", .8, .55, .6, .10, .06, cloud=44, clunk=1.4), B("great", .76, .55, .6, .10, .06, cloud=44, clunk=1.4), 1.6, 3.8e-4, rattle=1.4, crack=1.2, bright=0.8, thump=0.7, thump_f=95.0, balance=0.95)
    if n == "great_sword":                      # a falchion or a two-hander on an arming sword
        return run(B("falchion", .72, .7, .7, .08, .045, cloud=40, clunk=1.2), B("arming", .7, .7, .65, .075, .04, cloud=40), 1.3, 1.5e-4, rattle=1.6, crack=1.5, bright=0.95, thump=0.5, thump_f=120.0, balance=0.85)
    if n == "dagger":
        return run(B("dagger", .7, .5, .5, .06, .03, fmin=300.0, cloud=26, clunk=0.5), B("dagger", .66, .5, .5, .06, .03, fmin=300.0, cloud=26, clunk=0.5), 0.9, 6e-5, rattle=0.9, crack=0.8, bright=1.25)
    if n == "spear_sword":                      # a spearhead on a sword
        return run(B("spearhead", .7, .5, .5, .07, .035, fmin=200.0, cloud=30), B("long", .72, .5, .5, .075, cloud=36), 1.1, 1.1e-4, rattle=1.1, crack=0.9, balance=0.9)
    if n == "axe_sword":                        # an axe's thick head on a sword
        return run(P(650.0, 330.0, .05, 2300.0, 2.2, cloud=28), B("arming", .74, .65, .6, .075, cloud=38), 1.2, 2.6e-4, rattle=1.4, crack=1.1, bright=0.9, thump=0.6, thump_f=210.0, balance=0.9)
    if n == "axe_shield":                       # an axe on an iron shield: a dull plate with a hand behind it
        return run(P(650.0, 330.0, .05, 2300.0, 2.2, cloud=28), P(140.0, 85.0, .045, 900.0, 2.4, cloud=30), 0.9, 3.2e-4, rattle=1.5, crack=1.0, bright=0.8, thump=0.6, thump_f=130.0, balance=1.4)
    if n == "sword_helm":                       # a blade on a closed shell of iron: the ring is round and high
        return run(B("arming", .78, .65, .6, .075, cloud=38), P(420.0, 155.0, .12, 1750.0, 2.4, cloud=30), 1.2, 1.4e-4, rattle=1.3, crack=1.2, balance=1.8)
    if n == "sword_plate":                      # a blade on a breastplate: broad, boomy, quick
        return run(B("arming", .74, .65, .6, .07, cloud=36), P(130.0, 70.0, .035, 620.0, 2.4, cloud=26), 0.9, 2.3e-4, rattle=1.3, crack=1.0, bright=0.85, thump=0.45, thump_f=100.0, balance=2.0)
    if n == "blunt_plate":                      # a mace on a plate: the weight, a thud with a metal ring behind
        return run(P(520.0, 420.0, .06, 1300.0, 2.0, cloud=26), P(160.0, 90.0, .05, 700.0, 2.4, cloud=28), 1.2, 5.5e-4, rattle=1.5, crack=1.1, bright=0.75, thump=0.9, thump_f=85.0, balance=1.5)
    if n == "anvil":                            # a warhammer on an anvil: nothing on it to stop the ring
        return run(P(900.0, 520.0, .09, 2100.0, 2.0, cloud=22), P(700.0, 130.0, .55, 2600.0, 3.2, low=0.12, cloud=14), 2.6, 9e-5, rattle=1.0, crack=1.4, bright=1.05, thump=0.4, thump_f=75.0, balance=1.1)
    if n == "sword_boss":                       # a blade on a shield's iron boss
        return run(B("arming", .76, .6, .6, .075, cloud=36), P(700.0, 210.0, .08, 1900.0, 2.6, cloud=26), 1.1, 1.3e-4, rattle=1.3, crack=1.1, bright=0.95, balance=1.7)
    if n == "shield_shield":                    # two shields shoved together
        return run(P(140.0, 85.0, .06, 900.0, 2.4, cloud=30), P(170.0, 95.0, .06, 1100.0, 2.4, cloud=30), 0.9, 4.5e-4, rattle=1.4, crack=0.8, bright=0.7, thump=0.85, thump_f=88.0)
    if n == "sword_limb":                       # a blade on a bracer or a greave: small plate, a short rattle (the mail's rings with it)
        a = run(B("arming", .76, .65, .6, .06, cloud=34), P(300.0, 200.0, .04, 900.0, 2.0, cloud=24), 1.0, 2.0e-4, rattle=1.4, crack=0.9, bright=0.9, balance=1.3, thump=0.4, thump_f=110.0)
        a = a + mail_rattle(r, len(a), level=0.55, dur=0.22)
        return a
    raise KeyError(name)


SITUATIONS = ["sword_sword", "sword_sword_hard", "parry_light", "sword_hilt", "tips_ting", "flat_slap", "great_great", "great_sword", "dagger", "spear_sword",
              "axe_sword", "axe_shield", "sword_helm", "sword_plate", "blunt_plate", "anvil", "sword_boss", "shield_shield", "sword_limb"]


def scrape_situations(name, take):
    r = Rng(104729 * (1 + take) + sum(ord(c) for c in name))
    if name == "slide_shing":                   # an edge drawn along a blade: a third of a second and a little ring at the end
        y = scrape(r, 0.38, r.u(1500.0, 2200.0), r.u(5500.0, 7500.0), level=1.0, chatter=45.0, squeals=2, curve=0.8)
        tail = clash_mono(r, blade(r, "arming", .9, .6, .6, ring=.07, low=.04, cloud=30), blade(r, "long", .86, .55, .55, ring=.07, low=.04, cloud=30), dur=0.7, tp=1.0e-4, rattle=0.8, crack=0.5, first=0.5)
        out = np.zeros(int(1.1 * SR))
        out[:len(y)] += 0.5 * y
        out[int(0.34 * SR):int(0.34 * SR) + len(tail)] += tail[:len(out) - int(0.34 * SR)]
        return out
    if name == "bind_drag":                     # the blades lock and are dragged: a long scrape of stick and slip
        y = scrape(r, 1.3, r.u(1200.0, 1800.0), r.u(3500.0, 5000.0), level=1.0, chatter=80.0, squeals=3, pressure=1.0, curve=1.2)
        tail = clash_mono(r, blade(r, "long", .7, .7, .7, ring=.07, low=.04, cloud=30), blade(r, "arming", .66, .7, .7, ring=.07, low=.04, cloud=30), dur=0.6, tp=1.4e-4, rattle=0.9, crack=0.5, first=0.4)
        out = np.zeros(int(1.9 * SR))
        out[:len(y)] += 0.45 * y
        out[int(1.28 * SR):int(1.28 * SR) + len(tail)] += tail[:len(out) - int(1.28 * SR)]
        return out
    raise KeyError(name)


SCRAPES = ["slide_shing", "bind_drag"]


# How loud each is against the others, dB: a light parry is not as loud as a full blow, an anvil is the loudest ring.
LEVELS = {"sword_sword": 0.0, "sword_sword_hard": 2.0, "parry_light": -5.0, "sword_hilt": -1.0, "tips_ting": -4.0, "flat_slap": -1.0, "great_great": 2.0, "great_sword": 1.0, "dagger": -3.0,
          "spear_sword": -1.0, "axe_sword": 1.0, "axe_shield": 0.0, "sword_helm": 0.0, "sword_plate": -1.0, "blunt_plate": 2.0, "anvil": 2.0, "sword_boss": 0.0, "shield_shield": 1.0,
          "sword_limb": -3.0, "slide_shing": -2.0, "bind_drag": -3.0}
TARGET_RMS_DB = -14.0     # of the first 100 ms (the game's own clang, made on the fly, is -12.6)


def finish(y, name):
    """The level of a sound among the others (its first 100 ms at TARGET_RMS_DB plus its own offset, the peak under -0.5 dBFS), the low rumble off, the end faded."""
    y = highpass(y, 60.0)
    y = trim(y, -55.0, 80.0)
    w = int(0.1 * SR)
    rms = float(np.sqrt(np.mean(y[:w] ** 2))) + 1e-12
    y = y * 10 ** ((TARGET_RMS_DB + LEVELS.get(name, 0.0)) / 20.0) / rms
    pk = float(np.max(np.abs(y)))
    if pk > 0.944:
        y = y * 0.944 / pk
    return y




def render_all(out_dir, takes=3, only=None, wet_dir=None, wav_dir=None):
    """Every key, `takes` takes: out_dir/<key>_<take 1..>.ogg (dry, mono, 48 kHz, Vorbis quality 5)."""
    import shutil
    import subprocess
    import tempfile
    if shutil.which("ffmpeg") is None:
        raise SystemExit("ffmpeg is needed (with libvorbis)")
    os.makedirs(out_dir, exist_ok=True)
    if wet_dir:
        os.makedirs(wet_dir, exist_ok=True)
    tmp = wav_dir or tempfile.mkdtemp(prefix="clash")
    os.makedirs(tmp, exist_ok=True)
    for name in SITUATIONS + SCRAPES:
        if only and name not in only:
            continue
        for take in range(takes):
            y = scrape_situations(name, take) if name in SCRAPES else situation(name, take)
            y = finish(y, name)
            wav = os.path.join(tmp, "%s_%d.wav" % (name, take + 1))
            write(wav, [y], peak_db=None)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", os.path.join(out_dir, "%s_%d.ogg" % (name, take + 1))], check=True)
            if wet_dir:
                l, rr = room(Rng(5000 + take + sum(ord(c) for c in name)), y, wet=0.09, tail=0.45)
                l, rr = highpass(l, 55.0), highpass(rr, 55.0)
                m = int(0.08 * SR)
                l[-m:] *= np.linspace(1, 0, m) ** 2
                rr[-m:] *= np.linspace(1, 0, m) ** 2
                write(os.path.join(wet_dir, "%s_%d.wav" % (name, take + 1)), [l, rr], peak_db=None)
            print("%-18s take %d  %.2f s" % (name, take + 1, len(y) / SR), flush=True)
    if not wav_dir:
        shutil.rmtree(tmp, ignore_errors=True)


def main(argv):
    import argparse
    ap = argparse.ArgumentParser(description="Build the metal-on-metal sounds of the game.")
    ap.add_argument("--out", default="art/audio/clash")
    ap.add_argument("--takes", type=int, default=3)
    ap.add_argument("--wet", default=None)
    ap.add_argument("--wav", default=None)
    ap.add_argument("keys", nargs="*")
    a = ap.parse_args(argv)
    render_all(a.out, a.takes, a.keys or None, a.wet, a.wav)


if __name__ == "__main__":
    main(sys.argv[1:])
