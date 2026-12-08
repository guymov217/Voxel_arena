"""The Temple Court of Mars: its walls (six kinds of a length of the precinct), the temple's front, the tall braziers, the clutter of a battered
sacred ground, and the trees, towers and obelisks that stand round it against the dusk. Part of tools/gen_map_art.py."""
import math

import numpy as np

import voxlib as V
from voxlib import hash3, vnoise, tint, pack
import gen_voxel_art as G
import gen_map_art as K

LIME = (0.80, 0.70, 0.54)
CORE = [(0.62, 0.34, 0.22), (0.55, 0.30, 0.20), (0.50, 0.46, 0.42), (0.70, 0.60, 0.46), (0.45, 0.40, 0.36)]
GREEN = [(0.22, 0.34, 0.12), (0.30, 0.44, 0.16), (0.18, 0.28, 0.10), (0.36, 0.50, 0.20)]


def core_fn(seed):
    """The rubble heart of a wall: chunks of brick, grey stone and tufa, each its own colour."""
    pal = np.array(CORE, np.float32)

    def f(ix, iy, iz, x, y, z):
        idx = (hash3(np.floor(x / 0.2).astype(np.int64), np.floor(y / 0.2).astype(np.int64), np.floor(z / 0.2).astype(np.int64), seed) * len(pal)).astype(int)
        c = pal[idx] * (0.85 + 0.3 * hash3(ix, iy, iz, seed + 1))[:, None]
        return pack("stone", c)
    return f


def moss_fn(seed):
    pal = np.array(GREEN, np.float32)

    def f(ix, iy, iz, x, y, z):
        idx = (hash3(ix, iy, iz, seed) * len(pal)).astype(int)
        return pack("cloth", pal[idx] * (0.8 + 0.4 * hash3(ix, iy, iz, seed + 1))[:, None])
    return f


