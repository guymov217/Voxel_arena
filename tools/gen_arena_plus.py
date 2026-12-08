"""The colosseum's upgrade (art/voxel/*.glb for scripts/game/arena.gd): models that are finer than the bowl's 10 cm and stand in it: the Emperor's box (the pulvinar) with its columns,
its pediment and eagle, the bronze shields of the attic, the grates of the animal gates. Drawing only: nothing here is a collider.

    python3 tools/gen_arena_plus.py             # everything
    python3 tools/gen_arena_plus.py pulvinar    # one model
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, vnoise, tint, pack  # noqa: E402
import gen_voxel_art as G  # noqa: E402

OUT = G.OUT
MARBLE, GOLD, PURPLE, RED, BRONZE = G.MARBLE, G.GOLD, G.PURPLE, G.RED, G.BRONZE
LAUREL = (0.2, 0.38, 0.17)
WINE = (0.55, 0.30, 0.36)

# The letters the bowl's font has not (3 x 5, as its own).
G.FONT.update({
    "I": ["111", "010", "010", "010", "111"],
    "C": ["011", "100", "100", "100", "011"],
    "G": ["011", "100", "101", "101", "011"],
    "O": ["010", "101", "101", "101", "010"],
    "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "111"],
})


def export(name, s, cull_floor=-1e9):
    tris = V.export(s, os.path.join(OUT, name + ".glb"), name=name, cull_floor=cull_floor)
    print("%s.glb: %d triangles" % (name, tris))
    return tris


def eagle(u, v):
    """The aquila of the legions as a mask: a gold eagle with its wings raised and its tail spread, 2 m across and a little over a metre and a half high, centred on (0, 0)."""
    au = np.abs(u)
    head = (u * u + (v - 0.5) ** 2) < 0.115 ** 2
    beak = (v < 0.4) & (v > 0.27) & (au < 0.075 * (v - 0.27) / 0.13)
    body = (au < 0.17 - 0.06 * np.clip((0.35 - v) / 0.8, 0, 1)) & (v > -0.5) & (v < 0.42)
    # The wings: from the shoulder out and up, the feathers' tips scalloped along the lower edge.
    t = np.clip((au - 0.12) / 0.88, 0, 1)
    top = 0.22 + 0.62 * t ** 1.5
    bot = -0.16 + 0.5 * t ** 1.2 - 0.075 * np.abs(np.sin(np.pi * 6.0 * t)) * (0.35 + t)
    wing = (au > 0.1) & (au < 1.0) & (v < top) & (v > bot)
    # The tail, spread.
    ts = (v <= -0.5) & (v > -0.86) & (au < 0.07 + 0.22 * (-0.5 - v) / 0.36) & (np.abs(np.sin(np.pi * 5.0 * (u + 0.5))) > 0.18)
    # Legs and talons.
    legs = (np.abs(au - 0.1) < 0.03) & (v < -0.38) & (v > -0.62)
    return head | beak | body | wing | ts | legs


def pulvinar(s):
    """The Emperor's box: a raised room 8 m wide open to the sand, the throne's dais behind a balustrade of turned balusters, four fluted marble columns with gilt capitals under an
    entablature with the Emperor's title in gold on crimson, a pediment with a golden eagle and a wreath in a purple field, a purple canopy sloping back to a back wall of purple hangings
    with a gilt sun. Swags between the columns, laurel along the plinth, a crimson carpet up the steps. Local frame: the back wall at z = 0, the front (to the sand) at z = 4.2, the floor at y = 0."""
    x, y, z = s.grids()
    ax = np.abs(x)
    vs = s.vs
    FRONT = 4.2
    COLZ = 3.9
    COLS = (-3.45, -1.15, 1.15, 3.45)
    mb = G.ashlar("marble", MARBLE, 1.0, 0.5, 0.04, seed=2000, mortar=0.9, vs=vs, radial=False, dirt=0.15)
    mb_col = G.ashlar("marble", MARBLE, 2.2, 0.7, 0.04, seed=2001, mortar=0.94, vs=vs, radial=False)
    gold = G.plain("gold", GOLD, 0.03, 0.03, seed=2002)
    purple = G.plain("cloth", (0.5, 0.16, 0.47), 0.05, 0.12, seed=2003)
    crimson = G.plain("plaster", RED, 0.03, 0.06, seed=2004)
    # The floor: chequer of marble and wine, a crimson carpet with a gilt border up the middle, steps of the dais.
    tiles = (np.mod(np.floor(x / 0.3) + np.floor(z / 0.3), 2) == 0)
    floor_ = (ax < 4.05) & (z >= 0.0) & (z < FRONT) & (y >= -0.1) & (y < 0.0)
    s.put(floor_ & tiles, G.plain("marble", MARBLE, 0.02, 0.03, seed=2005))
    s.put(floor_ & ~tiles, G.plain("marble", WINE, 0.03, 0.04, seed=2006))
    step1 = (ax < 1.9) & (z >= 1.1) & (z < 3.1) & (y >= 0.0) & (y < 0.12)
    step2 = (ax < 1.5) & (z >= 1.4) & (z < 2.9) & (y >= 0.12) & (y < 0.24)
    s.put(step1 | step2, mb)
    carpet = (ax < 0.8) & (z >= 0.1) & (z < FRONT - 0.3)
    top_y = np.where(z < 1.1, 0.0, np.where(z < 1.4, 0.12, np.where(z < 2.9, 0.24, np.where(z < 3.1, 0.12, 0.0))))
    on_carpet = carpet & (y >= top_y) & (y < top_y + 0.04)
    border = np.abs(ax - 0.74) < 0.05
    s.put(on_carpet & ~border, G.plain("cloth", (0.62, 0.1, 0.1), 0.05, 0.1, seed=2007))
    s.put(on_carpet & border, gold)
    # The plinth along the front, with its moulding; balusters turned on a lathe, a rail with a gilt line.
    s.put((ax < 4.05) & (z >= 3.75) & (z < FRONT) & (y >= 0.0) & (y < 0.28), mb)
    s.put((ax < 4.1) & (z >= 3.72) & (z < FRONT + 0.05) & (y >= 0.24) & (y < 0.3), mb)
    near_col = np.zeros(x.shape, bool)
    for cx in COLS:
        near_col |= np.abs(x - cx) < 0.5
    bal_x = np.round(x / 0.2) * 0.2
    d_bal = np.sqrt((x - bal_x) ** 2 + (z - 3.98) ** 2)
    r_bal = np.interp(y, [0.3, 0.36, 0.46, 0.62, 0.78, 0.88, 0.95], [0.05, 0.075, 0.045, 0.07, 0.045, 0.06, 0.05])
    s.put((d_bal < r_bal) & (y >= 0.3) & (y < 0.95) & (ax < 4.0) & ~near_col, mb)
    s.put((ax < 4.1) & (z >= 3.78) & (z < FRONT + 0.03) & (y >= 0.95) & (y < 1.1), mb)
    s.put((ax < 4.1) & (z >= 3.9) & (z < FRONT) & (y >= 1.04) & (y < 1.1), gold)
    # Laurel swags along the plinth's face: green, with berries, hung in four arcs.
    swag_c = (-2.3, 0.0, 2.3)
    for cxx in swag_c:
        sag = 0.2 - 0.2 * ((x - cxx) / 1.0) ** 2
        hang = (np.abs(x - cxx) < 1.0) & (z >= FRONT) & (z < FRONT + 0.06) & (y >= 0.78 + sag - 0.12) & (y < 0.78 + sag + 0.06)
        s.put(hang, lambda ix, iy, iz, xx, yy, zz: pack("cloth", np.where((hash3(ix, iy, iz, 2011) > 0.88)[:, None], np.array([[0.7, 0.12, 0.1]]), np.array([[0.2, 0.4, 0.17]])) * (0.85 + 0.3 * hash3(ix, iy, iz, 2012))[:, None]))
    # The four columns: a base, a fluted shaft that thins a little upward, a gilt capital that flares and a square abacus.
    for cx in COLS:
        d = np.sqrt((x - cx) ** 2 + (z - COLZ) ** 2)
        ang = np.arctan2(z - COLZ, x - cx)
        groove = np.cos(ang * 12.0) > 0.7
        taper = 1.0 - 0.07 * np.clip((y - 0.45) / 3.9, 0, 1)
        s.put((d < 0.27 * taper - 0.022 * groove) & (y >= 0.45) & (y < 4.35), mb_col)
        s.put((np.maximum(np.abs(x - cx), np.abs(z - COLZ)) < 0.34) & (y >= 0.28) & (y < 0.4), mb)
        s.put((d < 0.31) & (y >= 0.4) & (y < 0.5), mb)
        r_cap = np.interp(y, [4.35, 4.5, 4.7, 4.95], [0.29, 0.32, 0.4, 0.47])
        leaves = np.cos(ang * 8.0) > -0.35
        s.put((d < r_cap) & (y >= 4.35) & (y < 4.95) & (leaves | (y < 4.5)), gold)
        s.put((np.maximum(np.abs(x - cx), np.abs(z - COLZ)) < 0.5) & (y >= 4.92) & (y < 5.02), gold)
    # The entablature: the architrave, the frieze (crimson, with gilt triglyphs and the title), the cornice with its teeth.
    s.put((ax < 4.05) & (z >= 3.45) & (z < FRONT + 0.1) & (y >= 5.02) & (y < 5.34), mb)
    frieze = (ax < 4.05) & (z >= 3.55) & (z < FRONT + 0.05) & (y >= 5.34) & (y < 5.7)
    s.put(frieze, crimson)
    s.put(frieze & (np.mod(x + 0.2, 0.4) < 0.07) & (z >= FRONT - 0.03), gold)
    cells, w = G.text_cells("IMP CAESAR AVG")
    col = (np.round(x / vs - 0.5) + w // 2).astype(int)
    row = np.round((5.62 - y) / vs).astype(int)
    letter = np.zeros(np.broadcast_shapes(col.shape, row.shape), bool)
    for (cx_, cy_) in cells:
        letter |= (col == cx_) & (row == cy_)
    s.put(frieze & letter & (z >= FRONT - 0.02) & (ax < 1.6), gold)
    s.put((ax < 4.1) & (z >= 3.45) & (z < FRONT + 0.3) & (y >= 5.7) & (y < 5.92), mb)
    dent = np.mod(np.floor(x / 0.1), 2) == 0
    s.carve((ax < 4.05) & dent & (z >= FRONT + 0.1) & (z < FRONT + 0.3) & (y >= 5.7) & (y < 5.8))
    s.put((ax < 4.1) & (z >= 3.45) & (z < FRONT + 0.3) & (y >= 5.86) & (y < 5.92), gold)
    # The pediment: a raking cornice round a purple field, the wreath and the eagle in it.
    H = 1.9
    apex = 5.92 + H * (1.0 - ax / 4.0)
    tri = (ax < 4.0) & (y >= 5.92) & (y < apex) & (z >= 3.6) & (z < FRONT + 0.25)
    inner = (y < apex - 0.22) & (ax < 3.78)
    s.put(tri & ~inner, mb)
    s.put(tri & inner & (z < 4.0), purple)
    s.put(tri & ~inner & (z >= FRONT + 0.15) & (y >= apex - 0.06), gold)
    cy_e = 6.55
    ring = np.sqrt(x * x + ((y - cy_e) * 1.0) ** 2)
    s.put(tri & inner & (z >= 3.98) & (z < 4.06) & (np.abs(ring - 1.02) < 0.05), pack("cloth", LAUREL))
    sc = 0.78
    em = eagle(x / sc, (y - cy_e) / sc)
    s.put(tri & inner & (z >= 3.98) & (z < 4.12) & em, gold)
    # The canopy: a sloping purple roof behind the pediment, gilt stripes along it.
    roof_y = 4.98 + 0.27 * z
    stripe = np.abs(np.mod(x + 0.25, 0.5) - 0.25) < 0.05
    canopy = (ax < 4.0) & (z >= 0.0) & (z < 3.6) & (y >= roof_y) & (y < roof_y + 0.1)
    s.put(canopy, purple)
    s.put(canopy & stripe, gold)
    # The back wall of purple hangings with gilt stripes, and the sun of gold behind the throne.
    back = (ax < 4.0) & (z >= 0.0) & (z < 0.14) & (y >= 0.0) & (y < roof_y)
    hang_red = G.plain("cloth", (0.66, 0.14, 0.15), 0.05, 0.12, seed=2008)
    s.put(back, hang_red)
    s.put(back & (np.abs(np.mod(x + 0.4, 0.8) - 0.4) < 0.035), gold)
    s.put(back & (np.mod(np.floor(x / vs), 2) == 0) & (y < 0.5), pack("cloth", (0.5, 0.1, 0.12)))
    sun_r = np.sqrt(x * x + (y - 2.55) ** 2)
    sun_a = np.arctan2(y - 2.55, x)
    s.put(back & (z >= 0.1) & (sun_r < 0.95) & (sun_r > 0.8), gold)
    s.put(back & (z >= 0.1) & (sun_r <= 0.8) & (sun_r > 0.3) & (np.cos(sun_a * 12.0) > 0.2), gold)
    s.put(back & (z >= 0.1) & (sun_r <= 0.3), gold)
    # The sides: marble walls half the height of a man, with a gilt cap, and curtains tied back at the outer columns.
    side = (ax >= 3.9) & (ax < 4.1) & (z >= 0.0) & (z < FRONT - 0.2) & (y >= 0.0) & (y < 1.3)
    s.put(side, mb)
    s.put(side & (y >= 1.22), gold)
    for sg in (-1, 1):
        cur = (np.abs(x - sg * 3.72) < 0.22) & (z >= COLZ - 0.1) & (z < COLZ + 0.1) & (y >= 1.7) & (y < 5.02)
        fold = 0.82 + 0.18 * np.abs(np.sin((z + x) * 20.0))
        s.put(cur, lambda ix, iy, iz, xx, yy, zz: pack("cloth", np.array((0.5, 0.16, 0.47)) * (0.8 + 0.3 * np.abs(np.sin(xx * 35.0)))[:, None]))
        s.put((np.abs(x - sg * 3.72) < 0.25) & (z >= COLZ - 0.13) & (z < COLZ + 0.13) & (np.abs(y - 2.7) < 0.05), gold)
    # Swags between the columns, hung from the architrave: purple, a gilt hem, tassels.
    for a_, b_ in ((-3.45, -1.15), (-1.15, 1.15), (1.15, 3.45)):
        mid = 0.5 * (a_ + b_)
        half = 0.5 * (b_ - a_)
        sag = 0.62 * (1.0 - ((x - mid) / half) ** 2)
        sw = (x > a_ + 0.25) & (x < b_ - 0.25) & (z >= COLZ + 0.1) & (z < COLZ + 0.2) & (y < 5.02 - 0.05) & (y >= 5.02 - 0.05 - sag - 0.06)
        s.put(sw, purple)
        s.put(sw & (y < 5.02 - 0.05 - sag + 0.0), gold)
    # Standards: a pole with the eagle on it, at each side of the dais.
    for sx in (-2.6, 2.6):
        s.seg((sx, 0.0, 1.0), (sx, 2.9, 1.0), 0.04, G.plain("wood", G.WOOD, 0.06, 0.1, seed=2020))
        s.sphere((sx, 3.0, 1.0), 0.1, gold)
        sd = eagle((x - sx) / 0.17, (y - 3.28) / 0.17) & (np.abs(z - 1.0) < 0.05)
        s.put(sd, gold)
        s.put((np.abs(x - sx) < 0.28) & (np.abs(z - 1.0) < 0.02) & (y >= 1.7) & (y < 2.6), crimson)
        s.put((np.abs(x - sx) < 0.28) & (np.abs(z - 1.0) < 0.03) & ((y < 1.78) | (y >= 2.52)) & (y >= 1.7) & (y < 2.6), gold)


MODELS = {
    "pulvinar": ((-4.3, -0.1, -0.1), (4.3, 7.9, 4.6), pulvinar, 0.05),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    for name, (lo, hi, fn, vs) in MODELS.items():
        if only and name not in only:
            continue
        sc = V.Sculpt(vs, lo, hi)
        G.PER_VOX[0] = os.environ.get("PERVOX", "1") == "1"
        fn(sc)
        export(name, sc, cull_floor=-1e9)


if __name__ == "__main__":
    main()
