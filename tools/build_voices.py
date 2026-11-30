#!/usr/bin/env python3
"""Builds every creature's voice (art/audio/voices/<key>_<take>.ogg) from real CC0 / public-domain
recordings, each species its own animal: a wolf's howl is an NPS wolf, a bear a Yellowstone grizzly,
a boar a wild pig, a crocodile an alligator; the beasts of myth are layered from the animals they
are made of (a chimera: lion, goat and snake; a basilisk: a serpent and a cock; a cerberus: three
hounds). The men are men, and Medusa is a woman (Warfork's female voices, the throat kept). The
Phoenix sings (a day bird, an octave down) and the griffin caws (a crow, far down, over a big cat).
See art/CREDITS.md for every recording.

  python3 tools/build_voices.py --pool <conquest>/client/sounds --cc0 <cc0-public-domain-sounds> [--out art/audio/voices] [--demo <dir>]

The pools are hoffspot/conquest (its processed CC0 creature cuts, 48 kHz mp3) and
lavenderdotpet/cc0-public-domain-sounds (Warfork's player voices, The Motion Monkey's vocal pack).
Needs numpy, scipy and ffmpeg (with librubberband: Medusa, the Phoenix and the --hq build use it).

Afterwards: python3 tools/clean_voices.py (clipping, hiss and the noise floor taken out).
"""
import argparse, glob, os, subprocess, sys, tempfile
import numpy as np
from scipy import signal

SR = 44100
POOL = None
# --hq: the same voices made with better tools: pitch and time through Rubber Band (the grains of
# the overlap-add stretch beat against each other, the "synthetic" warble), a light spectral
# denoise of the recordings instead of a 7 kHz low-pass after, the throat effects at half depth, an
# arena's own reflections for the room, and a gentle compressor and a true limiter in place of the
# squash and the soft clip.
HQ = False
CC0 = None
_cache = {}

# ---------------------------------------------------------------- loading
def load(path):
    if path in _cache:
        return _cache[path]
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)
    if HQ:
        x = ff(x, "afftdn=nr=10:nf=-50:tn=1")
    x = trim(x)
    _cache[path] = x
    return x

def ff(x, chain):
    """A mono buffer through an ffmpeg filter chain."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-f", "f64le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", chain,
                          "-f", "f64le", "-ar", str(SR), "-ac", "1", "-"], input=np.ascontiguousarray(x, dtype=np.float64).tobytes(),
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float64).copy()

def rb(x, pitch=1.0, tempo=1.0, formant=False):
    """Rubber Band: pitch (ratio) and tempo (speed ratio) each on its own, at studio quality
    (formant: the throat's own resonances kept as they were, so a woman lowered stays a woman)."""
    if abs(pitch - 1.0) < 1e-3 and abs(tempo - 1.0) < 1e-3:
        return x
    return ff(x, f"rubberband=pitch={pitch:.5f}:tempo={tempo:.5f}:transients=mixed:pitchq=quality:window=standard:phase=laminar"
                 + (":formant=preserved" if formant else ""))

def pool(name, n=1):
    """The n-th (1-based, cycled) cut of a conquest family: pool("wolf-call", 2)."""
    files = sorted(glob.glob(os.path.join(POOL, f"{name}-[0-9].*.mp3")) + glob.glob(os.path.join(POOL, f"{name}-[0-9][0-9].*.mp3")))
    if not files:
        raise SystemExit(f"no {name} in {POOL}")
    return load(files[(n - 1) % len(files)])

def cc0(rel):
    return load(os.path.join(CC0, rel))

def warfork(name):
    return cc0(f"warfork-cc0/sounds/players/male/{name}.ogg")

def mm(name):
    return cc0(f"MMRetroArcadeSoundsPack1_0_5/Vocal/m4a/{name}.m4a")

def warfork_f(name):
    """A woman: Warfork's female player voice."""
    return cc0(f"warfork-cc0/sounds/players/female/{name}.ogg")

# ---------------------------------------------------------------- processing
def trim(x, thr=0.004):
    a = np.abs(x)
    idx = np.where(a > thr * max(1e-9, a.max()))[0]
    if len(idx) == 0:
        return x
    s = max(0, idx[0] - int(0.01 * SR)); e = min(len(x), idx[-1] + int(0.08 * SR))
    return x[s:e]

def shift(x, r):
    """Pitch and speed together by ratio r (r < 1: deeper and slower), like a bigger throat."""
    if abs(r - 1.0) < 1e-3:
        return x
    n = int(len(x) / r)
    return signal.resample(x, n) if n > 8 else x

def stretch(x, r):
    """Longer by r at the same pitch (phase-vocoder-less: granular overlap-add)."""
    if abs(r - 1.0) < 1e-3:
        return x
    if HQ:
        return rb(x, tempo=1.0 / r)
    g = int(0.06 * SR); hop_in = g // 2; hop_out = int(hop_in * r)
    win = np.hanning(g)
    out = np.zeros(int(len(x) * r) + g)
    pos_in = 0; pos_out = 0
    while pos_in + g < len(x):
        out[pos_out:pos_out + g] += x[pos_in:pos_in + g] * win
        pos_in += hop_in; pos_out += hop_out
    return out[:pos_out]

def deep(x, r, keep=0.65):
    """A bigger throat: pitched down by r, then pulled back toward its own length (keep: how
    much of the slowing stays, 1.0 all of it), so a man slowed to a giant does not smear."""
    if HQ:
        return rb(x, pitch=r, tempo=1.0 / (1 + (1 / r - 1) * keep))
    y = shift(x, r)
    want = len(x) * (1 + (1 / r - 1) * keep)
    return stretch(y, want / len(y))

def gain(x, g):
    return x * g

def vshift(x, r):
    """A voice's pitch by ratio r with its throat kept (Rubber Band, formants preserved): lowered, a
    woman is a deeper woman, not a man (shift() moves the resonances with the pitch, and past
    about 0.8 a woman turns into one)."""
    return rb(x, pitch=r, formant=True)

def vstretch(x, r):
    """Longer by r at the same pitch, the throat as it was (Rubber Band)."""
    return rb(x, tempo=1.0 / r) if abs(r - 1.0) > 1e-3 else x

def glide(x, r0, r1):
    """Pitch and speed together, the rate running from r0 to r1 along the sound (a voice sinking:
    1.0 -> 0.6, or a bird's note rising)."""
    n = len(x)
    if n < 8:
        return x
    u = np.linspace(0.0, 1.0, 512)
    k = np.concatenate([[0.0], np.cumsum((n / (r0 + (r1 - r0) * 0.5 * (u[1:] + u[:-1]))) * np.diff(u))])
    out_n = int(k[-1])
    pos = np.interp(np.arange(out_n), k, u) * (n - 1)
    return np.interp(pos, np.arange(n), x)

def vibrato(x, hz=5.5, depth=0.01, delay=0.15):
    """A singer's vibrato: the pitch swaying by +-depth at hz, grown in after the first notes."""
    t = np.arange(len(x)) / SR
    ramp = np.clip((t - delay) / 0.25, 0.0, 1.0)
    pos = np.arange(len(x)) + ramp * depth * SR / (2 * np.pi * hz) * np.sin(2 * np.pi * hz * t)
    return np.interp(pos, np.arange(len(x)), x)

def under(x, ref, k):
    """x scaled so its peak is k times ref's: snaps and clicks kept beneath a voice, not over it."""
    m = np.max(np.abs(x)) if len(x) else 0.0
    return x * (k * np.max(np.abs(ref)) / m) if m > 1e-9 else x

def rms_norm(x, db=-17.0, ceil=0.89):
    """Level by the sound's own body (its RMS over what is not silence), the peaks softly kept under
    ceil (a tanh shoulder over 0.7), found by a few rounds since the shoulder takes some of what was
    added: a short cry and a long one, a clean voice and a breathy one, come out as loud as one another."""
    a = np.abs(x)
    live = a > 0.03 * (a.max() + 1e-9)
    want = 10 ** (db / 20)
    g = 1.0
    k = 0.7
    for _ in range(8):
        y = x * g
        big = np.abs(y) > k
        y[big] = np.sign(y[big]) * (k + (ceil - k) * np.tanh((np.abs(y[big]) - k) / (ceil - k)))
        r = np.sqrt(np.mean(y[live] ** 2)) + 1e-9
        if abs(20 * np.log10(r / want)) < 0.2:
            break
        g *= want / r
    return y

def loudest(x, t, hop=0.01):
    """The stretch of t seconds where the sound is fullest (a song's best notes, a cry's body)."""
    n = int(t * SR)
    if len(x) <= n:
        return x
    e = np.convolve(x * x, np.ones(int(hop * SR)), "same")
    c = np.concatenate([[0.0], np.cumsum(e)])
    i = int(np.argmax(c[n:] - c[:-n]))
    return env(x[i:i + n], 0.02, 0.05)

def env(x, a=0.005, r=0.05):
    x = x.copy(); na = int(a * SR); nr = int(r * SR)
    if na > 0 and na < len(x): x[:na] *= np.linspace(0, 1, na)
    if nr > 0 and nr < len(x): x[-nr:] *= np.linspace(1, 0, nr)
    return x

def fade_out(x, t):
    n = min(len(x), int(t * SR)); x = x.copy()
    x[-n:] *= np.linspace(1, 0, n) ** 1.5
    return x

def cut(x, t0, t1=None):
    s = int(t0 * SR); e = len(x) if t1 is None else int(t1 * SR)
    return env(x[s:e])

def lp(x, f, o=2):
    b, a = signal.butter(o, min(f, SR * 0.49) / (SR / 2), "low"); return signal.lfilter(b, a, x)

def hp(x, f, o=2):
    b, a = signal.butter(o, max(f, 20) / (SR / 2), "high"); return signal.lfilter(b, a, x)

def bp(x, f0, f1):
    return hp(lp(x, f1), f0)

def peak(x, f, q=2.0, db=6.0):
    """A bell boost (or cut) at f."""
    A = 10 ** (db / 40); w = 2 * np.pi * f / SR; al = np.sin(w) / (2 * q)
    b = [1 + al * A, -2 * np.cos(w), 1 - al * A]; a = [1 + al / A, -2 * np.cos(w), 1 - al / A]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x)

