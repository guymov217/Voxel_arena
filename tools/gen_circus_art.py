"""The Hippodrome: the track's floor, the spina with its obelisk, eggs and dolphins, the starting gates (carceres) with the tribune over them, the east end with the
imperial box, the stands with their faction colours and awnings, the chariot, its horses in jointed pieces (moved by the race), and the city round it. Part of tools/gen_map_art.py."""
import math

import numpy as np

import voxlib as V
from voxlib import hash3, vnoise, tint, pack
import gen_voxel_art as G
import gen_map_art as K

FACTION = {"red": (0.66, 0.12, 0.09), "white": (0.92, 0.9, 0.84), "blue": (0.13, 0.27, 0.66), "green": (0.16, 0.48, 0.22)}
SAND_TRACK = (0.80, 0.64, 0.44)
SAND_INFIELD = (0.90, 0.80, 0.60)
CHALK = (0.95, 0.93, 0.88)
WATER = (0.16, 0.46, 0.68)


# ====================================================================== the floor

def circus_floor(s):
    """The circus floor, 37 m by 23, three layers of 10 cm: the track a band of packed sand 6.4 m wide round the spina with the ruts of wheels in it (two grooves in a
    lane, worn here and there), hoof prints, dust and dung, white chalk at its edges and the lines of the start (at the west) and the finish (at the east); the infield
    of paler sand, raked in long lines; and the apron outside the track of flagstones with their joints, chipped, sanded over."""
    nx, ny, nz = s.shape
    X = np.broadcast_to(s.axis(0)[:, None], (nx, nz)).astype(np.float32)
    Z = np.broadcast_to(s.axis(2)[None, :], (nx, nz)).astype(np.float32)
    ix = np.broadcast_to(np.arange(nx)[:, None], (nx, nz))
    iz = np.broadcast_to(np.arange(nz)[None, :], (nx, nz))
    cx = np.clip(X, -6.0, 6.0)
    d = np.sqrt((X - cx) ** 2 + Z ** 2)               # distance from the spina's line
    inf = d < 3.0
    trk = (d >= 3.0) & (d < 9.4)
    apr = d >= 9.4
    # The apron's flagstones.
    sid, edge, n_slabs = K.flagstones(X, Z, 31, w=(1.2, 2.6), d=(1.0, 1.8))
    rng = np.random.default_rng(32)
    pal = np.array([(0.74, 0.70, 0.62), (0.68, 0.64, 0.58), (0.78, 0.72, 0.62), (0.64, 0.6, 0.55)], np.float32)
    slab_c = pal[rng.integers(0, len(pal), n_slabs)] * rng.uniform(0.94, 1.06, n_slabs).astype(np.float32)[:, None]
    apron_c = slab_c[sid]
    sand_wash = np.clip((vnoise(X, 0 * X, Z, 1.2, 61) - 0.45) * 3.0, 0, 1) * 0.55
    apron_c = apron_c * (1 - sand_wash)[..., None] + np.array(SAND_TRACK, np.float32) * sand_wash[..., None]
    # The track: tan sand with grain, paler where the dust lies, darker where it is packed (the racing line d = 6.2).
    n1 = vnoise(X, 0 * X, Z, 0.5, 62)
    packed = np.exp(-((d - 6.2) / 1.1) ** 2)
    track_c = np.array(SAND_TRACK, np.float32) * (0.9 + 0.2 * n1)[..., None] * (1.0 - 0.1 * packed)[..., None]
    dust = np.clip((vnoise(X, 0 * X, Z, 1.8, 63) - 0.55) * 3.0, 0, 1) * 0.25
    track_c = track_c * (1 - dust)[..., None] + np.array((0.92, 0.84, 0.66), np.float32) * dust[..., None]
    # Ruts: two grooves in each lane, worn in dashes; hoof prints in the lane's middle.
    rut = ((np.abs(d - 5.45) < 0.07) | (np.abs(d - 6.95) < 0.07)) & trk & (vnoise(X * 2, 0 * X, Z * 2, 1.0, 64) > 0.3)
    hoof = trk & (np.abs(d - 6.2) < 1.3) & (hash3(ix, 1, iz, 65) < 0.045)
    dung = trk & (hash3(ix // 2, 2, iz // 2, 66) < 0.006)
    # The infield: pale sand raked in lines along the spina.
    rake = np.abs(np.mod(d, 0.4) - 0.2) < 0.06
    inf_c = np.array(SAND_INFIELD, np.float32) * (0.94 + 0.12 * vnoise(X, 0 * X, Z, 0.7, 67))[..., None]
    inf_c = inf_c * (1 - 0.07 * rake)[..., None]
    # The chalk: the edges of the track, the start line (west, across the south lane) and the finish (east).
    chalk = (np.abs(d - 3.0) < 0.1) | (np.abs(d - 9.4) < 0.1)
    start = (np.abs(X + 6.0) < 0.18) & (d > 3.0) & (d < 9.4) & (Z < 0)
    finish = (np.abs(X - 6.0) < 0.18) & (d > 3.0) & (d < 9.4) & (Z < 0)
    chk = (np.floor((Z + 40) / 0.4).astype(np.int64) % 2 == 0)
    top = np.where(inf[..., None], inf_c, np.where(trk[..., None], track_c, apron_c))
    top = np.where((chalk | start)[..., None], np.array(CHALK, np.float32) * (0.93 + 0.1 * hash3(ix, 3, iz, 68))[..., None], top)
    top = np.where((finish & chk)[..., None], np.array((0.12, 0.11, 0.1), np.float32), np.where(finish[..., None], np.array(CHALK, np.float32), top))
    top = np.where(dung[..., None], np.array((0.26, 0.18, 0.1), np.float32), top)
    # Dark oil stains and old blood near the gates (west) and the pulvinar (east).
    gate_end = np.clip((np.abs(X) - 14.0) / 3.5, 0, 1)
    stain = np.clip((vnoise(X, 0 * X, Z, 0.8, 69) * vnoise(X + 4, 0 * X, Z, 2.0, 70) - 0.28) * 7.0, 0, 1) * gate_end * 0.5
    top = top * (1 - 0.5 * stain)[..., None] + np.array((0.2, 0.08, 0.06), np.float32) * (0.5 * stain)[..., None]
    wall_d = np.minimum(18.0 - np.abs(X), 11.0 - np.abs(Z))
    dirt = np.clip((1.2 - wall_d) / 1.2, 0, 1) * 0.6
    top = top * (1 - 0.4 * dirt)[..., None] + np.array((0.5, 0.4, 0.28), np.float32) * (0.4 * dirt)[..., None]
    # The ruts and the hoof prints are drawn darker where they lie, not dug: a hole a voxel deep reads as black (the bed's own shade, darkened again where the sun does not reach).
    top = np.where((rut | hoof)[..., None], top * 0.8, top)
    cut = (apr & (edge < 0.05)) | (apr & (hash3(ix, 4, iz, 71) < 0.03) & (edge < 0.2))
    zone = np.where(apr[..., None], np.array((0.50, 0.43, 0.32), np.float32), np.where(inf[..., None], np.array(SAND_INFIELD, np.float32) * 0.64, np.array(SAND_TRACK, np.float32) * 0.64))
    bed = zone * (0.9 + 0.2 * hash3(ix, 5, iz, 72))[..., None]
    allm = np.ones(X.shape, bool)
    K.put2d(s, 0, "stone", bed * 0.78, allm)
    K.put2d(s, 1, "stone", bed, allm)
    K.put2d(s, 2, "stone", top, ~cut)


# ====================================================================== the spina

def _taper(s, a, b, r0, r1):
    """The cells of a rod from a to b whose radius runs from r0 at a to r1 at b (a cone with a rounded end)."""
    x, y, z = s.grids()
    a = np.asarray(a, np.float32)
    ab = np.asarray(b, np.float32) - a
    t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]) / float(ab @ ab), 0.0, 1.0)
    d2 = (x - (a[0] + t * ab[0])) ** 2 + (y - (a[1] + t * ab[1])) ** 2 + (z - (a[2] + t * ab[2])) ** 2
    return d2 < (r0 + (r1 - r0) * t) ** 2