def wall_module(s, kind, seed):
    """A length of the precinct's wall, 3 m long, 5.6 high and 1.1 thick, its inner face toward +z, of limestone facing over a core of rubble: a plinth of big
    dark blocks, a cornice with dentils and a cap of tiles; `kind` says what is on it: panel (a crimson panel with a gilt sun), niche (a marble statue in an arch),
    torch (a flaming torch and a banner), breach (the wall broken down, the rubble lying at its foot), trophy (shields and crossed spears), window (a barred arch),
    plain. All of it worn: moss low down, soot, ivy hanging in drips, chips, cracks."""
    x, y, z = s.grids()
    vs = s.vs
    face = G.ashlar("stone", LIME, 0.6, 0.3, 0.08, seed=seed, mortar=0.78, radial=False, vs=vs, dirt=0.35, damp=0.4, streak=0.45)
    plinth = G.ashlar("stone", (0.56, 0.48, 0.38), 1.2, 0.35, 0.07, seed=seed + 1, mortar=0.74, radial=False, vs=vs, dirt=0.7, damp=0.5)
    body = (np.abs(x) < 1.5) & (z > -0.6) & (z < 0.5) & (y < 4.5)
    s.put(body, core_fn(seed + 2))
    skin = body & (z > 0.3)
    s.put(skin & (y >= 0.7), face)
    s.put(body & (y < 0.7) & (z > -0.1), plinth)
    s.put((np.abs(x) < 1.5) & (z > -0.6) & (z < 0.62) & (y < 0.3), plinth)
    # The cornice, its dentils, and the cap of tiles.
    s.put((np.abs(x) < 1.5) & (z > -0.6) & (z < 0.68) & (y >= 4.5) & (y < 4.75), G.ashlar("marble", (0.84, 0.8, 0.72), 0.8, 0.25, 0.05, seed=seed + 3, mortar=0.88, radial=False, vs=vs, dirt=0.4))
    s.put((np.abs(x) < 1.5) & (z > 0.48) & (z < 0.64) & (y >= 4.4) & (y < 4.5) & (np.mod(np.floor((x + 1.5) / 0.1), 2) == 0), pack("marble", (0.78, 0.74, 0.66)))
    s.put((np.abs(x) < 1.5) & (z > -0.6) & (z < 0.8) & (y >= 4.75) & (y < 5.0), G.ashlar("marble", (0.9, 0.86, 0.78), 0.9, 0.25, 0.04, seed=seed + 4, mortar=0.9, radial=False, vs=vs, dirt=0.3))
    cap = (np.abs(x) < 1.52) & (z > -0.6) & (z < 0.82) & (y >= 5.0) & (y < 5.5 - 0.25 * (z + 0.6) / 1.4)
    s.put(cap, G.plain("terracotta", (0.66, 0.34, 0.2), 0.08, 0.08, seed=seed + 5))
    s.put(cap & (np.mod(np.floor((x + 1.5) / 0.2), 2) == 0) & (y > 5.2 - 0.25 * (z + 0.6) / 1.4), pack("terracotta", (0.54, 0.26, 0.15)))
    # What is on it.
    deco = kind
    if deco == "panel":
        pan = (np.abs(x) < 1.0) & (y > 1.1) & (y < 3.9) & (z > 0.3)
        s.carve(pan & (z > 0.36))
        s.put(pan & (z <= 0.36), G.plain("plaster", (0.50, 0.09, 0.08), 0.05, 0.14, seed=seed + 6))
        fr = (np.abs(x) < 1.1) & (y > 1.0) & (y < 4.0) & (z > 0.36) & (z < 0.55) & ~((np.abs(x) < 1.0) & (y > 1.1) & (y < 3.9))
        s.put(fr, pack("marble", (0.9, 0.86, 0.78)))
        r = np.sqrt(x * x + (y - 2.5) ** 2)
        a = np.arctan2(y - 2.5, x)
        sun = (z > 0.3) & (z < 0.46) & ((r < 0.34) | ((r < 0.8) & (r > 0.46) & (np.abs(np.mod(a, math.tau / 14.0) - math.tau / 28.0) < (0.1 * (0.8 - r) / 0.34 + 0.02))))
        s.put(sun, pack("gold", K.GOLD))
        s.put((z > 0.3) & (z < 0.42) & (np.abs(r - 0.4) < 0.045), pack("gold", K.GOLD))
        pil_ok = True
    elif deco == "niche":
        arch_top = 3.0 + np.sqrt(np.maximum(0.9 ** 2 - x ** 2, 0.0))
        niche = (np.abs(x) < 0.9) & (y > 0.9) & (y < arch_top) & (z > 0.0)
        trim = (np.abs(x) < 1.05) & (y > 0.8) & (y < 3.0 + np.sqrt(np.maximum(1.05 ** 2 - x ** 2, 0.0))) & (z > 0.3) & ~niche
        s.carve(niche)
        s.put(niche & (z < 0.1), G.plain("plaster", (0.32, 0.10, 0.09), 0.05, 0.1, seed=seed + 6))
        s.put(niche & (y < 1.0), pack("marble", (0.84, 0.8, 0.72)))
        s.put(trim & (z < 0.56), pack("marble", (0.9, 0.86, 0.78)))
        s.put(trim & (z >= 0.56), pack("gold", K.GOLD))
        pill = G.plain("marble", (0.84, 0.8, 0.72), 0.04, 0.06, seed=seed + 7)
        s.put((np.abs(x) < 0.42) & (np.abs(z - 0.28) < 0.34) & (y >= 1.0) & (y < 1.5), pill)
        K.figure(s, 0.0, 1.5, 0.28, 2.2, pose=("sword", "spear", "torch")[seed % 3], seed=seed + 8, marble=True)
    elif deco == "torch":
        br = G.patina(G.BRONZE, seed=seed + 6, amount=0.2)
        s.put(s.seg_mask((0.95, 2.35, 0.5), (0.95, 2.35, 1.0), 0.05), br)
        s.put(s.seg_mask((0.95, 2.35, 1.0), (0.95, 3.15, 1.0), 0.065), G.grain("wood", (0.4, 0.26, 0.15), along=1, seed=seed + 7))
        s.put(s.cyl_mask((0.95, 0, 1.0), 0.1, 3.1, 3.2, r_in=0.0), br)
        s.put(s.sphere_mask((0.95, 3.5, 1.0), 0.28, (0.75, 1.55, 0.75)) & (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), seed + 8) < 0.9), pack("ember", (1.0, 0.52, 0.12)))
        s.put(s.sphere_mask((0.95, 3.45, 1.0), 0.15, (0.7, 1.5, 0.7)), pack("ember", (1.0, 0.82, 0.3)))
        soot = skin & (y > 3.0) & (y < 4.4) & (np.abs(x - 0.95) < 0.35 + (y - 3.0) * 0.1)
        G.stain(s, soot, 0.5)
        ban = (np.abs(x + 0.4) < 0.5) & (y > 1.2) & (y < 4.2) & (z > 0.5) & (z < 0.58) & (y < 4.2 - 0.0 * x) & ((y > 1.55) | (np.abs(np.mod(np.floor((x + 0.4) / 0.1), 3) - 1) < 1))
        s.put(ban, G.plain("cloth", (0.52, 0.07, 0.07), 0.06, 0.12, seed=seed + 9))
        s.put((np.abs(x + 0.4) < 0.54) & (y > 4.1) & (y < 4.3) & (z > 0.46) & (z < 0.62), pack("gold", K.GOLD))
        s.put(ban & ((np.abs(x + 0.4) > 0.4) | (y < 1.45) | ((y > 1.2) & (y < 1.3))), pack("gold", K.GOLD))
        r = np.sqrt((x + 0.4) ** 2 + (y - 2.9) ** 2)
        s.put((z > 0.5) & (z < 0.62) & ((r < 0.18) | ((r > 0.26) & (r < 0.34) & (np.mod(np.arctan2(y - 2.9, x + 0.4), math.tau / 12.0) < 0.2))), pack("gold", K.GOLD))
    elif deco == "breach":
        bx = 0.15
        prof = 1.0 + 1.9 * (np.abs(x - bx) / 1.05) ** 2 + 0.55 * (vnoise(x, 0 * x, 0 * x, 0.35, seed + 6) - 0.5)
        hole = (np.abs(x - bx) < 1.05 + 0.15 * vnoise(0 * x, y, 0 * x, 0.4, seed + 7)) & (y > prof) & (y < 5.6)
        s.carve(hole & (z < 1.0))
        # Rubble lying at its foot, to the front of the wall.
        hgt = 0.95 * np.exp(-(((x - bx) / 0.95) ** 2 + ((z - 0.95) / 0.5) ** 2)) * (0.6 + 0.8 * vnoise(x, 0 * x, z, 0.25, seed + 8))
        heap = (y < hgt) & (z > 0.45) & (z < 1.5) & (np.abs(x) < 1.5)
        s.put(heap, core_fn(seed + 9))
        s.put(heap & (hash3(np.floor(x / 0.1).astype(np.int64), np.floor(y / 0.1).astype(np.int64), np.floor(z / 0.1).astype(np.int64), seed + 10) < 0.3), face)
        s.put(s.box_mask((bx - 0.9, 0.0, 0.8), (bx - 0.35, 0.45, 1.2)) & (y < 0.4), face)
    elif deco == "trophy":
        for (cx, cy, rr, cc) in ((-0.85, 3.2, 0.4, (0.55, 0.08, 0.08)), (0.0, 3.2, 0.4, (0.9, 0.86, 0.76)), (0.85, 3.2, 0.4, (0.55, 0.08, 0.08)),
                                 (-0.45, 1.9, 0.4, (0.9, 0.86, 0.76)), (0.45, 1.9, 0.4, (0.55, 0.08, 0.08))):
            d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
            disc = (d < rr) & (z > 0.5) & (z < 0.64)
            s.put(disc, pack("bronze", (0.6, 0.4, 0.2)))
            s.put(disc & (d < rr * 0.8) & (d > rr * 0.45), G.plain("plaster", cc, 0.05, 0.08, seed=seed + 6))
            s.put(disc & (d < rr * 0.2), pack("gold", K.GOLD))
            s.put(disc & (d > rr * 0.9), pack("gold", K.GOLD))
        wood = G.grain("wood", (0.42, 0.28, 0.16), along=1, seed=seed + 7)
        for sgn in (-1, 1):
            s.put(s.seg_mask((-1.15 * sgn, 0.95, 0.52), (1.15 * sgn, 4.3, 0.52), 0.035), wood)
            s.put(s.sphere_mask((1.15 * sgn, 4.3, 0.52), 0.1, (0.7, 1.6, 0.7)), pack("iron", (0.62, 0.62, 0.66)))
    elif deco == "window":
        arch_top = 3.0 + np.sqrt(np.maximum(0.55 ** 2 - x ** 2, 0.0))
        win = (np.abs(x) < 0.55) & (y > 1.5) & (y < arch_top) & (z > -0.2)
        s.carve(win)
        s.put(win & (z < -0.05), pack("stone", (0.05, 0.04, 0.04)))
        s.put((np.abs(x) < 0.68) & (y > 1.4) & (y < 3.0 + np.sqrt(np.maximum(0.68 ** 2 - x ** 2, 0.0))) & (z > 0.3) & ~win, pack("marble", (0.9, 0.86, 0.78)))
        bars = win & (np.abs(np.mod(x + 0.5, 0.18) - 0.09) < 0.04) & (z > 0.2) & (z < 0.34)
        s.put(bars, G.rusty(G.IRON, seed=seed + 6, amount=0.4))
        s.put(win & (y > 2.2) & (y < 2.3) & (z > 0.2) & (z < 0.34), G.rusty(G.IRON, seed=seed + 7, amount=0.4))
    # The pilasters at the ends where the kind has none of its own.
    for sx in (-1, 1):
        pil = (np.abs(x - sx * 1.38) < 0.12) & (z > 0.45) & (z < 0.6) & (y > 0.7) & (y < 4.5)
        s.put(pil & (z > 0.4), pack("marble", (0.88, 0.84, 0.76)))
    # Wear: moss low down, ivy hanging in drips, soot, chips and cracks.
    moss = (y < 0.95) & (z > 0.25) & (vnoise(x, y * 0.6, 0 * x, 0.5, seed + 20) > 0.5) & (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), 1, seed + 21) < 0.8)
    s.put(moss & (s.c != 0), moss_fn(seed + 22))
    ivy_n = vnoise(x * 3.0, 0 * x, 0 * x, 1.0, seed + 23)
    ivy_len = 1.3 + 2.1 * vnoise(x, 0 * x, 0 * x, 0.3, seed + 24)
    ivy = (ivy_n > 0.62) & (y > 4.4 - ivy_len) & (y < 4.5) & (z > 0.45) & (z < 0.62) & (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), 2, seed + 25) < 0.78)
    if deco in ("plain", "window", "breach", "trophy"):
        s.put(ivy & (s.c == 0), moss_fn(seed + 26))
    ch = hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), seed + 27) < 0.035
    G.stain(s, ch & (z > 0.3) & (y > 0.3), 0.74)
    for k in range(3):
        a = (-1.3 + 2.6 * hash3(seed + k, 0, 0, 33), 0.8 + 3.4 * hash3(seed + k, 1, 0, 33))
        b = (a[0] + (hash3(seed + k, 2, 0, 33) - 0.5) * 0.8, a[1] + 0.9 + hash3(seed + k, 3, 0, 33) * 1.4)
        crack = s.seg_mask((a[0], a[1], 0.5), (b[0], b[1], 0.5), 0.045) & (z > 0.42) & (s.c != 0)
        G.stain(s, crack, 0.5)