def drive(x, k=2.0):
    """Throat rasp: soft clipping."""
    return np.tanh(x * k) / np.tanh(k)

def growl(x, hz=28.0, depth=0.5):
    """Sub-harmonic pulsing (vocal-fry) over a sound."""
    depth *= 0.5 if HQ else 1.0
    t = np.arange(len(x)) / SR
    return x * (1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * hz * t)) ** 0.7)

def tremolo(x, hz, depth=0.6):
    depth *= 0.5 if HQ else 1.0
    t = np.arange(len(x)) / SR
    return x * (1 - depth * 0.5 * (1 - np.cos(2 * np.pi * hz * t)))

def room(x, size=0.4, mix=0.18, seed=1):
    """A hall: decaying noise convolved in."""
    if HQ:
        return arena_room(x, size, mix, seed)
    rng = np.random.default_rng(seed)
    n = int(size * SR); t = np.arange(n) / SR
    ir = lp(rng.normal(0, 1, n) * np.exp(-t * (6.0 / size)), 5000)
    ir /= np.sqrt(np.sum(ir * ir)) + 1e-9
    wet = signal.fftconvolve(x, ir)[:len(x) + n]
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry + wet * mix * 3.0

def arena_room(x, size=0.4, mix=0.18, seed=1):
    """The arena: the first echoes off its wall and stands (dull: stone and people), then a tail
    whose top dies first (the sand drinks it), after a short gap (the walls are far)."""
    rng = np.random.default_rng(seed)
    n = int(size * SR); t = np.arange(n) / SR
    tail = rng.normal(0, 1, n)
    tail = lp(tail, 2200) * np.exp(-t * (6.0 / size)) + hp(tail, 2200) * np.exp(-t * (15.0 / size)) * 0.6
    tail[:int(0.014 * SR)] *= np.linspace(0, 1, int(0.014 * SR))
    tail /= np.sqrt(np.sum(tail * tail)) + 1e-9
    wet = signal.fftconvolve(x, tail)[:len(x) + n] * mix * 2.4
    early = np.zeros(len(wet))
    xl = lp(x, 3500)
    for d, g in ((0.019, 0.22), (0.031, 0.16), (0.047, 0.12), (0.071, 0.08)):
        i = int(d * SR)
        early[i:i + len(x)] += xl[:len(early) - i] * g * mix * 3.0
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry + wet + early