def spina2(s):
    """The spina, 12.4 m long down the middle of the track, 1 m high with rounded ends: dark travertine blocks with a marble coping and panels of crimson with gilt
    frames along both flanks, the water of the euripus shining in a channel on top; in the middle a red granite obelisk 8.4 m high on a stepped plinth, two gilded
    Victories on columns to either side of it, two marble statues; at the west a bar of seven golden eggs, at the east seven bronze dolphins; and at each end the meta, a
    marble pedestal with three bronze cones."""
    x, y, z = s.grids()
    vs = s.vs
    ax = np.abs(x)
    plan = ((ax <= 5.3) & (np.abs(z) < 0.95)) | (((ax - 5.3) ** 2 + z * z) < 0.95 ** 2)
    plan_in = ((ax <= 5.3) & (np.abs(z) < 0.8)) | (((ax - 5.3) ** 2 + z * z) < 0.8 ** 2)
    base = G.ashlar("stone", (0.58, 0.5, 0.4), 0.8, 0.25, 0.07, seed=1100, mortar=0.78, radial=False, vs=vs, dirt=0.6, damp=0.5, streak=0.35)
    s.put(plan & (y < 0.35), base)
    s.put(plan_in & (y >= 0.35) & (y < 0.9), G.ashlar("stone", (0.72, 0.63, 0.5), 0.8, 0.25, 0.07, seed=1101, mortar=0.8, radial=False, vs=vs, dirt=0.4, streak=0.4))
    # The panels on the flanks.
    for sg in (-1, 1):
        pan = plan_in & (sg * z > 0.7) & (y > 0.4) & (y < 0.82) & (np.abs(np.mod(x + 0.9, 1.8) - 0.9) < 0.7) & (ax < 5.2)
        s.put(pan, G.plain("plaster", (0.5, 0.09, 0.08), 0.05, 0.1, seed=1102))
        s.put(plan_in & (sg * z > 0.7) & (y > 0.36) & (y < 0.86) & ~((np.abs(np.mod(x + 0.9, 1.8) - 0.9) < 0.7) & (y > 0.4) & (y < 0.82)) & (np.abs(np.mod(x + 0.9, 1.8) - 0.9) < 0.78) & (ax < 5.28), pack("gold", K.GOLD))
    s.put(plan & (y >= 0.9) & (y < 1.0), pack("marble", (0.9, 0.86, 0.78)))
    # The channel with its water.
    ch = (ax < 5.0) & (np.abs(z) < 0.32) & (y >= 0.9) & (y < 1.0)
    s.carve(ch)
    s.put(ch & (y < 0.96), pack("glow", WATER))
    # The obelisk on its plinth.
    s.put((np.maximum(np.abs(x), np.abs(z)) < 1.0) & (y >= 1.0) & (y < 1.3), pack("marble", (0.84, 0.8, 0.72)))
    s.put((np.maximum(np.abs(x), np.abs(z)) < 0.82) & (y >= 1.3) & (y < 2.0), G.ashlar("marble", (0.88, 0.84, 0.76), 0.8, 0.35, 0.05, seed=1103, mortar=0.9, radial=False, vs=vs, dirt=0.3))
    s.put((np.maximum(np.abs(x), np.abs(z)) < 0.86) & (y >= 1.9) & (y < 2.0), pack("gold", K.GOLD))
    half = 0.58 - 0.2 * np.clip((y - 2.0) / 6.0, 0, 1)
    ob = (np.maximum(np.abs(x), np.abs(z)) < half) & (y >= 2.0) & (y < 8.0)
    s.put(ob, G.ashlar("stone", (0.52, 0.25, 0.21), 3.0, 4.0, 0.06, seed=1104, mortar=0.96, radial=False, vs=vs, streak=0.5, dirt=0.15))
    for by in (3.2, 4.6, 6.0):
        s.put(ob & (np.abs(y - by) < 0.06) & (np.maximum(np.abs(x), np.abs(z)) > half - 0.1), pack("gold", K.GOLD))
    band = ob & (np.mod(np.floor(y / 0.2), 3) == 0) & (np.abs(np.mod(np.where(np.abs(x) > np.abs(z), z, x) * 6.0, 1.0) - 0.5) < 0.3) & (np.maximum(np.abs(x), np.abs(z)) > half - 0.1) & (y > 2.4) & (y < 7.4)
    s.carve(band)
    s.put((np.maximum(np.abs(x), np.abs(z)) < 0.38 * (1 - np.clip((y - 8.0) / 0.9, 0, 1))) & (y >= 8.0) & (y < 8.9), pack("gold", K.GOLD))
    # The Victories on their columns, the statues.
    for sx in (-1, 1):
        cxv = sx * 2.4
        s.put(s.cyl_mask((cxv, 0, 0), 0.3, 1.0, 4.4), G.ashlar("marble", (0.9, 0.86, 0.78), 3.0, 1.1, 0.05, seed=1110 + sx, mortar=0.9, radial=False, vs=vs, dirt=0.3))
        s.put(s.cyl_mask((cxv, 0, 0), 0.45, 4.4, 4.7), pack("marble", (0.9, 0.86, 0.78)))
        s.put(s.cyl_mask((cxv, 0, 0), 0.38, 1.0, 1.25), pack("marble", (0.84, 0.8, 0.72)))
        s.put(s.sphere_mask((cxv, 5.35, 0), 0.34, (0.8, 1.5, 0.8)), pack("gold", K.GOLD))                   # the winged figure: a body,
        for wsg in (-1, 1):
            s.put(s.seg_mask((cxv, 5.5, 0), (cxv + wsg * 0.2, 6.4, wsg * 0.05 + 0.0), 0.08) | s.seg_mask((cxv, 5.5, 0), (cxv, 6.4, wsg * 0.55), 0.07), pack("gold", K.GOLD))
        s.put(s.sphere_mask((cxv, 6.0, 0), 0.16), pack("gold", K.GOLD))
        K.figure(s, sx * 1.15, 1.0, 0.0, 2.3, pose=("spear", "sword")[(sx + 1) // 2], seed=1120 + sx, marble=True, face=1.0)
    # The seven eggs (west) and the seven dolphins (east), on bars between two posts.
    for sx in (-1, 1):
        for post in (sx * 3.2, sx * 4.9):
            s.put(s.cyl_mask((post, 0, 0.0), 0.08, 1.0, 2.6), pack("marble", (0.86, 0.82, 0.74)))
        s.put(s.seg_mask((sx * 3.2, 2.5, 0.0), (sx * 4.9, 2.5, 0.0), 0.05), pack("bronze", (0.6, 0.42, 0.22)))
        for i in range(7):
            ex = sx * (3.35 + i * 0.22)
            if sx < 0:
                s.put(s.sphere_mask((ex, 2.28, 0.0), 0.12, (0.8, 1.3, 0.8)), pack("gold", (0.95, 0.8, 0.4)) if i < 4 else pack("plaster", (0.9, 0.86, 0.76)))
            else:
                dol = s.seg_mask((ex - 0.06, 2.12, 0.0), (ex + 0.02, 2.32, 0.0), 0.05) | s.seg_mask((ex + 0.02, 2.32, 0.0), (ex + 0.1, 2.12, 0.0), 0.035)
                s.put(dol, G.patina(G.BRONZE, seed=1130 + i, amount=0.2))
    # The metae: a pedestal, three bronze cones, a gilt ball.
    for sx in (-1, 1):
        mx = sx * 5.7
        s.put((np.maximum(np.abs(x - mx), np.abs(z)) < 0.55) & (y >= 1.0) & (y < 1.7), G.ashlar("marble", (0.86, 0.82, 0.74), 0.8, 0.35, 0.05, seed=1140 + sx, mortar=0.9, radial=False, vs=vs, dirt=0.4))
        for k in range(3):
            a = k * math.tau / 3.0
            # (Each cone leans in from its foot on the pedestal to meet the others under the ball: they hold it up.)
            s.put(_taper(s, (mx + math.sin(a) * 0.3, 1.6, math.cos(a) * 0.3), (mx, 3.75, 0.0), 0.2, 0.09), G.patina(G.BRONZE, seed=1150 + k, amount=0.2))
        s.put(s.sphere_mask((mx, 3.95, 0.0), 0.2), pack("gold", K.GOLD))
    G.stain(s, (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), 1160) < 0.04) & (s.c != 0) & (y < 1.1), 0.72)


# ====================================================================== the ends

def _gate_cut(x, y, w, cx, h):
    """An arched opening: width w, straight to height h, a half circle over it."""
    r = w * 0.5
    return (np.abs(x - cx) < r) & (y < h + np.sqrt(np.maximum(r * r - (x - cx) ** 2, 0.0)))