LETTERS = {
    "M": ["10001", "11011", "10101", "10001", "10001"], "A": ["01110", "10001", "11111", "10001", "10001"],
    "R": ["11110", "10001", "11110", "10010", "10001"], "T": ["11111", "00100", "00100", "00100", "00100"],
    "I": ["01110", "00100", "00100", "00100", "01110"], "V": ["10001", "10001", "01010", "01010", "00100"],
    "L": ["10000", "10000", "10000", "10000", "11111"], "O": ["01110", "10001", "10001", "10001", "01110"],
    " ": ["000", "000", "000", "000", "000"],
}


def inscription(text):
    """The set (column, row) of pixels of `text` in a face of five by five, a column between the letters, row 0 at the top, and the width in columns."""
    out = set()
    col = 0
    for ch in text:
        g = LETTERS[ch]
        for r, row in enumerate(g):
            for c, bit in enumerate(row):
                if bit == "1":
                    out.add((col + c, r))
        col += len(g[0]) + 1
    return out, col - 1


def temple_front2(s):
    """The temple of Mars the Avenger: a podium and three broad steps, eight fluted marble columns 9.4 m high, the architrave with MARTI VLTORI in gilt letters,
    a frieze of crimson metopes with gilt shields between dark triglyphs, the cornice with its dentils, the pediment with a great gilt sun on crimson, a roof of
    terracotta tiles with gilt acroteria, and behind the columns the cella's wall: a door with a gilt frame and the fire of the god burning inside, torches and
    crimson banners."""
    x, y, z = s.grids()
    vs = s.vs
    mb = G.ashlar("marble", (0.9, 0.87, 0.8), 0.9, 0.3, 0.05, seed=800, mortar=0.9, radial=False, vs=vs, dirt=0.35, streak=0.4, damp=0.25)
    mb2 = G.ashlar("marble", (0.84, 0.8, 0.73), 0.9, 0.3, 0.06, seed=801, mortar=0.9, radial=False, vs=vs, dirt=0.5, streak=0.3, damp=0.35)
    trav = G.ashlar("stone", (0.74, 0.65, 0.5), 0.9, 0.3, 0.07, seed=802, mortar=0.82, radial=False, vs=vs, dirt=0.5, streak=0.4, damp=0.4)
    top = 1.35
    # The podium and the steps (the lowest the longest).
    s.put((np.abs(x) < 10.9) & (z > -8.0) & (z < 1.5) & (y < top), trav)
    for k in range(3):
        s.put((np.abs(x) < 10.9 - 0.2 * k) & (z >= 1.5 + 0.9 * (2 - k)) & (z < 1.5 + 0.9 * (3 - k)) & (y < 0.45 * (k + 1) * 1.0) & (z < 4.2 - 0.0), mb2 if k % 2 else trav)
    # (The steps: the top step nearest the columns.)
    s.carve((z >= 1.5) & (z < 4.2) & (np.abs(x) < 11.0) & (y >= 0.45 * np.clip(np.ceil((4.2 - z) / 0.9), 1, 3)))
    for k in range(3):
        zk0 = 4.2 - 0.9 * (k + 1)
        s.put((np.abs(x) < 10.9 - 0.15 * (2 - k)) & (z >= zk0) & (z < 4.2 - 0.9 * k) & (y < 0.45 * (3 - k)), mb2 if k % 2 == 0 else trav)
    # The cella: its walls from the platform to the roof, a door in the front one.
    ytop = lambda xx: 17.0 - 0.31 * np.abs(xx)
    cella = (np.abs(x) < 7.4) & (z > -8.0) & (z < -2.4) & (y >= top) & (y < ytop(x) - 0.5)
    s.put(cella, mb)
    door_arch = 5.9 + np.sqrt(np.maximum(1.85 ** 2 - x ** 2, 0.0))
    door = (np.abs(x) < 1.85) & (y >= top) & (y < door_arch) & (z > -7.6) & (z < -2.0)
    s.carve(door)
    s.put((np.abs(x) < 1.85) & (y >= top) & (y < door_arch) & (z > -7.7) & (z <= -7.4), pack("ember", (1.0, 0.5, 0.12)))
    glow = (np.abs(x) < 1.85) & (y >= top) & (y < top + 0.3) & (z > -7.6) & (z < -2.4)
    s.put(glow & (hash3(np.floor(x / vs).astype(np.int64), 0, np.floor(z / vs).astype(np.int64), 803) < 0.55), pack("ember", (1.0, 0.45, 0.1)))
    s.put(glow & (hash3(np.floor(x / vs).astype(np.int64), 1, np.floor(z / vs).astype(np.int64), 804) >= 0.55), pack("stone", (0.12, 0.08, 0.07)))
    s.put(door & (np.abs(x) < 0.5) & (y < top + 1.0 + 0.9 * vnoise(x, 0 * x, z, 0.3, 805)) & (z > -7.0) & (z < -4.0), pack("ember", (1.0, 0.7, 0.2)))
    # The door's frame, gilt, with a lintel.
    fr = (np.abs(x) < 2.1) & (y >= top) & (y < 5.9 + np.sqrt(np.maximum(2.1 ** 2 - x ** 2, 0.0))) & (z > -2.9) & (z < -2.2) & ~door
    s.put(fr, pack("gold", K.GOLD))
    s.put((np.abs(x) < 2.6) & (y >= top) & (y < 5.9 + np.sqrt(np.maximum(2.6 ** 2 - x ** 2, 0.0))) & (z > -2.6) & (z < -2.35) & ~door & ~fr, mb2)
    # Pilasters and the banners of the pronaos.
    for sx in (-1, 1):
        s.put((np.abs(x - sx * 4.9) < 0.45) & (z > -2.6) & (z < -2.2) & (y >= top) & (y < 12.3), mb2)
        s.put((np.abs(x - sx * 3.6) < 0.7) & (z > -2.3) & (z < -2.2) & (y > 4.6) & (y < 11.4) & (y > 4.6 + 0.0), G.plain("cloth", (0.5, 0.07, 0.07), 0.06, 0.12, seed=806 + sx))
        s.put((np.abs(x - sx * 3.6) < 0.75) & (z > -2.35) & (z < -2.15) & (((y > 4.5) & (y < 4.65)) | ((y > 11.3) & (y < 11.45)) | ((y > 4.5) & (y < 11.45) & (np.abs(np.abs(x - sx * 3.6) - 0.7) < 0.06))), pack("gold", K.GOLD))
        br = G.patina(G.BRONZE, seed=810 + sx, amount=0.2)
        s.put(s.seg_mask((sx * 6.2, top, -1.4), (sx * 6.2, top + 3.0, -1.4), 0.09), br)
        s.put(s.sphere_mask((sx * 6.2, top + 3.3, -1.4), 0.34, (1.0, 0.6, 1.0)), br)
        s.put(s.sphere_mask((sx * 6.2, top + 3.8, -1.4), 0.4, (0.7, 1.5, 0.7)), pack("ember", (1.0, 0.55, 0.14)))
    # The columns: eight across the front.
    colx = (-9.1, -6.5, -3.9, -1.3, 1.3, 3.9, 6.5, 9.1)
    for ci, cx in enumerate(colx):
        d = np.sqrt((x - cx) ** 2 + (z - 0.2) ** 2)
        ang = np.arctan2(x - cx, z - 0.2)
        r_at = 0.74 - 0.15 * np.clip((y - top - 0.3) / 8.4, 0, 1)
        shaft = (d < r_at) & (y >= top + 0.3) & (y < top + 8.7)
        s.put(shaft, G.ashlar("marble", (0.9, 0.87, 0.8), 3.0, 1.4, 0.05, seed=820 + ci, mortar=0.9, radial=False, vs=vs, dirt=0.35, streak=0.45, damp=0.2))
        flute = np.abs(np.mod(ang * 16.0 / math.tau, 1.0) - 0.5) < 0.26
        s.carve(shaft & flute & (d > r_at - 0.1) & (y > top + 0.9) & (y < top + 8.2))
        s.put((np.maximum(np.abs(x - cx), np.abs(z - 0.2)) < 0.96) & (y >= top) & (y < top + 0.2), pack("marble", (0.86, 0.82, 0.74)))
        s.put((d < 0.88) & (y >= top + 0.2) & (y < top + 0.3), pack("marble", (0.88, 0.84, 0.76)))
        ech = (d < 0.58 + 0.42 * np.clip((y - (top + 8.7)) / 0.45, 0, 1) ** 0.8) & (y >= top + 8.7) & (y < top + 9.15)
        s.put(ech, pack("marble", (0.9, 0.86, 0.78)))
        s.put((np.maximum(np.abs(x - cx), np.abs(z - 0.2)) < 0.9) & (y >= top + 9.15) & (y < top + 9.45), pack("marble", (0.92, 0.88, 0.8)))
        G.stain(s, ((np.abs(np.mod(y - top, 1.4)) < vs * 0.6) & shaft), 0.85)
    # The entablature: architrave with the inscription, the frieze, the cornice.
    ent = (np.abs(x) < 10.2) & (z > -0.5) & (z < 0.95)
    s.put(ent & (y >= 10.8) & (y < 11.9), mb)
    cells, wdt = inscription("MARTI VLTORI")
    cw = 0.2
    x0 = -wdt * cw * 0.5
    for (cx_, cy_) in cells:
        s.put((x >= x0 + cx_ * cw) & (x < x0 + (cx_ + 1) * cw) & (y >= 11.75 - (cy_ + 1) * cw) & (y < 11.75 - cy_ * cw) & (z > 0.9) & (z < 1.07), pack("gold", K.GOLD))
    fr = ent & (y >= 11.9) & (y < 13.0)
    s.put(fr, mb)
    tri = np.abs(np.mod(x + 0.65, 1.3) - 0.65) < 0.22
    s.put(fr & (z > 0.8) & tri, pack("stone", (0.28, 0.24, 0.2)))
    meto = fr & (z > 0.72) & ~tri
    s.put(meto, G.plain("plaster", (0.5, 0.09, 0.08), 0.05, 0.1, seed=830))
    mx = np.mod(x + 0.65, 1.3) - 0.65
    mxc = np.floor((x + 0.65) / 1.3)
    rr = np.sqrt((np.mod(x + 1.3, 1.3) - 0.65) ** 2 + (y - 12.45) ** 2)
    s.put(meto & (z > 0.72) & (z < 0.9) & ~tri & (rr < 0.32), pack("gold", K.GOLD))
    s.put(meto & (z > 0.72) & (z < 0.9) & ~tri & (rr < 0.2), pack("plaster", (0.5, 0.09, 0.08)))
    s.put(meto & (z > 0.72) & (z < 0.9) & ~tri & (rr < 0.08), pack("gold", K.GOLD))
    s.put((np.abs(x) < 10.5) & (z > -0.5) & (z < 1.45) & (y >= 13.0) & (y < 13.55), mb2)
    s.put((np.abs(x) < 10.4) & (z > 0.8) & (z < 1.4) & (y >= 12.88) & (y < 13.0) & (np.mod(np.floor((x + 10.4) / 0.2), 2) == 0), pack("marble", (0.8, 0.76, 0.68)))
    s.put((np.abs(x) < 10.6) & (z > 1.35) & (z < 1.5) & (y >= 13.4) & (y < 13.7), pack("gold", K.GOLD))
    # The pediment, its tympanum a crimson field with the gilt sun, and the roof of tiles behind it.
    ped = (np.abs(x) < 10.4) & (z > 0.6) & (z < 1.4) & (y >= 13.55) & (y < ytop(x) - 0.0)
    s.put(ped, mb2)
    tym = (np.abs(x) < 9.6) & (z > 0.6) & (z < 1.5) & (y >= 13.9) & (y < ytop(x) - 0.55)
    s.carve(tym & (z > 0.75))
    s.put(tym & (z <= 0.75), G.plain("plaster", (0.42, 0.07, 0.07), 0.05, 0.1, seed=831))
    rs = np.sqrt(x * x + (y - 14.9) ** 2)
    as_ = np.arctan2(y - 14.9, x)
    s.put(tym & (z > 0.55) & (z < 0.9) & ((rs < 0.95) | ((rs < 2.0) & (rs > 1.15) & (np.abs(np.mod(as_, math.tau / 16.0) - math.tau / 32.0) < 0.1 + 0.12 * (2.0 - rs)))), pack("gold", K.GOLD))
    s.put(tym & (z > 0.55) & (z < 0.8) & (rs < 0.75), pack("gold", (1.0, 0.82, 0.38)))
    roof = (np.abs(x) < 10.6) & (z > -8.0) & (z < 1.5) & (y >= ytop(x) - 0.5) & (y < ytop(x))
    s.put(roof, G.plain("terracotta", (0.66, 0.33, 0.19), 0.09, 0.09, seed=832))
    s.put(roof & (np.mod(np.floor(z / 0.3), 2) == 0), pack("terracotta", (0.52, 0.25, 0.14)))
    s.put((np.abs(x) < 0.5) & (z > -8.0) & (z < 1.5) & (y >= 16.6) & (y < 17.3), pack("terracotta", (0.5, 0.24, 0.13)))
    for sx in (-1, 1):
        s.put((np.abs(x - sx * 10.4) < 0.3) & (z > -8.0) & (z < 1.5) & (y >= 13.4) & (y < 14.3), pack("gold", K.GOLD))
        s.put(s.cyl_mask((sx * 10.1, 0, 1.0), 0.45, 13.7, 14.6), pack("gold", K.GOLD))
    s.put(s.cyl_mask((0.0, 0, 1.0), 0.6, 16.7, 17.5), pack("gold", K.GOLD))
    s.put(s.sphere_mask((0.0, 17.9, 1.0), 0.6, (1.0, 1.2, 0.5)), pack("gold", K.GOLD))
    # Weathering: chips out of edges, bird-lime on the cornice, soot over the door.
    chp = (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), 840) < 0.02) & (z > -2.5)
    G.stain(s, chp & (y > 0.4), 0.8)
    G.stain(s, (np.abs(x) < 3.0) & (y > 5.9) & (y < 9.0) & (z > -2.9) & (z < -2.2) & (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), 3, 841) < 0.5), 0.6)