def mix(*parts):
    """Layers [(sound, offset_seconds, gain), ...] (or bare sounds)."""
    items = [p if isinstance(p, tuple) else (p, 0.0, 1.0) for p in parts]
    n = max(int(o * SR) + len(s) for s, o, g in items)
    out = np.zeros(n)
    for s, o, g in items:
        i = int(o * SR); out[i:i + len(s)] += s * g
    return out

def seq(*parts, gap=0.0):
    """One after another, with a gap (negative: overlapping)."""
    out = np.zeros(0)
    for p in parts:
        off = max(0.0, len(out) / SR + gap)
        out = mix((out, 0.0, 1.0), (p, off, 1.0))
    return out

def norm(x, p=0.9):
    m = np.max(np.abs(x)) if len(x) else 0
    return x * (p / m) if m > 1e-9 else x

def finish(x, p=0.9, hp_f=40):
    if HQ:
        # A gentle compressor (2.2:1 over the top 15 dB, soft knee) and a true limiter: the body
        # brought up without the squash, no clipping, no fizz of distortion on it.
        x = norm(np.nan_to_num(hp(x, hp_f)), 0.5)
        x = ff(x, "acompressor=threshold=0.09:ratio=2.2:attack=8:release=140:knee=4:makeup=1,"
                  "alimiter=limit=0.89:attack=1.5:release=50:level=disabled")
        return np.nan_to_num(norm(env(x, 0.003, 0.03), p))
    x = np.nan_to_num(hp(x, hp_f))
    # A gentle compressor: the loud bits tamed, the body brought up.
    e = np.sqrt(np.maximum(lp(x * x, 25), 0) + 1e-9); g = 1 / (0.35 + e * 2.0); x = x * g
    x = drive(norm(x, 0.95), 1.4)
    return np.nan_to_num(norm(env(x, 0.003, 0.03), p))

def noise(t, seed=0):
    return np.random.default_rng(seed).normal(0, 1, int(t * SR))

def thump(f=70.0, t=0.18, seed=0):
    """A chest beat / foot: a decaying low sine with a knock."""
    n = int(t * SR); tt = np.arange(n) / SR
    body = np.sin(2 * np.pi * (f * tt + 30 * np.exp(-tt * 25))) * np.exp(-tt * 14)
    knock = lp(noise(t, seed), 900) * np.exp(-tt * 60) * 0.5
    return (body + knock) * 0.8

def trumpet(t=1.2, f0=520.0, glide=(1.0, 1.35, 0.9), seed=0):
    """A brassy blare: a sawtooth with vibrato and breath, through two horn resonances."""
    n = int(t * SR); tt = np.arange(n) / SR
    k = np.interp(tt, [0, t * 0.35, t], glide)
    f = f0 * k * (1 + 0.025 * np.sin(2 * np.pi * 6.5 * tt + 1.0))
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = sum(np.sin(h * ph) / h for h in range(1, 14))
    rasp = bp(noise(t, seed), 800, 5000) * 0.35
    x = saw * (1 + 0.4 * rasp)
    x = peak(peak(x, 900, 1.6, 9), 2200, 2.0, 6)
    a = np.minimum(1, tt / 0.08) * np.minimum(1, (t - tt) / 0.25)
    return drive(x * a, 3.0)

# ---------------------------------------------------------------- the voices
V = {}
def voice(key):
    def deco(fn):
        V[key] = fn; return fn
    return deco

# The lion in the pool is inside the drake cuts (a lion's growl with a slowed bison or alligator);
# sped back up it is a lion's roar again, with the bison's bellow under it.
def lion_roar(i):
    return growl(drive(shift(pool("dragon-attack", i), 1.5), 1.6), 26, 0.35)

@voice("lion")
def lion(ev, i):
    if ev == "call":  # the roar, a heavy chest and a hall
        x = seq(lion_roar(i), gain(shift(pool("dragon-call", i), 1.45), 0.7), gap=-0.3)
        return room(peak(lp(x, 4500), 250, 1.2, 5), 0.5, 0.22)
    if ev == "hurt":
        return room(drive(shift(pool("big-cat-hurt", i), 0.72), 1.8), 0.3, 0.1)
    return room(fade_out(seq(lion_roar(i), shift(pool("dragon-death", i), 1.35), gap=-0.2), 1.2), 0.6, 0.25)

@voice("tiger")
def tiger(ev, i):
    if ev == "call":  # the puma's snarl and spit: sharper and hissier than the lion
        return room(peak(seq(shift(pool("big-cat-attack", i), 0.85), shift(pool("big-cat-call", i), 0.8), gap=-0.15), 1800, 1.5, 4), 0.35, 0.14)
    if ev == "hurt":
        return shift(pool("big-cat-hurt", i + 1), 0.85)
    return room(fade_out(shift(pool("big-cat-death", i), 0.85), 1.0), 0.4, 0.15)

@voice("bear")
def bear(ev, i):
    if ev == "call":  # a grizzly's roar
        return room(peak(pool("bear-attack", i), 180, 1.0, 4), 0.45, 0.16)
    if ev == "hurt":
        return pool("bear-hurt", i)
    return room(fade_out(pool("bear-death", i), 0.8), 0.5, 0.2)

@voice("gorilla")
def gorilla(ev, i):
    beats = mix(*[(thump(85, 0.16, k), 0.11 * k, 0.9 - 0.06 * k) for k in range(7)])
    if ev == "call":  # the chest beat, then a bellowing roar: a deep man's throat with a bear under it
        roar = mix(growl(deep(pool("human-rough-attack", i), 0.62), 32, 0.4), (shift(pool("bear-attack", i), 0.9), 0.05, 0.45))
        return room(seq(beats, drive(roar, 2.0), gap=-0.1), 0.5, 0.2)
    if ev == "hurt":
        return room(growl(deep(pool("human-rough-hurt", i), 0.68), 30, 0.3), 0.3, 0.1)
    return room(fade_out(mix(growl(deep(pool("human-rough-death", i), 0.6), 24, 0.4), (shift(pool("bear-death", i), 0.85), 0.3, 0.35)), 1.0), 0.6, 0.25)