def circus_carceres(s):
    """The starting gates, a wall 22 m long and 5 high with a gallery over it (local +z is the inside, the face at z = 0.5): four arched gates for the chariots, each
    2.6 m wide, 5 m to the top of its arch, wooden doors hung in all but the second from the south (that one is hung by the game, and opens), a great bay in the middle
    for the gladiators' gate, piers between with the colours of the four factions hanging on them, the starter's tribune over the middle with its awning and white flag, a tower at each end with a fire."""
    x, y, z = s.grids()
    vs = s.vs
    face = G.ashlar("stone", (0.74, 0.64, 0.5), 0.9, 0.35, 0.08, seed=1200, mortar=0.78, radial=False, vs=vs, dirt=0.45, damp=0.4, streak=0.4)
    core = K_core(1201)
    body = (np.abs(x) < 11.0) & (z > -3.0) & (z < 0.5) & (y < 5.2)
    s.put(body, core)
    s.put(body & (z > 0.3), face)
    # The gates: centres on z of the court, here local x (west wall: local x = - court z or +, the game turns the model): -9.6, -6.2, 6.2, 9.6; the middle bay 4.8 wide.
    gates = (-9.6, -6.2, 6.2, 9.6)
    for gx in gates:
        op = _gate_cut(x, y, 2.6, gx, 3.6) & (z > -3.1)
        s.carve(op & body)
        s.put(op & (z < -2.6), pack("stone", (0.08, 0.06, 0.05)))
        s.put(op & (y < 0.1) & (z > -2.6), G.plain("straw", (0.82, 0.68, 0.36), 0.15, 0.1, seed=1202))
        fr = _gate_cut(x, y, 3.0, gx, 3.6) & ~_gate_cut(x, y, 2.6, gx, 3.6) & (z > 0.25) & (z < 0.62)
        s.put(fr & (y > 0.1), pack("marble", (0.9, 0.86, 0.78)))
        s.put(_gate_cut(x, y, 3.3, gx, 3.6) & ~_gate_cut(x, y, 3.0, gx, 3.6) & (z > 0.3) & (z < 0.6) & (y > 3.2), pack("gold", K.GOLD))
        if gx != 6.2:
            # The doors: two leaves of oak with iron straps and studs, shut.
            for leaf in (-1, 1):
                lx = gx + leaf * 0.65
                dm = (np.abs(x - lx) < 0.65) & (z > -0.15) & (z < 0.0) & _gate_cut(x, y, 2.6, gx, 3.6) & (y > 0.1)
                s.put(dm, G.planks("wood", (0.46, 0.3, 0.17), along=1, width=0.3, seed=1203 + int(gx), vs=vs))
                for by in (0.9, 2.5):
                    s.put(dm & (np.abs(y - by) < 0.12), G.rusty(G.IRON, seed=1204, amount=0.4))
            s.put(_gate_cut(x, y, 0.1, gx, 3.6) & (z > -0.2) & (z < 0.0) & (y > 0.1) & (y < 3.5), pack("iron", (0.2, 0.19, 0.18)))
    # The gladiators' bay in the middle: the opening is the ludus gate's, 4.4 wide; here a frame of marble columns and a great arch over it.
    bay = _gate_cut(x, y, 4.6, 0.0, 3.6) & (z > -3.1)
    s.carve(bay & body)
    s.put(bay & (z < -2.6), pack("stone", (0.08, 0.06, 0.05)))
    s.put(_gate_cut(x, y, 5.4, 0.0, 3.6) & ~_gate_cut(x, y, 4.6, 0.0, 3.6) & (z > 0.25) & (z < 0.7), pack("marble", (0.9, 0.86, 0.78)))
    s.put(_gate_cut(x, y, 5.9, 0.0, 3.6) & ~_gate_cut(x, y, 5.4, 0.0, 3.6) & (z > 0.3) & (z < 0.7), pack("gold", K.GOLD))
    for sg in (-1, 1):
        s.put(s.cyl_mask((sg * 3.0, 0, 0.45), 0.3, 0.0, 5.2), G.ashlar("marble", (0.9, 0.86, 0.78), 3.0, 1.2, 0.05, seed=1210 + sg, mortar=0.9, radial=False, vs=vs, dirt=0.3, streak=0.4))
        s.put(s.cyl_mask((sg * 3.0, 0, 0.45), 0.42, 5.0, 5.25), pack("marble", (0.92, 0.88, 0.8)))
    # The piers' colours: a tall banner of each faction on each pier between the gates.
    cols = list(FACTION.values())
    for i, px in enumerate((-8.0, -4.2, 4.2, 8.0)):
        c = cols[i % 4]
        s.put((np.abs(x - px) < 0.45) & (y > 1.2) & (y < 4.8) & (z > 0.5) & (z < 0.58), G.plain("cloth", c, 0.05, 0.1, seed=1220 + i))
        s.put((np.abs(x - px) < 0.5) & (y > 4.7) & (y < 4.85) & (z > 0.46) & (z < 0.62), pack("gold", K.GOLD))
        s.put((np.abs(x - px) < 0.1) & (y > 3.3) & (y < 3.9) & (z > 0.55) & (z < 0.62), pack("gold", K.GOLD))
        s.put((np.abs(x - px) < 0.5) & (y > 1.2) & (y < 1.3) & (z > 0.5) & (z < 0.62), pack("gold", K.GOLD))
    # The gallery: a floor and a balustrade over the whole length, the roof of tiles behind.
    s.put((np.abs(x) < 11.0) & (z > -3.0) & (z < 0.9) & (y >= 5.2) & (y < 5.5), G.ashlar("marble", (0.86, 0.82, 0.74), 0.9, 0.3, 0.05, seed=1230, mortar=0.88, radial=False, vs=vs, dirt=0.4))
    for k in range(int(22 / 0.7)):
        bx = -10.8 + k * 0.7
        s.put(s.cyl_mask((bx, 0, 0.75), 0.11, 5.5, 6.4) & (np.abs(x) < 11.0), pack("marble", (0.9, 0.86, 0.78)))
    s.put((np.abs(x) < 11.0) & (np.abs(z - 0.75) < 0.16) & (y >= 6.4) & (y < 6.6), pack("marble", (0.9, 0.86, 0.78)))
    s.put((np.abs(x) < 11.0) & (z > -3.0) & (z < -2.4) & (y >= 5.5) & (y < 9.0), face)
    roof = (np.abs(x) < 11.0) & (z > -3.2) & (z < 0.7) & (y >= 9.0) & (y < 9.6 - 0.4 * (z + 3.2) / 3.9)
    s.put(roof, G.plain("terracotta", (0.66, 0.33, 0.19), 0.09, 0.09, seed=1231))
    s.put(roof & (np.mod(np.floor((x + 11) / 0.3), 2) == 0), pack("terracotta", (0.52, 0.25, 0.14)))
    for px in np.arange(-10.2, 10.3, 2.4):
        s.put(s.cyl_mask((px, 0, -2.0), 0.18, 5.5, 9.0), pack("marble", (0.88, 0.84, 0.76)))
    # The tribune over the middle: a box of marble with red and gold, an awning of red and white, a pole with the white flag (mappa).
    s.put((np.abs(x) < 3.2) & (z > -2.4) & (z < 1.0) & (y >= 5.5) & (y < 7.4), G.ashlar("marble", (0.88, 0.84, 0.76), 0.9, 0.3, 0.05, seed=1232, mortar=0.88, radial=False, vs=vs, dirt=0.3))
    s.put((np.abs(x) < 3.3) & (z > -2.5) & (z < 1.1) & (y >= 7.4) & (y < 7.6), pack("gold", K.GOLD))
    s.put((np.abs(x) < 3.0) & (z > 0.4) & (z < 1.0) & (y >= 5.7) & (y < 7.0), G.plain("plaster", (0.5, 0.09, 0.08), 0.05, 0.1, seed=1233))
    for ax_ in (-3.1, 3.1):
        s.put(s.cyl_mask((ax_, 0, 0.9), 0.1, 7.4, 9.4), pack("wood", (0.5, 0.34, 0.2)))
    aw = (np.abs(x) < 3.4) & (z > -2.6) & (z < 1.3) & (y >= 9.2 - 0.0) & (y < 9.45)
    s.put(aw, lambda ix, iy, iz, xx, yy, zz: pack("cloth", np.where((np.floor((xx + 5) / 0.5) % 2 == 0)[:, None], np.array([[0.62, 0.1, 0.08]]), np.array([[0.92, 0.9, 0.84]]))))
    s.put(s.cyl_mask((0, 0, -1.4), 0.07, 9.5, 12.0), pack("wood", (0.5, 0.34, 0.2)))
    s.put((np.abs(x - 0.5) < 0.5) & (np.abs(z + 1.4) < 0.05) & (y > 10.6) & (y < 11.7), G.plain("cloth", (0.93, 0.92, 0.88), 0.03, 0.06, seed=1234))
    # The towers at the ends, with a fire in a bowl on top.
    for sg in (-1, 1):
        tx = sg * 9.9
        tw = (np.abs(x - tx) < 1.2) & (z > -3.0) & (z < 1.0) & (y >= 5.2) & (y < 11.5)
        s.put(tw, face)
        s.put((np.abs(x - tx) < 1.5) & (z > -3.3) & (z < 1.3) & (y >= 11.5) & (y < 11.9), pack("marble", (0.86, 0.82, 0.74)))
        cren = (np.abs(x - tx) < 1.5) & (z > -3.3) & (z < 1.3) & (y >= 11.9) & (y < 12.6) & (np.mod(np.floor((x + z) / 0.5), 2) == 0) & ((np.abs(x - tx) > 1.0) | (z > 0.8) | (z < -2.5))
        s.put(cren, pack("stone", (0.7, 0.6, 0.48)))
        s.put(s.cyl_mask((tx, 0, -1.0), 0.5, 11.9, 12.5, r_in=0.35), G.patina(G.BRONZE, seed=1235))
        s.put(s.sphere_mask((tx, 12.9, -1.0), 0.45, (1.0, 1.6, 1.0)), pack("ember", (1.0, 0.5, 0.12)))
        s.carve((np.abs(x - tx) < 0.2) & (np.abs(y - 8.0) < 0.9) & (z > 0.3))
        s.put((np.abs(x - tx) < 0.5) & (z > 0.9) & (z < 1.0) & (y > 6.0) & (y < 10.4), G.plain("cloth", cols[1 if sg < 0 else 2], 0.05, 0.1, seed=1236))
    # Wear.
    ch = hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), 1240) < 0.03
    G.stain(s, ch & (z > 0.3) & (y > 0.3) & (y < 5.2), 0.74)
    moss = (y < 0.8) & (z > 0.25) & (vnoise(x, y * 0.6, 0 * x, 0.5, 1241) > 0.55) & (s.c != 0)
    s.put(moss, K_moss(1242))