def brazier_tall(s):
    """A bronze brazier on three legs, 3.3 m to the tip of its flame: the legs curved out at the foot, a ring and a stem with two knobs, a deep bowl with a gilt rim
    and handles, a bed of coals and the flame in glowing voxels."""
    x, y, z = s.grids()
    br = G.patina(G.BRONZE, seed=850, amount=0.16)
    for k in range(3):
        a = k * math.tau / 3.0
        foot = (math.sin(a) * 0.5, 0.0, math.cos(a) * 0.5)
        mid = (math.sin(a) * 0.3, 0.9, math.cos(a) * 0.3)
        tip = (math.sin(a) * 0.1, 2.2, math.cos(a) * 0.1)
        s.put(s.seg_mask(foot, mid, 0.05), br)
        s.put(s.seg_mask(mid, tip, 0.045), br)
        s.put(s.sphere_mask((foot[0], 0.07, foot[2]), 0.1, (1.0, 0.7, 1.0)), br)
    s.put(s.cyl_mask((0, 0, 0), 0.34, 0.95, 1.03, r_in=0.26), br)
    s.put(s.cyl_mask((0, 0, 0), 0.085, 1.0, 2.35), br)
    for ky in (1.45, 1.95):
        s.put(s.sphere_mask((0, ky, 0), 0.15, (1.0, 0.75, 1.0)), br)
    bowl = s.lathe_mask((0, 0, 0), lambda t: 0.16 + 0.5 * np.sqrt(t), 2.3, 2.85, thick=0.06)
    s.put(bowl, br)
    s.put(s.cyl_mask((0, 0, 0), 0.7, 2.8, 2.9, r_in=0.6), pack("gold", K.GOLD))
    for sx in (-1, 1):
        s.put(s.cyl_mask((sx * 0.7, 2.62, 0), 0.12, -0.03, 0.03, axis=2, r_in=0.075), br)

    def coals(ix, iy, iz, xx, yy, zz):
        h = hash3(ix, iy, iz, 851)
        hot = h > 0.45
        c = np.where(hot[:, None], np.array([[1.0, 0.42, 0.08]]), np.array([[0.12, 0.08, 0.06]])) * (0.7 + 0.6 * hash3(ix, iy, iz, 852))[:, None]
        out = pack("stone", c)
        out[hot] = pack("ember", c[hot])
        return out
    s.put((y < 2.75 + 0.07 * vnoise(x, 0 * y, z, 0.12, 853)) & s.lathe_mask((0, 0, 0), lambda t: 0.16 + 0.5 * np.sqrt(t) - 0.06, 2.35, 2.85), coals)
    h = (y - 2.75) / 0.62
    flame_r = 0.42 * np.clip(1.0 - h, 0, 1) ** 0.7 * (0.75 + 0.5 * vnoise(x, y, z, 0.1, 854))
    d = np.sqrt(x * x + z * z)
    fl = (d < flame_r) & (y >= 2.75) & (y < 3.4) & (hash3(np.floor(x / 0.05).astype(np.int64), np.floor(y / 0.05).astype(np.int64), np.floor(z / 0.05).astype(np.int64), 855) < 0.92)
    s.put(fl, lambda ix, iy, iz, xx, yy, zz: pack("ember", np.stack([np.ones(len(xx)), 0.45 + 0.5 * np.clip((yy - 2.75) / 0.62, 0, 1), 0.08 + 0.3 * np.clip((yy - 2.9) / 0.5, 0, 1)], axis=1)))