@voice("wolf")
def wolf(ev, i):
    if ev == "call":  # the snarl, and on the third take a howl
        if i == 3:
            return room(cut(pool("wolf-call", 1), 0, 2.6), 0.6, 0.2)
        return room(seq(pool("wolf-attack", i), gain(pool("wolf-attack", i + 2), 0.8), gap=-0.1), 0.3, 0.1)
    if ev == "hurt":
        return pool("wolf-hurt", i)
    return room(fade_out(pool("wolf-death", i), 0.7), 0.4, 0.15)

@voice("hyena")
def hyena(ev, i):
    # Darkened and quieter after the fact: the climbing yelps were the shrillest thing heard.
    return gain(lp(shift(_hyena(ev, i), 0.84), 2600), 0.35)

def _hyena(ev, i):
    yelp = pool("wolf-hurt", i)
    def giggle(n=7, r0=1.25, r1=1.7, k=0):  # the giggle: quick yelps climbing in pitch, "hee-hee-hee"
        bits = []
        for j in range(n):
            r = r0 + (r1 - r0) * j / max(1, n - 1)
            bits.append((cut(shift(yelp, r), 0, 0.13), 0.085 * j + 0.012 * ((j + k) % 2), 0.75 + 0.25 * j / n))
        return mix(*bits)
    def whoop():  # the whoop: a long rising "whooo-oop"
        a = stretch(cut(shift(yelp, 0.95), 0, 0.2), 4.0)
        b = stretch(cut(shift(yelp, 1.25), 0, 0.16), 2.0)
        return lp(seq(a, b, gap=-0.12), 3500)
    if ev == "call":
        return room(seq(whoop(), giggle(7 + i, 1.2, 1.55 + 0.1 * i, i), gap=0.05), 0.35, 0.12)
    if ev == "hurt":
        return seq(shift(pool("wolf-hurt", i + 1), 1.3), gain(giggle(4, 1.3, 1.5, i), 0.7), gap=-0.05)
    return room(fade_out(seq(shift(pool("wolf-death", i), 1.2), gain(giggle(5, 1.15, 0.95, i), 0.6), gap=-0.15), 0.8), 0.4, 0.15)

@voice("rat")
def rat(ev, i):
    # A giant rat. The squeals were the loudest, shrillest thing in the arena (a pack of them at
    # once): now low chitters and a hiss through the teeth, darkened, short and quiet.
    if ev == "call":
        return soft(short(shift(pool("rat-call", i), 0.6), 0.55), 0.26, 2600)
    if ev == "hurt":
        return soft(short(shift(pool("rat-hurt", i), 0.62), 0.35), 0.28, 2600)
    return soft(fade_out(cut(shift(pool("rat-death", i), 0.6), 0, 1.0), 0.45), 0.3, 2400)

@voice("boar")
def boar(ev, i):
    if ev == "call":
        return seq(pool("boar-call", i), pool("boar-attack", i), gap=-0.05)
    if ev == "hurt":
        return pool("boar-hurt", i)
    return fade_out(pool("boar-death", i), 0.6)

@voice("bull")
def bull(ev, i):
    if ev == "call":  # the bellow: a cow's moo brought down to a bull, rasped, a snort before it
        snort = drive(bp(noise(0.25, i), 300, 2500) * np.exp(-np.arange(int(0.25 * SR)) / SR * 18), 2.0) * 0.5
        bellow = growl(drive(deep(pool("cow-moo", i), 0.72, 0.5), 2.2), 30, 0.3)
        return room(seq(snort, peak(bellow, 220, 1.2, 6), gap=0.05), 0.4, 0.15)
    if ev == "hurt":
        return drive(shift(cut(pool("cow-moo", i + 1), 0, 0.7), 0.8), 1.8)
    return room(fade_out(growl(shift(pool("cow-moo", i), 0.62), 22, 0.4), 1.2), 0.5, 0.2)

@voice("rhino")
def rhino(ev, i):
    if ev == "call":  # the rhino's squeal-grunt: a pig brought far down, over a deep rumble
        rumble = shift(pool("croc-call", i), 0.6)
        return room(mix(drive(shift(pool("boar-attack", i), 0.55), 1.8), (rumble, 0.0, 0.6)), 0.45, 0.16)
    if ev == "hurt":
        return drive(shift(pool("boar-hurt", i), 0.58), 1.6)
    return room(fade_out(mix(shift(pool("boar-death", i), 0.5), (shift(pool("croc-death", i), 0.7), 0.2, 0.5)), 1.0), 0.5, 0.2)

@voice("goat")
def goat(ev, i):
    if ev == "call":  # the bleat, with a goat's wobble
        return tremolo(shift(pool("sheep-bleat", i), 1.12), 9.0, 0.5)
    if ev == "hurt":
        return tremolo(shift(cut(pool("sheep-bleat", i + 1), 0, 0.5), 1.3), 10.0, 0.5)
    return fade_out(tremolo(shift(pool("sheep-bleat", i), 0.95), 7.0, 0.6), 0.7)

def elephant_trumpet(i, r=1.0, t=None):
    # The trumpet: a horse's whinny brought down to an elephant's throat (its length kept),
    # blown hard through a brassy band; a short bright blast of a horn only at the start.
    whin = deep(pool("horse-whinny", i), 0.6 * r, 0.35)
    if t is not None:
        whin = cut(whin, 0, t)
    brass = drive(bp(whin, 260, 4200), 4.0)
    blast = trumpet(0.28, 520 * r, (0.9, 1.25, 1.2), i) * 0.3
    return peak(mix((brass, 0.0, 1.0), (blast, 0.0, 1.0)), 700, 1.2, 4)

def elephant_rumble(i, r=1.0):
    return lp(growl(shift(pool("croc-call", i), 0.55 * r), 14, 0.4), 220)

@voice("elephant")
def elephant(ev, i):
    if ev == "call":
        return room(mix(elephant_trumpet(i), (elephant_rumble(i), 0.0, 0.8)), 0.6, 0.2)
    if ev == "hurt":
        return room(mix(elephant_trumpet(i + 1, 1.1, 0.7), (elephant_rumble(i), 0.0, 0.5)), 0.4, 0.14)
    return room(fade_out(seq(elephant_trumpet(i, 0.92), gain(elephant_rumble(i, 0.9), 1.0), gap=-0.4), 1.3), 0.7, 0.24)