def K_core(seed):
    from gen_temple_art import core_fn
    return core_fn(seed)


def K_moss(seed):
    from gen_temple_art import moss_fn
    return moss_fn(seed)


def circus_east(s):
    """The east end (the inside toward +z, the face at z = 0.5): a great triumphal bay in the middle for the gladiators' gate with the imperial box over it (a marble
    balcony, a throne under a purple canopy, gilt eagles), the chariots' way out at the south (a gate with its doors, closed), banners of the factions, a tower at each end."""
    x, y, z = s.grids()
    vs = s.vs
    face = G.ashlar("stone", (0.76, 0.66, 0.52), 0.9, 0.35, 0.08, seed=1300, mortar=0.78, radial=False, vs=vs, dirt=0.45, damp=0.4, streak=0.4)
    body = (np.abs(x) < 11.0) & (z > -3.0) & (z < 0.5) & (y < 5.2)
    s.put(body, K_core(1301))
    s.put(body & (z > 0.3), face)
    bay = _gate_cut(x, y, 4.6, 0.0, 3.6) & (z > -3.1)
    s.carve(bay & body)
    s.put(bay & (z < -2.6), pack("stone", (0.08, 0.06, 0.05)))
    for w_, c_ in ((5.4, "marble"), (5.9, "gold")):
        pass
    s.put(_gate_cut(x, y, 5.4, 0.0, 3.6) & ~_gate_cut(x, y, 4.6, 0.0, 3.6) & (z > 0.25) & (z < 0.7), pack("marble", (0.9, 0.86, 0.78)))
    s.put(_gate_cut(x, y, 5.9, 0.0, 3.6) & ~_gate_cut(x, y, 5.4, 0.0, 3.6) & (z > 0.3) & (z < 0.7), pack("gold", K.GOLD))
    # The chariots' way out.
    ex = -6.2
    op = _gate_cut(x, y, 2.6, ex, 3.6) & (z > -3.1)
    s.carve(op & body)
    s.put(op & (z < -2.6), pack("stone", (0.08, 0.06, 0.05)))
    s.put(_gate_cut(x, y, 3.0, ex, 3.6) & ~_gate_cut(x, y, 2.6, ex, 3.6) & (z > 0.25) & (z < 0.62) & (y > 0.1), pack("marble", (0.9, 0.86, 0.78)))
    # The pulvinar: a balcony of marble over the bay, a throne, the purple canopy, gilt eagles at the corners.
    cols = list(FACTION.values())
    s.put((np.abs(x) < 4.8) & (z > -2.6) & (z < 1.4) & (y >= 5.2) & (y < 5.6), G.ashlar("marble", (0.9, 0.86, 0.78), 0.9, 0.3, 0.05, seed=1304, mortar=0.88, radial=False, vs=vs, dirt=0.3))
    for k in range(int(9.6 / 0.55)):
        bx = -4.65 + k * 0.55
        s.put(s.cyl_mask((bx, 0, 1.25), 0.1, 5.6, 6.5), pack("marble", (0.9, 0.86, 0.78)))
    s.put((np.abs(x) < 4.8) & (np.abs(z - 1.25) < 0.15) & (y >= 6.5) & (y < 6.7), pack("marble", (0.9, 0.86, 0.78)))
    s.put((np.abs(x) < 4.8) & (z > -2.6) & (z < -2.0) & (y >= 5.6) & (y < 9.4), face)
    for sg in (-1, 1):
        s.put(s.cyl_mask((sg * 4.6, 0, 1.0), 0.14, 5.6, 9.4), pack("gold", K.GOLD))
        s.put(s.sphere_mask((sg * 4.8, 6.9, 1.25), 0.22, (1.0, 1.4, 0.7)), pack("gold", K.GOLD))
        for wsg in (-1, 1):
            s.put(s.seg_mask((sg * 4.8, 6.95, 1.25), (sg * 4.8 + wsg * 0.4, 7.2, 1.25), 0.06), pack("gold", K.GOLD))
    s.put((np.abs(x) < 0.55) & (z > -1.7) & (z < -0.9) & (y >= 5.6) & (y < 6.6), pack("gold", K.GOLD))
    s.put((np.abs(x) < 0.7) & (z > -2.0) & (z < -1.6) & (y >= 5.6) & (y < 7.4), pack("gold", K.GOLD))
    can = (np.abs(x) < 5.0) & (z > -2.8) & (z < 1.6) & (y >= 9.2) & (y < 9.5)
    s.put(can, G.plain("cloth", (0.34, 0.1, 0.38), 0.05, 0.08, seed=1305))
    s.put((np.abs(x) < 5.1) & (z > 1.4) & (z < 1.7) & (y >= 8.9) & (y < 9.5) & (np.mod(np.floor((x + 6) / 0.35), 2) == 0), pack("gold", K.GOLD))
    # Banners on the piers, a tower at each end.
    for i, px in enumerate((-8.4, -4.0, 4.0, 8.4)):
        s.put((np.abs(x - px) < 0.45) & (y > 1.2) & (y < 4.8) & (z > 0.5) & (z < 0.58), G.plain("cloth", cols[(i + 2) % 4], 0.05, 0.1, seed=1310 + i))
        s.put((np.abs(x - px) < 0.5) & (y > 4.7) & (y < 4.85) & (z > 0.46) & (z < 0.62), pack("gold", K.GOLD))
    for sg in (-1, 1):
        tx = sg * 9.9
        s.put((np.abs(x - tx) < 1.2) & (z > -3.0) & (z < 1.0) & (y >= 5.2) & (y < 11.5), face)
        s.put((np.abs(x - tx) < 1.5) & (z > -3.3) & (z < 1.3) & (y >= 11.5) & (y < 11.9), pack("marble", (0.86, 0.82, 0.74)))
        s.put((np.abs(x - tx) < 1.5) & (z > -3.3) & (z < 1.3) & (y >= 11.9) & (y < 12.6) & (np.mod(np.floor((x + z) / 0.5), 2) == 0) & ((np.abs(x - tx) > 1.0) | (z > 0.8) | (z < -2.5)), pack("stone", (0.7, 0.6, 0.48)))
        s.put(s.cyl_mask((tx, 0, -1.0), 0.5, 11.9, 12.5, r_in=0.35), G.patina(G.BRONZE, seed=1311))
        s.put(s.sphere_mask((tx, 12.9, -1.0), 0.45, (1.0, 1.6, 1.0)), pack("ember", (1.0, 0.5, 0.12)))
    ch = hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), 1320) < 0.03
    G.stain(s, ch & (z > 0.3) & (y > 0.3) & (y < 5.2), 0.74)


# ====================================================================== the stands