# ---------------------------------------------------------------- the clutter

def _rubble_heap(s, seed, rx, rz, h, n_blocks=5):
    x, y, z = s.grids()
    vs = s.vs
    hgt = h * np.exp(-((x / rx) ** 2 + (z / rz) ** 2)) * (0.55 + 0.9 * vnoise(x, 0 * y, z, 0.18, seed))
    heap = y < hgt
    s.put(heap, core_fn(seed + 1))
    face = G.ashlar("stone", (0.62, 0.54, 0.42), 0.3, 0.2, 0.1, seed=seed + 2, mortar=0.85, radial=False, vs=vs, dirt=0.5)
    mar = G.ashlar("marble", (0.76, 0.72, 0.64), 0.3, 0.2, 0.06, seed=seed + 3, mortar=0.9, radial=False, vs=vs, dirt=0.6)
    rng = np.random.default_rng(seed)
    for k in range(n_blocks):
        bx = rng.uniform(-rx * 0.8, rx * 0.8)
        bz = rng.uniform(-rz * 0.8, rz * 0.8)
        sx, sy, sz = rng.uniform(0.12, 0.28), rng.uniform(0.08, 0.18), rng.uniform(0.1, 0.24)
        base = float(h * math.exp(-((bx / rx) ** 2 + (bz / rz) ** 2))) * 0.6
        s.put(s.box_mask((bx - sx, base, bz - sz), (bx + sx, base + sy * 2, bz + sz)), face if k % 2 else mar)
    G.stain(s, heap & (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), seed + 4) < 0.1), 0.7)


def rubble_a(s):
    _rubble_heap(s, 860, 0.7, 0.55, 0.5, 5)


def rubble_b(s):
    _rubble_heap(s, 870, 0.9, 0.5, 0.42, 4)


def fallen_column(s):
    """A fluted marble column lying on its side along x, 4.4 m long in three drums: one pushed a little out of line, the near end broken off in a jagged edge, the
    capital a little way off, chips and dust round it."""
    x, y, z = s.grids()
    r = 0.55
    cy = r
    d = np.sqrt((y - cy) ** 2 + (z - 0.0) ** 2)
    ang = np.arctan2(z, y - cy)
    shaft = (d < r) & (x > -2.3) & (x < 1.6)
    # The drums: joints at x = -0.9 and 0.5, the middle one nudged in z.
    drum = np.where(x < -0.9, 0, np.where(x < 0.5, 1, 2))
    d1 = np.sqrt((y - cy) ** 2 + (z - 0.16) ** 2)
    mid = (d1 < r) & (x >= -0.9) & (x < 0.5)
    ends = (d < r) & (((x > -2.3) & (x < -0.9)) | ((x >= 0.5) & (x < 1.6)))
    brk = 1.6 - 0.35 * vnoise(0 * x, y, z, 0.2, 880) - 0.12 * np.abs(np.sin(ang * 3))
    ends = ends & ((x < brk) | (x < 0.5))
    mb = G.ashlar("marble", (0.88, 0.84, 0.76), 1.4, 3.0, 0.06, seed=881, mortar=0.92, radial=False, vs=s.vs, dirt=0.5, streak=0.3, damp=0.3)
    s.put(mid | ends, mb)
    flute = np.abs(np.mod(ang * 20.0 / math.tau, 1.0) - 0.5) < 0.24
    s.carve((mid | ends) & flute & ((d > r - 0.07) | (d1 > r - 0.07)) & (np.abs(np.mod(x + 0.4, 1.0) - 0.5) < 0.42))
    # The capital, lying a little way off, upside down.
    cap = (np.sqrt((x - 2.2) ** 2 + (z + 0.4) ** 2) < 0.4 + 0.35 * np.clip((y - 0.05) / 0.35, 0, 1)) & (y >= 0.0) & (y < 0.45)
    s.put(cap, pack("marble", (0.86, 0.82, 0.74)))
    s.put((np.maximum(np.abs(x - 2.2), np.abs(z + 0.4)) < 0.78) & (y >= 0.45) & (y < 0.7), pack("marble", (0.9, 0.86, 0.78)))
    rng = np.random.default_rng(882)
    for k in range(9):
        bx, bz = rng.uniform(-2.4, 2.4), rng.uniform(-1.0, 1.0)
        sz_ = rng.uniform(0.07, 0.16)
        s.put(s.box_mask((bx - sz_, 0.0, bz - sz_), (bx + sz_, sz_ * 1.4, bz + sz_)) & (s.c == 0), pack("marble", (0.86, 0.82, 0.74)))