@voice("mammoth")
def mammoth(ev, i):
    # Deeper and heavier than the elephant: the trumpet lower, the rumble louder and longer.
    if ev == "call":
        return room(mix(elephant_trumpet(i, 0.78), (elephant_rumble(i, 0.8), 0.0, 1.1)), 0.8, 0.26)
    if ev == "hurt":
        return room(mix(elephant_trumpet(i + 1, 0.85, 0.8), (elephant_rumble(i, 0.8), 0.0, 0.8)), 0.5, 0.18)
    return room(fade_out(seq(elephant_trumpet(i, 0.72), gain(elephant_rumble(i, 0.7), 1.2), gap=-0.5), 1.6), 0.9, 0.3)

@voice("crocodile")
def crocodile(ev, i):
    # A deep rumbling bellow, the hiss taken down: deeper and darker than the alligator as cut.
    return lp(shift(_crocodile(ev, i), 0.74), 1400)

def _crocodile(ev, i):
    if ev == "call":  # an alligator's bellow and a hiss
        return room(peak(seq(pool("croc-call", i), pool("croc-attack", i), gap=-0.2), 120, 1.0, 5), 0.4, 0.14)
    if ev == "hurt":
        return pool("croc-hurt", i)
    return room(fade_out(pool("croc-death", i), 0.8), 0.5, 0.18)

@voice("python")
def python(ev, i):
    if ev == "call":  # a long, heavy hiss: a great snake
        return seq(shift(pool("snake-call", i), 0.78), shift(pool("snake-attack", i), 0.8), gap=-0.1)
    if ev == "hurt":
        return shift(pool("snake-hurt", i), 0.8)
    return fade_out(shift(pool("snake-death", i), 0.75), 0.8)

@voice("basilisk")
def basilisk(ev, i):
    # The king of serpents, hatched from a cock's egg: a cock's crow brought down to a croak over a hiss.
    # Low-passed at 3 kHz: the driven crow over the hiss was a piercing din (user).
    crow = growl(drive(shift(pool("rooster", i), 0.48), 1.8), 40, 0.35)
    if ev == "call":
        return lp(lp(room(mix(shift(pool("snake-call", i), 0.7), (crow, 0.25, 0.9)), 0.5, 0.2), 3000), 3000)
    if ev == "hurt":
        return lp(lp(room(mix(shift(pool("snake-hurt", i), 0.7), (cut(crow, 0, 0.5), 0.0, 0.8)), 0.3, 0.1), 3000), 3000)
    return lp(lp(room(fade_out(mix(shift(pool("snake-death", i), 0.65), (shift(crow, 0.85), 0.1, 0.8)), 1.0), 0.6, 0.22), 3000), 3000)

@voice("scorpion")
def scorpion(ev, i):
    # A rasp of stridulation (a rattle) and a cockroach's hiss, brought down to a giant's.
    rattle = shift(pool("skeleton-call", i), 1.3)
    hiss = drive(shift(pool("spider-attack", i), 0.6), 1.6)
    if ev == "call":
        return mix((rattle, 0.0, 0.7), (hiss, 0.15, 1.0))
    if ev == "hurt":
        return mix((shift(pool("spider-hurt", i), 0.6), 0, 1.0), (shift(pool("skeleton-hurt", i), 1.3), 0, 0.5))
    return fade_out(mix((shift(pool("spider-death", i), 0.6), 0, 1.0), (pool("skeleton-death", i), 0.2, 0.5)), 0.8)

@voice("spider")
def spider(ev, i):
    # A dry chitter of wing snaps, fast, with high chirps: nothing of the scorpion's rasp.
    chit = shift(pool("spider-call", i), 1.15)
    if ev == "call":
        return seq(chit, gain(shift(pool("bats-call", i), 0.55), 0.5), shift(pool("spider-call", i + 1), 1.0), gap=-0.05)
    if ev == "hurt":
        return mix(shift(pool("bats-hurt", i), 0.6), (shift(pool("spider-hurt", i), 1.2), 0.0, 0.6))
    return fade_out(seq(shift(pool("spider-death", i), 1.1), gain(shift(pool("bats-death", i), 0.6), 0.5), gap=-0.2), 0.6)

@voice("ostrich")
def ostrich(ev, i):
    # The ostrich's own two sounds: a low boom, felt more than heard (an owl's hoot brought far
    # down and darkened), and the hiss of a bird that means it. No shriek: it is not a gull.
    boom = lp(peak(growl(shift(pool("owl", i), 0.42), 16, 0.25), 90, 1.0, 6), 700)
    hiss = lp(hp(shift(pool("hiss", i), 0.85), 900), 5000)
    if ev == "call":
        return room(seq(boom, gain(boom, 0.6), gap=-0.05), 0.5, 0.15)
    if ev == "hurt":
        return seq(gain(cut(hiss, 0, 0.45), 0.7), gain(cut(boom, 0, 0.5), 0.6), gap=-0.15)
    return room(fade_out(seq(gain(cut(hiss, 0, 0.6), 0.6), boom, gap=-0.1), 1.0), 0.5, 0.18)

@voice("griffin")
def griffin(ev, i):
    # An eagle's head on a lion: a great bird's rasping caw (a crow brought far down) with a big
    # cat's snarl behind it, short, and neither shrill nor loud. It was a gull's wail brought down,
    # a din for three seconds at a time, and the Phoenix's too (user: "annoying, maddening").
    caw = lp(peak(shift(pool("crow", i), 0.66), 700, 1.2, 3), 3000)
    if ev == "call":
        return room(mix(caw, (cut(shift(pool("big-cat-call", i), 0.95), 0, 1.1), 0.16, 0.7)), 0.5, 0.18)
    if ev == "hurt":
        return mix(cut(caw, 0, 0.55), (shift(pool("big-cat-hurt", i), 0.9), 0.04, 0.6))
    return room(fade_out(seq(caw, gain(shift(pool("big-cat-death", i), 0.9), 0.8), gap=-0.25), 0.9), 0.6, 0.2)

# The day birds whose notes stay soft an octave down (the pool's 3 and 8 are shrill even then).
PHOENIX_SONGS = [1, 6, 4]