def _front(s, x, y, z, col, faction, seed):
    """The podium's painted front, a bay's 5.8 m by 2 m: six panels between pale pilasters, a lozenge in each with a gilt edge and a gilt boss at its heart, and a gilt wave
    along the top over a row of dentils; the plaster grained a voxel at a time and dusted darker toward the foot. The white faction's lozenges are grey, the others' a paler coat of
    their colour."""
    pw = 5.8 / 6.0
    band = (np.abs(x) < 2.9) & (z > 0.4) & (z < 0.52) & (y > 0.9) & (y < 2.9)
    u = np.mod(x + 2.9, pw) - pw * 0.5
    cx = x - u
    lozenge_col = (0.66, 0.65, 0.62) if faction == "white" else tuple(np.clip(np.asarray(col) * 0.62 + 0.38 * 0.95, 0, 1))

    def plaster(base, var=0.07, big=0.07, sd=0, dust=0.28):
        def f(ix, iy, iz, xx, yy, zz):
            c = tint(base, var, hash3(ix, iy, iz, seed + sd)) * tint((1, 1, 1), big, vnoise(xx, yy, zz, 0.7, seed + sd))
            c = c * (1.0 - dust * np.clip((1.9 - yy) / 1.0, 0.0, 1.0))[:, None]
            return pack("plaster", c)
        return f

    s.put(band, plaster(col, sd=3))
    # The pilasters between the panels (and at the bay's edges): marble, a hair proud of the plaster, with a capital and a base.
    pil = np.zeros_like(band)
    for k in range(7):
        pil |= np.abs(x - (-2.9 + pw * k)) < 0.1
    pil &= (z > 0.4) & (z < 0.58) & (y > 0.9) & (y < 2.9)
    s.put(pil, plaster((0.88, 0.84, 0.76), var=0.04, big=0.05, sd=4, dust=0.2))
    cap = np.zeros_like(band)
    for k in range(7):
        cap |= np.abs(x - (-2.9 + pw * k)) < 0.15
    s.put(cap & (z > 0.4) & (z < 0.6) & (((y > 0.9) & (y < 1.05)) | ((y > 2.35) & (y < 2.5))), pack("marble", (0.9, 0.86, 0.78)))
    # The lozenges.
    yc = 1.7
    d = np.abs(u) / 0.37 + np.abs(y - yc) / 0.6
    panel = band & ~pil & (z < 0.52)
    s.put(panel & (d < 0.8), plaster(lozenge_col, var=0.05, big=0.06, sd=5, dust=0.15))
    s.put(panel & (d >= 0.8) & (d < 1.0) & (z > 0.4), pack("gold", K.GOLD))
    s.put(panel & (np.abs(u) < 0.07) & (np.abs(y - yc) < 0.09) & (z > 0.44), pack("gold", K.GOLD))
    # The wave along the top (a gilt scroll) over its row of dentils.
    wave = 2.62 + 0.11 * np.sin(x / 0.66 * 2.0 * math.pi)
    s.put(band & ~pil & (np.abs(y - wave) < 0.065) & (z > 0.42), pack("gold", K.GOLD))
    dent = (y > 2.76) & (y < 2.9) & (np.mod(np.floor((x + 3.0) / 0.15), 2) == 0)
    s.put(band & ~pil & dent & (z > 0.46), pack("marble", (0.88, 0.84, 0.76)))


def circus_stand(s, faction, seed):
    """A bay of the stands, 6 m wide (the inside toward +z, the court face at z = 0.5): a podium wall 3.2 m high painted in the colour of its faction with a gilt line
    and an iron railing, six tiers of stone seats climbing behind it to 6 m with a stair at each edge, a walk behind them and the arcade of the back wall with its
    arches open to the city and its roof of tiles, a pole at each edge with the faction's pennant."""
    x, y, z = s.grids()
    vs = s.vs
    col = FACTION[faction]
    face = G.ashlar("stone", (0.74, 0.64, 0.5), 0.9, 0.35, 0.08, seed=seed, mortar=0.78, radial=False, vs=vs, dirt=0.35, damp=0.3, streak=0.4)
    seats = G.ashlar("stone", (0.70, 0.62, 0.5), 1.0, 0.5, 0.07, seed=seed + 1, mortar=0.8, radial=False, vs=vs, dirt=0.4, streak=0.3)
    s.put((np.abs(x) < 3.0) & (z > -1.2) & (z < 0.5) & (y < 3.2), K_core(seed + 2))
    s.put((np.abs(x) < 3.0) & (z > 0.3) & (z < 0.5) & (y < 3.2), face)
    # The painted band on the podium and its gilt line.
    _front(s, x, y, z, col, faction, seed)
    s.put((np.abs(x) < 2.95) & (z > 0.38) & (z < 0.55) & (((y > 0.82) & (y < 0.92)) | ((y > 2.88) & (y < 2.98))), pack("gold", K.GOLD))
    s.put((np.abs(x) < 3.0) & (z > 0.3) & (z < 0.62) & (y >= 3.0) & (y < 3.2), pack("marble", (0.88, 0.84, 0.76)))
    for k in range(int(6.0 / 0.4)):
        bx = -2.8 + k * 0.4
        s.put(s.cyl_mask((bx, 0, 0.3), 0.04, 3.2, 4.2), G.rusty(G.IRON, seed=seed + 4, amount=0.3))
        s.put(s.sphere_mask((bx, 4.25, 0.3), 0.07, (0.7, 1.5, 0.7)), pack("iron", (0.3, 0.28, 0.26)))
    s.put((np.abs(x) < 3.0) & (np.abs(z - 0.3) < 0.05) & (y >= 3.55) & (y < 3.65), G.rusty(G.IRON, seed=seed + 5, amount=0.3))
    # The tiers.
    for i in range(6):
        zf = -1.2 - 1.1 * i
        top = 3.4 + 0.55 * i
        s.put((np.abs(x) < 3.0) & (z > zf - 1.1) & (z <= zf) & (y < top), seats)
        s.put((np.abs(x) < 3.0) & (z > zf - 1.1) & (z <= zf) & (y >= top - 0.1) & (y < top) & (z > zf - 0.5), pack("stone", (0.6, 0.53, 0.43)))
        # The stairs at the edges: a paler tread with a dark line at each step.
        st = (np.abs(x) > 2.55) & (z > zf - 1.1) & (z <= zf) & (y >= top - 0.1) & (y < top)
        s.put(st, pack("marble", (0.84, 0.8, 0.72)))
    s.put((np.abs(x) < 3.0) & (z > -9.6) & (z <= -7.8) & (y < 6.15), seats)
    # The walk and the arcade behind: a wall with five arches, a cornice, the roof.
    wall = (np.abs(x) < 3.0) & (z > -10.2) & (z <= -9.2) & (y >= 0.0) & (y < 10.0)
    s.put(wall, face)
    for ax_ in (-2.4, -1.2, 0.0, 1.2, 2.4):
        arch = _gate_cut(x, y, 0.9, ax_, 7.3) & (z > -10.3) & (z < -9.1) & (y > 6.15)
        s.carve(arch)
    s.put((np.abs(x) < 3.05) & (z > -10.4) & (z < -8.8) & (y >= 10.0) & (y < 10.3), pack("marble", (0.88, 0.84, 0.76)))
    roof = (np.abs(x) < 3.05) & (z > -10.6) & (z < -8.6) & (y >= 10.3) & (y < 10.9)
    s.put(roof, G.plain("terracotta", (0.66, 0.33, 0.19), 0.09, 0.09, seed=seed + 6))
    s.put(roof & (np.mod(np.floor((x + 3) / 0.3), 2) == 0), pack("terracotta", (0.52, 0.25, 0.14)))
    # The poles with the pennants.
    for sg in (-1, 1):
        px = sg * 2.95
        s.put(s.cyl_mask((px, 0, -1.0), 0.11, 3.2, 9.6), pack("wood", (0.5, 0.34, 0.2)))
        # The pennant flies from the pole along the bay (its face to the court), a long tongue tapering to a point.
        u = -sg * (x - px)
        pen = (np.abs(z + 1.0) < 0.08) & (u > 0.05) & (u < 1.9) & (np.abs(y - 8.55) < 0.55 * (1.0 - u / 1.9) + 0.04)
        s.put(pen, G.plain("cloth", col, 0.05, 0.1, seed=seed + 7))
        s.put(pen & (np.abs(y - 8.55) < 0.09), pack("gold", K.GOLD))
        s.put(s.sphere_mask((px, 9.75, -1.0), 0.16), pack("gold", K.GOLD))
    # Wear: chips, moss low down, soot.
    ch = hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), seed + 8) < 0.03
    G.stain(s, ch & (s.c != 0) & (y > 0.3), 0.74)
    moss = (y < 0.7) & (z > 0.25) & (vnoise(x, y * 0.6, 0 * x, 0.5, seed + 9) > 0.56) & (s.c != 0)
    s.put(moss, K_moss(seed + 10))


def circus_awning(s):
    """A strip of the awning over the stands, 6 m wide: red and white stripes of cloth on a slope from 9.5 m at the back to 6.9 m, hung from ropes; cast over the seats."""
    x, y, z = s.grids()
    slope = 9.6 - 2.7 * (z + 9.0) / 7.0
    aw = (np.abs(x) < 3.0) & (z > -9.0) & (z < -2.0) & (np.abs(y - slope) < 0.13)
    s.put(aw, lambda ix, iy, iz, xx, yy, zz: pack("cloth", np.where((np.floor((xx + 5) / 0.5) % 2 == 0)[:, None], np.array([[0.64, 0.1, 0.08]]), np.array([[0.93, 0.91, 0.85]])) * (0.95 + 0.1 * hash3(ix, 0, iz, 1400))[:, None]))
    for sg in (-1, 1):
        s.put(s.seg_mask((sg * 3.0, 9.6, -9.0), (sg * 3.0, 10.4, -9.0), 0.04), pack("wood", (0.5, 0.34, 0.2)))