def offering_table(s):
    """A marble table at an altar of the dead: a slab on two carved supports, a bull's skull, a bowl of fruit, a jug, burning candles, a laurel wreath."""
    x, y, z = s.grids()
    mb = G.ashlar("marble", (0.88, 0.84, 0.77), 0.8, 0.2, 0.05, seed=890, mortar=0.9, radial=False, vs=s.vs, dirt=0.4, damp=0.3)
    s.put((np.abs(x) < 0.88) & (np.abs(z) < 0.46) & (y >= 0.78) & (y < 0.9), mb)
    for sx in (-1, 1):
        s.put((np.abs(x - sx * 0.62) < 0.14) & (np.abs(z) < 0.38) & (y < 0.78), mb)
        s.put((np.abs(x - sx * 0.62) < 0.2) & (np.abs(z) < 0.42) & ((y < 0.08) | ((y > 0.68) & (y < 0.78))), pack("marble", (0.8, 0.76, 0.68)))
    s.put((np.abs(x) < 0.5) & (np.abs(z) < 0.3) & (y >= 0.5) & (y < 0.58), pack("marble", (0.8, 0.76, 0.68)))
    # The things on it.
    s.put(s.sphere_mask((-0.5, 1.0, -0.05), 0.15, (1.15, 0.85, 1.0)), pack("plaster", (0.9, 0.87, 0.76)))
    s.put(s.sphere_mask((-0.62, 1.06, -0.05), 0.045), pack("stone", (0.05, 0.04, 0.04)))
    s.put(s.sphere_mask((-0.62, 1.0, 0.0), 0.045), pack("stone", (0.05, 0.04, 0.04)))
    for sg in (-1, 1):
        s.put(s.seg_mask((-0.42, 1.12, -0.05 + sg * 0.08), (-0.22, 1.28, -0.05 + sg * 0.2), 0.03), pack("plaster", (0.88, 0.85, 0.74)))
    s.put(s.lathe_mask((0.05, 0, 0.05), lambda t: 0.06 + 0.2 * np.sqrt(t), 0.9, 1.08, thick=0.03), pack("terracotta", (0.7, 0.38, 0.22)))
    for i, (fx, fz, col) in enumerate(((0.0, 0.03, (0.8, 0.12, 0.08)), (0.09, 0.08, (0.85, 0.5, 0.1)), (0.04, 0.12, (0.3, 0.5, 0.15)), (-0.05, 0.08, (0.8, 0.12, 0.08)))):
        s.put(s.sphere_mask((0.05 + fx, 1.1, fz), 0.06), pack("cloth", col))
    s.put(s.lathe_mask((0.55, 0, 0.12), lambda t: np.interp(t, [0, 0.2, 0.55, 0.85, 1.0], [0.07, 0.12, 0.1, 0.05, 0.075]), 0.9, 1.3), pack("terracotta", (0.62, 0.34, 0.2)))
    for cx_, cz_ in ((-0.1, -0.25), (0.25, -0.22), (0.6, -0.2)):
        s.put(s.cyl_mask((cx_, 0, cz_), 0.03, 0.9, 1.04), pack("plaster", (0.9, 0.87, 0.78)))
        s.put(s.sphere_mask((cx_, 1.08, cz_), 0.04, (0.8, 1.4, 0.8)), pack("ember", (1.0, 0.7, 0.2)))
    s.put(s.cyl_mask((-0.15, 0, 0.0), 0.0, 0, 0), 0) if False else None
    s.put(s.cyl_mask((0.0, 0, 0.0), 0.3, 0.9, 0.94, r_in=0.25) & (np.abs(x + 0.15) > 0.0) & (y < 0.93) & (z > 0.0) & (np.abs(x - 0.0) < 0.36), pack("cloth", (0.3, 0.44, 0.16)))


def stele(s):
    """A carved memorial stone 1.8 m tall with a round top: a gilt wreath above crossed swords, three lines of cut lettering, a crimson ribbon, on a stepped base."""
    x, y, z = s.grids()
    mb = G.ashlar("marble", (0.86, 0.82, 0.74), 0.7, 0.3, 0.05, seed=895, mortar=0.9, radial=False, vs=s.vs, dirt=0.4, streak=0.4, damp=0.3)
    s.put((np.abs(x) < 0.4) & (np.abs(z) < 0.22) & (y < 0.12), pack("marble", (0.76, 0.72, 0.64)))
    s.put((np.abs(x) < 0.34) & (np.abs(z) < 0.17) & (y >= 0.12) & (y < 0.28), pack("marble", (0.8, 0.76, 0.68)))
    arch = (np.abs(x) < 0.3) & (np.abs(z) < 0.1) & (y >= 0.28) & (y < 1.5 + np.sqrt(np.maximum(0.3 ** 2 - x ** 2, 0.0)))
    s.put(arch, mb)
    fz = (z > 0.06)
    r = np.sqrt(x * x + (y - 1.38) ** 2)
    s.put(arch & fz & (np.abs(r - 0.19) < 0.03), pack("gold", K.GOLD))
    for sg in (-1, 1):
        s.put(s.seg_mask((sg * 0.16, 0.86, 0.1), (-sg * 0.16, 1.18, 0.1), 0.014), pack("iron", (0.7, 0.7, 0.74)))
    for ly in (0.7, 0.58, 0.46):
        s.carve(arch & fz & (np.abs(y - ly) < 0.015) & (np.abs(x) < 0.2) & (np.abs(np.mod(x * 25, 1.0) - 0.5) < 0.38))
    s.put(arch & fz & (y > 0.34) & (y < 0.4), G.plain("cloth", (0.5, 0.07, 0.07), 0.05, 0.08, seed=896))
    G.stain(s, (hash3(np.floor(x / 0.05).astype(np.int64), np.floor(y / 0.05).astype(np.int64), np.floor(z / 0.05).astype(np.int64), 897) < 0.06) & (s.c != 0), 0.74)