@voice("phoenix")
def phoenix(ev, i):
    # The firebird sings, it does not screech: a day bird's clearest notes an octave down and slower,
    # as a bird the size of a house would, swaying like a singer's, two voices a hair apart (warm,
    # not a pure whistle), the snaps of a fire beneath and a hall's tail. Soft, nothing of the
    # griffin's rasp; short, and not loud.
    base = lp(rb(loudest(pool("bird-day", PHOENIX_SONGS[(i - 1) % 3]), 1.0), pitch=0.46, tempo=0.72), 2600)
    def sing(x):
        x = vibrato(x, 5.4, 0.011)
        return env(mix((x, 0.0, 1.0), (shift(x, 1.007), 0.011, 0.6)), 0.05, 0.12)
    embers = lp(hp(pool("crackle", i), 800), 3000)
    if ev == "call":
        song = sing(glide(base, 0.92, 1.08))
        return room(mix((song, 0.0, 1.0), (under(cut(embers, 0, 1.2), song, 0.22), 0.15, 1.0)), 0.8, 0.26)
    if ev == "hurt":
        song = sing(glide(fade_out(cut(base, 0, 0.55), 0.2), 1.12, 0.88))
        return room(mix((song, 0.0, 1.0), (under(cut(embers, 0, 0.35), song, 0.3), 0.0, 1.0)), 0.4, 0.15)
    song = sing(glide(base, 1.0, 0.55))
    return room(fade_out(mix((song, 0.0, 1.0), (under(embers, song, 0.25), 0.25, 1.0), (under(pool("crackle", i + 1), song, 0.22), 0.9, 1.0)), 1.2), 1.0, 0.3)

@voice("cerberus")
def cerberus(ev, i):
    # Three hounds at once, each its own depth, in a cavern.
    def three(fam, k, rs=(0.62, 0.78, 0.95), offs=(0.0, 0.12, 0.22)):
        return mix(*[(shift(pool(fam, k + j), rs[j]), offs[j], 1.0 - 0.15 * j) for j in range(3)])
    if ev == "call":
        return room(seq(three("wolf-attack", i), gain(three("dog-bark", i, (0.6, 0.75, 0.9), (0.0, 0.18, 0.3)), 0.9), gap=-0.1), 0.9, 0.3)
    if ev == "hurt":
        return room(three("wolf-hurt", i), 0.5, 0.2)
    return room(fade_out(three("wolf-death", i, (0.6, 0.75, 0.9), (0.0, 0.3, 0.55)), 1.0), 1.0, 0.3)

@voice("hydra")
def hydra(ev, i):
    # Many serpents hissing over one another, over a deep reptile bellow.
    def hisses(fam, k):
        return mix(*[(shift(pool(fam, k + j), r), o, g) for j, (r, o, g) in enumerate([(0.7, 0.0, 1.0), (0.9, 0.15, 0.8), (1.1, 0.28, 0.7), (0.8, 0.45, 0.8)])])
    if ev == "call":
        return room(mix(hisses("snake-call", i), (growl(shift(pool("croc-call", i), 0.65), 20, 0.4), 0.2, 0.9)), 0.8, 0.28)
    if ev == "hurt":
        return room(mix(hisses("snake-hurt", i), (shift(pool("croc-hurt", i), 0.75), 0.0, 0.8)), 0.4, 0.15)
    return room(fade_out(mix(hisses("snake-death", i), (shift(pool("croc-death", i), 0.6), 0.1, 1.0)), 1.4), 0.9, 0.3)

@voice("chimera")
def chimera(ev, i):
    # Lion, goat and serpent, one after another.
    if ev == "call":
        return room(seq(lion_roar(i), tremolo(shift(pool("sheep-bleat", i), 0.95), 9.0, 0.5), shift(pool("snake-attack", i), 0.85), gap=-0.1), 0.6, 0.22)
    if ev == "hurt":
        return mix(tremolo(shift(cut(pool("sheep-bleat", i + 1), 0, 0.6), 1.1), 10.0, 0.5), (shift(pool("big-cat-hurt", i), 0.75), 0.0, 0.7))
    return room(fade_out(seq(lion_roar(i), gain(tremolo(shift(pool("sheep-bleat", i), 0.8), 7.0, 0.6), 0.8), shift(pool("snake-death", i), 0.8), gap=-0.2), 1.2), 0.7, 0.25)

@voice("manticore")
def manticore(ev, i):
    # A lion's body with a man's face: the roar and a man's cry in one throat.
    if ev == "call":
        return room(mix(lion_roar(i), (growl(deep(pool("human-rough-attack", i), 0.75), 35, 0.3), 0.1, 0.9)), 0.6, 0.22)
    if ev == "hurt":
        return mix(shift(pool("human-rough-hurt", i), 0.8), (shift(pool("big-cat-hurt", i), 0.75), 0.0, 0.6))
    return room(fade_out(mix(deep(pool("human-rough-death", i), 0.72), (shift(pool("dragon-death", i), 1.35), 0.3, 0.8)), 1.2), 0.7, 0.25)

@voice("dragon")
def dragon(ev, i):
    if ev == "call":  # the drake's roar, with the fire's breath after it
        return room(seq(pool("dragon-call", i), pool("dragon-attack", i), gain(pool("dragon-breath", i), 0.5), gap=-0.3), 1.0, 0.3)
    if ev == "hurt":
        return room(pool("dragon-hurt", i), 0.5, 0.18)
    return room(fade_out(pool("dragon-death", i), 1.2), 1.1, 0.32)

# The men.
# The men: three throats (a lighter man, a middling one, a heavy one), each quiet and short.
# Only the soft cuts (the conquest "human" family), no saturation, the level a third of a
# beast's: a blow draws a breath or a grunt, not a war cry; the cry is kept for a lost limb
# and for death.
def soft(x, p=0.42, lpf=None):
    x = np.nan_to_num(hp(trim(x), 60))
    if lpf:
        x = lp(x, lpf)
    e = np.sqrt(np.maximum(lp(x * x, 20), 0) + 1e-9)
    x = x / (0.6 + e * 1.2)
    return np.nan_to_num(norm(env(x, 0.004, 0.04), p))

def short(x, t):
    return fade_out(cut(x, 0, t), 0.12)