def circus_door(s):
    """One leaf of the chariots' gate, 1.3 m wide and 3.7 high, hinged on its left edge at x = 0: oak boards, iron straps and studs, a ring."""
    x, y, z = s.grids()
    lf = (x >= 0.0) & (x < 1.3) & (np.abs(z) < 0.08) & (y > 0.1) & (y < 3.6 + 0.0 * x)
    s.put(lf, G.planks("wood", (0.46, 0.3, 0.17), along=1, width=0.3, seed=1500, vs=s.vs))
    for by in (0.7, 1.9, 3.0):
        s.put(lf & (np.abs(y - by) < 0.1), G.rusty(G.IRON, seed=1501, amount=0.4))
    for sx in (0.25, 0.65, 1.05):
        for by in (0.7, 1.9, 3.0):
            s.put(s.sphere_mask((sx, by, 0.09), 0.045), pack("iron", (0.3, 0.29, 0.27)))
    s.put(s.cyl_mask((1.0, 1.7, 0.1), 0.12, -0.03, 0.03, axis=2, r_in=0.08), pack("iron", (0.3, 0.28, 0.26)))


# ====================================================================== the team

# The horse in jointed pieces, each its own model, put together and moved by the race (scripts/game/hazards.gd: a gallop drawn as it goes, not four
# still frames in turn, user: improve the horses' animation): the body, the neck and head (turning at the neck's root), and each leg's upper piece
# (from the hip) and lower piece with its hoof (from the knee). The hips, the neck's root and the pieces' lengths are the race's too.
HORSE_COATS = {"bay": (0.58, 0.34, 0.18), "black": (0.2, 0.17, 0.17), "white": (0.92, 0.9, 0.84), "chestnut": (0.66, 0.38, 0.18)}
HORSE_THIGH = 0.40
HORSE_SHANK = 0.56


def horse(s, part, coat):
    """A piece of a racing horse, facing +z, 1.6 m at the withers: "body" a deep chest, the barrel and quarters, the tail streaming, red leather harness with a
    gilt disc; "head" the neck arched with its mane, the head with its ears and its eye, a gilt cheek-piece (in the horse's frame: it turns about the neck's
    root, (0, 1.3, 0.55)); "thigh" a leg's upper piece hanging from its joint at the origin, HORSE_THIGH long; "shank" its lower piece from the knee at the
    origin, HORSE_SHANK down to the hoof."""
    x, y, z = s.grids()
    col = HORSE_COATS[coat]
    hide = G.plain("cloth", col, 0.05, 0.1, seed=1600)
    dark = G.plain("cloth", tuple(c * 0.45 for c in col), 0.06, 0.1, seed=1610)
    if part == "body":
        s.put(s.sphere_mask((0, 1.12, -0.05), 1.0, (0.3, 0.33, 0.64)), hide)
        s.put(s.sphere_mask((0, 1.2, 0.4), 1.0, (0.26, 0.32, 0.3)), hide)                   # the chest
        s.put(s.sphere_mask((0, 1.15, -0.5), 1.0, (0.26, 0.3, 0.3)), hide)                  # the quarters
        for k in range(5):
            a = (k - 2) * 0.12
            s.put(s.seg_mask((0, 1.38, -0.62), (a, 1.0 - 0.04 * abs(k - 2), -1.25 - 0.1 * (k % 2)), 0.035 + 0.01 * (k == 2)), dark)   # the tail
        red = G.plain("cloth", (0.55, 0.08, 0.07), 0.05, 0.08, seed=1620)
        s.put((np.abs(z - 0.25) < 0.05) & (np.sqrt((x / 0.3) ** 2 + ((y - 1.2) / 0.36) ** 2) < 1.06) & (np.sqrt((x / 0.27) ** 2 + ((y - 1.2) / 0.3) ** 2) > 0.8), red)
        s.put(s.sphere_mask((0, 1.15, 0.7), 0.06), pack("gold", K.GOLD))
    elif part == "head":
        neck_a, neck_b = (0, 1.3, 0.55), (0, 1.78, 0.95)
        s.put(s.seg_mask((0, 1.22, 0.45), neck_b, 0.15), hide)                                # (its root down in the chest: no gap as it nods)
        s.put(s.sphere_mask((0, 1.88, 1.12), 1.0, (0.1, 0.12, 0.18)), hide)
        s.put(s.seg_mask((0, 1.84, 1.12), (0, 1.66, 1.4), 0.075), hide)                      # the muzzle
        s.put(s.sphere_mask((0, 1.64, 1.43), 0.07), dark)
        for sg in (-1, 1):
            s.put(s.seg_mask((sg * 0.07, 2.0, 1.04), (sg * 0.09, 2.14, 1.0), 0.03), hide)   # the ears
            s.put(s.sphere_mask((sg * 0.095, 1.91, 1.2), 0.03), pack("stone", (0.04, 0.03, 0.03)))  # the eyes
        for t in np.linspace(0.0, 1.0, 9):
            px = np.array(neck_a) * (1 - t) + np.array(neck_b) * t
            s.put(s.sphere_mask((0, px[1] + 0.16, px[2] - 0.08), 0.06 + 0.02 * (1 - t)), dark)   # the mane
        s.put(s.seg_mask((0, 1.8, 1.05), (0, 1.88, 1.22), 0.025), pack("gold", K.GOLD))
    elif part == "thigh":
        s.put(s.seg_mask((0, 0.08, 0), (0, -HORSE_THIGH, 0), 0.088), hide)                  # (up past its joint, into the body: no gap as it swings)
    else:
        s.put(s.seg_mask((0, 0.05, 0), (0, -HORSE_SHANK, 0), 0.058), hide)
        s.put(s.sphere_mask((0, -HORSE_SHANK, 0.02), 0.065, (1.0, 0.9, 1.3)), dark)        # the hoof


def chariot_body(s):
    """The car of a racing chariot with its scythes, facing +z, 1 m behind the pole's foot at z = 0: a curved front of wood, a floor of boards, two wheels of eight spokes
    with an iron tyre, a long pole to the yoke, a long steel scythe on each hub, the driver leaning into the front with the reins and a whip."""
    x, y, z = s.grids()
    vs = s.vs
    wood = G.planks("wood", (0.5, 0.33, 0.18), along=2, width=0.12, seed=1700, vs=vs)
    car = (np.abs(x) < 0.62) & (z > -1.35) & (z < 0.1) & (y >= 0.45) & (y < 0.55)
    s.put(car, wood)
    front = (np.abs(x) < 0.66) & (z > -0.1) & (z < 0.0) & (y >= 0.5) & (y < 1.25)
    s.put(front | ((np.abs(np.abs(x) - 0.62) < 0.04) & (z > -1.3) & (z < 0.0) & (y >= 0.5) & (y < 1.15 - 0.3 * (np.abs(z + 0.65) / 0.7))), wood)
    s.put((np.abs(x) < 0.7) & (np.abs(z + 0.05) < 0.06) & (y >= 1.2) & (y < 1.3), pack("gold", K.GOLD))
    # The axle and the wheels.
    s.put(s.cyl_mask((0, 0.5, -0.75), 0.05, -1.0, 1.0, axis=0), pack("iron", (0.3, 0.29, 0.27)))
    for sg in (-1, 1):
        wx = sg * 0.98
        rr = np.sqrt((y - 0.58) ** 2 + (z + 0.75) ** 2)
        ang = np.arctan2(y - 0.58, z + 0.75)
        wheel = (np.abs(x - wx) < 0.07)
        s.put(wheel & (rr < 0.58) & (rr > 0.5), pack("iron", (0.28, 0.27, 0.25)))
        s.put(wheel & (rr < 0.5) & (rr > 0.42), G.grain("wood", (0.46, 0.3, 0.17), along=1, seed=1701))
        s.put(wheel & (rr < 0.43) & (np.abs(np.mod(ang, math.tau / 8.0) - math.tau / 16.0) < 0.07) & (rr > 0.12), G.grain("wood", (0.46, 0.3, 0.17), along=1, seed=1702))
        s.put(wheel & (rr < 0.13), pack("bronze", (0.62, 0.42, 0.22)))
        # The scythe: a long blade from the hub out, curving forward at its tip.
        for side in (sg,):
            tip = (wx + side * 1.9, 0.58, -0.45)
            s.put(s.seg_mask((wx + side * 0.08, 0.58, -0.75), (wx + side * 1.2, 0.58, -0.78), 0.035), pack("iron", (0.62, 0.62, 0.66)))
            s.put(s.seg_mask((wx + side * 1.2, 0.58, -0.78), tip, 0.03), pack("iron", (0.8, 0.8, 0.84)))
            s.put(s.seg_mask((wx + side * 1.2, 0.58, -0.78), (wx + side * 1.9, 0.58, -0.62), 0.012), pack("iron", (0.9, 0.9, 0.95)))
    # The pole and the yoke.
    s.put(s.seg_mask((0, 0.7, 0.0), (0, 0.95, 2.4), 0.06), G.grain("wood", (0.44, 0.29, 0.16), along=2, seed=1703))
    s.put(s.seg_mask((-1.7, 1.05, 2.45), (1.7, 1.05, 2.45), 0.05), G.grain("wood", (0.44, 0.29, 0.16), along=0, seed=1704))
    # The driver, standing: a tunic in the colour of his faction, a helmet, the reins forward.
    K.figure(s, 0.0, 0.5, -0.45, 1.5, pose="sword", seed=1710, marble=False)
    for rx in (-1.2, -0.4, 0.4, 1.2):
        s.put(s.seg_mask((0.1, 1.0, -0.2), (rx, 1.05, 2.4), 0.012), pack("cloth", (0.5, 0.08, 0.07)))