def amphora_stack(s):
    """Five amphorae stood together in a corner of straw: three tall, two squat."""
    x, y, z = s.grids()
    s.put((np.abs(x) < 0.72) & (np.abs(z) < 0.55) & (y < 0.04) & (hash3(np.floor(x / 0.05).astype(np.int64), 0, np.floor(z / 0.05).astype(np.int64), 900) < 0.7), G.plain("straw", (0.84, 0.7, 0.38), 0.15, 0.1, seed=900))
    prof_t = lambda t: np.interp(t, [0, 0.08, 0.4, 0.68, 0.78, 0.95, 1.0], [0.06, 0.1, 0.19, 0.16, 0.1, 0.1, 0.13])
    prof_w = lambda t: np.interp(t, [0, 0.1, 0.45, 0.8, 0.86, 1.0], [0.1, 0.2, 0.26, 0.2, 0.13, 0.15])
    spots = ((-0.4, -0.2, 0.84, prof_t), (0.0, -0.3, 0.78, prof_t), (0.4, -0.15, 0.84, prof_t), (-0.2, 0.25, 0.62, prof_w), (0.25, 0.28, 0.62, prof_w))
    for i, (cx, cz, h, prof) in enumerate(spots):
        def terra(ix, iy, iz, xx, yy, zz, i=i, h=h):
            c = tint(G.TERRA, 0.06, hash3(ix, iy, iz, 901 + i)) * tint((1, 1, 1), 0.08, vnoise(xx, yy, zz, 0.2, 902))
            c[np.abs(yy - h * 0.55) < 0.025] = np.array([0.15, 0.1, 0.08])
            return pack("terracotta", c)
        s.put(s.lathe_mask((cx, 0.03, cz), prof, 0.03, 0.03 + h), terra)
        s.carve(s.cyl_mask((cx, 0, cz), 0.05, 0.03 + h - 0.06, 0.03 + h + 0.01))
        for sg in (-1, 1):
            s.put(s.seg_mask((cx + sg * 0.08, 0.03 + h * 0.9, cz), (cx + sg * 0.18, 0.03 + h * 0.86, cz), 0.032), pack("terracotta", G.TERRA))
            s.put(s.seg_mask((cx + sg * 0.18, 0.03 + h * 0.86, cz), (cx + sg * 0.18, 0.03 + h * 0.6, cz), 0.032), pack("terracotta", G.TERRA))


# ---------------------------------------------------------------- what stands round the court, against the sky

def _tree_cone(s, cx, cz, height, base_r, seed, colors, lean=0.0, top_r=0.0):
    x, y, z = s.grids()
    vs = s.vs
    t = np.clip(y / height, 0, 1)
    prof = base_r * (np.sin(np.clip(t * 1.0, 0, 1) * math.pi * 0.55 + 0.35) ** 0.8) * (1.0 - t) ** 0.55 + top_r * (1.0 - t)
    wob = 0.18 * base_r * (vnoise(x, y, z, 0.7, seed) - 0.5) * 2
    d = np.sqrt((x - cx - lean * t * height) ** 2 + (z - cz) ** 2)
    m = (d < prof + wob) & (y >= 0.6) & (y < height)
    pal = np.array(colors, np.float32)

    def f(ix, iy, iz, xx, yy, zz):
        k = (vnoise(xx, yy, zz, 0.9, seed + 1) * 0.75 + hash3(ix, iy, iz, seed + 2) * 0.25) * len(pal)
        c = pal[np.clip(k.astype(int), 0, len(pal) - 1)] * (0.8 + 0.4 * (yy / height))[:, None]
        return pack("cloth", c)
    s.put(m, f)
    s.put((d < 0.3) & (y < 1.0), G.grain("wood", (0.3, 0.2, 0.12), along=1, seed=seed + 3))


def cypress_a(s):
    _tree_cone(s, 0.0, 0.0, 12.0, 1.5, 910, [(0.10, 0.18, 0.09), (0.14, 0.24, 0.11), (0.18, 0.28, 0.12), (0.08, 0.14, 0.08)])


def cypress_b(s):
    _tree_cone(s, 0.0, 0.0, 9.0, 1.15, 920, [(0.11, 0.2, 0.1), (0.15, 0.26, 0.12), (0.09, 0.16, 0.08)], lean=0.012)


def umbrella_pine(s):
    """An umbrella pine: a bare trunk 6 m high that leans a little, and a flat crown of dark green in layers."""
    x, y, z = s.grids()
    tx = 0.35 * np.clip(y / 7.5, 0, 1) ** 1.6
    s.put((np.sqrt((x - tx) ** 2 + z ** 2) < 0.38 - 0.1 * np.clip(y / 7.0, 0, 1)) & (y < 7.4), G.grain("wood", (0.34, 0.22, 0.14), along=1, seed=930))
    pal = np.array([(0.12, 0.22, 0.1), (0.17, 0.3, 0.13), (0.1, 0.18, 0.09), (0.2, 0.33, 0.14)], np.float32)
    for k, (cy, rr) in enumerate(((6.4, 2.6), (7.1, 3.8), (7.8, 3.2), (8.4, 1.9))):
        wob = 0.5 * (vnoise(x, 0 * y, z, 0.8, 931 + k) - 0.5)
        m = (np.sqrt((x - 0.35) ** 2 + z ** 2) < rr + wob) & (np.abs(y - cy) < 0.28 + 0.2 * (1 - np.sqrt((x - 0.35) ** 2 + z ** 2) / rr))
        s.put(m, lambda ix, iy, iz, xx, yy, zz: pack("cloth", pal[(hash3(ix, iy, iz, 935) * 4).astype(int) % 4] * (0.85 + 0.3 * (yy - 6) / 3.0)[:, None]))


def tower(s):
    """A square watch-tower of ashlar 22 m high, narrowing a little, with arrow slits, a gallery of arches under a flat roof with battlements, and a fire in a brazier on top."""
    x, y, z = s.grids()
    vs = s.vs
    w = 2.6 - 0.35 * np.clip(y / 18.0, 0, 1)
    body = (np.maximum(np.abs(x), np.abs(z)) < w) & (y < 18.0)
    st = G.ashlar("stone", (0.74, 0.64, 0.5), 1.0, 0.5, 0.09, seed=940, mortar=0.8, radial=False, vs=vs, dirt=0.5, streak=0.5, damp=0.4)
    s.put(body, st)
    for ky in (5.0, 9.0, 13.0):
        for sg in (-1, 1):
            s.carve((np.abs(x) < 0.18) & (np.abs(y - ky) < 0.8) & (sg * z > 1.9))
            s.carve((np.abs(z) < 0.18) & (np.abs(y - ky) < 0.8) & (sg * x > 1.9))
    gal = (np.maximum(np.abs(x), np.abs(z)) < 3.0) & (y >= 18.0) & (y < 21.0)
    s.put(gal, st)
    inner = (np.maximum(np.abs(x), np.abs(z)) < 2.3) & (y >= 18.3) & (y < 20.7)
    s.carve(inner)
    for sg in (-1, 1):
        s.carve((np.abs(np.mod(x * sg + 100, 1.6) - 0.8) < 0.5) & (np.abs(z) > 2.0) & (y > 18.6) & (y < 20.3) & (sg * z > 0))
    s.put((np.maximum(np.abs(x), np.abs(z)) < 3.2) & (y >= 21.0) & (y < 21.5), pack("stone", (0.6, 0.52, 0.42)))
    cren = (np.maximum(np.abs(x), np.abs(z)) < 3.2) & (np.maximum(np.abs(x), np.abs(z)) > 2.7) & (y >= 21.5) & (y < 22.3) & (np.mod(np.floor((x + z) / 0.9), 2) == 0)
    s.put(cren, pack("stone", (0.66, 0.57, 0.46)))
    s.put(s.cyl_mask((0, 0, 0), 0.5, 21.5, 22.2, r_in=0.35), G.patina(G.BRONZE, seed=941))
    s.put(s.sphere_mask((0, 22.7, 0), 0.5, (1.0, 1.5, 1.0)), pack("ember", (1.0, 0.5, 0.12)))
    s.put((np.maximum(np.abs(x), np.abs(z)) < 2.0) & (y >= 18.3) & (y < 18.5) & (np.abs(x) < 0.5) & (np.abs(z) < 0.5), pack("ember", (1.0, 0.45, 0.1)))