THROATS = {
    "man_light": dict(r=1.12, lpf=9000, hurt=[1, 3, 1, 3, 1, 3], att=[1, 4, 2, 1, 4, 2], rough=[3, 2, 3, 2, 3, 2], death=[1, 2, 3]),
    "man_mid":   dict(r=1.0,  lpf=7000, hurt=[3, 4, 1, 3, 4, 1], att=[2, 5, 4, 2, 5, 4], rough=[3, 1, 3, 1, 3, 1], death=[2, 1, 3]),
    "man_heavy": dict(r=0.86, lpf=4500, hurt=[4, 3, 4, 3, 4, 3], att=[4, 1, 5, 4, 1, 5], rough=[1, 4, 3, 1, 4, 3], death=[3, 2, 1]),
}

def man_voice(key, ev, i):
    T = THROATS[key]
    r = T["r"] * (1 + 0.035 * ((i % 3) - 1))
    k = i - 1
    if ev == "effort":    # a breath of effort with the swing
        x = short(pool("human-attack", T["att"][k]), 0.3) * 0.8
    elif ev == "grunt":   # the breath knocked out of him
        x = short(pool("human-hurt", T["hurt"][k]), 0.22) * 0.7
    elif ev == "pain":
        x = short(pool("human-hurt", T["hurt"][k]), 0.45)
    elif ev == "scream":  # a lost limb: the rough hurt, still no bellow
        x = short(pool("human-rough-hurt", T["rough"][k]), 0.6)
    else:
        x = fade_out(cut(pool("human-death", T["death"][k % 3]), 0, 1.1), 0.5)
    p = {"effort": 0.3, "grunt": 0.3, "pain": 0.42, "scream": 0.5, "death": 0.45}[ev]
    return soft(shift(x, r), p, T["lpf"])

for _k in THROATS:
    V[_k] = (lambda key: (lambda ev, i: man_voice(key, ev, i)))(_k)

# The giants of myth (bosses): each his own throat.
@voice("cyclops")
def cyclops(ev, i):
    if ev == "rage":
        # His one eye put out: a huge man's scream of agony, doubled by a second voice, a bear's
        # pain under it, and the ragged breath after (user: he screams and rages).
        scream = stretch(deep(pool("human-rough-death", i), 0.62), 1.3)
        second = stretch(deep(pool("human-rough-hurt", i + 1), 0.58), 1.2)
        beast = shift(pool("bear-hurt", i), 0.78)
        gasp = fade_out(cut(drive(shift(pool("breath", i), 0.55), 1.4), 0, 0.8), 0.4) * 0.55
        x = mix(scream, (second, 0.16, 0.7), (beast, 0.04, 0.4))
        x = growl(drive(x, 1.7), 22, 0.32)
        return room(seq(fade_out(x, 0.7), gasp, gap=-0.2), 1.0, 0.32)
    if ev == "rampage":
        # Blind and mad with it: bellows and snarls as he lashes about after the man he cannot see.
        src = "human-rough-attack" if i <= 4 else "human-rough-hurt"   # (four cuts: the fifth a hurt one)
        x = mix(deep(pool(src, i), 0.55), (shift(pool("troll-attack", i), 0.82), 0.06, 0.55))
        if i % 2 == 0:
            x = seq(x, cut(drive(shift(pool("bear-attack", i), 0.85), 1.5), 0, 0.5), gap=-0.12)
        return room(growl(drive(x, 1.9), 26, 0.3), 0.8, 0.28)
    if ev == "call":  # a huge, slow man's bellow
        return room(growl(drive(deep(pool("human-rough-attack", i), 0.55), 1.8), 24, 0.35), 0.8, 0.28)
    if ev == "hurt":
        return room(deep(pool("human-rough-hurt", i), 0.6), 0.5, 0.18)
    return room(fade_out(deep(pool("human-rough-death", i), 0.55), 1.2), 0.9, 0.3)

@voice("giant")
def giant(ev, i):
    if ev == "call":  # Polyphemus: deeper still, with a heavy breath
        breath = drive(shift(pool("breath", i), 0.5), 1.5) * 0.5
        return room(seq(cut(breath, 0, 0.6), growl(deep(pool("human-attack", i), 0.45), 18, 0.45), gap=-0.1), 1.0, 0.3)
    if ev == "hurt":
        return room(growl(deep(pool("human-hurt", i), 0.48), 20, 0.3), 0.6, 0.2)
    return room(fade_out(growl(deep(pool("human-death", i), 0.45), 16, 0.4), 1.5), 1.1, 0.32)

@voice("minotaur")
def minotaur(ev, i):
    # The bull's head on a man: a bellow and a man's grunt in one.
    if ev == "call":
        return room(mix(growl(drive(deep(pool("cow-moo", i), 0.62, 0.5), 2.0), 28, 0.35), (deep(pool("human-rough-attack", i), 0.7), 0.1, 0.9)), 0.7, 0.25)
    if ev == "hurt":
        return room(mix(deep(pool("human-rough-hurt", i), 0.72), (drive(shift(cut(pool("cow-moo", i + 1), 0, 0.6), 0.75), 1.6), 0.0, 0.6)), 0.4, 0.15)
    return room(fade_out(mix(deep(pool("human-rough-death", i), 0.68), (growl(shift(pool("cow-moo", i), 0.55), 20, 0.4), 0.2, 0.8)), 1.3), 0.8, 0.28)

@voice("troll")
def troll(ev, i):
    if ev == "call":
        return room(seq(pool("troll-call", i), pool("troll-attack", i), gap=-0.2), 0.7, 0.25)
    if ev == "hurt":
        return room(pool("troll-hurt", i), 0.4, 0.15)
    return room(fade_out(pool("troll-death", i), 1.0), 0.8, 0.28)

@voice("titan")
def titan(ev, i):
    # A voice like weather: a man's cry far down, thunder rolling under it.
    thunder = lp(pool("thunder", i), 400)
    if ev == "call":
        return room(mix(growl(drive(deep(pool("human-rough-attack", i), 0.5), 1.6), 14, 0.3), (cut(thunder, 0, 1.6), 0.1, 0.7)), 1.2, 0.35)
    if ev == "hurt":
        return room(mix(deep(pool("human-rough-hurt", i), 0.52), (cut(thunder, 0, 0.8), 0.0, 0.5)), 0.7, 0.22)
    return room(fade_out(mix(deep(pool("human-rough-death", i), 0.48), (cut(thunder, 0, 2.5), 0.3, 0.8)), 1.8), 1.4, 0.38)