def charioteer(s):
    K.figure(s, 0.0, 0.0, 0.0, 1.7, pose="torch", seed=1720)


# ====================================================================== the city round it

def insula(s, floors, seed):
    """A block of flats, 8 m by 6 and `floors` storeys of 3 m, plaster in warm colours, rows of shuttered windows with a balcony on each storey, a cloth awning here and there, a pitched roof of tiles."""
    x, y, z = s.grids()
    vs = s.vs
    rng = np.random.default_rng(seed)
    wall_c = [(0.86, 0.72, 0.5), (0.8, 0.6, 0.42), (0.9, 0.84, 0.7), (0.76, 0.5, 0.38), (0.82, 0.78, 0.62)][seed % 5]
    h = floors * 3.0
    body = (np.abs(x) < 4.0) & (np.abs(z) < 3.0) & (y < h)
    s.put(body, G.plain("plaster", wall_c, 0.06, 0.1, seed=seed))
    for fl in range(floors):
        yb = fl * 3.0
        for wx in (-2.7, -0.9, 0.9, 2.7):
            win = (np.abs(x - wx) < 0.42) & (y > yb + 1.0) & (y < yb + 2.5) & (z > 2.8)
            s.carve(win)
            s.put(win & (z < 3.0) & (z > 2.8), pack("stone", (0.12, 0.09, 0.07)))
            sh = (np.abs(np.abs(x - wx) - 0.5) < 0.12) & (y > yb + 1.0) & (y < yb + 2.5) & (z > 2.85) & (z < 3.08)
            s.put(sh, G.plain("wood", (0.4, 0.26, 0.16), 0.08, 0.1, seed=seed + 1))
        if fl > 0:
            s.put((np.abs(x) < 3.8) & (z > 3.0) & (z < 3.6) & (np.abs(y - (yb + 0.9)) < 0.08), G.plain("wood", (0.4, 0.26, 0.16), 0.08, 0.1, seed=seed + 2))
            if rng.random() < 0.6:
                ax_ = rng.uniform(-2.5, 2.5)
                s.put((np.abs(x - ax_) < 0.9) & (z > 2.9) & (z < 3.9) & (np.abs(y - (yb + 2.7 - 0.45 * (z - 2.9))) < 0.07), G.plain("cloth", [(0.62, 0.1, 0.08), (0.93, 0.9, 0.84), (0.14, 0.28, 0.62)][int(rng.integers(0, 3))], 0.05, 0.1, seed=seed + 3))
    roof = (np.abs(x) < 4.4) & (np.abs(z) < 3.4) & (y >= h) & (y < h + 1.8 - 0.55 * np.abs(z))
    s.put(roof, G.plain("terracotta", (0.66, 0.33, 0.19), 0.1, 0.1, seed=seed + 4))
    s.put(roof & (np.mod(np.floor((x + 5) / 0.4), 2) == 0), pack("terracotta", (0.54, 0.26, 0.15)))
    G.stain(s, (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), seed + 5) < 0.05) & (s.c != 0), 0.8)


def palace(s):
    """A palace of the Palatine, 24 m by 12 and 16 m high: a podium, a front of twelve columns in two storeys, a pediment with gilt figures, a roof of gilded tiles over bronze."""
    x, y, z = s.grids()
    vs = s.vs
    mb = G.ashlar("marble", (0.9, 0.86, 0.78), 1.0, 0.5, 0.05, seed=1800, mortar=0.88, radial=False, vs=vs, dirt=0.3, streak=0.4)
    s.put((np.abs(x) < 12.0) & (np.abs(z) < 6.0) & (y < 1.6), G.ashlar("stone", (0.74, 0.64, 0.5), 1.0, 0.5, 0.07, seed=1801, mortar=0.8, radial=False, vs=vs, dirt=0.5))
    s.put((np.abs(x) < 10.8) & (z > -5.0) & (z < 2.0) & (y >= 1.6) & (y < 14.5), G.plain("plaster", (0.9, 0.78, 0.56), 0.05, 0.1, seed=1802))
    for st in (0, 1):
        for cx in np.arange(-10.2, 10.3, 1.9):
            s.put(s.cyl_mask((cx, 0, 4.0), 0.38 - 0.04 * st, 1.6 + st * 6.4, 7.8 + st * 6.4), G.ashlar("marble", (0.92, 0.88, 0.8), 3.0, 1.6, 0.05, seed=1810 + st, mortar=0.9, radial=False, vs=vs, dirt=0.3))
        s.put((np.abs(x) < 11.0) & (z > 2.5) & (z < 5.0) & (y >= 7.8 + st * 6.4) & (y < 8.2 + st * 6.4), mb)
    s.put((np.abs(x) < 11.4) & (z > 1.0) & (z < 5.3) & (y >= 14.2) & (y < 14.6), mb)
    ped = (np.abs(x) < 11.0) & (z > 3.0) & (z < 5.0) & (y >= 14.6) & (y < 14.6 + 3.2 * np.clip(1.0 - np.abs(x) / 11.0, 0, 1))
    s.put(ped, mb)
    s.put(ped & (z > 3.6), G.plain("plaster", (0.42, 0.07, 0.07), 0.05, 0.1, seed=1803))
    s.put(s.sphere_mask((0, 16.2, 4.2), 0.9, (1.0, 1.0, 0.3)), pack("gold", K.GOLD))
    roof = (np.abs(x) < 11.4) & (z > -5.6) & (z < 5.4) & (y >= 14.5) & (y < 14.5 + 3.0 * np.clip(1.0 - np.abs(z) / 5.6, 0, 1) + 0.4)
    s.put(roof & (z < 3.0), G.plain("gold", (0.94, 0.74, 0.3), 0.08, 0.1, seed=1804))


def aqueduct(s):
    """A run of arches 24 m long and 16 m high: two storeys of round arches in travertine, a channel along the top."""
    x, y, z = s.grids()
    vs = s.vs
    st = G.ashlar("stone", (0.78, 0.68, 0.52), 1.0, 0.5, 0.08, seed=1900, mortar=0.8, radial=False, vs=vs, dirt=0.4, streak=0.4)
    body = (np.abs(x) < 12.0) & (np.abs(z) < 1.4) & (y < 16.0)
    s.put(body, st)
    for k in range(-3, 4):
        s.carve(_gate_cut(x, y, 3.2, k * 3.9, 4.2) & (y < 8.0) & body)
        s.carve(_gate_cut(x, y - 8.0, 3.2, k * 3.9, 4.2) & (y >= 8.0) & body & (y < 15.0))
    s.put((np.abs(x) < 12.0) & (np.abs(z) < 1.5) & (y >= 7.9) & (y < 8.2), pack("stone", (0.7, 0.6, 0.46)))
    s.put((np.abs(x) < 12.0) & (np.abs(z) < 1.6) & (y >= 15.0) & (y < 16.4), pack("stone", (0.72, 0.62, 0.48)))
    s.carve((np.abs(x) < 12.0) & (np.abs(z) < 0.6) & (y >= 15.7))


def sol(s):
    """The Colossus of the Sun, 28 m of gilded bronze on a plinth of 6: a great figure with a crown of rays, one arm raised, the other holding a spear, drawn large in blocks of 30 cm."""
    K.plinth(s, 5.0, 5.0, 6.0, 1950, frieze=False)
    plain_bronze = K.bronze_fn
    K.bronze_fn = lambda seed, amount=0.16, scale=0.3: G.patina((0.90, 0.66, 0.26), seed=seed, amount=amount * 0.6, scale=scale)   # (gilded: a colossus that shines is seen from afar)
    try:
        K.figure(s, 0.0, 6.0, 0.0, 26.0, pose="spear", seed=1951)
    finally:
        K.bronze_fn = plain_bronze
    x, y, z = s.grids()
    hc = (0.0, 6.0 + 26.0 * 0.905, 0.006 * 26.0)
    for k in range(13):
        a = k * math.tau / 13.0
        s.put(s.seg_mask((hc[0] + math.sin(a) * 2.4, hc[1] + 0.6 + math.cos(a) * 2.4 * 0.0 + 1.6, hc[2] + math.cos(a) * 2.0), (hc[0] + math.sin(a) * 4.6, hc[1] + 0.9 + 3.2, hc[2] + math.cos(a) * 3.6), 0.34), pack("gold", K.GOLD))