def stoa(s):
    """A long portico, 22 m by 5, 8.5 m high: a row of twelve plain columns holding a beam and a roof of tiles, the dark back wall behind them lit by lamps,
    on three steps."""
    x, y, z = s.grids()
    vs = s.vs
    mb = G.ashlar("marble", (0.88, 0.84, 0.76), 1.0, 0.5, 0.06, seed=950, mortar=0.88, radial=False, vs=vs, dirt=0.4, streak=0.4)
    for k in range(3):
        s.put((np.abs(x) < 11.4 - 0.3 * k) & (z > -3.0) & (z < 3.4 - 0.5 * k) & (y < 0.25 * (3 - k)), mb)
    s.put((np.abs(x) < 11.0) & (z > -3.0) & (z < -2.2) & (y >= 0.75) & (y < 7.4), G.ashlar("stone", (0.64, 0.5, 0.38), 1.0, 0.5, 0.1, seed=951, mortar=0.8, radial=False, vs=vs, dirt=0.3))
    for i in range(12):
        cx = -9.9 + i * 1.8
        d = np.sqrt((x - cx) ** 2 + (z - 1.8) ** 2)
        s.put((d < 0.5 - 0.08 * np.clip((y - 0.75) / 6.0, 0, 1)) & (y >= 0.75) & (y < 6.6), G.ashlar("marble", (0.9, 0.86, 0.78), 3.0, 1.1, 0.05, seed=952 + i, mortar=0.9, radial=False, vs=vs, dirt=0.3, streak=0.4))
        s.put((np.maximum(np.abs(x - cx), np.abs(z - 1.8)) < 0.7) & (y >= 6.6) & (y < 7.0), pack("marble", (0.92, 0.88, 0.8)))
    s.put((np.abs(x) < 11.2) & (z > -3.0) & (z < 2.6) & (y >= 7.0) & (y < 7.9), mb)
    s.put((np.abs(x) < 11.2) & (z > 2.0) & (z < 2.6) & (y >= 7.0) & (y < 7.9) & (np.abs(np.mod(x, 1.2) - 0.6) < 0.18), pack("plaster", (0.5, 0.09, 0.08)))
    roof = (np.abs(x) < 11.4) & (z > -3.2) & (z < 3.0) & (y >= 7.9) & (y < 8.5 - 0.7 * (np.abs(z + 0.1) / 3.2) + 0.7)
    s.put(roof & (y < 8.2 + 0.8 * (1 - np.abs(z + 0.1) / 3.1)), G.plain("terracotta", (0.64, 0.32, 0.19), 0.09, 0.09, seed=953))
    for lx in (-8.0, -2.7, 2.7, 8.0):
        s.put(s.sphere_mask((lx, 3.4, -2.0), 0.28, (0.8, 1.4, 0.8)), pack("ember", (1.0, 0.6, 0.2)))
        s.put(s.seg_mask((lx, 3.0, -2.2), (lx, 3.4, -2.0), 0.04), pack("iron", (0.3, 0.28, 0.26)))


def obelisk(s):
    """A red granite obelisk 21 m tall, narrowing to a gilt pyramid, bands of cut signs on its faces, on a stepped plinth with a bronze collar."""
    x, y, z = s.grids()
    vs = s.vs
    s.put((np.maximum(np.abs(x), np.abs(z)) < 1.6) & (y < 0.6), pack("marble", (0.8, 0.76, 0.68)))
    s.put((np.maximum(np.abs(x), np.abs(z)) < 1.35) & (y >= 0.6) & (y < 1.4), pack("marble", (0.86, 0.82, 0.74)))
    half = 0.95 - 0.38 * np.clip((y - 1.4) / 18.0, 0, 1)
    shaft = (np.maximum(np.abs(x), np.abs(z)) < half) & (y >= 1.4) & (y < 19.4)
    s.put(shaft, G.ashlar("stone", (0.52, 0.26, 0.22), 3.0, 4.0, 0.06, seed=960, mortar=0.96, radial=False, vs=vs, streak=0.5, dirt=0.2))
    band = shaft & (np.mod(np.floor(y / 0.3), 3) == 0) & (np.abs(np.mod(np.maximum(np.abs(x), np.abs(z)) * 0 + np.where(np.abs(x) > np.abs(z), z, x) * 5.0, 1.0) - 0.5) < 0.28) & (np.maximum(np.abs(x), np.abs(z)) > half - 0.12) & (y > 2.5) & (y < 17.0)
    s.carve(band)
    pyr = (np.maximum(np.abs(x), np.abs(z)) < 0.57 * (1.0 - np.clip((y - 19.4) / 1.6, 0, 1))) & (y >= 19.4) & (y < 21.0)
    s.put(pyr, pack("gold", K.GOLD))
    s.put((np.maximum(np.abs(x), np.abs(z)) < half + 0.08) & (y >= 1.4) & (y < 1.7), G.patina(G.BRONZE, seed=961))


MODELS = {
    "tc_wall_panel": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.5), lambda s: wall_module(s, "panel", 1010), 0.1, 0.001),
    "tc_wall_niche": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.5), lambda s: wall_module(s, "niche", 1020), 0.1, 0.001),
    "tc_wall_torch": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.5), lambda s: wall_module(s, "torch", 1030), 0.1, 0.001),
    "tc_wall_breach": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.7), lambda s: wall_module(s, "breach", 1040), 0.1, 0.001),
    "tc_wall_trophy": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.5), lambda s: wall_module(s, "trophy", 1050), 0.1, 0.001),
    "tc_wall_window": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.5), lambda s: wall_module(s, "window", 1060), 0.1, 0.001),
    "tc_wall_plain": ((-1.5, 0.0, -0.6), (1.5, 5.6, 1.5), lambda s: wall_module(s, "plain", 1070), 0.1, 0.001),
    "temple_front2": ((-11.4, 0.0, -8.4), (11.4, 18.8, 4.6), temple_front2, 0.1, 0.001),
    "brazier_tall": ((-0.9, 0.0, -0.9), (0.9, 3.5, 0.9), brazier_tall, 0.05, 0.001),
    "rubble_a": ((-0.95, 0.0, -0.75), (0.95, 0.75, 0.75), rubble_a, 0.05, 0.001),
    "rubble_b": ((-1.1, 0.0, -0.7), (1.1, 0.7, 0.7), rubble_b, 0.05, 0.001),
    "fallen_column": ((-2.5, 0.0, -1.2), (3.2, 1.3, 1.2), fallen_column, 0.05, 0.001),
    "offering_table": ((-1.0, 0.0, -0.6), (1.0, 1.4, 0.6), offering_table, 0.05, 0.001),
    "stele": ((-0.5, 0.0, -0.3), (0.5, 1.9, 0.3), stele, 0.05, 0.001),
    "amphora_stack": ((-0.8, 0.0, -0.65), (0.8, 1.0, 0.65), amphora_stack, 0.05, 0.001),
    "cypress_a": ((-2.2, 0.0, -2.2), (2.2, 12.4, 2.2), cypress_a, 0.15, 0.001),
    "cypress_b": ((-1.8, 0.0, -1.8), (1.8, 9.4, 1.8), cypress_b, 0.15, 0.001),
    "umbrella_pine": ((-4.6, 0.0, -4.6), (4.6, 9.2, 4.6), umbrella_pine, 0.15, 0.001),
    "tower": ((-3.6, 0.0, -3.6), (3.6, 23.6, 3.6), tower, 0.2, 0.001),
    "stoa": ((-12.0, 0.0, -3.4), (12.0, 9.6, 3.8), stoa, 0.2, 0.001),
    "obelisk": ((-1.8, 0.0, -1.8), (1.8, 21.4, 1.8), obelisk, 0.15, 0.001),
}