# Medusa: a woman. Warfork's real female voices (a breath drawn, a cry, a death, a pain), the pitch
# lowered with the throat kept (vshift: she stays a woman), the serpents of her hair hissing under
# and after her. Her own throat, a woman's, among the men, beasts and giants. Only the lower of
# the recordings: the long fall-scream and the third pain are a soprano's squeal.
MEDUSA_CALLS = [   # (recording, pitch, longer by): a cry in two parts, the breath before it or a second shout after
    [("gasp", 0.95, 1.0), ("death", 0.88, 1.4)],
    [("gasp", 0.9, 1.0), ("death", 0.8, 1.7)],
    [("dash_2", 0.85, 2.0), ("pain50", 0.9, 1.5)],
    [("death", 0.95, 1.2), ("dash_1", 0.85, 1.6)],
]
MEDUSA_HURT = ["pain100", "pain50", "dash_1", "dash_2"]
MEDUSA_EFFORT = [("dash_1", 0.95), ("dash_2", 0.92), ("jump_1", 0.98), ("jump_2", 0.95)]   # the shout as she strikes: short, a woman's "hah!"

def _woman(name, r, st=1.0):
    x = warfork_f(name)
    if name == "gasp":     # the breath drawn: its fullest half second, quiet
        return gain(loudest(x, 0.5), 0.55)
    return vstretch(vshift(x, r), st)

@voice("medusa")
def medusa(ev, i):
    k = (i - 1) % 4
    hiss = bp(pool("snake-attack", i), 2200, 7500)
    if ev == "call":    # a breath, a woman's shriek, and the hiss of her snakes after it
        cry = seq(*[_woman(*part) for part in MEDUSA_CALLS[k]], gap=-0.12)[:int(1.9 * SR)]
        x = mix((cry, 0.0, 1.0), (gain(cut(hiss, 0, 1.0), 0.5), len(cry) / SR * 0.5, 1.0))
        return rms_norm(soft(room(x, 0.9, 0.26), 0.68, 7000), -15.0)
    if ev == "effort":  # a swing's shout (quiet, short: she strikes more often than she calls)
        name, r = MEDUSA_EFFORT[k]
        return rms_norm(soft(vshift(warfork_f(name), r), 0.5, 7000), -17.0)
    if ev == "hurt":
        x = vshift(warfork_f(MEDUSA_HURT[k]), 0.92 + 0.04 * (i % 3))
        return rms_norm(soft(mix((x, 0.0, 1.0), (gain(cut(hiss, 0, 0.35), 0.4), 0.05, 1.0)), 0.6, 7000), -15.5)
    # death: the cry, her last breath out after it, and the serpents' hiss
    cry = vstretch(vshift(warfork_f("death"), 0.8 + 0.03 * (i - 1)), 1.4)
    last = glide(vstretch(vshift(warfork_f("gasp"), 0.82 + 0.03 * (i - 1)), 1.3)[:int(1.4 * SR)], 1.0, 0.75)
    x = mix((cry, 0.0, 1.0), (gain(last, 0.6), len(cry) / SR * 0.7, 1.0), (gain(pool("snake-death", i + 1), 0.5), 1.0, 1.0))
    return rms_norm(soft(room(fade_out(x, 1.0), 1.0, 0.3), 0.68, 7000), -15.0)

EVENTS = {k: ["effort", "grunt", "pain", "scream", "death"] for k in ["man_light", "man_mid", "man_heavy"]}
EVENTS["cyclops"] = ["call", "hurt", "death", "rage", "rampage"]
EVENTS["medusa"] = ["call", "hurt", "death", "effort"]
# The longest a cut may run (seconds): a fight has no time for an aria.
LIMIT = {"call": 3.2, "hurt": 1.2, "death": 4.5, "rage": 3.8, "rampage": 1.9}

def limit(x, ev):
    n = int(LIMIT.get(ev, 1.5) * SR)
    return fade_out(x[:n], 0.35) if len(x) > n else x
TAKES = 3
TAKES_OF = {"man_light": 6, "man_mid": 6, "man_heavy": 6, "medusa": 4}
EVENT_TAKES = {"rampage": 5}
# Quieter than the rest after finishing (peak): a bird, not a lion.
LEVEL = {"ostrich": 0.42, "basilisk": 0.6, "griffin": 0.5, "phoenix": 0.5}
SOFT = ["man_light", "man_mid", "man_heavy", "rat", "medusa"]   # already finished quietly: no limiter, no drive

# ---------------------------------------------------------------- output
def write_ogg(x, path):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        wav = f.name
    y = np.clip(x, -1, 1).astype(np.float32)
    import wave, struct
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    os.unlink(wav)

def main():
    global POOL, CC0
    ap = argparse.ArgumentParser()
    ap.add_argument("--pool", required=True); ap.add_argument("--cc0", required=True)
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "art", "audio", "voices"))
    ap.add_argument("--demo", default=""); ap.add_argument("--only", default="")
    ap.add_argument("--events", default="", help="only these events (rage,rampage)")
    ap.add_argument("--hq", action="store_true", help="the better tools (Rubber Band, denoise, a true limiter)")
    a = ap.parse_args()
    global HQ
    POOL, CC0 = a.pool, a.cc0
    HQ = a.hq
    os.makedirs(a.out, exist_ok=True)
    if a.demo:
        os.makedirs(a.demo, exist_ok=True)
    for key, fn in V.items():
        if a.only and key not in a.only.split(","):
            continue
        demo = []
        for ev in EVENTS.get(key, ["call", "hurt", "death"]):
            if a.events and ev not in a.events.split(","):
                continue
            for i in range(1, EVENT_TAKES.get(ev, TAKES_OF.get(key, TAKES)) + 1):
                x = fn(ev, i) if key in SOFT else finish(limit(fn(ev, i), ev), LEVEL.get(key, 0.9))
                write_ogg(x, os.path.join(a.out, f"{key}_{ev}_{i}.ogg"))
                if a.demo and (ev in ("call", "death") or key in SOFT or i == 1):
                    demo.append(x)
        print(key, "ok", flush=True)
        if a.demo:
            d = np.zeros(0)
            for x in demo:
                d = np.concatenate([d, x, np.zeros(int(0.45 * SR))])
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libmp3lame", "-q:a", "3", os.path.join(a.demo, f"demo_{key}.mp3")], input=d.astype(np.float32).tobytes(), check=True)

if __name__ == "__main__":
    main()