def water_trough(s):
    """A stone trough for the horses, 2.2 m by 0.8, 0.8 high: ashlar sides with a coping, the water in it, a lip chipped here and there, damp at the foot."""
    x, y, z = s.grids()
    st = G.ashlar("stone", (0.72, 0.64, 0.5), 0.5, 0.2, 0.08, seed=1950, mortar=0.8, radial=False, vs=s.vs, dirt=0.5, damp=0.5, streak=0.4)
    body = (np.abs(x) < 1.1) & (np.abs(z) < 0.4) & (y < 0.8)
    s.put(body, st)
    s.carve((np.abs(x) < 0.95) & (np.abs(z) < 0.25) & (y >= 0.3))
    s.put((np.abs(x) < 0.95) & (np.abs(z) < 0.25) & (y >= 0.3) & (y < 0.62), pack("glow", WATER))
    s.put((np.abs(x) < 1.14) & (np.abs(z) < 0.44) & (y >= 0.74) & (y < 0.82) & ~((np.abs(x) < 0.95) & (np.abs(z) < 0.25)), pack("stone", (0.8, 0.72, 0.58)))
    G.stain(s, (hash3(np.floor(x / 0.05).astype(np.int64), np.floor(y / 0.05).astype(np.int64), np.floor(z / 0.05).astype(np.int64), 1951) < 0.05) & (s.c != 0), 0.74)


def hay_bale(s):
    """Two bales of hay with a third on them, bound with rope: 1.2 m by 0.6."""
    x, y, z = s.grids()
    straw = G.plain("straw", (0.86, 0.72, 0.38), 0.14, 0.12, seed=1960)
    for (cx, cz, cy, sx, sz, rot) in ((-0.32, 0.0, 0.0, 0.5, 0.3, 0), (0.34, 0.02, 0.0, 0.5, 0.3, 0), (0.0, 0.0, 0.3, 0.45, 0.3, 0)):
        m = (np.abs(x - cx) < sx) & (np.abs(z - cz) < sz) & (y >= cy) & (y < cy + 0.3)
        s.put(m, straw)
        s.put(m & ((np.abs(x - cx - 0.15) < 0.025) | (np.abs(x - cx + 0.15) < 0.025)), pack("cloth", (0.46, 0.34, 0.2)))
    rng = np.random.default_rng(1961)
    for k in range(18):
        bx, bz = rng.uniform(-0.9, 0.9), rng.uniform(-0.45, 0.45)
        s.put(s.seg_mask((bx, 0.0, bz), (bx + rng.uniform(-0.15, 0.15), 0.03, bz + rng.uniform(-0.1, 0.1)), 0.015) & (s.c == 0), pack("straw", (0.85, 0.7, 0.36)))


def chariot_wreck(s):
    """A wrecked chariot on its side: the car stove in, one wheel gone and the other leaning, the pole snapped, boards and spokes spilled round it."""
    x, y, z = s.grids()
    wood = G.planks("wood", (0.46, 0.3, 0.17), along=2, width=0.12, seed=1970, vs=s.vs)
    s.put((np.abs(x) < 0.55) & (z > -0.5) & (z < 0.5) & (y >= 0.0) & (y < 0.1) & (hash3(np.floor(x / 0.05).astype(np.int64), 0, np.floor(z / 0.05).astype(np.int64), 1971) < 0.8), wood)
    s.put((np.abs(x + 0.55) < 0.05) & (z > -0.5) & (z < 0.5) & (y >= 0.0) & (y < 0.95 - 0.5 * np.abs(z)), wood)
    s.put((np.abs(x - 0.4) < 0.05) & (z > -0.5) & (z < 0.1) & (y >= 0.0) & (y < 0.5), wood)
    rr = np.sqrt((y - 0.6) ** 2 + (z - 0.1) ** 2)
    ang = np.arctan2(y - 0.6, z - 0.1)
    wheel = (np.abs(x - 0.75) < 0.07) & (rr < 0.58)
    s.put(wheel & (rr > 0.5), pack("iron", (0.28, 0.27, 0.25)))
    s.put(wheel & (rr <= 0.5) & (rr > 0.42) & (np.mod(np.floor(ang * 3), 7) != 3), G.grain("wood", (0.46, 0.3, 0.17), along=1, seed=1972))
    s.put(wheel & (rr < 0.43) & (np.abs(np.mod(ang, math.tau / 8.0) - math.tau / 16.0) < 0.07) & (rr > 0.1) & (np.mod(np.floor(ang * 1.27), 5) != 1), G.grain("wood", (0.46, 0.3, 0.17), along=1, seed=1973))
    s.put(s.seg_mask((-0.2, 0.1, 0.5), (-1.3, 0.12, 0.9), 0.05), G.grain("wood", (0.44, 0.29, 0.16), along=0, seed=1974))
    rng = np.random.default_rng(1975)
    for k in range(14):
        bx, bz = rng.uniform(-1.3, 1.3), rng.uniform(-0.9, 0.9)
        s.put(s.box_mask((bx - 0.2, 0.0, bz - 0.04), (bx + 0.2, 0.05, bz + 0.04)) & (s.c == 0), wood)
    s.put(s.seg_mask((0.0, 0.4, -0.5), (0.9, 0.0, -0.9), 0.012), pack("iron", (0.62, 0.62, 0.66)))
    G.stain(s, (hash3(np.floor(x / 0.05).astype(np.int64), np.floor(y / 0.05).astype(np.int64), np.floor(z / 0.05).astype(np.int64), 1976) < 0.08) & (s.c != 0), 0.7)


MODELS = {
    "water_trough": ((-1.2, 0.0, -0.5), (1.2, 0.9, 0.5), water_trough, 0.05, 0.001),
    "hay_bale": ((-1.0, 0.0, -0.6), (1.0, 0.7, 0.6), hay_bale, 0.05, 0.001),
    "chariot_wreck": ((-1.4, 0.0, -1.0), (1.4, 1.3, 1.1), chariot_wreck, 0.05, 0.001),
    "circus_floor": ((-18.5, -0.3, -11.5), (18.5, 0.0, 11.5), circus_floor, 0.1, 0.001),
    "spina2": ((-7.0, 0.0, -1.6), (7.0, 9.4, 1.6), spina2, 0.1, 0.001),
    "circus_carceres": ((-11.2, 0.0, -3.4), (11.2, 13.6, 1.4), circus_carceres, 0.1, 0.001),
    "circus_east": ((-11.2, 0.0, -3.4), (11.2, 13.6, 1.8), circus_east, 0.1, 0.001),
    "circus_stand_red": ((-3.05, 0.0, -10.8), (3.05, 11.2, 0.8), lambda s: circus_stand(s, "red", 1400), 0.1, 0.001),
    "circus_stand_white": ((-3.05, 0.0, -10.8), (3.05, 11.2, 0.8), lambda s: circus_stand(s, "white", 1410), 0.1, 0.001),
    "circus_stand_blue": ((-3.05, 0.0, -10.8), (3.05, 11.2, 0.8), lambda s: circus_stand(s, "blue", 1420), 0.1, 0.001),
    "circus_stand_green": ((-3.05, 0.0, -10.8), (3.05, 11.2, 0.8), lambda s: circus_stand(s, "green", 1430), 0.1, 0.001),
    "circus_awning": ((-3.05, 6.0, -9.2), (3.05, 11.0, -1.8), circus_awning, 0.1, -1e9),
    "circus_door": ((-0.05, 0.0, -0.2), (1.4, 3.8, 0.2), circus_door, 0.05, -1e9),
    **{"horse_%s_%s" % (part, coat): (box[0], box[1], (lambda s, part=part, coat=coat: horse(s, part, coat)), 0.05, -1e9) for coat in ("bay", "white", "black")
       for part, box in (("body", ((-0.5, 0.6, -1.5), (0.5, 1.75, 1.0))), ("head", ((-0.4, 1.0, 0.25), (0.4, 2.3, 1.6))),
                         ("thigh", ((-0.15, -0.55, -0.15), (0.15, 0.2, 0.15))), ("shank", ((-0.12, -0.72, -0.15), (0.12, 0.15, 0.2))))},
    "chariot_body": ((-3.0, 0.0, -1.6), (3.0, 2.3, 2.7), chariot_body, 0.05, -1e9),
    "insula_a": ((-4.6, 0.0, -3.6), (4.6, 15.0, 4.2), lambda s: insula(s, 4, 11), 0.25, 0.001),
    "insula_b": ((-4.6, 0.0, -3.6), (4.6, 12.0, 4.2), lambda s: insula(s, 3, 22), 0.25, 0.001),
    "insula_c": ((-4.6, 0.0, -3.6), (4.6, 18.0, 4.2), lambda s: insula(s, 5, 33), 0.25, 0.001),
    "palace": ((-12.4, 0.0, -6.4), (12.4, 20.0, 6.0), palace, 0.2, 0.001),
    "aqueduct": ((-12.4, 0.0, -2.0), (12.4, 17.0, 2.0), aqueduct, 0.2, 0.001),
    "sol_colossus": ((-9.0, 0.0, -7.0), (9.0, 42.0, 7.0), sol, 0.3, 0.001),
}
