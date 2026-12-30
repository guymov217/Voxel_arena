"""The beasts sculpted for the new look (drawing only), each over its own parts in data/beasts.json
as they stand at rest: a signed distance (metres, < 0 inside), a colour and a kind (the voxel
shader's: 8 fur, 7 wet or glossy, 6 bone, 10 scales, 12 a glowing eye) for every cell of a grid
round the beast. tools/gen_fine_beasts.py lays the cells on the beast's own voxels. numpy.

So far the big cats (the lion and the tiger): a deep chest and a tucked waist, shoulder blades and
haunches, legs tapering to broad paws with toes and claws, a skull with cheeks, a muzzle and
whisker pads, a nose, brows over the eyes, round ears; the lion's mane in tufts, the tiger's
stripes."""
import math
import numpy as np


# ---------- distances on a grid ----------

class Grid:
    def __init__(self, lo, n, cell):
        self.lo = np.asarray(lo, float)
        self.cell = float(cell)
        self.shape = tuple(int(v) for v in n)
        xs = self.lo[0] + (np.arange(self.shape[0]) + 0.5) * cell
        ys = self.lo[1] + (np.arange(self.shape[1]) + 0.5) * cell
        zs = self.lo[2] + (np.arange(self.shape[2]) + 0.5) * cell
        self.X, self.Y, self.Z = np.meshgrid(xs, ys, zs, indexing="ij")


def ell(g, c, r):
    x = (g.X - c[0]) / r[0]
    y = (g.Y - c[1]) / r[1]
    z = (g.Z - c[2]) / r[2]
    return (np.sqrt(x * x + y * y + z * z) - 1.0) * min(r)


def cap(g, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    ab = b - a
    L2 = float(ab @ ab)
    t = np.clip(((g.X - a[0]) * ab[0] + (g.Y - a[1]) * ab[1] + (g.Z - a[2]) * ab[2]) / L2, 0.0, 1.0)
    dx, dy, dz = g.X - (a[0] + ab[0] * t), g.Y - (a[1] + ab[1] * t), g.Z - (a[2] + ab[2] * t)
    return np.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.clip(k - np.abs(a - b), 0.0, None) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def hash3(ix, iy, iz, seed=0):
    h = (np.asarray(ix, np.int64) * 73856093) ^ (np.asarray(iy, np.int64) * 19349663) ^ \
        (np.asarray(iz, np.int64) * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFF).astype(np.float32) / 65536.0


def vnoise(x, y, z, scale, seed=0):
    px, py, pz = np.asarray(x) / scale, np.asarray(y) / scale, np.asarray(z) / scale
    ix, iy, iz = np.floor(px).astype(np.int64), np.floor(py).astype(np.int64), np.floor(pz).astype(np.int64)
    fx, fy, fz = px - ix, py - iy, pz - iz
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (fx if dx else 1 - fx) * (fy if dy else 1 - fy) * (fz if dz else 1 - fz)
                out = out + w * hash3(ix + dx, iy + dy, iz + dz, seed)
    return out


def hexc(h):
    return np.array([(h >> 16 & 255) / 255.0, (h >> 8 & 255) / 255.0, (h & 255) / 255.0])


def quat_m(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def parts_of(sp):
    """Each part as it stands at rest: (its turn, its middle, its half size), metres."""
    out = {}
    for p in sp["parts"]:
        v = 0.0275 * float(p["scale"])
        out[p["name"]] = (quat_m(p["rot"]), np.array(p["pos"], float), np.array(p["grid"]) * v * 0.5)
    return out


# ---------- the big cats ----------

FUR, WET, BONE = 8, 7, 6
MOIST = 9
NOSE = 2         # a nose: a dull sheen (leather's), not the hard highlight of a wet ball            # a nose's leather: a sheen on it, not a mirror (wet, it shone the sky's blue)
MANE_COAT = 0.035    # the least depth of a mane where it lies on the hide as a coat

CATS = {
    "lion": dict(fur=0xc8913f, light=0xead09a, dark=0x9c6a2c, mane=0x84461c, mane2=0x5e2c10, nose=0x4a2a24, eye=0xd8a030, ear=0x6a4420, mane_on=True, stripes=False, head=1.2, leg=1.08),
    "tiger": dict(fur=0xd98a2b, light=0xf2ead8, dark=0xb06a1e, mane=None, mane2=None, nose=0xb06a6a, eye=0xe0b030, ear=0x2a2018, mane_on=False, stripes=True, head=1.08, leg=1.0),
}

NEMEAN = dict(CATS["lion"], fur=0xd3b27d, light=0xeee0c3, mane=0x967653,
              mane2=0x544237, nose=0x392c28, ear=0x70503b, eye=0xe8b750,
              nemean=True)


def cat(sp, g, P):
    """A big cat over the parts of `sp` (data/beasts.json's): (distance, colour, kind) on `g`."""
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    _, head, hh = K["beastHead"]
    top = body[1] + bh[1]
    bot = body[1] - bh[1]
    zf = body[2] + bh[2]
    zb = body[2] - bh[2]
    W, Hh, L = bh
    # The trunk: a deep chest, ribs, a waist tucked up under the loins, the rump.
    d = ell(g, (0, body[1] - 0.02 * Hh, body[2] + 0.42 * L), (0.9 * W, 0.94 * Hh, 0.62 * L))
    d = smin(d, ell(g, (0, body[1] + 0.06 * Hh, body[2]), (0.86 * W, 0.84 * Hh, 0.8 * L)), 0.12)
    d = smin(d, ell(g, (0, body[1] + 0.2 * Hh, body[2] - 0.45 * L), (0.72 * W, 0.66 * Hh, 0.42 * L)), 0.14)
    d = smin(d, ell(g, (0, body[1] + 0.16 * Hh, body[2] - 0.7 * L), (0.82 * W, 0.78 * Hh, 0.36 * L)), 0.14)
    for sx in (-1, 1):
        d = smin(d, ell(g, (sx * 0.42 * W, top - 0.36 * Hh, body[2] + 0.56 * L), (0.32 * W, 0.36 * Hh, 0.26 * L)), 0.1)
        d = smin(d, ell(g, (sx * 0.5 * W, body[1] + 0.05 * Hh, body[2] - 0.66 * L), (0.42 * W, 0.62 * Hh, 0.3 * L)), 0.12)
    # The legs, from the shoulder and the hip down to the paw, its toes and claws forward.
    legs = None
    claws = None
    gmin = min(K[n][1][1] - K[n][2][1] for n in ("legFLLo", "legBLLo"))
    for fb, up, lo_n in (("F", "legFL", "legFLLo"), ("F", "legFR", "legFRLo"), ("B", "legBL", "legBLLo"), ("B", "legBR", "legBRLo")):
        _, pu, hu = K[up]
        _, pl, hl = K[lo_n]
        x = pu[0]
        sx = 1 if x > 0 else -1
        ground = pl[1] - hl[1]
        knee = pu[1] - hu[1]
        hip = pu[1] + hu[1]
        zc = pu[2]
        r0 = hu[0] * 0.92 * P.get("leg", 1.0)
        if fb == "F":
            l = cap(g, (x, hip, zc), (x, knee + 0.02, pl[2] - 0.01), r0 * 1.02, r0 * 0.66)
            l = smin(l, ell(g, (x + sx * 0.02, hip - 0.04, zc + 0.01), (r0 * 1.05, (hip - knee) * 0.62, r0 * 1.25)), 0.08)
            l = smin(l, cap(g, (x, knee + 0.02, pl[2] - 0.01), (x, ground + 0.09, pl[2] - 0.02), r0 * 0.62, r0 * 0.52), 0.06)
        else:
            l = ell(g, (x, hip - 0.02, zc + 0.02), (r0 * 1.12, (hip - knee) * 0.72, r0 * 1.5))
            l = smin(l, cap(g, (x, knee + 0.1, zc - 0.03), (x, knee - 0.02, pl[2] - 0.17), r0 * 0.8, r0 * 0.55), 0.07)
            l = smin(l, cap(g, (x, knee - 0.02, pl[2] - 0.17), (x, ground + 0.09, pl[2] - 0.02), r0 * 0.5, r0 * 0.5), 0.05)
        pz = pl[2] + 0.06
        l = smin(l, ell(g, (x, ground + 0.055, pz), (r0 * 0.78, 0.062, r0 * 1.0)), 0.05)
        for tx in (-0.55, -0.18, 0.18, 0.55):
            tc = (x + tx * r0 * 0.95, ground + 0.045, pz + r0 * 0.78)
            l = smin(l, ell(g, tc, (r0 * 0.26, 0.045, r0 * 0.3)), 0.02)
            cl = cap(g, (tc[0], ground + 0.03, tc[2] + r0 * 0.2), (tc[0], ground + 0.012, tc[2] + r0 * 0.36), 0.014, 0.008)
            claws = cl if claws is None else np.minimum(claws, cl)
        legs = l if legs is None else np.minimum(legs, l)
    d = smin(d, legs, 0.1)
    d = np.minimum(d, claws)
    # The neck and the head: a skull, cheeks, a muzzle with whisker pads, the bridge of the nose,
    # a chin, brows; the eyes sit in under the brow; round ears.
    hs = P["head"]
    hc = np.array([0.0, head[1] + 0.07, head[2] + 0.06])
    d = smin(d, cap(g, (0, top - 0.3 * Hh, zf - 0.3 * L), (0, hc[1] - 0.06, hc[2] - 0.08), 0.26 * hs + 0.04, 0.2 * hs), 0.14)
    sk = ell(g, hc, np.array([0.25, 0.22, 0.26]) * hs)
    for sx in (-1, 1):
        sk = smin(sk, ell(g, hc + np.array([sx * 0.15, -0.09, 0.12]) * hs, np.array([0.135, 0.12, 0.14]) * hs), 0.05)
    mz = hc + np.array([0.0, -0.15, 0.25]) * hs
    sk = smin(sk, ell(g, mz, np.array([0.155, 0.125, 0.16]) * hs), 0.06)
    for sx in (-1, 1):
        sk = smin(sk, ell(g, mz + np.array([sx * 0.07, -0.015, 0.08]) * hs, np.array([0.085, 0.075, 0.075]) * hs), 0.03)
        # (The brow a ridge slanting down to the nose, a scowl: over the eye's outer end, not down
        # over all of it; seen from a man's height a level brow hid half the eye.)
        sk = smin(sk, cap(g, hc + np.array([sx * 0.03, 0.068, 0.2]) * hs, hc + np.array([sx * 0.185, 0.118, 0.15]) * hs, 0.034 * hs, 0.028 * hs), 0.03)
    sk = smin(sk, cap(g, hc + np.array([0, 0.02, 0.18]) * hs, mz + np.array([0, 0.07, 0.1]) * hs, 0.055 * hs, 0.05 * hs), 0.04)
    chin = mz + np.array([0.0, -0.11, -0.03]) * hs
    sk = smin(sk, ell(g, chin, np.array([0.11, 0.065, 0.12]) * hs), 0.04)
    eyes = []
    for sx in (-1, 1):
        ec = hc + np.array([sx * 0.105, 0.02, 0.215]) * hs
        eyes.append(ec)
        # (A shallow socket and the ball of the eye in it: sunk deep under the brow the eye was a
        # dark slit.)
        sk = smax(sk, -ell(g, ec + np.array([0, 0, 0.045]) * hs, np.array([0.055, 0.04, 0.04]) * hs), 0.012)
        sk = smin(sk, ell(g, ec + np.array([0, 0, -0.012]) * hs, np.array([0.045, 0.036, 0.03]) * hs), 0.008)
    ears = None
    for sx in (-1, 1):
        e = ell(g, hc + np.array([sx * 0.19, 0.2, -0.04]) * hs, np.array([0.085, 0.08, 0.035]) * hs)
        ears = e if ears is None else np.minimum(ears, e)
    sk = smin(sk, ears, 0.03)
    d = smin(d, sk, 0.08)
    # The lion's mane: a ruff of tufts round the face and down the chest.
    mane = None
    mane_layers = None
    if P["mane_on"]:
        n1 = vnoise(np.abs(g.X), g.Y, g.Z, 0.07, 3)
        n2 = vnoise(np.abs(g.X), g.Y, g.Z, 0.03, 5)
        m = ell(g, hc + np.array([0, -0.1, -0.24]), (0.5, 0.6, 0.44))
        m = smin(m, ell(g, (0, bot + 0.3, zf - 0.08), (0.3, 0.36, 0.22)), 0.12)
        m = smin(m, ell(g, (0, top - 0.05, zf - 0.32), (0.3, 0.2, 0.4)), 0.12)
        m = m - 0.07 * (n1 - 0.5) - 0.035 * (n2 - 0.5)
        face = ell(g, mz + np.array([0, 0.06, 0.02]) * hs, np.array([0.33, 0.36, 0.3]) * hs)
        mane = smax(m, -face, 0.05)
        # Over the back of his neck it is whole (user: the mane on his back was not). It lay as
        # shallow there as his hide is high: the top of his neck stood through it, and between
        # its tufts every other cell was his hide's gold. Where it grows there, his neck from
        # above and a hand down each side, his hide wears it as a coat of its own depth, in the
        # same tufts: none of him shows through it, and its edge is one line.
        saddle = np.maximum((np.sqrt((g.X / 0.36) ** 2 + ((g.Z - (zf - 0.32)) / 0.46) ** 2) - 1.0) * 0.36 - 0.07 * (n1 - 0.5), (top - 0.3) - g.Y)
        mane = np.minimum(mane, np.maximum(saddle, d - (MANE_COAT + 0.05 * n1 + 0.02 * n2)))
        if P.get("nemean"):
            # Trim the lion's existing ruff into wide overlapping locks. The shoulder ridge
            # keeps its full original height, while shorter locks expose the throat and jaw.
            x = np.abs(g.X)
            y = g.Y - hc[1]
            z = g.Z - hc[2]
            clumps = vnoise(g.X, g.Y, g.Z, 0.18, 21)
            sweep = z * 6.7 - y * 3.1 + x * 3.4 + 4.2 * y * x + 1.55 * (clumps - 0.5)
            mane_layers = 0.5 + 0.5 * np.cos(sweep * math.pi)
            grooves = (1.0 - mane_layers) ** 2 * np.clip(0.24 + 0.86 * clumps, 0.0, 1.0)
            back_ridge = np.exp(-((g.Z - (zf - 0.20)) / 0.29) ** 2) * np.clip((g.Y - top + 0.33) / 0.30, 0.0, 1.0)
            throat = np.clip((hc[1] - 0.20 - g.Y) / 0.36, 0.0, 1.0) * np.clip((g.Z - hc[2] + 0.31) / 0.33, 0.0, 1.0)
            mane = mane + (0.011 + 0.048 * grooves) * (1.0 - 0.72 * back_ridge) + 0.095 * throat
        d = np.minimum(d, mane)
    # The tail along its parts, the lion's tuft at its end. One curve through its joints (user:
    # the tail was a stick with a sharp bend in it, drawn straight from joint to joint): it falls
    # from the rump, sweeps round under its joint and back, and its end turns up a little.
    ends = _tail_points(K, ("tail", "tailTip"))
    tail = None
    if len(ends) == 2:
        way = _tail_curve(ends[0][0], ends[0][1], ends[1][1])
        tail = _chain(g, way, np.linspace(0.057, 0.043, len(way)))
    elif ends:
        tail = cap(g, ends[0][0], ends[0][1], 0.055, 0.045)
    if tail is not None:
        d = smin(d, tail, 0.05)
    tuft = None
    if "tuft" in K:
        R, pos, half = K["tuft"]
        tuft = ell(g, pos, (0.1, 0.1, 0.13)) - 0.03 * (vnoise(np.abs(g.X), g.Y, g.Z, 0.03, 9) - 0.5)
        d = np.minimum(d, tuft)
    occ = d < 0
    # Colours and kinds.
    col = np.zeros(g.shape + (3,))
    kind = np.full(g.shape, FUR, np.uint8)
    fur = hexc(P["fur"])
    light = hexc(P["light"])
    clump = vnoise(np.abs(g.X), g.Y, g.Z, 0.045, 1)
    fine = hash3(np.floor(np.abs(g.X) / g.cell * 0.5), np.floor(g.Y / g.cell * 0.5), np.floor(g.Z / g.cell * 0.5), 2)
    base = fur[None, None, None, :] * (1.0 + 0.16 * (clump - 0.5) + 0.06 * (fine - 0.5))[..., None]
    if P.get("nemean"):
        base = 0.55 * base + 0.45 * fur
    back = np.clip((g.Y - (top - 0.25)) / 0.25, 0, 1) * (np.abs(g.X) < 0.25)
    base = base * (1 - 0.18 * back)[..., None]
    # Its underside pale, one tone running into the other (user: the cream lay in a band across
    # the top of every leg and in a square down the inside of each; it made no sense and did not
    # blend): where the skin of its trunk looks down, its belly and the floor of its chest, the
    # more the further under it is; and the inner side of each leg, less, fading out to the paw.
    nx_, ny_, _ = _facing(g, d)
    soft = 0.2 * (clump - 0.5)
    belly = np.clip((-ny_ - P.get("under", 0.2)) / 0.5 + soft, 0.0, 1.0) * (g.Y > bot - 0.25) * (g.Y < body[1]) * (g.Z < zf + 0.1) * (g.Z > zb)
    inner = np.clip((-np.sign(g.X) * nx_ - 0.35) / 0.4 + soft, 0.0, 1.0) * (legs < 0.04) * np.clip((g.Y - (gmin + 0.12)) / 0.15, 0.0, 1.0)
    lt = np.maximum(belly, inner * P.get("inner", 0.5))
    col[:] = base * (1 - lt[..., None]) + light[None, None, None, :] * (1.0 + 0.08 * (clump - 0.5))[..., None] * lt[..., None]
    near_mz = ell(g, mz + np.array([0, -0.02, 0.06]) * hs, np.array([0.15, 0.12, 0.14]) * hs) < 0.01
    near_ch = ell(g, chin, np.array([0.12, 0.075, 0.13]) * hs) < 0.01
    col[near_mz | near_ch] = light * (0.98 + 0.06 * (fine[near_mz | near_ch] - 0.5))[:, None]
    nose = ell(g, mz + np.array([0, 0.07, 0.13]) * hs, np.array([0.06, 0.045, 0.06]) * hs) < 0
    col[nose] = hexc(P["nose"])
    kind[nose] = MOIST
    mouth = (np.abs(g.Y - (mz[1] - 0.075 * hs)) < 0.012) & (g.Z > mz[2] - 0.02) & (np.abs(g.X) < 0.12 * hs)
    col[mouth & occ] = (0.16, 0.08, 0.06)
    col[ears < 0.004] = hexc(P["ear"])
    inner_e = (ears < 0.004) & (g.Z > hc[2] - 0.04 * hs + 0.015)
    col[inner_e] = light * 0.85
    if mane is not None:
        # (All of the mane's own room, not only where it is the outermost: the head and the chest
        # come through its tufts here and there, and stayed golden flecks in the dark mane.)
        # (And the tips of his ears where they stand a finger out of it: pale specks on the mane.)
        mk = (mane < 0.012) | ((ears < 0.004) & (mane < 0.05))
        mn = vnoise(np.abs(g.X), g.Y, g.Z, 0.035, 7)
        if mane_layers is not None:
            # Shade down the neck, with a lighter crown. Grooves change the silhouette
            # only. Repeating their rhythm in the paint reads as tiger stripes in motion.
            fall = np.clip((hc[1] + 0.30 - g.Y) / 0.79, 0.0, 1.0)
            mn = np.clip(0.13 + fall * 0.72 + (clumps - 0.5) * 0.24 + (mn - 0.5) * 0.16, 0, 1)
        mc = hexc(P["mane"])[None, :] * (1 - mn[mk])[:, None] + hexc(P["mane2"])[None, :] * mn[mk][:, None]
        col[mk] = mc * (1.0 + 0.1 * (fine[mk] - 0.5))[:, None]
        if mane_layers is not None:
            # Light face and dark jaw line remain readable at arena distance.
            col[near_mz & ~nose] = light
            col[mouth & occ] = (0.13, 0.065, 0.034)
    if tuft is not None:
        col[tuft < 0.004] = hexc(P["mane2"] or P["dark"])
    if P["stripes"]:
        wv = vnoise(np.abs(g.X), g.Y, g.Z, 0.12, 4)
        s1 = np.sin((g.Z * 9.5 + (g.Y - 1.3) * 3.0 + wv * 2.4) * math.pi)
        st = (s1 > 0.8) & (g.Y > bot + 0.1) & ~(belly > 0.75) & (sk >= 0.004)
        legst = (np.sin((g.Y * 11.0 + wv * 2.0) * math.pi) > 0.8) & (g.Y < 0.9) & (np.abs(g.X) > 0.2)
        facest = (np.sin(((g.Y - hc[1]) * 18.0 + np.abs(g.X) * 7.0 + wv) * math.pi) > 0.9) & (sk < 0.004) & (g.Z < mz[2] - 0.05) & ((np.abs(g.X) > 0.16 * hs) | (g.Y > hc[1] + 0.12 * hs))
        tailst = (np.sin(((g.Z + g.Y) * 10.0) * math.pi) > 0.6) & (tail < 0.004) if tail is not None else np.zeros_like(st)
        col[(st | legst | facest | tailst) & ~(ears < 0.004) & ~near_mz & ~near_ch & ~nose] = (0.09, 0.06, 0.04)
        for ec in eyes:
            col[(ell(g, ec + np.array([0, 0.055, -0.01]) * hs, np.array([0.05, 0.022, 0.05]) * hs) < 0.004)] = light
        cheek = (sk < 0.004) & (g.Y < hc[1] - 0.05) & (np.abs(g.X) > 0.1) & (g.Z > hc[2] - 0.02)
        col[cheek & ~near_mz] = light * 0.98
    ck = claws < 0.003
    col[ck] = (0.9, 0.86, 0.76)
    kind[ck] = BONE
    # The eyes last, over every marking (user: the lion's eyes were not whole).
    iris = hexc(P["eye"])
    for ec in eyes[:1]:
        # (Its iris is not wet to the light as it was: in the arena it shone white with the sky.)
        stamp(g, col, kind, ec, EYE, {"L": ((0.06, 0.04, 0.03), None), "l": (fur * 0.45, None), "A": (iris, None),
                                      "P": ((0.02, 0.015, 0.015), None), "w": (light, None)}, ec[2] - 0.09 * hs, ec[2] + 0.09 * hs, row=1)
    return d, np.clip(col, 0, 1), kind


def _tail_curve(p0, p1, p2, n=7):
    """A tail's line from its root `p0` through its joint `p1` to its end `p2`, in one curve: it
    leaves the root falling steeper than its first part lies, passes the joint the way the whole
    of it runs, and comes to its end turned up. Points along it, `n` a part."""
    up = np.array([0.0, 1.0, 0.0])
    l0, l1 = np.linalg.norm(p1 - p0), np.linalg.norm(p2 - p1)
    unit = lambda v: v / np.linalg.norm(v)
    t0 = unit(unit(p1 - p0) - up * 0.3) * l0
    t1 = unit(p2 - p0) * (l0 + l1) * 0.5
    t2 = unit(unit(p2 - p1) + up * 0.35) * l1
    out = []
    for a, ta, b, tb in ((p0, t0, p1, t1), (p1, t1, p2, t2)):
        for k in range(n):
            t = k / n
            out.append((2 * t ** 3 - 3 * t ** 2 + 1) * a + (t ** 3 - 2 * t ** 2 + t) * ta + (-2 * t ** 3 + 3 * t ** 2) * b + (t ** 3 - t ** 2) * tb)
    out.append(p2)
    return out


def _facing(g, d):
    """Which way the skin faces at every cell: the distance's own slope, a unit way."""
    gx, gy, gz = np.gradient(d, g.cell)
    gl = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9
    return gx / gl, gy / gl, gz / gl


# A big cat's eye drawn whole on the grid's own cells, as a face is drawn on squared paper (user:
# the lion's eyes were not whole: laid as a small ball in a ring, the few cells a ball that size
# came to were a slit of a pupil with flecks of its rim round it). A hunter's eye, not a kitten's
# (user: the lion's and the tiger's eyes are to look aggressive, not innocent), and a cat's as it
# is, not a face drawn angry (user: something in his eyes did not look real: two black strokes
# for brows over a white of the eye, as big as half his face). An amber iris with its round black
# pupil in it, under a heavy dark lid that comes lower at the nose's side than at the outer one
# (the scowl is the lid's and the brow's own ridge, nothing drawn over them); a softer line under
# the eye and the pale fur below that. Rows from the top, columns from the nose outwards: L the
# dark lid, l the softer line under the eye, A the iris, P the pupil, w the pale fur.
EYE = ["..LLLL",
       "LLAAAL",
       "lAAPAl",
       ".llll.",
       ".wwww."]


def stamp(g, col, kind, at, rows, tones, lo, hi, row=0, side=False):
    """`rows` (strings, the top one first; a column a fine cell) painted on the cells of a head,
    the same both sides of the beast: the row `row` of them on the cells level with `at`, their
    middle column on the cell `at` is in. On its face (columns counted from the beast's middle
    outwards, on the cells between `lo` and `hi` in front), or on its `side` (columns counted from
    the front backwards, on the cells from `lo` to `hi` out from its middle). `tones`: a letter's
    colour and its kind (None: as it is)."""
    c = g.cell
    if side:
        iu = int(math.floor((at[2] - g.lo[2]) / c)) - np.floor((g.Z - g.lo[2]) / c).astype(int) + len(rows[0]) // 2
        near = (np.abs(g.X) > lo) & (np.abs(g.X) < hi)
    else:
        iu = np.floor(np.abs(g.X) / c).astype(int) - int(math.floor(abs(at[0]) / c)) + len(rows[0]) // 2
        near = (g.Z > lo) & (g.Z < hi)
    jv = np.floor((g.Y - g.lo[1]) / c).astype(int) - int(math.floor((at[1] - g.lo[1]) / c))
    for r, line in enumerate(rows):
        for q, ch in enumerate(line):
            if ch == ".":
                continue
            m = near & (iu == q) & (jv == row - r)
            col[m] = tones[ch][0]
            if tones[ch][1] is not None:
                kind[m] = tones[ch][1]


# The eyes of the dogs, the bear, the boar and the grazers, drawn whole on the grid's cells as the
# cats' are (they were pits a cell or two across with a white spark in them: a dot, or nothing,
# from a man's height; and wet as glass, they shone the sky's blue). A hunter's: amber either
# side of its pupil between dark corners, under a dark lid set a cell further out than the eye,
# so it slants. A bear's, a rat's: small and dark under its lid. A grazer's, on the side of its
# head: its iris and its pupil in a dark rim. Rows from the top; columns from the nose outwards,
# or from the front backwards: L the dark lid or rim, l a softer one, A the iris, P the pupil.
EYES_QUAD = {
    "hunter": [".LLLL",
               "LAPAL"],
    "small": ["ll",
              "PP"],
    "beady": ["PP",
              "PP"],
    "plain": ["lll",
              "APA",
              "www"],
}


SCULPTS = {name: (lambda sp, g, P=P: cat(sp, g, P)) for name, P in CATS.items()}
SCULPTS["nemean"] = lambda sp, g: cat(sp, g, NEMEAN)


# ---------- the dogs, the bear and the boar ----------

QUADS = {
    "wolf": dict(eyes="hunter", head="dog", ears="pointed", tail="bushy", fur=0x8e8e96, light=0xd8d4cc, dark=0x55555d, nose=0x141214, eye=0xd8a030, leg=1.0, mark="saddle"),
    "hyena": dict(eyes="hunter", face="hyena", head="dog", ears="round", tail="tufted", fur=0xb89a6a, light=0xd8c49a, dark=0x3e2c1c, ear=0x6e5236, spot=0x4c3622, nose=0x1c1614, eye=0x8a5a20, leg=1.0, mark="spots", ridge=True),
    "bear": dict(eyes="bead_front", head="bear", ears="round", tail="none", fur=0x74492c, light=0x9e7a50, dark=0x46291a, nose=0x120e0c, eye=0x2a1a10, leg=1.05, mark="none", hump=True, paw="bear", back=0.8),
    # A wild boar (user: it looked like a brown lump): a long wedge of a head ending in the disc of
    # its snout, small eyes, ears pricked; the trunk deep in the chest and narrow, the belly drawn
    # up to the hind legs; a crest of bristles down the spine (hair, not a hump); a coarse coat
    # grizzled grey over dark brown, the legs darker; the tusks long and white, curled up.
    "boar": dict(head="boar", ears="pointed", tail="thin", fur=0x58493f, light=0x84766a, dark=0x261d18, nose=0x7a5e58, eye=0x6a4420, leg=0.9, mark="grizzle", ridge="crest", paw="hoof", trunk="boar", tusk_k=1.35, eye_r=0.055, horn_r=0.95),
    "bull": dict(head="bovine", ears="side", tail="thin", fur=0x46362e, light=0x6a5448, dark=0x221a16, nose=0x4a3c3a, eye=0x7a4418, leg=1.0, mark="none", paw="hoof", horn_tip=0x2a2420, muzzle=0x6e5c52),
    "goat": dict(head="bovine", ears="side", tail="short", fur=0xece6d6, light=0xf6f2ea, dark=0x8a8478, nose=0x8a6e68, eye=0xb08020, leg=0.9, mark="none", paw="hoof", snout=0.68, horn_r=1.15, nose_k=0.6),
    "rat": dict(eyes="beady", face="rat", head="dog", ears="big", tail="rat", fur=0x5a4a44, light=0x8a7a72, dark=0x3a2e2a, nose=0xd08a8a, eye=0x0a0606, leg=1.0, mark="none"),
    "rhino": dict(head="rhino", ears="side", tail="thin", fur=0x9a9288, light=0xaaa298, dark=0x6a645c, nose=0x847c72, eye=0x5e3e22, leg=1.05, mark="hide", paw="pillar", nails=3),
    "elephant": dict(head="elephant", ears="fan", tail="thin", fur=0x9a9a9e, light=0xaeaeb0, dark=0x6e6e74, nose=0x7a7a80, eye=0x1a1410, leg=1.0, mark="hide", paw="pillar", eye_r=0.06),
    "mammoth": dict(head="elephant", ears="small_fan", tail="thin", fur=0x8a5a32, light=0xa8784a, dark=0x4e301a, nose=0x5a3a22, eye=0x1a1008, leg=1.0, mark="shaggy", paw="pillar", back=0.92, eye_r=0.055),
}


def _tail_points(K, names):
    pts = []
    for n in names:
        if n in K:
            R, pos, half = K[n]
            pts.append((pos + R @ np.array([0, 0, half[2]]), pos - R @ np.array([0, 0, half[2]])))
    return pts


def quad(sp, g, P):
    """A dog, a bear or a boar over the parts of `sp`: (distance, colour, kind) on `g`."""
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    _, hp, hh = K["beastHead"]
    hx, hy, hz = hh
    top = body[1] + bh[1]
    bot = body[1] - bh[1]
    zf = body[2] + bh[2]
    zb = body[2] - bh[2]
    W, Hh, L = bh
    # The trunk (as the cats', its shoulders and haunches; a bear's low hump over the shoulders, its
    # back level behind it: the box it fills is taller than a bear's back is high).
    bk = P.get("back", 1.0)
    cy = body[1] - (1.0 - bk) * Hh * 0.8
    if P.get("trunk") == "boar":
        # Deep and narrow in the chest, the back level, the belly drawn up toward the hind legs,
        # the haunches smaller than the shoulders.
        # (The box it fills is deeper than a boar is: the belly drawn up off its bottom, so the
        # legs show long under it, more behind than in front.)
        # (Narrow, as a boar is from the side: deep, not broad.)
        d = ell(g, (0, cy + 0.08 * Hh, body[2] + 0.4 * L), (0.64 * W, 0.84 * Hh, 0.6 * L))
        d = smin(d, ell(g, (0, cy + 0.16 * Hh, body[2]), (0.6 * W, 0.72 * Hh, 0.78 * L)), 0.12)
        d = smin(d, ell(g, (0, cy + 0.26 * Hh, body[2] - 0.52 * L), (0.54 * W, 0.58 * Hh, 0.4 * L)), 0.14)
        d = smin(d, ell(g, (0, cy + 0.24 * Hh, body[2] - 0.74 * L), (0.54 * W, 0.56 * Hh, 0.28 * L)), 0.12)
        for sx in (-1, 1):
            d = smin(d, ell(g, (sx * 0.34 * W, cy + 0.12 * Hh, body[2] + 0.5 * L), (0.26 * W, 0.6 * Hh, 0.28 * L)), 0.1)
            d = smin(d, ell(g, (sx * 0.36 * W, cy + 0.16 * Hh, body[2] - 0.66 * L), (0.28 * W, 0.5 * Hh, 0.28 * L)), 0.1)
    else:
        d = ell(g, (0, cy - 0.02 * Hh, body[2] + 0.4 * L), (0.92 * W, 0.94 * Hh * bk, 0.62 * L))
        d = smin(d, ell(g, (0, cy + 0.04 * Hh * bk, body[2]), (0.88 * W, 0.86 * Hh * bk, 0.8 * L)), 0.12)
        d = smin(d, ell(g, (0, cy + 0.1 * Hh * bk, body[2] - 0.5 * L), (0.8 * W, 0.78 * Hh * bk, 0.42 * L)), 0.14)
        d = smin(d, ell(g, (0, cy + 0.08 * Hh * bk, body[2] - 0.72 * L), (0.84 * W, 0.8 * Hh * bk, 0.32 * L)), 0.14)
        for sx in (-1, 1):
            d = smin(d, ell(g, (sx * 0.44 * W, cy + (0.64 * Hh) * bk, body[2] + 0.52 * L), (0.34 * W, 0.38 * Hh * bk, 0.26 * L)), 0.1)
            d = smin(d, ell(g, (sx * 0.5 * W, cy + 0.02 * Hh * bk, body[2] - 0.66 * L), (0.42 * W, 0.6 * Hh * bk, 0.3 * L)), 0.12)
    if P.get("hump"):
        d = smin(d, ell(g, (0, cy + 0.72 * Hh * bk, body[2] + 0.46 * L), (0.5 * W, 0.2 * Hh, 0.26 * L)), 0.12)
    # The legs, down to the paw (a bear's broad, clawed; a boar's small cloven hoof).
    legs = None
    claws = None
    hooves = None
    paw = P.get("paw", "paw")
    for fb, up, lo_n in (("F", "legFL", "legFLLo"), ("F", "legFR", "legFRLo"), ("B", "legBL", "legBLLo"), ("B", "legBR", "legBRLo")):
        if up not in K or lo_n not in K:
            continue
        _, pu, hu = K[up]
        _, pl, hl = K[lo_n]
        x = pu[0]
        sx = 1 if x > 0 else -1
        ground = pl[1] - hl[1]
        knee = pu[1] - hu[1]
        hip = pu[1] + hu[1]
        zc = pu[2]
        r0 = hu[0] * 0.92 * P.get("leg", 1.0)
        if paw == "pillar":
            # An elephant's leg (user: its legs were not an elephant's; a dog's they were, a thigh
            # and a thin shank under it, the hind ones with a hock): a column straight down from
            # the shoulder or the hip, nearly as thick at the foot as at the top; its knee a low
            # swell half way down; the foot a round pad a little wider than the leg, flat on the
            # sand (it ran on a hand's breadth under the leg's own foot, into the sand), its
            # nails round the front of it.
            zk = 0.5 * (zc + pl[2])
            l = cap(g, (x, hip, zc), (x, ground + r0 * 0.5, pl[2]), r0, r0 * 0.82)
            l = smin(l, ell(g, (x, knee, zk + (0.1 if fb == "F" else 0.06) * r0), (r0 * 0.88, r0 * 0.42, r0 * 0.9)), 0.07)
            l = smin(l, ell(g, (x, ground + r0 * 0.3, pl[2] + r0 * 0.06), (r0 * 0.98, r0 * 0.42, r0 * 1.04)), 0.07)
            l = np.maximum(l, ground - g.Y)
        elif paw == "bear":
            # A bear's legs (user: they were not a bear's; a dog's thin shanks on broad flat
            # feet, the hind ones with a hock): thick all the way down, short and straight. The
            # foreleg a column from the shoulder to the wrist; the hind leg a heavy thigh and a
            # thick shank straight under it. It walks on the whole of its foot.
            if fb == "F":
                l = cap(g, (x, hip, zc), (x, ground + r0 * 0.5, pl[2] - 0.01), r0 * 1.05, r0 * 0.8)
                l = smin(l, ell(g, (x + sx * 0.02, hip - 0.04, zc), (r0 * 1.0, (hip - knee) * 0.7, r0 * 1.25)), 0.08)
            else:
                l = ell(g, (x + sx * 0.01, hip - 0.02, zc + 0.03), (r0 * 1.05, (hip - knee) * 0.85, r0 * 1.4))
                l = smin(l, cap(g, (x, knee + 0.08, zc), (x, ground + r0 * 0.5, pl[2] - 0.02), r0 * 0.95, r0 * 0.8), 0.08)
        elif fb == "F":
            l = cap(g, (x, hip, zc), (x, knee + 0.02, pl[2] - 0.01), r0 * 1.02, r0 * 0.66)
            l = smin(l, ell(g, (x + sx * 0.01, hip - 0.04, zc + 0.01), (r0 * 0.9, (hip - knee) * 0.62, r0 * 1.2)), 0.08)
            l = smin(l, cap(g, (x, knee + 0.02, pl[2] - 0.01), (x, ground + 0.06, pl[2] - 0.02), r0 * 0.62, r0 * 0.5), 0.06)
        else:
            l = ell(g, (x, hip - 0.02, zc + 0.02), (r0 * 0.95, (hip - knee) * 0.72, r0 * 1.35))
            l = smin(l, cap(g, (x, knee + 0.06, zc - 0.03), (x, knee - 0.02, pl[2] - 0.6 * hl[2]), r0 * 0.8, r0 * 0.55), 0.07)
            l = smin(l, cap(g, (x, knee - 0.02, pl[2] - 0.6 * hl[2]), (x, ground + 0.06, pl[2] - 0.02), r0 * 0.5, r0 * 0.48), 0.05)
        pz = pl[2] + 0.2 * hl[2]
        if paw == "hoof":
            hf = ell(g, (x, ground + 0.04, pz), (r0 * 0.5, 0.045, r0 * 0.55))
            hooves = hf if hooves is None else np.minimum(hooves, hf)
            l = smin(l, hf, 0.03)
        elif paw == "pillar":
            for a in ((-0.8, 0.0, 0.8) if P.get("nails") == 3 else (-1.0, -0.35, 0.35, 1.0)):
                nl = ell(g, (x + math.sin(a) * r0 * 0.93, ground + r0 * 0.16, pl[2] + r0 * 0.06 + math.cos(a) * r0 * 1.0), (r0 * 0.17, r0 * 0.16, r0 * 0.1))
                nl = np.maximum(nl, ground - g.Y)
                claws = nl if claws is None else np.minimum(claws, nl)
        elif paw == "bear":
            # (The whole foot on the sand: a broad pad, longer behind on the hind foot, the heel;
            # five toes across its front and a long claw on each.)
            back = 0.25 if fb == "B" else 0.0
            l = smin(l, ell(g, (x, ground + 0.075, pz - back * r0 * 0.6), (r0 * 0.98, 0.085, r0 * (1.15 + back))), 0.05)
            l = np.maximum(l, ground - g.Y)
            for tx in (-0.7, -0.35, 0.0, 0.35, 0.7):
                tc = (x + tx * r0 * 0.98, ground + 0.05, pz + r0 * (1.05 - 0.22 * abs(tx)))
                l = smin(l, np.maximum(ell(g, tc, (r0 * 0.2, 0.055, r0 * 0.26)), ground - g.Y), 0.02)
                cl = cap(g, (tc[0], ground + 0.045, tc[2] + r0 * 0.18), (tc[0], ground + 0.012, tc[2] + r0 * 0.56), 0.02, 0.008)
                claws = cl if claws is None else np.minimum(claws, cl)
        else:
            big = 1.0
            l = smin(l, ell(g, (x, ground + 0.05 * big, pz), (r0 * 0.78 * big, 0.06 * big * big, r0 * 1.0 * big)), 0.05)
            for tx in (-0.55, -0.18, 0.18, 0.55):
                tc = (x + tx * r0 * 0.95 * big, ground + 0.04, pz + r0 * 0.8 * big)
                l = smin(l, ell(g, tc, (r0 * 0.26 * big, 0.045, r0 * 0.3 * big)), 0.02)
                cl = cap(g, (tc[0], ground + 0.03, tc[2] + r0 * 0.2 * big), (tc[0], ground + 0.01, tc[2] + r0 * 0.34 * big), 0.016 * big, 0.008)
                claws = cl if claws is None else np.minimum(claws, cl)
        legs = l if legs is None else np.minimum(legs, l)
    if legs is not None:
        d = smin(d, legs, 0.1)
    if claws is not None:
        d = np.minimum(d, claws)
    # The neck to the head.
    back = hp + np.array([0, 0.1 * hy, -0.75 * hz])
    d = smin(d, cap(g, (0, cy + 0.5 * Hh * bk, zf - 0.25 * L), back, min(W, Hh * bk) * 0.56, min(hx, hy) * 0.6), 0.14)
    # The head, by its kind.
    kind_h = P["head"]
    eyes = []
    lips = None
    if kind_h == "dog":
        # A wolf's head, a hyena's, a rat's (user: their faces looked terrible; one ball with a
        # stub of a muzzle and a ring for a nose did for all three). Each by what it is: its
        # skull, the fall of its brow to the muzzle, its cheeks, the muzzle by its own length and
        # breadth with the jaw under it, and the nose standing on the muzzle's end.
        face = P.get("face", "wolf")
        #        the skull's half sizes, the muzzle's root and end radii and how far forward it ends, the cheeks' breadth, the nose's size
        F = {"wolf": ((0.56, 0.5, 0.48), 0.27, 0.15, 0.95, 0.26, 0.11),
             "hyena": ((0.6, 0.54, 0.5), 0.34, 0.215, 0.88, 0.3, 0.105),
             "rat": ((0.5, 0.48, 0.44), 0.36, 0.1, 0.92, 0.0, 0.09)}[face]
        hc = hp + np.array([0, 0.14 * hy, -0.25 * hz])
        sk = ell(g, hc, (F[0][0] * hx, F[0][1] * hy, F[0][2] * hz))
        mz_a = hp + np.array([0, -0.1 * hy, 0.18 * hz])
        mz_b = hp + np.array([0, -0.2 * hy, F[3] * hz])
        if face == "rat":
            # (A cone from the skull to the nose: no brow, no cheeks.)
            mz_a = hp + np.array([0, 0.04 * hy, -0.08 * hz])
            mz_b = hp + np.array([0, -0.16 * hy, F[3] * hz])
        else:
            sk = smin(sk, cap(g, hp + np.array([0, 0.1 * hy, -0.05 * hz]), hp + np.array([0, -0.1 * hy, 0.36 * hz]), 0.42 * hx, (F[1] + 0.02) * hx), 0.07)
            for sx in (-1, 1):
                sk = smin(sk, ell(g, hp + np.array([sx * 0.42 * hx, -0.16 * hy, -0.18 * hz]), (F[4] * hx, 0.34 * hy, 0.36 * hz)), 0.06)
                sk = smin(sk, ell(g, hp + np.array([sx * 0.26 * hx, 0.3 * hy, 0.08 * hz]), (0.2 * hx, 0.1 * hy, 0.18 * hz)), 0.04)
        sk = smin(sk, cap(g, mz_a, mz_b, F[1] * hx, F[2] * hx), 0.05)
        jaw = cap(g, hp + np.array([0, -0.34 * hy, 0.08 * hz]), hp + np.array([0, -0.37 * hy, (F[3] - 0.12) * hz]), 0.72 * F[1] * hx, 0.66 * F[2] * hx)
        if face != "rat":
            sk = smin(sk, jaw, 0.03)
        else:
            # (Its small jaw under the muzzle's root, over the head's own jaw voxels: with nothing
            # of the sculpt there the game drew the classic jaw, a grey box under its nose.)
            sk = smin(sk, cap(g, hp + np.array([0, -0.4 * hy, -0.05 * hz]), hp + np.array([0, -0.33 * hy, 0.6 * hz]), 0.2 * hx, 0.1 * hx), 0.03)
        nose_c = mz_b + np.array([0, 0.45 * F[2] * hx, 0.55 * F[2] * hx])
        nose_r = (F[5] * hx, 0.9 * F[5] * hx, 0.9 * F[5] * hx)
        # (Its lips: the line its mouth shuts on, along the muzzle's sides and round its end.)
        ax_t = np.clip((g.Z - mz_a[2]) / (mz_b[2] - mz_a[2]), 0.0, 1.15)
        lip_y = mz_a[1] + (mz_b[1] - mz_a[1]) * ax_t - 0.6 * (F[1] + (F[2] - F[1]) * np.clip(ax_t, 0, 1)) * hx
        lips = (np.abs(g.Y - lip_y) < 0.55 * g.cell) & (g.Z > mz_a[2] + 0.3 * (mz_b[2] - mz_a[2])) & (np.abs(g.X) < 0.4 * hx)
        if face == "rat":
            lips = (np.abs(g.Y - (hp[1] - 0.4 * hy)) < 0.55 * g.cell) & (g.Z > hp[2] + 0.14 * hz) & (g.Z < hp[2] + 0.56 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * (0.3 if face != "rat" else 0.3) * hx, (0.16 if face != "rat" else 0.2) * hy, (0.24 if face != "rat" else 0.0) * hz]))
        ear_c = [hp + np.array([sx * 0.42 * hx, 0.6 * hy, -0.3 * hz]) for sx in (-1, 1)]
        if face == "rat":
            ear_c = [hp + np.array([sx * 0.46 * hx, 0.4 * hy, -0.42 * hz]) for sx in (-1, 1)]
    elif kind_h == "bear":
        # A bear's head (user: it did not look like a bear at all; a ball with a pale square
        # stuck on it, a stuffed toy's): a broad skull with the fur of its cheeks wide either
        # side; the brow coming steeply down to a long muzzle that narrows to its end, the big
        # nose standing on the end of it; the jaw under the muzzle; small eyes set by the
        # muzzle's root; small round ears wide apart on top.
        hc = hp + np.array([0, 0.1 * hy, -0.24 * hz])
        sk = ell(g, hc, (0.6 * hx, 0.56 * hy, 0.5 * hz))
        for sx in (-1, 1):
            sk = smin(sk, ell(g, hp + np.array([sx * 0.36 * hx, -0.14 * hy, -0.1 * hz]), (0.32 * hx, 0.36 * hy, 0.4 * hz)), 0.07)
            sk = smin(sk, ell(g, hp + np.array([sx * 0.2 * hx, 0.26 * hy, 0.14 * hz]), (0.2 * hx, 0.14 * hy, 0.2 * hz)), 0.05)
        sk = smin(sk, cap(g, hp + np.array([0, 0.1 * hy, 0.0]), hp + np.array([0, -0.12 * hy, 0.46 * hz]), 0.38 * hx, 0.27 * hx), 0.08)
        sk = smin(sk, cap(g, hp + np.array([0, -0.15 * hy, 0.34 * hz]), hp + np.array([0, -0.2 * hy, 0.9 * hz]), 0.25 * hx, 0.17 * hx), 0.05)
        sk = smin(sk, ell(g, hp + np.array([0, -0.4 * hy, 0.5 * hz]), (0.17 * hx, 0.1 * hy, 0.36 * hz)), 0.04)
        nose_c = hp + np.array([0, -0.11 * hy, 1.03 * hz])
        nose_r = (0.105 * hx, 0.085 * hy, 0.085 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * 0.22 * hx, 0.1 * hy, 0.33 * hz]))
        ear_c = [hp + np.array([sx * 0.46 * hx, 0.5 * hy, -0.32 * hz]) for sx in (-1, 1)]
    elif kind_h == "bovine":
        hc = hp + np.array([0, 0.16 * hy, -0.18 * hz])
        sk = ell(g, hc, (0.56 * hx, 0.56 * hy, 0.52 * hz))
        sn = P.get("snout", 1.0)
        sk = smin(sk, cap(g, hp + np.array([0, 0.05 * hy, 0.0]), hp + np.array([0, -0.18 * hy, (0.68 + 0.2 * (1.0 - sn)) * hz]), 0.4 * hx * sn, 0.36 * hx * sn), 0.08)
        sk = smin(sk, ell(g, hp + np.array([0, -0.4 * hy, 0.4 * hz]), (0.3 * hx, 0.16 * hy, 0.4 * hz)), 0.05)
        # (A goat's nose small on the end of its muzzle: the whole end dark, it was a ball.)
        nk = P.get("nose_k", 1.0)
        nose_c = hp + np.array([0, (-0.2 + 0.1 * (1.0 - nk)) * hy, (0.9 + 0.2 * (1.0 - sn)) * hz])
        nose_r = (0.36 * hx * sn * nk, 0.3 * hy * sn * nk, 0.08 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * 0.44 * hx, 0.2 * hy, 0.12 * hz]))
        ear_c = [hp + np.array([sx * 0.5 * hx, 0.28 * hy, -0.3 * hz]) for sx in (-1, 1)]
    elif kind_h == "rhino":
        # A rhinoceros's head (user: its face was not a rhinoceros's; a bull's small skull with a
        # horn as wide as itself on it): long and low, the back of the skull high between the
        # ears, the face running down from it to the boss the great horn stands on, the upper lip
        # wide and square under that with the jaw behind it; small eyes low on its sides, a brow
        # over each; its ears stiff tubes at the back of the skull.
        hc = hp + np.array([0, 0.12 * hy, -0.45 * hz])
        sk = ell(g, hc, (0.62 * hx, 0.62 * hy, 0.5 * hz))
        sk = smin(sk, cap(g, hp + np.array([0, 0.0, -0.3 * hz]), hp + np.array([0, -0.12 * hy, 0.62 * hz]), 0.56 * hx, 0.44 * hx), 0.1)
        sk = smin(sk, ell(g, hp + np.array([0, 0.1 * hy, 0.62 * hz]), (0.34 * hx, 0.26 * hy, 0.3 * hz)), 0.08)
        sk = smin(sk, ell(g, hp + np.array([0, -0.3 * hy, 0.74 * hz]), (0.46 * hx, 0.3 * hy, 0.26 * hz)), 0.07)
        sk = smin(sk, ell(g, hp + np.array([0, -0.46 * hy, 0.2 * hz]), (0.4 * hx, 0.2 * hy, 0.6 * hz)), 0.06)
        for sx in (-1, 1):
            sk = smin(sk, ell(g, hp + np.array([sx * 0.5 * hx, 0.14 * hy, -0.05 * hz]), (0.14 * hx, 0.12 * hy, 0.2 * hz)), 0.05)
        nose_c = hp + np.array([0, -0.26 * hy, 0.97 * hz])
        nose_r = (0.3 * hx, 0.12 * hy, 0.06 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * 0.56 * hx, -0.02 * hy, 0.0]))
        ear_c = [hp + np.array([sx * 0.42 * hx, 0.5 * hy, -0.62 * hz]) for sx in (-1, 1)]
        # (Its mouth: the line under the square lip, back along each side.)
        lips = (np.abs(g.Y - (hp[1] - 0.44 * hy)) < 0.55 * g.cell) & (g.Z > hp[2] + 0.4 * hz) & (np.abs(g.X) < 0.5 * hx)
    elif kind_h == "elephant":
        # (Its head's box is as wide as its ears: the skull goes by its height.)
        hc = hp + np.array([0, 0.18 * hy, -0.05 * hz])
        sk = ell(g, hc, (0.62 * hy, 0.74 * hy, 0.8 * hz))
        sk = smin(sk, ell(g, hp + np.array([0, -0.2 * hy, 0.45 * hz]), (0.42 * hy, 0.5 * hy, 0.5 * hz)), 0.12)
        nose_c = hp + np.array([0, -0.55 * hy, 0.75 * hz])
        nose_r = (0.22 * hy, 0.2 * hy, 0.2 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * 0.41 * hy, 0.1 * hy, 0.42 * hz]))
        ear_c = [hp + np.array([sx * 0.55 * hy, 0.05 * hy, -0.35 * hz]) for sx in (-1, 1)]
    elif kind_h == "boar":
        # A long wedge: the brow running straight down to the snout, the jaw under it, the snout
        # ending flat in its disc; small eyes high and far back; the ears pricked.
        hc = hp + np.array([0, 0.1 * hy, -0.34 * hz])
        sk = ell(g, hc, (0.5 * hx, 0.54 * hy, 0.44 * hz))
        sk = smin(sk, cap(g, hp + np.array([0, 0.02 * hy, -0.12 * hz]), hp + np.array([0, -0.2 * hy, 0.9 * hz]), 0.4 * hx, 0.2 * hx), 0.1)
        sk = smin(sk, cap(g, hp + np.array([0, -0.3 * hy, -0.12 * hz]), hp + np.array([0, -0.38 * hy, 0.62 * hz]), 0.28 * hx, 0.15 * hx), 0.06)
        for sx in (-1, 1):
            sk = smin(sk, ell(g, hp + np.array([sx * 0.26 * hx, -0.12 * hy, -0.2 * hz]), (0.26 * hx, 0.3 * hy, 0.32 * hz)), 0.05)
        # (Its jaw carried on under the snout, its lip swollen over each tusk's root: the tusks
        # grow out of the jaw there, they hung in the air beside the snout.)
        sk = smin(sk, cap(g, hp + np.array([0, -0.38 * hy, 0.5 * hz]), hp + np.array([0, -0.37 * hy, 0.76 * hz]), 0.15 * hx, 0.13 * hx), 0.05)
        for n in ("tuskL", "tuskR"):
            if n in K:
                Rt, pt, ht = K[n]
                root = min((pt - Rt @ np.array([0, ht[1], 0]), pt + Rt @ np.array([0, ht[1], 0])), key=lambda e: abs(e[0]))
                gum = root + np.array([-np.sign(root[0]) * 0.14 * hx, -0.01 * hy, -0.07 * hz])
                sk = smin(sk, ell(g, gum, (0.21 * hx, 0.19 * hy, 0.21 * hz)), 0.05)
        nose_c = hp + np.array([0, -0.2 * hy, 0.97 * hz])
        nose_r = (0.22 * hx, 0.19 * hy, 0.05 * hz)
        # (The line its mouth shuts on, along the snout's sides from its corner to the tusks.)
        ax_t = np.clip((g.Z - (hp[2] - 0.12 * hz)) / (1.02 * hz), 0.0, 1.0)
        lip_y = hp[1] + (0.02 - 0.22 * ax_t) * hy - 0.6 * (0.4 - 0.2 * ax_t) * hx
        lips = (np.abs(g.Y - lip_y) < 0.55 * g.cell) & (g.Z > hp[2] + 0.12 * hz) & (g.Z < hp[2] + 0.8 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * 0.33 * hx, 0.2 * hy, -0.02 * hz]))
        ear_c = [hp + np.array([sx * 0.3 * hx, 0.46 * hy, -0.46 * hz]) for sx in (-1, 1)]
    else:   # "pig"
        hc = hp + np.array([0, 0.12 * hy, -0.28 * hz])
        sk = ell(g, hc, (0.6 * hx, 0.6 * hy, 0.54 * hz))
        sk = smin(sk, cap(g, hp + np.array([0, 0.02 * hy, -0.05 * hz]), hp + np.array([0, -0.2 * hy, 0.9 * hz]), 0.44 * hx, 0.3 * hx), 0.08)
        sk = smin(sk, ell(g, hp + np.array([0, -0.42 * hy, 0.3 * hz]), (0.3 * hx, 0.14 * hy, 0.4 * hz)), 0.05)
        nose_c = hp + np.array([0, -0.2 * hy, 0.96 * hz])
        nose_r = (0.32 * hx, 0.28 * hy, 0.07 * hz)
        for sx in (-1, 1):
            eyes.append(hp + np.array([sx * 0.4 * hx, 0.26 * hy, 0.08 * hz]))
        ear_c = [hp + np.array([sx * 0.44 * hx, 0.56 * hy, -0.4 * hz]) for sx in (-1, 1)]
    nose = ell(g, nose_c, nose_r)
    sk = smin(sk, nose, 0.02)
    er = P.get("eye_r", 0.09 * hx)
    beads = None
    for ec in eyes:
        if P.get("eyes") in ("beady", "bead_front"):
            # (A rat's: a black bead standing out of the side of its head; a bear's small dark
            # eyes the same, to the front. Drawn into a socket on the grid they came out a ragged
            # black patch, two slanted dashes.)
            n_ = np.array([np.sign(ec[0]) * 0.85, 0.45, 0.25]) if P["eyes"] == "beady" else np.array([np.sign(ec[0]) * 0.4, 0.3, 0.86])
            n_ /= np.linalg.norm(n_)
            ii = np.clip(np.floor((ec - g.lo) / g.cell).astype(int), 0, np.array(g.shape) - 1)
            bc = ec + n_ * max(-float(sk[ii[0], ii[1], ii[2]]), 0.0)
            rb_ = max(1.3 * g.cell, (0.1 if P["eyes"] == "beady" else 0.062) * hx)
            b_ = ell(g, bc, (rb_, rb_, rb_))
            beads = b_ if beads is None else np.minimum(beads, b_)
            continue
        sk = smax(sk, -ell(g, ec + np.array([0, 0, 0.6 * er]), (er, er * 0.75, er * 0.8)), 0.012)
    if beads is not None:
        sk = np.minimum(sk, beads)
    ears = None
    ear_in = None
    for sx, ec in zip((-1, 1), ear_c):
        if kind_h == "boar":
            # (A boar's: broad leaves standing up and a little out, hollow to the front: dark
            # cones, they were two flat wedges on its head.)
            mid = ec + np.array([sx * 0.07 * hx, 0.26 * hy, -0.03 * hz])
            e = ell(g, mid, (0.15 * hx, 0.32 * hy, 0.075 * hz))
            hollow = ell(g, mid + np.array([sx * 0.01 * hx, -0.03 * hy, 0.08 * hz]), (0.075 * hx, 0.2 * hy, 0.06 * hz))
            e = smax(e, -hollow, 0.01)
            ear_in = hollow if ear_in is None else np.minimum(ear_in, hollow)
        elif P["ears"] == "pointed":
            e = cap(g, ec, ec + np.array([sx * 0.1 * hx, 0.5 * hy, -0.1 * hz]), 0.2 * hx, 0.025)
        elif P["ears"] == "flap":
            e = cap(g, ec, ec + np.array([sx * 0.28 * hx, 0.32 * hy, -0.12 * hz]), 0.14 * hx, 0.03)
        elif kind_h == "rhino":
            e = cap(g, ec, ec + np.array([sx * 0.14 * hx, 0.44 * hy, -0.04 * hz]), 0.1 * hx, 0.13 * hx)
            e = smax(e, -ell(g, ec + np.array([sx * 0.2 * hx, 0.4 * hy, 0.02 * hz]), (0.08 * hx, 0.14 * hy, 0.08 * hz)), 0.012)
        elif P["ears"] == "side":
            e = cap(g, ec, ec + np.array([sx * 0.42 * hx, -0.04 * hy, -0.08 * hz]), 0.13 * hx, 0.05 * hx)
        elif P["ears"] == "big":
            # (A rat's: round, thin, standing out from the side of its head, hollow to the front.)
            e = ell(g, ec + np.array([sx * 0.1 * hx, 0.16 * hy, 0]), (0.27 * hx, 0.29 * hy, 0.09 * hz))
        elif P["ears"] == "round" and kind_h == "dog":
            # (A hyena's: round and thick, hollow to the front.)
            e = ell(g, ec + np.array([sx * 0.04 * hx, 0.06 * hy, 0]), (0.2 * hx, 0.24 * hy, 0.12 * hz))
            e = smax(e, -ell(g, ec + np.array([sx * 0.04 * hx, 0.05 * hy, 0.11 * hz]), (0.13 * hx, 0.16 * hy, 0.09 * hz)), 0.012)
        elif P["ears"] in ("fan", "small_fan"):
            k_e = 1.0 if P["ears"] == "fan" else 0.45
            e = ell(g, ec + np.array([sx * 0.42 * hy * k_e, -0.05 * hy, 0.0]), (0.5 * hy * k_e, 0.72 * hy * k_e, 0.07 * hy))
        elif kind_h == "bear":
            # (Round and thick, hollow to the front: flat discs, they were spikes from the side.)
            e = ell(g, ec + np.array([0, 0.08 * hy, 0]), (0.17 * hx, 0.18 * hy, 0.13 * hz))
            e = smax(e, -ell(g, ec + np.array([0, 0.07 * hy, 0.12 * hz]), (0.11 * hx, 0.12 * hy, 0.1 * hz)), 0.012)
        else:
            e = ell(g, ec + np.array([0, 0.1 * hy, 0]), (0.18 * hx, 0.2 * hy, 0.08 * hz))
        ears = e if ears is None else np.minimum(ears, e)
    sk = smin(sk, ears, 0.03)
    d = smin(d, sk, 0.06)
    # A ridge of bristles down the neck and the back (a boar's, a hyena's mane).
    ridge = None
    if P.get("ridge") == "crest":
        # A boar's: a narrow crest of long bristles standing up from the nape along the spine to
        # past the middle of the back, in tufts (each bristle a column).
        # (Along the top of the back from the shoulders, and on from the nape to them: from the head,
        # carried low, it ran under the back.)
        # (A ridge round in section, broad where it stands on the back and running into it, its
        # top in tufts along its length: a thin slab on edge, it was a plank on the boar's back.)
        a0 = np.array([0, top - 0.06 * Hh, zf - 0.08 * L])
        a1 = np.array([0, top - 0.22 * Hh, body[2] - 0.34 * L])
        tuft = vnoise(0.0 * g.X, 0.0 * g.Y, g.Z, 0.06, 11)
        narrow = Grid.__new__(Grid)
        narrow.X, narrow.Y, narrow.Z = g.X / 0.55, g.Y, g.Z
        crest_spine = cap(narrow, a0, a1, 0.3 * W, 0.24 * W)
        crest_spine = np.minimum(crest_spine, cap(narrow, hc + np.array([0, 0.36 * hy, -0.3 * hz]), a0, 0.2 * W, 0.3 * W))
        # (In tufts only where it stands clear of the back: its low end broke up into specks.)
        crest_spine = crest_spine - 0.03 * (tuft - 0.5) * np.clip((d - crest_spine) / 0.04, 0.0, 1.0)
        ridge = crest_spine
        d = smin(d, ridge, 0.04)
    elif P.get("ridge"):
        n1 = vnoise(np.abs(g.X), g.Y, g.Z, 0.04, 11)
        ridge = cap(g, hc + np.array([0, 0.45 * hy, -0.1 * hz]), (0, top - 0.02, body[2] - 0.1 * L), 0.12 * W, 0.08 * W) - 0.05 * (n1 - 0.4)
        d = np.minimum(d, ridge)
    # The tail.
    tail = None
    segs = _tail_points(K, ("tail", "tailTip"))
    for a, b in segs:
        r_a, r_b = {"bushy": (0.075, 0.09), "tufted": (0.06, 0.08), "thin": (0.035, 0.025), "rat": (0.045, 0.012), "short": (0.04, 0.03)}.get(P["tail"], (0.05, 0.04))
        t = cap(g, a, b, r_a, r_b)
        if P["tail"] == "bushy":
            t = t - 0.03 * (vnoise(np.abs(g.X), g.Y, g.Z, 0.035, 13) - 0.5)
        tail = t if tail is None else smin(tail, t, 0.04)
    if tail is not None:
        d = smin(d, tail, 0.05)
    tuft = None
    if "tuft" in K and P["tail"] == "thin":
        R, pos, half = K["tuft"]
        tuft = ell(g, pos, (0.05, 0.06, 0.08)) - 0.02 * (vnoise(np.abs(g.X), g.Y, g.Z, 0.02, 9) - 0.5)
        d = np.minimum(d, tuft)
    if P["mark"] == "shaggy":
        d = d - 0.045 * (vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 33) - 0.45)   # (a mammoth's coat, in locks)
    # Tusks and horns along their own parts, broad at the root (the end by what they grow from).
    tusks = None
    horns = None
    pmap = {p["name"]: p for p in sp["parts"]}
    # A boar's tusks, an elephant's and a bull's or a goat's horns, each one curve from its root
    # (sunk in the lip, in the skull) through its joint to its point, never thinner than a cell:
    # two straight pieces at an angle, they were a bent bar stuck on beside the head, its point a
    # speck in the air.
    curved = []
    horn_ends = []
    grown = {"boar": "tusk", "bovine": "horn", "elephant": "tusk"}.get(kind_h)
    for sd in ("L", "R") if grown else ():
        # Its parts in order from the head: the root's, then each one that grows from the last.
        chain = [grown + sd] if grown + sd in K else []
        while chain:
            nxt = [n for n in K if n.startswith(grown) and pmap[n].get("parent") == chain[-1]]
            if not nxt:
                break
            chain.append(nxt[0])
        if len(chain) < 2:
            continue
        ends = []
        for n in chain:
            R, pos, half = K[n]
            ends.append((pos - R @ np.array([0, half[1], 0]), pos + R @ np.array([0, half[1], 0])))
        poly = list(sorted(ends[0], key=lambda e: np.linalg.norm(e - hp)))
        for e in ends[1:]:
            poly.append(max(e, key=lambda q: np.linalg.norm(q - poly[-1])))
        tk = P.get("tusk_k", 1.0) if grown == "tusk" else 1.0
        poly[-1] = poly[-2] + (poly[-1] - poly[-2]) * (1.0 + 0.6 * (tk - 1.0))
        if kind_h == "boar":
            poly[0] = poly[0] + np.array([-np.sign(poly[0][0]) * 0.1 * hx, 0.0, -0.04 * hz])
        else:
            poly[0] = poly[0] + (hc - poly[0]) * 0.25
        # (One curve through them: from each joint's side to the next's, bent at the joint.)
        way = [poly[0]]
        for i in range(1, len(poly) - 1):
            a0 = way[-1]
            a2 = poly[i + 1] if i == len(poly) - 2 else 0.5 * (poly[i] + poly[i + 1])
            way += [(1 - t) ** 2 * a0 + 2 * (1 - t) * t * poly[i] + t * t * a2 for t in np.linspace(0.0, 1.0, 9)[1:]]
        r0 = P.get("horn_r", 0.75) * K[chain[0]][2][0] * tk
        t = _chain(g, way, np.maximum(r0 * (1.0 - 0.85 * np.linspace(0.0, 1.0, len(way)) ** 1.5), 0.88 * g.cell))
        if grown == "tusk":
            tusks = t if tusks is None else np.minimum(tusks, t)
        else:
            horns = t if horns is None else np.minimum(horns, t)
            horn_ends.append((poly[-1], sum(np.linalg.norm(poly[i + 1] - poly[i]) for i in range(len(poly) - 1))))
        curved += chain
    for n in K:
        if not (n.startswith("tusk") or n.startswith("horn")) or n in curved:
            continue
        R, pos, half = K[n]
        e0 = pos - R @ np.array([0, half[1], 0])
        e1 = pos + R @ np.array([0, half[1], 0])
        par = pmap[n].get("parent")
        if par in K and np.linalg.norm(e1 - K[par][1]) < np.linalg.norm(e0 - K[par][1]):
            e0, e1 = e1, e0
        tip = "Tip" in n or n in ("horn", "hornSmall")
        ra = 0.75 * half[0] if not tip or n in ("horn", "hornSmall") else 0.55 * half[0]
        rb = 0.45 * half[0] if not tip else 0.12 * half[0]
        if n in ("horn", "hornSmall"):
            # (A rhinoceros's horn: a cone bowed forward, sweeping back to its point, whole all the
            # way: a straight cone thinner than a cell at its end, its point came out broken.)
            ax_h = (e1 - e0) / np.linalg.norm(e1 - e0)
            fw_h = np.array([0.0, 0.0, 1.0]) - ax_h * ax_h[2]
            fw_h = fw_h / max(np.linalg.norm(fw_h), 1e-6)
            mid_h = 0.5 * (e0 + e1) + fw_h * 0.16 * np.linalg.norm(e1 - e0)
            b0 = e0 - ax_h * 0.3 * half[0]
            way = [(1 - t) ** 2 * b0 + 2 * (1 - t) * t * mid_h + t * t * e1 for t in np.linspace(0.0, 1.0, 11)]
            t = _chain(g, way, np.maximum(0.82 * half[0] * (1.0 - 0.88 * np.linspace(0.0, 1.0, len(way)) ** 1.3), 0.88 * g.cell))
            horns = t if horns is None else np.minimum(horns, t)
            continue
        tk = P.get("tusk_k", 1.0) if n.startswith("tusk") else 1.0
        if tk != 1.0:
            # (Longer at the tip, as thick as the scale at the root: a boar's are a hand long.)
            e1 = e0 + (e1 - e0) * (1.0 + 0.3 * (tk - 1.0) * (2.0 if tip else 1.0))
            ra *= tk
            rb *= tk if not tip else 1.4
        t = cap(g, e0, e1, ra, rb)
        if n.startswith("tusk"):
            tusks = t if tusks is None else np.minimum(tusks, t)
        else:
            horns = t if horns is None else np.minimum(horns, t)
    if tusks is not None:
        d = np.minimum(d, tusks)
    if horns is not None:
        d = smin(d, horns, 0.02)
    trunk = None
    for n in ("trunk", "trunkTip"):
        if n in K:
            R, pos, half = K[n]
            e0 = pos + R @ np.array([0, half[1], 0])
            e1 = pos - R @ np.array([0, half[1], 0])
            ra, rb = (0.85 * half[0], 0.62 * half[0]) if n == "trunk" else (0.8 * half[0], 0.5 * half[0])
            t = cap(g, e0, e1, ra, rb)
            trunk = t if trunk is None else smin(trunk, t, 0.06)
    if trunk is not None:
        d = smin(d, trunk, 0.1)
    extra = None
    if "dewlap" in K:
        R, pos, half = K["dewlap"]
        extra = ell(g, pos + np.array([0, 0.2 * half[1], 0]), (0.7 * half[0], 1.0 * half[1], 0.75 * half[2]))
        d = smin(d, extra, 0.08)
    beard = None
    if "beard" in K:
        R, pos, half = K["beard"]
        beard = cap(g, pos + R @ np.array([0, half[1], 0]), pos - R @ np.array([0, half[1] * 0.6, 0]), 0.75 * half[1] * 0.5, max(0.2 * half[0], 0.9 * g.cell)) - 0.012 * (vnoise(np.abs(g.X), g.Y, g.Z, 0.015, 5) - 0.5)
        d = smin(d, beard, 0.02)
    occ = d < 0
    # Colours and kinds.
    col = np.zeros(g.shape + (3,))
    kind = np.full(g.shape, FUR, np.uint8)
    fur = hexc(P["fur"])
    light = hexc(P["light"])
    dark = hexc(P["dark"])
    clump = vnoise(np.abs(g.X), g.Y, g.Z, 0.04, 1)
    fine = hash3(np.floor(np.abs(g.X) / g.cell * 0.5), np.floor(g.Y / g.cell * 0.5), np.floor(g.Z / g.cell * 0.5), 2)
    base = fur[None, None, None, :] * (1.0 + 0.18 * (clump - 0.5) + 0.07 * (fine - 0.5))[..., None]
    col[:] = base
    # Its underside pale, one tone running into the other, as the cats' (user, of the lion: the
    # pale of the belly lay in a band across the top of every leg, cut off in a line; it made no
    # sense and did not blend): where the skin of its trunk looks down, and less on the inner
    # side of each leg, fading out to the foot.
    nx_, ny_, _ = _facing(g, d)
    soft = 0.2 * (clump - 0.5)
    belly = np.clip((-ny_ - 0.2) / 0.5 + soft, 0.0, 1.0) * (g.Y > bot - 0.5 * Hh) * (g.Y < body[1]) * (g.Z < zf + 0.1) * (g.Z > zb)
    if legs is not None:
        gmin = min(K[n][1][1] - K[n][2][1] for n in K if n.startswith("leg") and n.endswith("Lo"))
        inner = np.clip((-np.sign(g.X) * nx_ - 0.35) / 0.4 + soft, 0.0, 1.0) * (legs < 0.04) * np.clip((g.Y - (gmin + 0.25 * Hh)) / (0.3 * Hh), 0.0, 1.0)
        belly = np.maximum(belly, inner * 0.5)
    col = col * (1 - belly[..., None] * 0.7) + light[None, None, None, :] * (belly[..., None] * 0.7)
    if P["mark"] == "grizzle":
        # Coarse bristles, dark at the root and pale at the tip: a grey over the brown, in flecks;
        # the legs darker toward the hooves, the face a shade greyer.
        gz = hash3(np.floor(np.abs(g.X) / g.cell), np.floor(g.Y / g.cell), np.floor(g.Z / g.cell), 41)
        fleck = gz > 0.66
        col[fleck] = col[fleck] * 0.55 + light[None, :] * 0.45 * (1.0 + 0.2 * gz[fleck][:, None])
        if legs is not None:
            lk = legs < 0.004
            low = np.clip((bot - g.Y[lk]) / 0.3, 0, 1)[:, None]
            col[lk] = col[lk] * (1 - low * 0.55) + dark[None, :] * (low * 0.55)
    if P["mark"] == "saddle":
        sad = np.clip((g.Y - (top - 0.35 * Hh)) / (0.3 * Hh), 0, 1) * (g.Z > zb - 0.1) * (g.Z < zf + 0.2)
        col = col * (1 - sad[..., None] * 0.6) + dark[None, None, None, :] * sad[..., None] * 0.6
    if P["mark"] == "spots":
        # Round spots of all sizes, scattered (a lattice of them, each off its place and some
        # missing), dark brown: patches cut out of a noise, near black, were blotches of camouflage.
        per = 0.1
        ax_, ay_, az_ = np.abs(g.X) / per, g.Y / per, g.Z / per
        ix_, iy_, iz_ = np.floor(ax_).astype(np.int64), np.floor(ay_).astype(np.int64), np.floor(az_).astype(np.int64)
        near = np.full(g.X.shape, 9.0, np.float32)
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                for oz in (-1, 0, 1):
                    jx, jy, jz = ix_ + ox, iy_ + oy, iz_ + oz
                    there = hash3(jx, jy, jz, 53) > 0.22
                    px_ = jx + 0.5 + 0.96 * (hash3(jx, jy, jz, 21) - 0.5)
                    py_ = jy + 0.5 + 0.96 * (hash3(jx, jy, jz, 22) - 0.5)
                    pz_ = jz + 0.5 + 0.96 * (hash3(jx, jy, jz, 23) - 0.5)
                    rad = 0.3 + 0.2 * hash3(jx, jy, jz, 24)
                    dist = np.sqrt((ax_ - px_) ** 2 + (ay_ - py_) ** 2 + (az_ - pz_) ** 2) / rad
                    near = np.where(there, np.minimum(near, dist), near)
        # (On its trunk and its legs: none on its neck and its chest.)
        spots = (near < 1.0) & (g.Y > 0.3) & (sk >= 0.004) & (belly < 0.4) & (g.Z < zf - 0.04 * L)
        col[spots] = hexc(P["spot"]) if P.get("spot") else dark * 1.1
    # The muzzle and the face (a dog's light cheeks and a dark muzzle; a bear's pale snout).
    near_mz = (sk < 0.004) & (g.Z > hp[2] + 0.3 * hz) & (g.Y < hp[1] + 0.05 * hy)
    if kind_h == "dog":
        face = P.get("face", "wolf")
        if face == "hyena":
            # (Its muzzle dark to behind the nose, and a dark patch round each eye.)
            # (Dark brown, not near black: in the arena's light the whole muzzle was one black ball.)
            mz_c = np.array([0.36, 0.27, 0.19])
            mzk = np.clip((g.Z - (hp[2] + 0.42 * hz)) / (0.22 * hz), 0.0, 1.0) * (sk < 0.004) * (g.Y < hp[1] + 0.1 * hy)
            col[:] = col * (1 - 0.85 * mzk[..., None]) + mz_c[None, None, None, :] * (0.85 * mzk[..., None])
            for ec in eyes:
                pk = (ell(g, ec, (0.2 * hx, 0.14 * hy, 0.3 * hz)) < 0) & (sk < 0.004)
                col[pk] = col[pk] * 0.62 + mz_c[None, :] * 0.34
        elif face == "wolf":
            # (A wolf's mask: its cheeks, the sides of its muzzle, its jaw and its throat pale; the
            # top of its muzzle and its brow the coat's own grey, darker between the eyes.)
            under = (sk < 0.004) & (g.Z > hp[2] - 0.2 * hz) & (g.Y < lip_y + 0.9 * g.cell)
            col[under] = light[None, :] * (0.94 + 0.1 * (clump[under] - 0.5))[:, None]
            ck_ = np.clip((np.abs(g.X) - 0.26 * hx) / (0.16 * hx), 0.0, 1.0) * np.clip((hp[1] + 0.04 * hy - g.Y) / (0.2 * hy), 0.0, 1.0) * (sk < 0.004) * (g.Z > hp[2] - 0.5 * hz)
            col[:] = col * (1 - 0.8 * ck_[..., None]) + light[None, None, None, :] * (0.8 * ck_[..., None])
            brow = (sk < 0.004) & (np.abs(g.X) < 0.16 * hx) & (g.Y > hp[1] + 0.05 * hy) & (g.Z > hp[2] - 0.1 * hz)
            col[brow] = col[brow] * 0.8
        if lips is not None:
            col[lips & (sk < 0.004)] = {"wolf": dark * 1.05, "hyena": np.array([0.2, 0.15, 0.11])}.get(face, fur * 0.5)
    elif kind_h == "boar":
        col[lips & (sk < 0.004)] = dark * 0.6
    elif kind_h == "rhino":
        col[lips & (sk < 0.004)] = dark * 0.55
        for sx in (-1, 1):
            nst = ell(g, hp + np.array([sx * 0.24 * hx, -0.16 * hy, 0.96 * hz]), (0.07 * hx, 0.05 * hy, 0.1 * hz)) < 0.004
            col[nst & (sk < 0.004)] = dark * 0.4
    elif kind_h == "bear":
        # (Its muzzle paler than its face, running into it: the whole lower half of its face one
        # pale square, it was a toy's.)
        mzk = np.clip((g.Z - (hp[2] + 0.42 * hz)) / (0.3 * hz), 0.0, 1.0) * (sk < 0.004) * (g.Y < hp[1] + 0.12 * hy)
        col[:] = col * (1 - 0.6 * mzk[..., None]) + light[None, None, None, :] * (0.6 * mzk[..., None])
    col[nose < 0.004] = hexc(P["nose"])
    kind[nose < 0.004] = MOIST if kind_h == "boar" else NOSE
    if beads is not None:
        col[beads < 0.004] = (0.045, 0.035, 0.035)
        kind[beads < 0.004] = NOSE
    if eyes and beads is None:
        ek_ = P.get("eyes", "plain")
        on_side = kind_h in ("bovine", "elephant", "boar", "pig", "rhino")
        tones = {"L": (np.array([0.06, 0.045, 0.04]), None), "l": (fur * 0.42, None), "A": (hexc(P["eye"]), None), "P": (np.array([0.02, 0.015, 0.015]), None),
                 "w": (fur * 0.4 + np.array([0.6, 0.54, 0.48]) * 0.6, None)}
        ec = eyes[0]
        if on_side:
            stamp(g, col, kind, ec, EYES_QUAD[ek_], tones, abs(ec[0]) - 0.16 * hx, 9.0, row=1 if ek_ != "hunter" else 1, side=True)
        else:
            stamp(g, col, kind, ec, EYES_QUAD[ek_], tones, ec[2] - 0.14 * hz, ec[2] + 0.2 * hz, row=1)
    if ears is not None:
        ek = ears < 0.004
        col[ek] = fur * 0.82 if P["mark"] in ("none", "hide", "shaggy") else dark
        if P.get("ear"):
            col[ek] = hexc(P["ear"])[None, :] * (0.92 + 0.16 * clump[ek])[:, None]
        if ear_in is not None:
            col[ek] = fur[None, :] * (0.66 + 0.2 * (clump[ek] - 0.5))[:, None]
            col[ek & (ear_in < 0.012)] = dark * 1.15
    if ridge is not None:
        rk = (ridge < 0.004) & (d >= ridge - 0.004)
        col[rk] = dark * (0.9 + 0.2 * fine[rk])[:, None]
        if P.get("ridge") == "crest":
            # The bristles dark brown (not black: a block on its back), their tips pale along the
            # crest's top.
            col[rk] = dark * (1.35 + 0.3 * fine[rk])[:, None]
            tipk = rk & (np.abs(g.X) < 0.07 * W)
            col[tipk] = col[tipk] * 0.45 + light[None, :] * 0.6
    if kind_h == "bovine":
        # Its muzzle paler round the nose, two dark nostrils in the nose.
        if P.get("muzzle"):
            mk_ = (np.clip((g.Z - (nose_c[2] - 0.34 * hz)) / (0.16 * hz), 0.0, 1.0) * (sk < 0.004) * (nose >= 0.004) * (g.Y < hp[1] + 0.1 * hy))[..., None]
            col[:] = col * (1 - 0.7 * mk_) + hexc(P["muzzle"])[None, None, None, :] * (0.7 * mk_)
        sn_ = P.get("snout", 1.0) * P.get("nose_k", 1.0)
        for sx in (-1, 1):
            nst = ell(g, nose_c + np.array([sx * max(0.17 * hx * sn_, 1.5 * g.cell), 0.04 * hy * sn_, 0.02 * hz]), (max(0.075 * hx * sn_, 0.52 * g.cell), max(0.07 * hy * sn_, 0.52 * g.cell), 0.08 * hz)) < 0.004
            col[nst & (nose < 0.004)] = (0.07, 0.05, 0.05)
    if kind_h == "boar":
        # The snout's disc: pinkish grey, two dark nostrils in it.
        dk = nose < 0.004
        for sx in (-1, 1):
            nst = ell(g, nose_c + np.array([sx * 0.09 * hx, 0.0, 0.02 * hz]), (0.05 * hx, 0.07 * hy, 0.06 * hz)) < 0.004
            col[nst & dk] = (0.08, 0.05, 0.05)
    if tail is not None and P["tail"] in ("bushy", "tufted"):
        tk = tail < 0.004
        tip = tk & (g.Y < np.percentile(g.Y[tk], 30) if tk.any() else tk)
        col[tip] = dark
    if tuft is not None:
        col[tuft < 0.004] = dark
    if tusks is not None:
        tk2 = tusks < 0.004
        col[tk2] = (0.92, 0.88, 0.78)
        kind[tk2] = BONE
    if horns is not None:
        hk = horns < 0.004
        hn = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 17)
        col[hk] = ((hexc(P["horn_c"]) if P.get("horn_c") else np.array([0.84, 0.78, 0.64])) * (0.8 + 0.3 * hn[hk])[:, None])
        kind[hk] = BONE
        if P.get("horn_tip"):
            # (A bull's: pale, their points dark.)
            for tip_, len_ in horn_ends:
                far = np.sqrt((g.X - tip_[0]) ** 2 + (g.Y - tip_[1]) ** 2 + (g.Z - tip_[2]) ** 2)
                k_ = (np.clip(1.0 - (far - 0.18 * len_) / (0.14 * len_), 0.0, 1.0) * hk)[..., None]
                col[:] = col * (1 - k_) + hexc(P["horn_tip"])[None, None, None, :] * k_
    if beard is not None:
        col[beard < 0.004] = dark * 1.25
    if trunk is not None:
        tkk = trunk < 0.004
        rings = tkk & (np.sin(g.Y * 70.0) > 0.6)
        col[rings] = col[rings] * 0.8
    if P["mark"] == "shaggy":
        sh_n = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 31)
        col[occ] = col[occ] * (0.82 + 0.3 * sh_n[occ])[:, None]
    if P["mark"] == "hide":
        folds = (np.sin(g.Y * 60.0 + vnoise(np.abs(g.X), g.Y, g.Z, 0.08, 23) * 6.0) > 0.85) & (sk >= 0.004)
        col[folds & occ] = col[folds & occ] * 0.82
    if P["tail"] == "rat" and tail is not None:
        col[tail < 0.004] = hexc(P["nose"]) * 0.9
    if P["ears"] == "big" and ears is not None:
        col[(ears < 0.004)] = hexc(P["nose"])
    if claws is not None:
        ck = claws < 0.003
        col[ck] = (0.25, 0.2, 0.17) if paw == "bear" else ((0.78, 0.74, 0.66) if paw == "pillar" else (0.85, 0.8, 0.72))
        kind[ck] = BONE
    if hooves is not None:
        col[(hooves < 0.004) & (g.Y < 0.12)] = (0.16, 0.12, 0.1)
    return d, np.clip(col, 0, 1), kind


for _name, _P in QUADS.items():
    SCULPTS[_name] = (lambda sp, g, P=_P: quad(sp, g, P))


# ---------- the rest, sculpted part by part (the reptiles, the serpents, the birds, the crawlers,
# the ape and the beasts of myth) ----------
#
# Each part gets a shape by what it is: the trunk a body, a neck, a leg, a tail or a coil a limb
# tapering from where it hangs to where the next hangs (or to the far side of its box), a head by
# its kind (a reptile's long snout, a bird's beak, a dog's muzzle, a goat's, an ape's brow), a wing
# a membrane (or feathers), a horn, a fang, a sting a tapering point, a scorpion's claw a pincer;
# each joined smoothly to the part it hangs from. The colours are the beast's own, as its voxels
# are painted (gen_fine_beasts.voxel_paint: the outside's, never the flesh inside), with the
# texture of what it is over them: scales in plates, a shell in segments, fur in clumps.

KIT = {}
REMAKES = {}   # (a look put aside and not used: tools/gen_fine_beasts.py makes it only when asked, `name:remake`)
SCALE_KIND, CHITIN_KIND, GLOW_KIND = 10, 11, 12


def _part_info(sp):
    """name -> (R, pos, half, joint (world, or None), scale, parent name, children names)."""
    K = parts_of(sp)
    out = {}
    kids = {}
    for p in sp["parts"]:
        kids.setdefault(p.get("parent"), []).append(p["name"])
    for p in sp["parts"]:
        R, pos, half = K[p["name"]]
        s = float(p["scale"])
        j = None
        if p.get("ca") is not None and p.get("parent"):
            j = pos + R @ (np.array(p["ca"], float) * s)
        out[p["name"]] = (R, pos, half, j, s, p.get("parent"), kids.get(p["name"], []))
    return out


def _limb_ends(info, n):
    """Where a limb starts (its joint) and ends (where its one child hangs, else the far side of
    its box from the joint)."""
    R, pos, half, j, s, par, kids = info[n]
    if j is None:
        ax = int(np.argmax(half))
        e = R[:, ax] * half[ax]
        return pos - e, pos + e
    if len(kids) == 1 and info[kids[0]][3] is not None:
        return j, info[kids[0]][3]
    far = pos + (pos - j)
    return j, far


def _across(half, R, a, b):
    """The box's half size across the line a-b (the mean of the two halves most across it)."""
    u = b - a
    L = np.linalg.norm(u)
    if L < 1e-6:
        return float(np.mean(half))
    u = u / L
    w = [abs(float(R[:, i] @ u)) for i in range(3)]
    order = np.argsort(w)   # the axes least along the line first
    return float(half[order[0]] + half[order[1]]) * 0.5


def _head(g, R, pos, half, kind, P):
    """A head of `kind` in its box (R, pos, half): its forward is its +z."""
    f = R[:, 2]
    up = R[:, 1]
    hx, hy, hz = half
    if kind == "reptile":
        # A low skull and a long flat snout tapering to the nostrils, the jaw under it.
        sk = ell(g, pos - f * 0.35 * hz + up * 0.08 * hy, (0.78 * hx, 0.7 * hy, 0.5 * hz))
        sk = smin(sk, cap(g, pos - f * 0.1 * hz + up * 0.02 * hy, pos + f * 0.92 * hz - up * 0.05 * hy, 0.62 * min(hx, hy), 0.36 * min(hx, hy)), 0.08 * hz)
        for sx in (-1, 1):
            sk = smin(sk, ell(g, pos - f * 0.3 * hz + R[:, 0] * sx * 0.48 * hx + up * 0.36 * hy, (0.22 * hx, 0.2 * hy, 0.22 * hz)), 0.05 * hz)
        return sk
    if kind == "snake":
        sk = ell(g, pos - f * 0.1 * hz, (0.82 * hx, 0.62 * hy, 0.8 * hz))
        return smin(sk, cap(g, pos, pos + f * 0.9 * hz - up * 0.05 * hy, 0.5 * min(hx, hy), 0.3 * min(hx, hy)), 0.06 * hz)
    if kind == "bird":
        # A round skull and a beak, hooked when P says (a griffin's: an eagle's).
        sk = ell(g, pos - f * 0.25 * hz + up * 0.1 * hy, (0.7 * hx, 0.72 * hy, 0.58 * hz))
        if P.get("hooked"):
            sk = smin(sk, cap(g, pos + f * 0.05 * hz, pos + f * 0.82 * hz - up * 0.12 * hy, 0.42 * min(hx, hy), 0.12 * min(hx, hy)), 0.05 * hz)
            sk = smin(sk, cap(g, pos + f * 0.78 * hz - up * 0.1 * hy, pos + f * 0.9 * hz - up * 0.5 * hy, 0.12 * min(hx, hy), 0.04 * min(hx, hy)), 0.02 * hz)
        else:
            sk = smin(sk, cap(g, pos + f * 0.05 * hz, pos + f * 0.95 * hz - up * 0.08 * hy, 0.38 * min(hx, hy), 0.2 * min(hx, hy)), 0.04 * hz)
        return sk
    if kind == "dog":
        sk = ell(g, pos - f * 0.22 * hz + up * 0.14 * hy, (0.62 * hx, 0.6 * hy, 0.52 * hz))
        sk = smin(sk, cap(g, pos + f * 0.05 * hz - up * 0.05 * hy, pos + f * 0.88 * hz - up * 0.18 * hy, 0.38 * hx, 0.24 * hx), 0.06 * hz)
        for sx in (-1, 1):
            e = cap(g, pos - f * 0.3 * hz + R[:, 0] * sx * 0.4 * hx + up * 0.6 * hy, pos - f * 0.4 * hz + R[:, 0] * sx * 0.5 * hx + up * 1.05 * hy, 0.18 * hx, 0.03)
            sk = smin(sk, e, 0.03 * hz)
        return sk
    if kind == "goat":
        sk = ell(g, pos - f * 0.2 * hz + up * 0.12 * hy, (0.58 * hx, 0.6 * hy, 0.55 * hz))
        return smin(sk, cap(g, pos + f * 0.05 * hz, pos + f * 0.85 * hz - up * 0.25 * hy, 0.36 * hx, 0.26 * hx), 0.06 * hz)
    if kind == "ape":
        # A domed skull with a heavy brow, a muzzle under it, the jaw deep.
        sk = ell(g, pos + up * 0.12 * hy - f * 0.12 * hz, (0.72 * hx, 0.78 * hy, 0.7 * hz))
        sk = smin(sk, ell(g, pos + f * 0.45 * hz - up * 0.22 * hy, (0.5 * hx, 0.4 * hy, 0.4 * hz)), 0.08 * hz)
        sk = smin(sk, cap(g, pos + f * 0.55 * hz + up * 0.2 * hy - R[:, 0] * 0.42 * hx, pos + f * 0.55 * hz + up * 0.2 * hy + R[:, 0] * 0.42 * hx, 0.13 * hy), 0.04 * hz)
        return sk
    if kind == "spider":
        return ell(g, pos, (0.86 * hx, 0.8 * hy, 0.86 * hz))
    if kind == "scorpion":
        return ell(g, pos - f * 0.05 * hz, (0.9 * hx, 0.7 * hy, 0.86 * hz))
    if kind == "lion":
        sk = ell(g, pos - f * 0.15 * hz + up * 0.08 * hy, (0.68 * hx, 0.68 * hy, 0.6 * hz))
        return smin(sk, cap(g, pos + f * 0.1 * hz - up * 0.08 * hy, pos + f * 0.8 * hz - up * 0.18 * hy, 0.42 * hx, 0.3 * hx), 0.07 * hz)
    # A plain round head.
    return ell(g, pos, (0.82 * hx, 0.82 * hy, 0.86 * hz))


def _poly2(u, v, pts):
    """A convex polygon's signed distance in the plane (pts counter-clockwise, (u, v)): exact
    inside, a fair bound outside."""
    d = None
    n = len(pts)
    for i in range(n):
        a = np.array(pts[i], float)
        b = np.array(pts[(i + 1) % n], float)
        e = b - a
        L = float(np.hypot(e[0], e[1]))
        if L < 1e-9:
            continue
        nx, ny = e[1] / L, -e[0] / L   # outward for counter-clockwise
        di = (u - a[0]) * nx + (v - a[1]) * ny
        d = di if d is None else np.maximum(d, di)
    return d


def _ccw(pts):
    """The convex hull of 2-D points, counter-clockwise."""
    pts = sorted(set((float(a), float(b)) for a, b in pts))
    if len(pts) < 3:
        return pts
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for q in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], q) <= 0:
            lower.pop()
        lower.append(q)
    for q in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], q) <= 0:
            upper.pop()
        upper.append(q)
    return lower[:-1] + upper[:-1]


def _wing(g, J, s, c, Ls, Hc, thick, style, bone_k=1.0):
    """A wing from its root J outward along s (its span Ls), its chord along c (front +, half
    Hc), the normal across them: a bat's (a dragon's, a manticore's) an arm bone along its front to
    the wrist and fingers fanning from it to the tips, a membrane between them scalloped behind;
    a bird's (`feathers`) as thick as its feathers, their tips in a comb behind."""
    n = np.cross(s, c)
    n = n / max(np.linalg.norm(n), 1e-9)
    rx, ry, rz = g.X - J[0], g.Y - J[1], g.Z - J[2]
    u = rx * s[0] + ry * s[1] + rz * s[2]
    v = rx * c[0] + ry * c[1] + rz * c[2]
    w = rx * n[0] + ry * n[1] + rz * n[2]
    def at(a, b):
        return J + s * a + c * b
    wrist = (0.42 * Ls, 0.62 * Hc)
    tips = [(1.0 * Ls, 0.5 * Hc), (0.94 * Ls, -0.2 * Hc), (0.74 * Ls, -0.8 * Hc), (0.42 * Ls, -1.0 * Hc)]
    root = [(0.0, 0.45 * Hc), (0.0, -0.75 * Hc)]
    hull = _ccw([root[0], wrist] + tips + [root[1]])
    plane = _poly2(u, v, hull)
    if style == "feathers":
        # The feathers' tips in a comb along the back edge.
        comb = 0.04 * Hc * (np.abs(np.sin(u / max(Ls, 1e-6) * math.pi * 9.0)))
        plane = plane + np.where(v < -0.2 * Hc, comb, 0.0)
        mem = np.maximum(plane, np.abs(w) - thick)
    else:
        # Scalloped between the fingers' tips behind.
        for a, b in zip(tips[1:], tips[2:] + [root[1]]):
            mu, mv = (a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5
            gap = math.hypot(a[0] - b[0], a[1] - b[1])
            # (Pushed out from the wing's middle, past the line between the two tips.)
            if style == "arched":
                # Both endpoints lie on the circle. A fixed offset along the
                # span used to cut through a finger, leaving its tip hanging.
                cu, cv = mu + 0.6 * (a[1] - b[1]), mv - 0.6 * (a[0] - b[0])
                radius = math.hypot(0.5, 0.6) * gap
            else:
                cu, cv = mu - 0.15 * Ls, mv - 0.42 * gap
                radius = 0.55 * gap
            plane = np.maximum(plane, radius - np.hypot(u - cu, v - cv))
        mem = np.maximum(plane, np.abs(w) - thick)
    rb = max(thick * 1.6, 0.035 * Hc) * bone_k
    bones = cap(g, at(*root[0]), at(*wrist), rb * 1.5, rb * 1.1)
    for t in tips:
        bones = np.minimum(bones, cap(g, at(*wrist), at(*t), rb, rb * 0.35))
    return smin(mem, bones, rb * 0.6)


def _foot(g, b, r, style):
    """A foot at the bottom b of a leg (its radius there r), forward the beast's +z: a cat's or a
    dog's `paw` (a pad and four toes), a reptile's `claw` (flat, splayed toes), a bird's `talon`
    (three toes forward, one back), an ape's `fist` (on its knuckles). (shape, its nails)."""
    fwd = np.array([0.0, 0.0, 1.0])
    up = np.array([0.0, 1.0, 0.0])
    side = np.array([1.0, 0.0, 0.0])
    nails = None
    if style == "fist":
        return ell(g, b + up * 0.1 * r + fwd * 0.25 * r, (1.3 * r, 0.95 * r, 1.2 * r)), None
    if style == "paw":
        sh = ell(g, b + fwd * 0.5 * r - up * 0.3 * r, (1.15 * r, 0.7 * r, 1.4 * r))
        for sx in (-0.62, -0.21, 0.21, 0.62):
            t = b + fwd * (1.5 - 0.35 * abs(sx)) * r + side * sx * 1.25 * r - up * 0.45 * r
            sh = np.minimum(sh, ell(g, t, (0.36 * r, 0.42 * r, 0.44 * r)))
        return sh, None
    p0 = b + fwd * 0.35 * r - up * 0.55 * r
    if style == "claw":
        sh = ell(g, p0 + up * 0.08 * r, (1.2 * r, 0.5 * r, 1.05 * r))
        dirs = [(a, 1.75) for a in (-0.75, -0.26, 0.26, 0.75)]
    else:   # talon
        sh = ell(g, p0 + up * 0.12 * r, (0.75 * r, 0.55 * r, 0.75 * r))
        dirs = [(a, 2.3) for a in (-0.42, 0.0, 0.42)] + [(math.pi, 1.3)]
    for a, L in dirs:
        dv = fwd * math.cos(a) + side * math.sin(a)
        tip = p0 + dv * L * r - up * 0.12 * r
        sh = np.minimum(sh, cap(g, p0, tip, 0.33 * r, 0.2 * r))
        nl = cap(g, tip - dv * 0.1 * r, tip + dv * 0.55 * r - up * 0.22 * r, 0.2 * r, 0.04 * r)
        nails = nl if nails is None else np.minimum(nails, nl)
    return np.minimum(sh, nails), nails


def kit(sp, g, P, vc, vk):
    info = _part_info(sp)
    names = [p["name"] for p in sp["parts"]]
    d = None
    nails = None
    rad = {}
    roles = P.get("roles", {})
    heads = P.get("heads", {})
    for n in names:
        R, pos, half, j, s, par, kids = info[n]
        role = roles.get(n)
        if role is None:
            low = n.lower()
            if n == "beastBody":
                role = "body"
            elif n in heads:
                role = "head"
            elif low.startswith("wing"):
                role = "wing"
            elif low.startswith(("horn", "goathorn", "fang", "stinger", "tongue")):
                role = "point"
            elif low.startswith("claw"):
                role = "pincer"
            elif low in ("abdomen",):
                role = "blob"
            elif low in ("spines",):
                role = "spines"
            elif low in ("tailfin", "crest", "ruff", "plume", "collar", "tuft"):
                role = "blob"
            else:
                role = "limb"
        if role == "body":
            k = P.get("body", (0.94, 0.88, 0.96))
            sh = ell(g, pos, (half[0] * k[0], half[1] * k[1], half[2] * k[2]))
            r_here = float(min(half))
        elif role == "blob":
            k = list(P.get("blob", {}).get(n, (0.92, 0.92, 0.92)))
            th = int(np.argmin(half))
            if float(half[th]) < 0.45 * float(np.sort(half)[1]):
                k[th] *= 0.6   # (a fin, a crest, a ruff: thin, not a ball)
            sh = ell(g, pos, (half[0] * k[0], half[1] * k[1], half[2] * k[2]))
            if n.lower() == "crest":
                # A crown of spikes fanning up and back from the head.
                up = R[:, 1]
                fw = R[:, 2]
                base = pos - up * 0.6 * float(half[1])
                sh = ell(g, base, (half[0] * 0.5, half[1] * 0.45, half[2] * 0.7))
                for a in np.linspace(-0.9, 0.9, 5):
                    tip = base + up * float(half[1]) * 1.5 * math.cos(a * 0.8) - fw * float(half[2]) * 1.1 * math.sin(a)
                    sh = np.minimum(sh, cap(g, base + up * 0.1 * float(half[1]), tip, half[0] * 0.55, 0.01))
            if n.lower() in ("ruff", "plume", "tuft"):
                sh = sh - 0.25 * min(half) * (vnoise(np.abs(g.X), g.Y, g.Z, 0.35 * min(half), 7) - 0.4)
            r_here = float(min(half))
        elif role == "head":
            sh = _head(g, R, pos, half, heads[n], P)
            r_here = float(min(half))
        elif role == "wing":
            style = P.get("wings", "membrane")
            th = int(np.argmin(half))
            if style == "fold" or j is None:
                # Folded on the flank (an ostrich's): a plume of feathers, drooping behind.
                k = [0.9, 0.9, 0.9]
                k[th] = 0.6
                sh = ell(g, pos, tuple(half[i] * k[i] for i in range(3)))
                sh = sh - 0.3 * float(half[th]) * (vnoise(np.abs(g.X), g.Y, g.Z, 0.5 * float(half[th]), 19) - 0.4)
            else:
                # Spread: its span from the root out along the box's longest side, its chord along
                # the box's other side (front: the beast's front).
                spn = int(np.argmax(half))
                chd = 3 - spn - th
                sv = pos - j
                sv = sv - R[:, chd] * float(sv @ R[:, chd])
                sv = sv / max(np.linalg.norm(sv), 1e-9)
                cv = R[:, chd] if float(R[:, chd][2]) >= 0 else -R[:, chd]
                Ls = float(np.linalg.norm(pos - j)) + float(half[spn])
                thick = max(g.cell * 0.55, float(half[th]) * (0.35 if style == "membrane" else 0.8))
                sh = _wing(g, j, sv, cv, Ls, float(half[chd]), thick, style)
            r_here = float(half[th])
        elif role == "point":
            a, b = _limb_ends(info, n)
            r0 = _across(half, R, a, b) * 0.85
            sh = cap(g, a, b, r0, max(0.006, r0 * 0.12))
            r_here = r0
        elif role == "pincer":
            # The palm and two fingers forward of it, the outer one the thumb.
            a, b = _limb_ends(info, n)
            u = b - a
            L = float(np.linalg.norm(u))
            u = u / max(L, 1e-6)
            r0 = _across(half, R, a, b)
            palm = ell(g, a + u * 0.38 * L, (r0 * 0.95, r0 * 0.75, 0.42 * L)) if abs(u[2]) > 0.5 else cap(g, a, a + u * 0.6 * L, r0 * 0.9, r0 * 0.8)
            side = np.cross(u, np.array([0.0, 1.0, 0.0]))
            side = side / max(np.linalg.norm(side), 1e-6)
            f1 = cap(g, a + u * 0.6 * L + side * 0.3 * r0, b + side * 0.12 * r0, r0 * 0.42, r0 * 0.08)
            f2 = cap(g, a + u * 0.6 * L - side * 0.35 * r0, b - side * 0.3 * r0 - u * 0.08 * L, r0 * 0.36, r0 * 0.08)
            sh = smin(palm, np.minimum(f1, f2), 0.03)
            r_here = r0
        elif role == "spines":
            # A row of spines along the back, each a cone standing up.
            a, b = _limb_ends(info, n)
            sh = None
            up = R[:, 1]
            hgt = float(half[1]) * 1.6
            for t in np.linspace(0.06, 0.94, int(P.get("spines", 7))):
                c0 = a + (b - a) * t - up * 0.4 * hgt
                c1 = c0 + up * hgt * (0.7 + 0.3 * math.sin(t * math.pi))
                cone = cap(g, c0, c1, float(half[0]) * 1.1, 0.008)
                sh = cone if sh is None else np.minimum(sh, cone)
            r_here = float(half[0])
        else:
            a, b = _limb_ends(info, n)
            low = n.lower()
            leg = low.startswith("leg")
            r0 = _across(half, R, a, b) * P.get("limb_k", 0.95 if leg else 0.88)
            taper = 0.72
            if low.startswith("neck"):
                taper = 0.86
            elif low in ("tailtip", "tail3") or (low.startswith("tail") and not kids):
                taper = 0.22
            elif low.startswith(("tail", "coil")):
                taper = 0.8
            elif low.endswith("lo"):
                taper = P.get("foot_taper", 0.7)
            sh = cap(g, a, b, r0, r0 * taper)
            hk = float(P.get("haunch", 1.0))
            if leg and not low.endswith("lo") and par == "beastBody" and hk > 0:
                # The thigh's (the shoulder's) muscle, from the joint up into the body over it.
                bp, bh = info["beastBody"][1], info["beastBody"][2]
                top_y = bp[1] - 0.1 * bh[1]
                if top_y > a[1] + 0.5 * r0:
                    top = np.array([a[0] * 0.8, top_y, a[2]])
                    sh = smin(sh, cap(g, a - np.array([0.0, 0.45 * r0, 0.0]), top, r0 * 1.12 * hk, r0 * 1.4 * hk), 0.45 * r0)
            if leg and low.endswith("lo") and not kids:
                fs = P.get("feet", "none")
                if isinstance(fs, dict):
                    fs = fs.get(n[3:4], "none")   # (legFLLo: its front's or its back's)
                if fs != "none":
                    ft, nl = _foot(g, b, r0 * taper, fs)
                    sh = smin(sh, ft, 0.3 * r0 * taper)
                    if nl is not None:
                        nails = nl if nails is None else np.minimum(nails, nl)
            r_here = r0
        rad[n] = r_here
        if d is None:
            d = sh
        else:
            k = 0.06 if role in ("point", "pincer", "spines") else max(0.03, 0.45 * min(r_here, rad.get(par, r_here)))
            d = smin(d, sh, k)
    if P.get("yoke") and "legFL" in info and "legFR" in info:
        # An ape's shoulders over its arms: a yoke between them and its back's hump from them down
        # to the body.
        jl, jr = info["legFL"][3], info["legFR"][3]
        r = rad["legFL"] * float(P["yoke"])
        mid = (jl + jr) * 0.5
        bp, bh = info["beastBody"][1], info["beastBody"][2]
        yk = cap(g, jl + np.array([0.0, 0.25 * r, -0.2 * r]), jr + np.array([0.0, 0.25 * r, -0.2 * r]), r * 1.05)
        yk = smin(yk, cap(g, mid + np.array([0.0, 0.15 * r, -0.5 * r]), bp + np.array([0.0, 0.35 * bh[1], -0.25 * bh[2]]), r * 1.45, r * 1.25), 0.4 * r)
        # Its chest as broad as from arm to arm.
        yk = smin(yk, ell(g, np.array([0.0, mid[1] - 1.9 * r, mid[2] - 0.8 * r]), (abs(float(jl[0])) * 0.82, r * 2.3, r * 2.0)), 0.5 * r)
        d = smin(d, yk, 0.45 * r)
    # Colours: the beast's own, with the texture of what it is.
    col = np.array(vc, copy=True)
    kind = np.array(vk, copy=True)
    if nails is not None:
        m = nails < 0.5 * g.cell
        col[m] = np.array([0.62, 0.57, 0.48], np.float32)
        kind[m] = 6
    tex = P.get("tex", "scales")
    ax = np.abs(g.X)
    if tex == "scales":
        cs = P.get("scale_size", 0.05)
        pl = hash3(np.floor(ax / cs), np.floor(g.Y / cs), np.floor(g.Z / cs), 3)
        seam = (np.abs((ax / cs) % 1.0 - 0.5) > 0.42) | (np.abs((g.Z / cs) % 1.0 - 0.5) > 0.42)
        k = (0.9 + 0.2 * pl) * np.where(seam, 0.85, 1.0)
        col = col * k[..., None]
    elif tex == "chitin":
        seg = np.abs((g.Z / P.get("seg", 0.12)) % 1.0 - 0.5) > 0.44
        col = col * np.where(seg, 0.7, 1.0)[..., None]
    else:
        clump = vnoise(ax, g.Y, g.Z, 0.04, 1)
        fine = hash3(np.floor(ax / g.cell), np.floor(g.Y / g.cell), np.floor(g.Z / g.cell), 2)
        col = col * (0.88 + 0.16 * clump + 0.06 * fine)[..., None]
    return d, np.clip(col, 0, 1), kind


def _kit(name, **P):
    KIT[name] = (lambda sp, g, vc, vk, P=P: kit(sp, g, P, vc, vk))


# _kit("griffin", heads={"beastHead": "bird"}, hooked=True, tex="fur", wings="feathers", feet={"F": "talon", "B": "paw"})
# _kit("spider", heads={"beastHead": "spider"}, tex="chitin", seg=0.1, limb_k=0.8, foot_taper=0.45, haunch=0)
# _kit("scorpion", heads={"beastHead": "scorpion"}, tex="chitin", seg=0.12, body=(0.94, 0.8, 0.96), limb_k=0.8, foot_taper=0.5, haunch=0)


# ---------- the beasts of myth sculpted whole: the dragon and the hydra; and the great ape ----------
#
# (The user: the kit's dragon, hydra and gorilla did not look good enough, and the monsters should
# be bigger and more menacing.) Each over its own parts as the cats and the bears are: the trunk in
# its masses, the legs in their muscles down to clawed feet, a neck in a curve, a head in its bones
# and jaws with a row of teeth, heavy brows over eyes that glow, horns and spikes.

INF = 1e9


class _Sub:
    """The cells of a grid round a box (lo..hi, metres), a grid of their own (ell, cap and the rest
    take it as they take the whole): a head, a foot, a horn drawn where it is, not everywhere."""
    def __init__(self, g, lo, hi):
        n = np.array(g.shape)
        a = np.clip(np.floor((np.asarray(lo, float) - g.lo) / g.cell).astype(int), 0, n)
        b = np.clip(np.ceil((np.asarray(hi, float) - g.lo) / g.cell).astype(int) + 1, 0, n)
        self.sl = tuple(slice(int(a[i]), int(b[i])) for i in range(3))
        self.X, self.Y, self.Z = g.X[self.sl], g.Y[self.sl], g.Z[self.sl]
        self.cell = g.cell
        self.lo = g.lo + a * g.cell
        self.shape = self.X.shape


def _around(g, pts, pad):
    pts = np.array(pts, float)
    return _Sub(g, pts.min(0) - pad, pts.max(0) + pad)


def ell_o(g, c, R, r):
    """An ellipsoid turned as R is (its radii along R's columns)."""
    dx, dy, dz = g.X - c[0], g.Y - c[1], g.Z - c[2]
    x = (dx * R[0, 0] + dy * R[1, 0] + dz * R[2, 0]) / r[0]
    y = (dx * R[0, 1] + dy * R[1, 1] + dz * R[2, 1]) / r[1]
    z = (dx * R[0, 2] + dy * R[1, 2] + dz * R[2, 2]) / r[2]
    return (np.sqrt(x * x + y * y + z * z) - 1.0) * min(r)


class _Shape:
    """A beast's distance on the grid built up piece by piece, and its features (where its teeth,
    eyes, horns, claws... are: each the distance to the nearest of its kind)."""
    def __init__(self, g):
        self.g = g
        self.d = np.full(g.shape, INF)
        self.feat = {}

    def add(self, sh, k=0.0, sub=None):
        sl = sub.sl if sub is not None else (slice(None),) * 3
        self.d[sl] = smin(self.d[sl], sh, k) if k > 0 else np.minimum(self.d[sl], sh)

    def cut(self, sh, k=0.0, sub=None):
        sl = sub.sl if sub is not None else (slice(None),) * 3
        self.d[sl] = smax(self.d[sl], -sh, k) if k > 0 else np.maximum(self.d[sl], -sh)

    def mark(self, key, sh, sub=None):
        f = self.feat.get(key)
        if f is None:
            f = self.feat[key] = np.full(self.g.shape, INF, np.float32)
        sl = sub.sl if sub is not None else (slice(None),) * 3
        f[sl] = np.minimum(f[sl], sh)

    def on(self, key, thr):
        f = self.feat.get(key)
        if f is None:
            return np.zeros(self.g.shape, bool)
        return (f < thr) & (self.d < 0)


def _chain(g, pts, radii):
    """Capsules through points, the radius running from one to the next."""
    out = None
    for i in range(len(pts) - 1):
        c = cap(g, pts[i], pts[i + 1], radii[i], radii[i + 1])
        out = c if out is None else np.minimum(out, c)
    return out


def _peg(S, g, sub, a, b, r0, r1, flesh=None, key="tooth"):
    """A tooth of whole cells, from `a` (its root, in the jaw) to `b` (its tip), `r0` thick at the root and `r1` at the tip (metres): the cell the line goes through at every step of
    it, and those within its radius where that is more than a cell, so that however thin it is and whichever way it leans it is a peg of cells, one at least across all along, and no
    gap breaks it. (A capsule thinner than a cell was sampled to a dotted line or to nothing, and what was left of the teeth was spots of white paint on the lips: user, the Cerberus's
    teeth are drawn on, not modelled; the dragon's mouth has white parts round it.) Added to the beast; marked for the paint where it stands out of `flesh` (the distance of the
    head it is rooted in, < 0 inside: the cells of it in the jaw are the jaw's, in its colour), all of it where there is none."""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    cell = g.cell
    n = max(2, int(math.ceil(float(np.linalg.norm(b - a)) / (0.3 * cell))) + 1)
    shape = np.array(sub.shape)
    mask = np.zeros(sub.shape, bool)
    for k in range(n):
        t = k / (n - 1)
        p = a + (b - a) * t
        r = r0 + (r1 - r0) * t
        c = np.floor((p - sub.lo) / cell).astype(int)
        w = int(math.ceil(r / cell)) + 1
        lo = np.maximum(c - w, 0)
        hi = np.minimum(c + w + 1, shape)
        if np.any(lo >= hi):
            continue
        sl = tuple(slice(int(lo[i]), int(hi[i])) for i in range(3))
        d2 = (sub.X[sl] - p[0]) ** 2 + (sub.Y[sl] - p[1]) ** 2 + (sub.Z[sl] - p[2]) ** 2
        mask[sl] |= d2 <= r * r
        if np.all(c >= 0) and np.all(c < shape):
            mask[tuple(c)] = True
    S.add(np.where(mask, -0.5 * cell, 1e3), 0, sub)
    vis = mask if flesh is None else mask & (flesh >= 0.0)
    S.mark(key, np.where(vis, -0.5 * cell, 1e3), sub)
    return mask


def _clawed_foot(S, g, F, fwd, r, toes, claw_k=1.0, spread=0.62):
    """A clawed foot on the ground at F (its sole there), forward `fwd`: a pad, toes splayed from it
    and a hooked claw at the end of each (a dragon's, a hydra's)."""
    fwd = fwd / np.linalg.norm(fwd)
    up = np.array([0.0, 1.0, 0.0])
    side = np.cross(up, fwd)
    pts = [F + up * r * 0.6, F + fwd * r * 3.2, F - fwd * r * 1.5, F + side * r * 2.4, F - side * r * 2.4]
    sub = _around(g, pts, r * 1.6)
    pad = ell(sub, F + up * r * 0.55 + fwd * r * 0.2, (r * 1.15, r * 0.6, r * 1.25))
    S.add(pad, r * 0.3, sub)
    n = len(toes)
    for i, a in enumerate(toes):
        dv = fwd * math.cos(a) + side * math.sin(a)
        L = r * (1.7 if abs(a) < 0.5 else 1.35) if a < 2.0 else r * 0.9
        t0 = F + up * r * 0.45 + dv * r * 0.5
        t1 = F + up * r * 0.32 + dv * (r * 0.5 + L)
        S.add(cap(sub, t0, t1, r * 0.36, r * 0.26), r * 0.15, sub)
        cl = cap(sub, t1 - dv * r * 0.1 + up * r * 0.05, t1 + dv * r * 0.75 * claw_k - up * r * 0.28, r * 0.2, r * 0.03)
        S.add(cl, 0, sub)
        S.mark("claw", cl, sub)


def _wyrm_head(S, g, R, pos, half, P):
    """A dragon's (a hydra's) head in its box, forward its +z: the skull broad behind with the jaw's
    muscles under it, a long snout flat on top narrowing to the nostrils, the jaw hung open under it,
    a row of teeth along each, the fangs longest; heavy brows down over eyes set deep (they glow);
    horns swept back from the crown and spikes back from the cheeks."""
    hx, hy, hz = (float(v) for v in half)
    ax, up, f = R[:, 0], R[:, 1], R[:, 2]

    def L(x, y, z):
        return pos + ax * (x * hx) + up * (y * hy) + f * (z * hz)
    m = min(hx, hy)
    gape = P.get("gape", 0.16)
    # (all eight corners: a turned head's two opposite corners alone left the box short on one side,
    # and the hydra's outer heads were not each other's mirror)
    sub = _around(g, [L(x, y, z) for x in (-1.6, 1.6) for y in (-1.4, 1.9) for z in (-2.4, 1.5)], 0.05)
    # The skull and the cheeks (broader if `skull_w`: a viper's).
    sw = float(P.get("skull_w", 1.0))
    sk = ell_o(sub, L(0, 0.14, -0.42), R, (0.64 * sw * hx, 0.52 * hy, 0.46 * hz))
    for s in (-1, 1):
        sk = smin(sk, ell_o(sub, L(s * 0.42 * sw, -0.06, -0.38), R, (0.36 * sw * hx, 0.42 * hy, 0.38 * hz)), 0.06 * hz)
    # The snout, flat on top, narrowing and dropping a little to the nose.
    for zz, wx, wy in ((-0.1, 0.56, 0.36), (0.26, 0.48, 0.32), (0.58, 0.4, 0.28), (0.84, 0.31, 0.23)):
        sk = smin(sk, ell_o(sub, L(0, 0.1 - 0.12 * (zz + 0.1), zz), R, (wx * hx, wy * hy, 0.27 * hz)), 0.09 * hz)
    # The jaw, from its hinges under the cheeks to the chin, hung open; the throat between.
    chin = L(0, -0.46 - gape, 0.82 if P.get("clean_jaw") else 0.7)
    jaw = None
    for s in (-1, 1):
        j = cap(sub, L(s * 0.44, -0.3, -0.5), chin + ax * (s * 0.08 * hx), 0.21 * m, 0.12 * m)
        jaw = j if jaw is None else smin(jaw, j, 0.08 * m)
    jaw = smin(jaw, ell_o(sub, L(0, -0.42 - 0.4 * gape, -0.05), R, (0.3 * hx, 0.13 * hy, 0.5 * hz)), 0.06 * m)
    if P.get("clean_jaw"):
        # A single broad chin and a raised arch above each eye.
        jaw = smin(jaw, cap(sub, L(0, -0.68, 0), chin, 0.24 * m, 0.195 * m), 0.09 * m)
        sk = smin(sk, cap(sub, L(0, 0.21, -0.14), L(0, 0.07, 0.8),
                          0.43 * m, 0.27 * m), 0.07 * m)
        for side in (-1, 1):
            sk = smin(sk, cap(sub, L(side * 0.62, 0.63, -0.58), L(side * 0.38, 0.38, 0.13),
                              0.214 * m, 0.145 * m), 0.105 * m)
            sk = smin(sk, ell_o(sub, L(side * 0.47, -0.20, -0.44), R,
                                (0.36 * hx, 0.41 * hy, 0.34 * hz)), 0.12 * m)
    sk = smin(sk, jaw, 0.05 * m)
    sk_fl = sk   # (the skull and the jaws: what the teeth stand out of)
    # The mouth inside (dark, wet: a dragon's glowing with its fire), set in between the jaws.
    mouth = ell_o(sub, L(0, -0.3 - 0.5 * gape, 0.12), R, (0.26 * hx, 0.11 * hy, 0.62 * hz))
    if P.get("clean_jaw"):
        # Anchor the glow in the throat, well behind the upper fangs.
        mouth = ell_o(sub, L(0, -0.32, -0.16), R, (0.25 * hx, 0.15 * hy, 0.26 * hz))
    sk = np.minimum(sk, mouth)
    S.mark("mouth", mouth, sub)
    # Teeth: down from the snout's edges, up from the jaw's; the fangs longest. Real ones, pegs of whole cells (_peg), the fangs as long as six cells and the rest three: before they
    # were capsules thinner than a cell, sampled to dots, and the paint round them lay on the lips as white parts (user: the white round the dragon's mouth that is not clear what it is).
    # (`legacy_teeth`: the capsules as they were, for the hydra that is kept as it was.)
    nt = int(P.get("teeth", 7))
    if P.get("clean_jaw"):
        # Root each tooth inside the lip. The large front pair frames
        # the open mouth without crossing into the moving mandible.
        for side in (-1, 1):
            for zz, x, length in ((0.30, 0.295, 0.345), (0.67, 0.235, 0.412)):
                tooth = cap(sub, L(side * x, -0.08, zz), L(side * x, -length, zz - 0.055), 0.143 * m, 0.018 * m)
                S.add(tooth, 0.0, sub)
                S.mark("tooth", np.where(sk_fl >= 0, tooth, INF), sub)
    elif P.get("legacy_teeth"):
        for s in (-1, 1):
            for i in range(nt):
                t = i / (nt - 1)
                zz = -0.18 + 0.96 * t
                fang = i == nt - 2
                lt = (0.18 + (0.14 if fang else 0.0)) * hy
                a0 = L(s * (0.36 - 0.17 * t), -0.12 - 0.06 * t, zz)
                tooth = cap(sub, a0, a0 - up * lt + f * 0.02 * hz, max((0.07 if fang else 0.05) * m, (1.0 if fang else 0.75) * g.cell), 0.006)
                S.add(tooth, 0, sub)
                S.mark("tooth", tooth, sub)
                if i % 2 == 0 or fang:
                    b0 = L(s * (0.33 - 0.22 * t), -0.36 - gape * (0.4 + 0.6 * t), zz - 0.05)
                    tooth = cap(sub, b0, b0 + up * lt * 0.8 + f * 0.02 * hz, max(0.045 * m, 0.7 * g.cell), 0.006)
                    S.add(tooth, 0, sub)
                    S.mark("tooth", tooth, sub)
    else:
        for s in (-1, 1):
            for i in range(nt):
                t = i / (nt - 1)
                zz = -0.18 + 0.96 * t
                fang = i == nt - 2
                lt = max((0.18 + (0.14 if fang else 0.0)) * hy, (6.0 if fang else 3.0) * g.cell)
                a0 = L(s * (0.36 - 0.17 * t), -0.12 - 0.06 * t, zz)
                _peg(S, g, sub, a0 + up * 0.05 * hy, a0 - up * lt + f * 0.03 * hz, max((0.07 if fang else 0.05) * m, 0.95 * g.cell), 0.3 * g.cell, sk_fl)
                if i % 2 == 0 or fang:
                    b0 = L(s * (0.33 - 0.22 * t), -0.36 - gape * (0.4 + 0.6 * t), zz - 0.05)
                    _peg(S, g, sub, b0 - up * 0.05 * hy, b0 + up * (lt * 0.85) + f * 0.03 * hz, max(0.045 * m, 0.8 * g.cell), 0.3 * g.cell, sk_fl)
    if P.get("tongue"):
        # A forked tongue out between the jaws: a peg of whole cells from the floor of the mouth to past the chin, and a prong each way at its end.
        t0 = L(0, -0.3 - 0.4 * gape, -0.1)
        t1 = L(0, -0.36 - 0.5 * gape, 1.05)
        _peg(S, g, sub, t0, t1, max(0.6 * g.cell, 0.03 * m), max(0.5 * g.cell, 0.02 * m), None, key="tongue")
        for s in (-1, 1):
            _peg(S, g, sub, t1, L(s * 0.16, -0.38 - 0.5 * gape, 1.4), max(0.5 * g.cell, 0.02 * m), 0.3 * g.cell, None, key="tongue")
    # Brows: heavy ridges down to the front over the eyes, the eyes set in under them.
    for s in (-1, 1):
        ec = L(s * 0.5, 0.24, -0.12)
        er = 0.15 * m
        sk = smax(sk, -ell_o(sub, ec, R, (er * 1.3, er * 1.0, er * 1.35)), 0.01)
        eye = ell_o(sub, ec - ax * (s * er * 0.25), R, (er, er * 0.8, er * 1.1))
        sk = np.minimum(sk, eye)
        S.mark("eye", eye, sub)
        sk = smin(sk, cap(sub, L(s * 0.58, 0.52, -0.5), L(s * 0.36, 0.42, 0.06), 0.15 * m, 0.1 * m), 0.05 * m)
    detail = bool(P.get("detail", False))
    if detail:
        # A raised lip along each side of the upper jaw (the teeth rooted in it), a rim standing round each nostril, a ridge of the skull between the brows and the nose.
        for s in (-1, 1):
            sk = smin(sk, cap(sub, L(s * 0.4, -0.1, -0.3), L(s * 0.22, -0.15, 0.8), 0.07 * m, 0.045 * m), 0.03 * m)
            sk = smin(sk, ell_o(sub, L(s * 0.14, 0.08, 0.95), R, (0.085 * hx, 0.065 * hy, 0.09 * hz)), 0.02 * m)
        sk = smin(sk, cap(sub, L(0, 0.34, -0.2), L(0, 0.2, 0.8), 0.07 * m, 0.045 * m), 0.03 * m)
    # Nostrils at the tip of the snout.
    for s in (-1, 1):
        nst = ell_o(sub, L(s * 0.14, 0.06, 0.95), R, (0.045 * hx, 0.035 * hy, 0.05 * hz))
        sk = smax(sk, -nst, 0.01)
        S.mark("nostril", nst, sub)
    S.add(sk, P.get("join", 0.0), sub)
    if P.get("clean_jaw"):
        return [L(s * 0.5, 0.24, -0.12) for s in (-1, 1)]
    # Horns swept back from the crown, curving up at their tips; spikes back from the cheeks.
    hk = P.get("horn_k", 1.0)
    if hk > 0:
        for s in (-1, 1):
            h0 = L(s * 0.28, 0.42, -0.6)
            h1 = L(s * 0.44, 0.7, -1.1)
            h2 = L(s * 0.52, 1.05, -1.55)
            hn = smin(cap(sub, h0, h1, 0.16 * m * hk, 0.1 * m * hk), cap(sub, h1, h2, 0.1 * m * hk, 0.012), 0.02 * m)
            S.add(hn, 0.03 * m, sub)
            S.mark("horn", hn, sub)
    for s in (-1, 1):
        for y0, z1, y1, k in ((-0.18, -1.05, -0.32, 1.0), (0.06, -1.2, 0.0, 0.85), (0.3, -1.1, 0.4, 0.7)):
            spk = cap(sub, L(s * 0.5, y0, -0.6), L(s * (0.86 + 0.1 * k), y1, z1), 0.13 * m * k, 0.01)
            S.add(spk, 0.02 * m, sub)
            S.mark("spike", spk, sub)
    if detail:
        # Little horns down the snout from between the brows, two along each side of the lower jaw's line, a pair under the chin.
        for z0, k in ((-0.1, 1.0), (0.2, 0.85), (0.5, 0.7)):
            b0 = L(0, 0.1 - 0.12 * (z0 + 0.1) + 0.3, z0)
            _spike(S, g, b0 - up * 0.04 * hy, b0 + up * 0.3 * hy * k - f * 0.12 * hz * k, 0.1 * m * k)
        for s in (-1, 1):
            for t, k in ((0.2, 1.0), (0.5, 0.8)):
                hinge = L(s * 0.44, -0.3, -0.5)
                b0 = hinge + (chin - hinge) * t + ax * (s * 0.16 * m)
                _spike(S, g, b0, b0 + ax * (s * 0.2 * m * k) - up * 0.26 * m * k - f * 0.28 * m * k, 0.09 * m * k)
            b0 = chin + ax * (s * 0.1 * hx) - up * 0.06 * hy
            _spike(S, g, b0, b0 - up * 0.3 * hy - f * 0.1 * hz, 0.07 * m)
    return [L(s * 0.5, 0.24, -0.12) for s in (-1, 1)]


def _wing_full(S, g, J, s, c, Ls, Hc, thick, arched=False):
    """A dragon's wing (_wing's), its bones and its membrane marked; a hooked claw at its wrist and
    at each finger's tip."""
    n = np.cross(s, c)
    n = n / max(np.linalg.norm(n), 1e-9)
    tip_pts = [J, J + s * Ls + c * 0.6 * Hc, J + s * 0.42 * Ls - c * 1.1 * Hc, J - c * Hc]
    sub = _around(g, tip_pts, Hc * 0.4)
    w = _wing(sub, J, s, c, Ls, Hc, thick, "arched" if arched else "membrane", 1.4)
    S.add(w, 0.06, sub)
    # (the membrane: where the wing is thin; the bones where it is not)
    rx, ry, rz = sub.X - J[0], sub.Y - J[1], sub.Z - J[2]
    across = np.abs(rx * n[0] + ry * n[1] + rz * n[2])
    S.mark("membrane", np.where(across < thick * 1.4, w, INF), sub)
    S.mark("wbone", np.where(across >= thick * 1.4, w, INF), sub)
    if arched:
        return
    wrist = J + s * 0.42 * Ls + c * 0.62 * Hc
    cl = cap(sub, wrist, wrist + c * 0.32 * Hc + n * 0.04 * Hc + s * 0.05 * Ls, 0.045 * Hc, 0.006)
    S.add(cl, 0.02, sub)
    S.mark("claw", cl, sub)
    tip = J + s * Ls + c * 0.5 * Hc
    cl = cap(sub, tip, tip + s * 0.08 * Ls + c * 0.08 * Hc, 0.03 * Hc, 0.004)
    S.add(cl, 0.02, sub)
    S.mark("claw", cl, sub)


def _scales(g, col, size, seed=3):
    """Scales over the colours: each a shade of its own, their edges darker."""
    ax = np.abs(g.X)
    cs = size
    pl = hash3(np.floor(ax / cs), np.floor(g.Y / cs + 0.5 * np.floor(g.Z / cs)), np.floor(g.Z / cs), seed)
    seam = (np.abs((ax / cs) % 1.0 - 0.5) > 0.4) | (np.abs((g.Z / cs) % 1.0 - 0.5) > 0.4)
    k = (0.88 + 0.22 * pl) * np.where(seam, 0.8, 1.0)
    return col * k[..., None]


def _spine_row(S, g, pts, ups, backs, hs, thick, key="spine"):
    """A row of blade-like spines standing up from points (each raked back), as thin as `thick`."""
    for p, u, b, h in zip(pts, ups, backs, hs):
        tip = p + u * h + b * h * 0.55
        sub = _around(g, [p - b * h * 0.6, tip, p + b * h * 0.4], h * 0.2 + thick)
        bl = cap(sub, p - u * h * 0.15, tip, h * 0.32, 0.008)
        side = np.cross(u, b)
        side = side / max(np.linalg.norm(side), 1e-9)
        slab = np.abs((sub.X - p[0]) * side[0] + (sub.Y - p[1]) * side[1] + (sub.Z - p[2]) * side[2]) - thick
        bl = smax(bl, slab, thick * 0.5)
        S.add(bl, thick * 0.6, sub)
        S.mark(key, bl, sub)


def _top_line(S, g, z, x=0.0, below=1e9):
    """The height of the beast's back over (x, z): its highest cell there (under `below`)."""
    ix = int(np.clip(round((x - g.lo[0]) / g.cell - 0.5), 0, g.shape[0] - 1))
    iz = int(np.clip(round((z - g.lo[2]) / g.cell - 0.5), 0, g.shape[2] - 1))
    ys = g.lo[1] + (np.arange(g.shape[1]) + 0.5) * g.cell
    col = np.where((S.d[ix, :, iz] < 0) & (ys < below))[0]
    if col.size == 0:
        return None
    return float(g.lo[1] + (col.max() + 0.5) * g.cell)


def _flank_x(S, g, y, z, s=1):
    """Where the beast's side is over (y, z): the x of the last cell of its body going out from the middle on side `s`, None if the middle is empty there."""
    iy = int(np.clip(round((y - g.lo[1]) / g.cell - 0.5), 0, g.shape[1] - 1))
    iz = int(np.clip(round((z - g.lo[2]) / g.cell - 0.5), 0, g.shape[2] - 1))
    nx = g.shape[0]
    i = nx // 2 if s < 0 else nx // 2 - 1
    if S.d[i, iy, iz] >= 0:
        return None
    step = 1 if s > 0 else -1
    i0 = i
    while 0 <= i + step < nx and S.d[i + step, iy, iz] < 0:
        i += step
        if abs(i - i0) > 200:
            break
    return float(g.lo[0] + (i + 0.5) * g.cell)


def _spike(S, g, base, tip, r, key="spike", k=0.02):
    """A horn of the hide: a cone from `base` (radius `r`) to `tip`, marked `key`."""
    base = np.asarray(base, float)
    tip = np.asarray(tip, float)
    sub = _around(g, [base, tip], r * 1.5 + 0.02)
    sp_ = cap(sub, base, tip, r, 0.008)
    S.add(sp_, k, sub)
    S.mark(key, sp_, sub)


def _bands(g, d, where, idx, amp=1.02, pitch=3, wid=2):
    """Ridges across a surface (the belly's plates, the throat's): a band `wid` cells wide in every `pitch` along `idx` (an index of cells along the beast), one cell proud."""
    blk = ((idx % pitch) < wid) & where
    return d - amp * g.cell * blk, blk


def dragon(sp, g, contact=False):
    """Keep the original solid for damage depth and contact. The rendered
    surface has broad connected features that read at combat distance."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    ground = min(float(K[n][1][1] - K[n][2][1]) for n in K if n.startswith("leg") and n.endswith("Lo"))
    S = _Shape(g)
    # The trunk: a deep chest between the shoulders, the belly under it, the waist drawn in, broad
    # haunches; the withers high where the wings and the neck come out.
    S.add(ell(g, (0, cy - 0.1 * H, zc + 0.5 * Lz), (0.82 * W, 0.95 * H, 0.56 * Lz)))
    S.add(ell(g, (0, cy - 0.2 * H, zc - 0.05 * Lz), (0.68 * W, 0.78 * H, 0.62 * Lz)), 0.3)
    S.add(ell(g, (0, cy + 0.04 * H, zc - 0.56 * Lz), (0.7 * W, 0.7 * H, 0.42 * Lz)), 0.3)
    if not contact:
        S.add(ell(g, (0, cy + 0.10 * H, zc + 0.52 * Lz), (0.92 * W, 0.91 * H, 0.57 * Lz)), 0.23)
        for side in (-1, 1):
            shoulder = cap(g, (side * 0.62 * W, cy + 0.53 * H, zc + 0.38 * Lz),
                           (side * 0.69 * W, cy - 0.26 * H, zc + 0.62 * Lz), W * 0.35, W * 0.31)
            S.add(shoulder, 0.21)
    trunk = np.array(S.d, copy=True)
    S.add(ell(g, (0, cy + 0.42 * H, zc + 0.36 * Lz), (0.55 * W, 0.42 * H, 0.45 * Lz)), 0.25)
    for sx in (-1, 1):
        S.add(ell(g, (sx * 0.5 * W, cy + 0.38 * H, zc + 0.52 * Lz), (0.32 * W, 0.42 * H, 0.3 * Lz)), 0.18)
        S.add(ell(g, (sx * 0.56 * W, cy - 0.02 * H, zc - 0.6 * Lz), (0.38 * W, 0.62 * H, 0.36 * Lz)), 0.2)
    # The legs: a lion's in their muscles, the hind ones bent back at the hock, down to clawed feet.
    for fb in ("F", "B"):
        for side in ("L", "R"):
            up_n, lo_n = "leg%s%s" % (fb, side), "leg%s%sLo" % (fb, side)
            if up_n not in info or lo_n not in info:
                continue
            ja = info[up_n][3]
            x, zj = float(ja[0]), float(ja[2])
            sx = 1.0 if x > 0 else -1.0
            r = float(min(K[up_n][2][0], K[up_n][2][2]))   # (the upper leg's half width)
            if fb == "F":
                sh_ = np.array([x * 0.98, cy - 0.1 * H, zj - 0.06])
                el = np.array([x * 1.08, 0.95 + ground, zj - 0.1])
                wr = np.array([x * 1.0, ground + 0.34, zj + 0.12])
                ft = np.array([x * 1.0, ground, zj + 0.3])
                S.add(cap(g, sh_, el, r * 1.0, r * 0.7), 0.22)
                S.add(ell(g, (x * 1.06, el[1] + 0.62 * (sh_[1] - el[1]) - 0.1, zj + 0.02), (r * 0.82, r * 1.4, r * 0.92)), 0.2)
                S.add(cap(g, el, wr, r * 0.7, r * 0.48), 0.15)
                S.add(ell(g, (x * 1.05, el[1] - 0.2, zj - 0.04), (r * 0.66, r * 0.9, r * 0.72)), 0.12)
            else:
                hp_ = np.array([x * 0.96, cy - 0.05 * H, zj + 0.04])
                kn = np.array([x * 1.06, ground + 1.0, zj + 0.32])
                hk = np.array([x * 1.02, ground + 0.45, zj - 0.25])
                ft = np.array([x * 1.0, ground, zj + 0.14])
                S.add(ell(g, (x * 1.0, cy - 0.45 * H, zj + 0.06), (r * 1.08, r * 1.75, r * 1.4)), 0.25)
                S.add(cap(g, hp_, kn, r * 1.0, r * 0.72), 0.2)
                S.add(cap(g, kn, hk, r * 0.72, r * 0.46), 0.12)
                S.add(ell(g, (x * 1.03, kn[1] - 0.16, zj + 0.05), (r * 0.6, r * 0.85, r * 0.7)), 0.1)
                S.add(cap(g, hk, ft + np.array([0, 0.25, 0]), r * 0.46, r * 0.4), 0.1)
                wr = hk
            if contact:
                # (spurs of bone at the joints: the elbow's and the wrist's out and back, the knee's forward and out, the hock's back)
                if fb == "F":
                    _spike(S, g, el + np.array([sx * 0.12, 0.05, -0.08]), el + np.array([sx * 0.2, 0.16, -0.56]), r * 0.46)
                    _spike(S, g, wr + np.array([sx * 0.1, 0.1, 0.0]), wr + np.array([sx * 0.16, 0.2, -0.34]), r * 0.32)
                else:
                    _spike(S, g, kn + np.array([sx * 0.12, 0.06, 0.1]), kn + np.array([sx * 0.2, 0.12, 0.56]), r * 0.46)
                    _spike(S, g, hk + np.array([0.0, 0.05, -0.1]), hk + np.array([sx * 0.08, 0.2, -0.56]), r * 0.38)
            _clawed_foot(S, g, ft, np.array([sx * 0.12, 0.0, 1.0]), r * (0.55 if contact else 0.63), tuple(sx * a for a in (-0.62, -0.2, 0.22, 0.64)) + (math.pi - sx * 0.5,), 1.2)
    # The neck: out of the chest, rising in a curve to the back of the head.
    a, b = _limb_ends(info, "neck")
    Rn = K["neck"][0]
    u = (b - a) / np.linalg.norm(b - a)
    thr = Rn[:, 2]
    ln = float(np.linalg.norm(b - a))
    rn = float(K["neck"][2][0])
    # (arched: its crest bowed up between the withers and the head)
    npts = [a - u * 0.35, a + u * 0.33 * ln - thr * 0.12, a + u * 0.68 * ln - thr * 0.14, b + u * 0.02]
    nrad = [rn * 1.45, rn * 1.15, rn * 0.95, rn * 0.8]
    if not contact:
        nrad = [rn * 1.50, rn * 1.26, rn * 1.03, rn * 0.89]
    neck = _chain(g, npts, nrad)
    S.add(neck, 0.3)
    # The head.
    Rh, hp, hh = K["beastHead"]
    S.feat["_eyes"] = _wyrm_head(S, g, Rh, hp, hh, {"gape": 0.42 if contact else 0.55, "teeth": 6, "horn_k": 0.0, "join": 0.18, "detail": True, "clean_jaw": not contact, "skull_w": 1.0 if contact else 1.12})
    # Its horns, along their own parts: thick at the crown, swept back, curving up at their tips.
    for n in ("hornL", "hornR"):
        if n not in info:
            continue
        h0, h1 = _limb_ends(info, n)
        mid = h0 + (h1 - h0) * 0.55 + np.array([0, -0.1, 0])
        tip = h1 + np.array([0, 0.3, -0.12])
        rh = float(min(K[n][2][0], K[n][2][2]))
        sub = _around(g, [h0, tip], rh * 1.5)
        hn = smin(cap(sub, h0 - (h1 - h0) * 0.15, mid, rh * 0.8, rh * 0.5), cap(sub, mid, tip, rh * 0.5, 0.012), 0.03)
        if not contact:
            hn = smin(cap(sub, h0 - (h1 - h0) * 0.16, mid, rh, rh * 0.63),
                      cap(sub, mid, tip, rh * 0.63, 0.043), 0.055)
        S.add(hn, 0.06, sub)
        S.mark("horn", hn, sub)
    # The tail: thick from the hips, tapering to a spade.
    ta, tb = _limb_ends(info, "tail")
    fa, fb_ = _limb_ends(info, "tailFin") if "tailFin" in info else (tb, tb)
    tu = (tb - ta) / np.linalg.norm(tb - ta)
    rt = float(K["tail"][2][0])
    tpts = [ta - tu * 0.6, ta + (tb - ta) * 0.3 + np.array([0, 0.06, 0]), ta + (tb - ta) * 0.7 - np.array([0, 0.04, 0]), tb, fb_]
    trad = [rt * 1.3, rt * 0.9, rt * 0.58, rt * 0.3, rt * 0.14]
    S.add(_chain(g, tpts, trad), 0.3)
    if "tailFin" in K:
        Rf, fp, fh = K["tailFin"]
        sub = _around(g, [fp - np.array([fh[0], 0.1, fh[2] * 1.2]), fp + np.array([fh[0], 0.1, fh[2] * 1.2])], 0.05)
        dz = (sub.Z - fp[2]) * 0.95
        spade = (np.abs(sub.X) / (fh[0] * 1.0) + np.abs(dz) / (fh[2] * 1.05) - 1.0) * min(fh[0], fh[2]) * 0.7
        spade = smax(spade, np.abs(sub.Y - fp[1]) - 0.05, 0.02)
        S.add(spade, 0.04, sub)
        S.mark("spine", spade, sub)
    # The wings.
    for n in ("wingL", "wingR"):
        if n not in info:
            continue
        R, pos, half, j, s_, par, kids = info[n]
        th = int(np.argmin(half))
        spn = int(np.argmax(half))
        chd = 3 - spn - th
        sv = pos - j
        sv = sv - R[:, chd] * float(sv @ R[:, chd])
        sv = sv / max(np.linalg.norm(sv), 1e-9)
        cv = R[:, chd] if float(R[:, chd][2]) >= 0 else -R[:, chd]
        Ls = float(np.linalg.norm(pos - j)) + float(half[spn])
        _wing_full(S, g, j, sv, cv, Ls * 1.04, float(half[chd]) * 1.05, max(g.cell * 0.6, float(half[th]) * 0.4), arched=not contact)
    # The spines: blades down the back from the withers, smaller down the tail, and up the neck.
    zs = np.linspace(zc + 0.62 * Lz, zc - 0.9 * Lz, 9)
    pts, ups, backs, hs = [], [], [], []
    for i, z in enumerate(zs):
        y = _top_line(S, g, z, below=cy + H + 0.25)
        if y is None:
            continue
        pts.append(np.array([0.0, y - 0.06, z]))
        ups.append(np.array([0.0, 1.0, 0.0]))
        backs.append(np.array([0.0, 0.0, -1.0]))
        hs.append(0.42 * (1.0 - 0.3 * abs(i - 3) / 6.0))
    if not contact:
        # One overlapping dorsal crest instead of isolated pins.
        for point, height in zip(pts, hs):
            crest = ell(g, point, (0.16, height * 0.84, 0.36))
            S.add(crest, 0.11)
            S.mark("spine", crest)
    else:
        for t in np.linspace(0.08, 0.85, 7):
            p = ta + (tb - ta) * t
            y = _top_line(S, g, float(p[2]))
            if y is None:
                continue
            pts.append(np.array([0.0, y - 0.04, p[2]]))
            ups.append(np.array([0.0, 1.0, 0.0]))
            backs.append(np.array([0.0, 0.0, -1.0]))
            hs.append(0.3 * (1.0 - 0.75 * t))
        back_n = -thr
        for t in np.linspace(0.1, 0.86, 6):
            q = a + u * t * ln - thr * (0.14 * math.sin(t * math.pi))
            r_here = rn * (1.25 - 0.5 * t)
            pts.append(q + back_n * r_here * 0.8)
            ups.append(back_n)
            backs.append(-u)
            hs.append(0.26 * (1.0 - 0.35 * t))
        _spine_row(S, g, pts, ups, backs, hs, 0.045)
        # The horns of the flanks: a row along each side from the shoulder to the haunch, longest at the middle.
        yy = cy + 0.4 * H
        for s_ in (-1, 1):
            for i, z in enumerate(np.linspace(zc + 0.6 * Lz, zc - 0.62 * Lz, 8)):
                xf = _flank_x(S, g, yy, float(z), s_)
                if xf is None:
                    continue
                k = 1.0 - 0.35 * abs(i - 3.5) / 3.5
                _spike(S, g, np.array([xf - s_ * 0.05, yy, float(z)]), np.array([xf + s_ * 0.24 * k, yy + 0.2 * k, float(z) - 0.2 * k]), 0.085 * k)
    # The belly and the throat in plates (ridges across them, one cell proud); everything else in scales, a cell proud, big on the body and the legs, smaller on the head; not the wings, nor
    # what stands out of the hide (the horns, the teeth, the claws), nor the eyes and the mouth.
    cell = g.cell
    belly = (trunk < 0.6 * cell) & (g.Y < cy - 0.3 * H) & (np.abs(g.X) < 0.5 * W)
    rx, ry, rz = g.X - a[0], g.Y - a[1], g.Z - a[2]
    tt = np.clip((rx * u[0] + ry * u[1] + rz * u[2]) / ln, -0.3, 1.05)
    wx, wy, wz = rx - u[0] * tt * ln, ry - u[1] * tt * ln, rz - u[2] * tt * ln
    wn = np.sqrt(wx * wx + wy * wy + wz * wz) + 1e-6
    throat = ((wx * thr[0] + wy * thr[1] + wz * thr[2]) / wn > 0.62) & (tt > -0.1) & (tt < 0.9) & (neck < 0.6 * cell)
    under_tail = (g.Z < zc - 0.9 * Lz) & (g.Y < np.interp(-g.Z, [-float(ta[2]), -float(tb[2])], [float(ta[1]), float(tb[1])]) - 0.12) & (np.abs(g.X) < 0.4)
    bel_geo = belly | throat | under_tail
    excl = np.zeros(g.shape, bool)
    for kf in ("tooth", "spike", "spine", "horn", "claw", "eye", "mouth", "nostril", "membrane", "wbone"):
        fd = S.feat.get(kf)
        if fd is not None:
            excl |= fd < 0.14

    def zone(name, pad):
        Rz_, pz_, hz_ = K[name]
        lx = (g.X - pz_[0]) * Rz_[0, 0] + (g.Y - pz_[1]) * Rz_[1, 0] + (g.Z - pz_[2]) * Rz_[2, 0]
        ly = (g.X - pz_[0]) * Rz_[0, 1] + (g.Y - pz_[1]) * Rz_[1, 1] + (g.Z - pz_[2]) * Rz_[2, 1]
        lz = (g.X - pz_[0]) * Rz_[0, 2] + (g.Y - pz_[1]) * Rz_[1, 2] + (g.Z - pz_[2]) * Rz_[2, 2]
        return (np.abs(lx) < hz_[0] + pad) & (np.abs(ly) < hz_[1] + pad) & (np.abs(lz) < hz_[2] + pad)
    wing_zone = np.zeros(g.shape, bool)
    for n in ("wingL", "wingR"):
        if n in K:
            wing_zone |= zone(n, 0.12)
    head_zone = zone("beastHead", 0.1)
    free = ~excl & ~wing_zone & (g.Y > ground + 0.1)
    d = S.d
    d, blk_h, tone_h = _hide_scales(g, d, free & head_zone & ~bel_geo, flank=(3, 3, 2, 2, 1, True), back=(3, 3, 2, 2, 1, True), end=(3, 3, 2, 2, 1, True), seed=21)
    d, blk_b, tone_b = _hide_scales(g, d, free & ~head_zone & ~bel_geo, flank=(4, 3, 3, 2, 2, True), back=(4, 3, 3, 2, 2, True), end=(4, 3, 3, 2, 2, True), seed=31)
    idx_z = np.floor((g.Z - g.lo[2]) / cell).astype(np.int64)
    idx_t = np.floor(tt * ln / cell).astype(np.int64) + 4000
    d, blk_p = _bands(g, d, bel_geo & ~excl & ~wing_zone & ~head_zone, np.where(throat, idx_t, idx_z), pitch=4, wid=3)
    if not contact:
        # Keep shallow relief instead of a voxel of noise at every scale.
        d = S.d + 0.18 * (d - S.d)
    S.d = d
    occ = d < 0
    thr_c = 0.4 * cell
    blk = blk_h | blk_b
    tone = np.where(head_zone, tone_h, tone_b)
    # Colours: a deep red in scales, darker over the back, brighter down the flanks and mottled, each scale a tone of its own with its grooves dark; the belly and the throat in plates of pale
    # gold; the membranes dark; horns, claws, spines and teeth.
    red = np.array([0.62, 0.08, 0.05])
    dark = np.array([0.3, 0.03, 0.03])
    gold = np.array([0.88, 0.66, 0.32])
    col = np.zeros(g.shape + (3,))
    col[:] = red
    hi = np.clip((g.Y - (cy + 0.2 * H)) / (0.9 * H), 0, 1)
    col = col * (1 - hi[..., None] * 0.55) + dark * (hi[..., None] * 0.55)
    mott = vnoise(np.abs(g.X), g.Y, g.Z, 0.4, 17)
    col = col * (0.82 + 0.36 * mott[..., None])
    kind = np.full(g.shape, SCALE_KIND, np.uint8)
    scaled = free & ~bel_geo
    col = np.where(scaled[..., None], col * np.where(blk, 0.9 + 0.22 * tone, 0.8)[..., None], col)
    bel = (bel_geo | blk_p) & occ
    col[bel] = gold * np.where(blk_p[bel], 1.0, 0.62)[:, None]
    if "membrane" in S.feat:
        mm = S.on("membrane", thr_c)
        vein = vnoise(np.abs(g.X), g.Y, g.Z, 0.12, 5)
        col[mm] = np.array([0.46, 0.08, 0.09]) * (0.8 + 0.4 * vein[mm])[:, None]
        kind[mm] = 2
    wb = S.on("wbone", thr_c)
    col[wb] = np.array([0.56, 0.26, 0.16])
    kind[wb] = BONE
    sp_k = S.on("spine", thr_c)
    col[sp_k] = np.array([0.22, 0.03, 0.03])
    sk_k = S.on("spike", thr_c)
    # (the horns of the hide, ivory at their roots to dark at their tips: the claws' colour at the end of each)
    col[sk_k] = np.array([0.34, 0.1, 0.07])
    kind[sk_k] = BONE
    hk = S.on("horn", thr_c)
    if hk.any() and "hornL" in info:
        # (ivory at the crown, darkening to black at the tips)
        h0, h1 = _limb_ends(info, "hornL")
        hu = (h1 - h0) / np.linalg.norm(h1 - h0)
        t_h = np.clip(((np.abs(g.X) - abs(h0[0])) * abs(hu[0]) + (g.Y - h0[1]) * hu[1] + (g.Z - h0[2]) * hu[2]) / float(np.linalg.norm(h1 - h0)), 0, 1)
        ivory, black = np.array([0.84, 0.78, 0.64]), np.array([0.1, 0.08, 0.07])
        tk = t_h[hk][:, None] ** 1.5
        col[hk] = ivory * (1 - tk) + black * tk
        kind[hk] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.06, 0.05, 0.05])
    kind[ck] = BONE
    th_k = S.on("tooth", thr_c)
    col[th_k] = np.array([0.86, 0.82, 0.68])
    kind[th_k] = BONE
    mo = S.on("mouth", thr_c) & ~th_k
    col[mo] = np.array([1.0, 0.42, 0.08])
    kind[mo] = GLOW_KIND
    ns = (S.feat.get("nostril", np.full(g.shape, INF)) < thr_c * 1.5) & occ & ~th_k
    col[ns] = np.array([0.16, 0.03, 0.03])
    kind[ns] = NOSE
    ey = S.on("eye", thr_c)
    col[ey] = np.array([1.0, 0.78, 0.12])
    kind[ey] = GLOW_KIND
    _slits(S, g, ey, Rh, hh, col)
    return d, np.clip(col, 0, 1), kind


def _slits(S, g, ey, R, half, col):
    """A slit of a pupil down the middle of each glowing eye (seen from the side)."""
    f = R[:, 2]
    up = R[:, 1]
    for c in S.feat.get("_eyes", []):
        dz = (g.X - c[0]) * f[0] + (g.Y - c[1]) * f[1] + (g.Z - c[2]) * f[2]
        slit = ey & (np.abs(dz) < 0.32 * g.cell + 0.012) & (np.abs((g.X - c[0]) * up[0] + (g.Y - c[1]) * up[1] + (g.Z - c[2]) * up[2]) < float(min(half[0], half[1])) * 0.11)
        col[slit] = np.array([0.08, 0.02, 0.0])


SCULPTS["dragon"] = dragon


def _throat_mask(g, a, b, thr, neck_d, rn):
    """The throat's side of a neck from a to b (`thr` the way it faces)."""
    u = b - a
    ln = float(np.linalg.norm(u))
    u = u / ln
    rx, ry, rz = g.X - a[0], g.Y - a[1], g.Z - a[2]
    tt = np.clip((rx * u[0] + ry * u[1] + rz * u[2]) / ln, -0.3, 1.05)
    wx, wy, wz = rx - u[0] * tt * ln, ry - u[1] * tt * ln, rz - u[2] * tt * ln
    wn = np.sqrt(wx * wx + wy * wy + wz * wz) + 1e-6
    return ((wx * thr[0] + wy * thr[1] + wz * thr[2]) / wn > 0.74) & (tt > -0.1) & (tt < 0.92) & (neck_d < 0.6 * g.cell)


def _neck_index(g, a, b):
    """A cell's place along a neck from `a` to `b`, in cells (for the rings across it)."""
    u = b - a
    ln = float(np.linalg.norm(u))
    u = u / ln
    tt = np.clip(((g.X - a[0]) * u[0] + (g.Y - a[1]) * u[1] + (g.Z - a[2]) * u[2]) / ln, -0.3, 1.05)
    return np.floor(tt * ln / g.cell).astype(np.int64) + 4000


def _belly_plates(g, col, mask, gold, dark_k=0.72, step=0.12):
    """Plates across the belly (and the throat): pale gold, the seams between them darker."""
    plates = np.abs(((g.Z + 0.6 * g.Y) / step) % 1.0 - 0.5) > 0.42
    col[mask] = gold * np.where(plates[mask], dark_k, 1.0)[:, None]


def hydra(sp, g, finish=None):
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    ground = min(float(K[n][1][1] - K[n][2][1]) for n in K if n.startswith("leg") and n.endswith("Lo"))
    S = _Shape(g)
    # The trunk: low and heavy, broadest at the shoulders where the necks come out of it, the hips
    # narrower, the belly slung low.
    S.add(ell(g, (0, cy - 0.08 * H, zc - 0.05 * Lz), (0.84 * W, 0.86 * H, 0.92 * Lz)))
    S.add(ell(g, (0, cy + 0.05 * H, zc + 0.48 * Lz), (0.92 * W, 0.84 * H, 0.52 * Lz)), 0.25)
    S.add(ell(g, (0, cy + 0.02 * H, zc - 0.62 * Lz), (0.72 * W, 0.78 * H, 0.44 * Lz)), 0.25)
    trunk = np.array(S.d, copy=True)
    # The legs: a crocodile's, sprawled out from the sides to clawed feet.
    for fb in ("F", "B"):
        for side in ("L", "R"):
            up_n, lo_n = "leg%s%s" % (fb, side), "leg%s%sLo" % (fb, side)
            if up_n not in info or lo_n not in info:
                continue
            ja = info[up_n][3]
            x, zj = float(ja[0]), float(ja[2])
            sx = 1.0 if x > 0 else -1.0
            r = float(min(K[up_n][2][0], K[up_n][2][2])) * 0.9
            sh_ = np.array([x * 0.85, cy - 0.15 * H, zj])
            # (Sprawled no further out than the legs' own boxes: a blade through an elbow drawn
            # out past them met nothing.)
            el = np.array([x * 1.2, ground + 0.48, zj + 0.04])
            wr = np.array([x * 1.14, ground + 0.2, zj + 0.12])
            ft = np.array([x * 1.14, ground, zj + 0.16])
            big = 1.15 if fb == "B" else 1.0
            S.add(ell(g, (x * 1.0, cy - 0.3 * H, zj), (r * 1.3 * big, r * 1.2 * big, r * 1.35 * big)), 0.16)
            S.add(cap(g, sh_, el, r * 1.0 * big, r * 0.78), 0.14)
            S.add(cap(g, el, wr, r * 0.78, r * 0.6), 0.1)
            _clawed_foot(S, g, ft, np.array([sx * 0.25, 0.0, 1.0]), r * 0.5, tuple(sx * a for a in (-0.75, -0.28, 0.2, 0.66)) + (math.pi - sx * 0.6,), 1.15)
    if finish:
        finish.chest(S, g, body)
    # The necks: thick at their roots in the shoulders, arched, up to the heads.
    necks = []
    for nk in sorted(n for n in K if n.startswith("neck")):
        a, b = _limb_ends(info, nk)
        Rn = K[nk][0]
        u = (b - a) / np.linalg.norm(b - a)
        thr = Rn[:, 2]
        ln = float(np.linalg.norm(b - a))
        rn = float(K[nk][2][0])
        npts = [a - u * 0.3, a + u * 0.33 * ln - thr * 0.08, a + u * 0.68 * ln - thr * 0.1, b + u * 0.02]
        # (No thicker than the neck's own box over its length, broad only at the root in the
        # shoulders: drawn wider, a blade went through the drawing of a neck and met nothing, and
        # its heads could not be cut off, user.)
        nrad = [rn * 1.45, rn * 1.0, rn * 0.92, rn * 0.9]
        nd = _chain(g, npts, nrad)
        if finish:
            nd = finish.neck(g, nd, Rn, a, b, K[nk][2][1]/g.cell)
        S.add(nd, 0.2)
        necks.append((nk, a, b, u, thr, ln, rn, nd))
    # The heads, each at the end of its neck.
    eyes = []
    for nk, a, b, u, thr, ln, rn, nd in necks:
        hd = info[nk][6][0] if info[nk][6] else None
        if hd is None:
            continue
        Rh, hp, hh = K[hd]
        if finish:
            finish.head(S, g, Rh, hp, hd)
            continue
        for e in _wyrm_head(S, g, Rh, hp, hh, {"gape": 0.36, "teeth": 5, "horn_k": 0.75, "join": 0.08}):
            eyes.append((e, Rh, hh))
    # The tail: thick from the hips, tapering to a point.
    ta, tb = _limb_ends(info, "tail")
    tu = (tb - ta) / np.linalg.norm(tb - ta)
    rt = float(K["tail"][2][0])
    tpts = [ta - tu * 0.5, ta + (tb - ta) * 0.35 + np.array([0, 0.03, 0]), ta + (tb - ta) * 0.75 - np.array([0, 0.05, 0]), tb - tu * 0.04 - np.array([0, 0.06, 0])]
    trad = [rt * 1.05, rt * 0.8, rt * 0.5, rt * 0.08]
    S.add(_chain(g, tpts, trad), 0.25)
    # Spines: a ridge of them down the back to the tail's end, and down the back of each neck.
    pts, ups, backs, hs = [], [], [], []
    zs = np.linspace(zc + 0.55 * Lz, float(tb[2]) + 0.2, 14)
    for i, z in enumerate(zs):
        y = _top_line(S, g, z, below=cy + H + 0.2)
        if y is None:
            continue
        t = i / (len(zs) - 1)
        pts.append(np.array([0.0, y - 0.04, z]))
        ups.append(np.array([0.0, 1.0, 0.0]))
        backs.append(np.array([0.0, 0.0, -1.0]))
        hs.append(0.2 * (1.0 - 0.6 * t) * (0.7 if i == 0 else 1.0))
    for nk, a, b, u, thr, ln, rn, nd in necks:
        if finish:
            continue  # the new neck has a continuous mantle instead of loose dorsal needles
        for t in np.linspace(0.22, 0.86, 5):
            q = a + u * t * ln - thr * (0.1 * math.sin(t * math.pi))
            r_here = rn * (1.6 - 0.65 * t)
            pts.append(q - thr * r_here * 0.85)
            ups.append(-thr)
            backs.append(-u)
            hs.append(0.09 * (1.0 - 0.3 * t))
    _spine_row(S, g, pts, ups, backs, hs, 0.035)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    # Colours: a deep green in scales, darker over the back with dark bands across it; the belly and
    # the throats pale in plates; bone, horn, claws, teeth; the eyes glowing.
    green = np.array([0.14, 0.33, 0.17])
    dark = np.array([0.05, 0.14, 0.07])
    gold = np.array([0.82, 0.76, 0.46])
    col = np.zeros(g.shape + (3,))
    col[:] = green
    hi = np.clip((g.Y - (cy + 0.1 * H)) / (1.0 * H), 0, 1)
    col = col * (1 - hi[..., None] * 0.6) + dark * (hi[..., None] * 0.6)
    bands = (np.sin(g.Z * 7.0 + vnoise(np.abs(g.X), g.Y, g.Z, 0.25, 9) * 3.0) > 0.55) & (g.Y > cy) & (trunk < 0.3)
    col[bands] = col[bands] * 0.55
    col = _scales(g, col, 0.07, 5)
    kind = np.full(g.shape, SCALE_KIND, np.uint8)
    belly = (trunk < 0.6 * g.cell) & (g.Y < cy - 0.25 * H) & (np.abs(g.X) < 0.55 * W)
    under_tail = (g.Z < zc - 0.8 * Lz) & (g.Y < float(ta[1]) - 0.18) & occ & (np.abs(g.X) < 0.3)
    bel = belly | under_tail
    for nk, a, b, u, thr, ln, rn, nd in necks:
        bel |= _throat_mask(g, a, b, thr, nd, rn)
    bel &= occ
    _belly_plates(g, col, bel, gold, 0.75, 0.1)
    sp_k = S.on("spine", thr_c)
    col[sp_k] = np.array([0.07, 0.12, 0.06])
    sk_k = S.on("spike", thr_c)
    col[sk_k] = np.array([0.1, 0.14, 0.08])
    hk = S.on("horn", thr_c)
    col[hk] = np.array([0.5, 0.47, 0.36])
    kind[hk] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.06, 0.05, 0.05])
    kind[ck] = BONE
    th_k = S.on("tooth", thr_c)
    col[th_k] = np.array([0.93, 0.9, 0.8])
    kind[th_k] = BONE
    mo = S.on("mouth", thr_c) & ~th_k
    col[mo] = np.array([0.42, 0.05, 0.06])
    kind[mo] = MOIST
    ns = (S.feat.get("nostril", np.full(g.shape, INF)) < thr_c * 1.5) & occ & ~th_k
    col[ns] = np.array([0.03, 0.06, 0.03])
    kind[ns] = NOSE
    ey = S.on("eye", thr_c)
    col[ey] = np.array([1.0, 0.86, 0.15])
    kind[ey] = GLOW_KIND
    for e, Rh, hh in eyes:
        S.feat["_eyes"] = [e]
        _slits(S, g, ey, Rh, hh, col)
    return d, np.clip(col, 0, 1), kind


SCULPTS["hydra"] = hydra


def hydra_remake(sp, g):
    """(Put aside at the owner's word, 'bring back the old hydra and do not use the new one': it is not what data/fine_beasts/hydra.json is made of, and tools/gen_fine_beasts.py makes it only when asked, as
    `hydra:remake`.) A swamp hydra, remade: a low heavy body in the crocodile's hide, a dry coat of scales standing a cell proud in staggered rows (_hide_scales), rows of square keeled plates down the
    back and the tail (_croc_plate), the legs sprawled to webbed feet with a spur at every joint, a sail of violet fins down its back and tail and down the back of each of its five necks,
    two rows of little horns up each neck, the throats banded in pale plates; at the ends of the necks the heads of vipers with a crown of horns, a hood of spikes, a brow heavy over a
    glowing slit eye, long fangs and a forked tongue. Deep green above, lime along the flanks, cream under."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    ground = min(float(K[n][1][1] - K[n][2][1]) for n in K if n.startswith("leg") and n.endswith("Lo"))
    cell = g.cell
    S = _Shape(g)
    # The trunk: low and heavy, broadest at the shoulders where the necks come out of it, the hips narrower, the belly slung low.
    S.add(ell(g, (0, cy - 0.08 * H, zc - 0.05 * Lz), (0.84 * W, 0.86 * H, 0.92 * Lz)))
    S.add(ell(g, (0, cy + 0.05 * H, zc + 0.48 * Lz), (0.92 * W, 0.84 * H, 0.52 * Lz)), 0.25)
    S.add(ell(g, (0, cy + 0.02 * H, zc - 0.62 * Lz), (0.72 * W, 0.78 * H, 0.44 * Lz)), 0.25)
    trunk = np.array(S.d, copy=True)
    # The legs: a crocodile's, sprawled out from the sides to clawed feet, a spur of bone at the elbow or the knee and at the heel.
    for fb in ("F", "B"):
        for side in ("L", "R"):
            up_n, lo_n = "leg%s%s" % (fb, side), "leg%s%sLo" % (fb, side)
            if up_n not in info or lo_n not in info:
                continue
            ja = info[up_n][3]
            x, zj = float(ja[0]), float(ja[2])
            sx = 1.0 if x > 0 else -1.0
            r = float(min(K[up_n][2][0], K[up_n][2][2])) * 0.9
            sh_ = np.array([x * 0.85, cy - 0.15 * H, zj])
            # (Sprawled no further out than the legs' own boxes: a blade through an elbow drawn out past them met nothing.)
            el = np.array([x * 1.2, ground + 0.48, zj + 0.04])
            wr = np.array([x * 1.14, ground + 0.2, zj + 0.12])
            ft = np.array([x * 1.14, ground, zj + 0.16])
            big = 1.15 if fb == "B" else 1.0
            S.add(ell(g, (x * 1.0, cy - 0.3 * H, zj), (r * 1.3 * big, r * 1.2 * big, r * 1.35 * big)), 0.16)
            S.add(cap(g, sh_, el, r * 1.0 * big, r * 0.78), 0.14)
            S.add(cap(g, el, wr, r * 0.78, r * 0.6), 0.1)
            _spike(S, g, el + np.array([sx * 0.06, 0.04, 0.0]), el + np.array([sx * 0.16, 0.1, -0.3 if fb == "F" else 0.3]), r * 0.4)
            _spike(S, g, wr + np.array([0.0, 0.03, -0.05]), wr + np.array([sx * 0.04, 0.1, -0.3]), r * 0.3)
            _clawed_foot(S, g, ft, np.array([sx * 0.25, 0.0, 1.0]), r * 0.5, tuple(sx * a for a in (-0.75, -0.28, 0.2, 0.66)) + (math.pi - sx * 0.6,), 1.15)
    # The necks: thick at their roots in the shoulders, arched, up to the heads.
    necks = []
    for nk in sorted(n for n in K if n.startswith("neck")):
        a, b = _limb_ends(info, nk)
        Rn = K[nk][0]
        u = (b - a) / np.linalg.norm(b - a)
        thr = Rn[:, 2]
        ln = float(np.linalg.norm(b - a))
        rn = float(K[nk][2][0])
        npts = [a - u * 0.3, a + u * 0.33 * ln - thr * 0.08, a + u * 0.68 * ln - thr * 0.1, b + u * 0.02]
        # (No thicker than the neck's own box over its length, broad only at the root in the shoulders: drawn wider, a blade went through the drawing of a neck and met nothing, and its
        # heads could not be cut off, user.)
        nrad = [rn * 1.45, rn * 1.0, rn * 0.92, rn * 0.9]
        nd = _chain(g, npts, nrad)
        S.add(nd, 0.2)
        necks.append((nk, a, b, u, thr, ln, rn, nd))
    # The heads, each at the end of its neck.
    eyes = []
    heads = []
    for nk, a, b, u, thr, ln, rn, nd in necks:
        hd = info[nk][6][0] if info[nk][6] else None
        if hd is None:
            continue
        Rh, hp, hh = K[hd]
        heads.append(hd)
        for e in _wyrm_head(S, g, Rh, hp, hh, {"gape": 0.36, "teeth": 5, "horn_k": 0.8, "join": 0.08, "detail": True, "skull_w": 1.2, "tongue": True}):
            eyes.append((e, Rh, hh))
    # The tail: thick from the hips, tapering to a point.
    ta, tb = _limb_ends(info, "tail")
    tu = (tb - ta) / np.linalg.norm(tb - ta)
    rt = float(K["tail"][2][0])
    tpts = [ta - tu * 0.5, ta + (tb - ta) * 0.35 + np.array([0, 0.03, 0]), ta + (tb - ta) * 0.75 - np.array([0, 0.05, 0]), tb - tu * 0.04 - np.array([0, 0.06, 0])]
    trad = [rt * 1.05, rt * 0.8, rt * 0.5, rt * 0.08]
    S.add(_chain(g, tpts, trad), 0.25)
    # The scales, a cell proud and as the crocodile's (blocks in rows each shifted a chance of its own; big on the body, small on the necks, the legs and the heads), and the bands of plates under the belly and along each throat.
    belly = (trunk < 0.6 * cell) & (g.Y < cy - 0.25 * H) & (np.abs(g.X) < 0.55 * W)
    under_tail = (g.Z < zc - 0.8 * Lz) & (g.Y < float(ta[1]) - 0.18) & (np.abs(g.X) < 0.3)
    throats = np.zeros(g.shape, bool)
    idx_n = np.zeros(g.shape, np.int64)
    for nk, a, b, u, thr, ln, rn, nd in necks:
        thm = _throat_mask(g, a, b, thr, nd, rn)
        throats |= thm
        idx_n = np.where(thm, _neck_index(g, a, b), idx_n)
    bel_geo = belly | under_tail | throats
    excl = np.zeros(g.shape, bool)
    for kf in ("tooth", "spike", "horn", "claw", "eye", "mouth", "nostril", "tongue"):
        fd = S.feat.get(kf)
        if fd is not None:
            excl |= fd < 0.1

    def zone(name, pad):
        Rz_, pz_, hz_ = K[name]
        lx = (g.X - pz_[0]) * Rz_[0, 0] + (g.Y - pz_[1]) * Rz_[1, 0] + (g.Z - pz_[2]) * Rz_[2, 0]
        ly = (g.X - pz_[0]) * Rz_[0, 1] + (g.Y - pz_[1]) * Rz_[1, 1] + (g.Z - pz_[2]) * Rz_[2, 1]
        lz = (g.X - pz_[0]) * Rz_[0, 2] + (g.Y - pz_[1]) * Rz_[1, 2] + (g.Z - pz_[2]) * Rz_[2, 2]
        return (np.abs(lx) < hz_[0] + pad) & (np.abs(ly) < hz_[1] + pad) & (np.abs(lz) < hz_[2] + pad)
    small = np.zeros(g.shape, bool)
    for hd in heads:
        small |= zone(hd, 0.06)
    for nk, *_r in necks:
        small |= zone(nk, 0.02)
    for n in K:
        if n.startswith("leg"):
            small |= zone(n, 0.02)
    free = ~excl & (g.Y > ground + 0.06)
    d = S.d
    d, blk_s, tone_s = _hide_scales(g, d, free & small & ~bel_geo, flank=(3, 3, 2, 2), back=(3, 3, 2, 2), end=(3, 3, 2, 2), seed=51)
    d, blk_b, tone_b = _hide_scales(g, d, free & ~small & ~bel_geo, flank=(4, 3, 3, 2), back=(4, 4, 3, 3), end=(4, 3, 3, 2), seed=61)
    idx_z = np.floor((g.Z - g.lo[2]) / cell).astype(np.int64)
    d, blk_p = _bands(g, d, bel_geo & ~excl, np.where(throats, idx_n, idx_z), pitch=4, wid=3)
    S.d = d
    # The armour of the back, as the crocodile's: rows of square plates from the shoulders to the tail's end, eight across, a keel to each; a row of them along each side of the back.
    top_at = lambda x, z: _top_line(S, g, z, x)
    for ri, z in enumerate(np.arange(zc + 0.52 * Lz, float(tb[2]) + 0.15, -0.17)):
        for xk, k in ((0.085, 1.0), (0.255, 0.96), (0.425, 0.9), (0.595, 0.8)):
            for s_ in (-1, 1):
                y = top_at(s_ * xk, float(z))
                if y is None:
                    continue
                kk = k * (1.0 if ri % 2 == 0 else 0.94)
                _croc_plate(S, g, np.array([s_ * xk, y - 0.006, float(z)]), 0.05 * kk, 0.024 * kk, 0.058 * kk, 0.036 * kk)
    # The sail: fins standing up down the back to the tail's end, high over the shoulders, and down the back of each neck.
    pts, ups, backs, hs = [], [], [], []
    zs = np.linspace(zc + 0.55 * Lz, float(tb[2]) + 0.2, 16)
    for i, z in enumerate(zs):
        y = _top_line(S, g, z, below=cy + H + 0.2)
        if y is None:
            continue
        t = i / (len(zs) - 1)
        pts.append(np.array([0.0, y - 0.04, z]))
        ups.append(np.array([0.0, 1.0, 0.0]))
        backs.append(np.array([0.0, 0.0, -1.0]))
        hs.append(0.4 * (1.0 - 0.7 * t) * (0.7 if i == 0 else 1.0))
    for nk, a, b, u, thr, ln, rn, nd in necks:
        for t in np.linspace(0.14, 0.88, 8):
            q = a + u * t * ln - thr * (0.1 * math.sin(t * math.pi))
            r_here = rn * (1.6 - 0.65 * t)
            pts.append(q - thr * r_here * 0.85)
            ups.append(-thr)
            backs.append(-u)
            hs.append(0.15 * (1.0 - 0.35 * t))
    _spine_row(S, g, pts, ups, backs, hs, 0.035)
    # Two rows of little horns down the back of each neck, raked toward the shoulders, and a ring of four round it twice along it.
    for nk, a, b, u, thr, ln, rn, nd in necks:
        p2 = np.cross(u, thr)
        p2 = p2 / max(float(np.linalg.norm(p2)), 1e-9)
        nrad = [rn * 1.45, rn * 1.0, rn * 0.92, rn * 0.9]
        for t in np.linspace(0.14, 0.88, 7):
            q = a + u * t * ln - thr * (0.1 * math.sin(t * math.pi))
            r_t = float(np.interp(t, [0.0, 0.33, 0.68, 1.0], nrad))
            for s_ in (-1, 1):
                n_ = -thr * 0.93 + p2 * (s_ * 0.38)
                n_ = n_ / float(np.linalg.norm(n_))
                base = q + n_ * r_t * 0.92
                _spike(S, g, base, base + n_ * 0.12 - u * 0.07, 0.036, key="nspike")
        for t in (0.34, 0.68):
            q = a + u * t * ln - thr * (0.1 * math.sin(t * math.pi))
            r_t = float(np.interp(t, [0.0, 0.33, 0.68, 1.0], nrad))
            for ang in (90.0, 150.0, 210.0, 270.0):
                n_ = thr * math.cos(math.radians(ang)) + p2 * math.sin(math.radians(ang))
                base = q + n_ * r_t * 0.92
                _spike(S, g, base, base + n_ * 0.1 - u * 0.05, 0.03, key="nspike")
    occ = S.d < 0
    d = S.d
    thr_c = 0.4 * cell
    blk = blk_s | blk_b
    tone = np.where(small, tone_s, tone_b)
    # Colours: deep green over the back, banded across it, lime down the flanks and mottled, each scale a tone of its own, its grooves dark; cream plates under the belly and the throats;
    # violet fins; bone, horn, claws, teeth; the eyes glowing, the mouths dark red.
    green = np.array([0.25, 0.47, 0.23])
    dark = np.array([0.17, 0.36, 0.17])
    lime = np.array([0.36, 0.52, 0.2])
    cream = np.array([0.88, 0.82, 0.52])
    col = np.zeros(g.shape + (3,))
    col[:] = green
    side = np.clip((cy + 0.1 * H - g.Y) / (1.0 * H), 0, 1)
    col = col * (1 - 0.55 * side[..., None]) + lime * (0.55 * side[..., None])
    # (darker over the trunk's back only: the necks and the heads stand high above it and are their own colours)
    on_trunk = (trunk < 2.0 * cell) | (g.Z < zc - 0.3 * Lz)
    hi = np.clip((g.Y - (cy + 0.1 * H)) / (1.0 * H), 0, 1) * on_trunk
    col = col * (1 - hi[..., None] * 0.4) + dark * (hi[..., None] * 0.4)
    bands = (np.sin(g.Z * 7.0 + vnoise(np.abs(g.X), g.Y, g.Z, 0.25, 9) * 3.0) > 0.55) & (g.Y > cy) & on_trunk
    col[bands] = col[bands] * 0.8
    # The necks: a brighter green, a ring of darker across them every few cells; the heads brighter still with a darker mask over the eyes and the crown.
    neck_green = np.array([0.2, 0.44, 0.2])
    head_green = np.array([0.3, 0.52, 0.2])
    ring_idx = np.zeros(g.shape, np.int64)
    in_neck = np.zeros(g.shape, bool)
    for nk, a, b, u, thr, ln, rn, nd in necks:
        zn = zone(nk, 0.02)
        in_neck |= zn
        ring_idx = np.where(zn, _neck_index(g, a, b), ring_idx)
    in_head = np.zeros(g.shape, bool)
    for hd in heads:
        in_head |= zone(hd, 0.06)
    nk_w = (in_neck & ~on_trunk)[..., None]
    col = np.where(nk_w, neck_green * np.where(((ring_idx // 4) % 2 == 0), 1.0, 0.72)[..., None] * (1 - 0.3 * np.clip((g.Y - cy) / 3.0, 0, 1))[..., None] , col)
    mask_noise = vnoise(np.abs(g.X), g.Y, g.Z, 0.12, 29)
    col = np.where(in_head[..., None], head_green * (0.7 + 0.5 * mask_noise)[..., None], col)
    mott = vnoise(np.abs(g.X), g.Y, g.Z, 0.3, 19)
    col = col * (0.88 + 0.24 * mott[..., None])
    kind = np.full(g.shape, 8, np.uint8)   # (a dry hide, as the crocodile's)
    scaled = free & ~bel_geo
    col = np.where(scaled[..., None], col * np.where(blk, 0.9 + 0.2 * tone, 0.84)[..., None], col)
    bel = (bel_geo | blk_p) & occ
    col[bel] = cream * np.where(blk_p[bel], 1.0, 0.66)[:, None]
    sc = S.on("scute", thr_c)
    col[sc] = np.array([0.24, 0.27, 0.12]) * (0.85 + 0.3 * mott[sc])[:, None]
    kl = S.on("keel", thr_c)
    col[kl] = np.array([0.66, 0.68, 0.4])
    ns_k = S.on("nspike", thr_c)
    col[ns_k] = np.array([0.5, 0.52, 0.3])
    kind[ns_k] = BONE
    sp_k = S.on("spine", thr_c)
    col[sp_k] = np.array([0.46, 0.12, 0.4])
    kind[sp_k] = 2
    sk_k = S.on("spike", thr_c)
    col[sk_k] = np.array([0.28, 0.3, 0.16])
    kind[sk_k] = BONE
    hk = S.on("horn", thr_c)
    col[hk] = np.array([0.55, 0.5, 0.36])
    kind[hk] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.06, 0.05, 0.05])
    kind[ck] = BONE
    th_k = S.on("tooth", thr_c)
    col[th_k] = np.array([0.86, 0.83, 0.7])
    kind[th_k] = BONE
    mo = S.on("mouth", thr_c) & ~th_k
    col[mo] = np.array([0.42, 0.05, 0.1])
    kind[mo] = MOIST
    tg = S.on("tongue", thr_c)
    col[tg] = np.array([0.78, 0.12, 0.22])
    kind[tg] = MOIST
    ns = (S.feat.get("nostril", np.full(g.shape, INF)) < thr_c * 1.5) & occ & ~th_k
    col[ns] = np.array([0.03, 0.06, 0.03])
    kind[ns] = NOSE
    ey = S.on("eye", thr_c)
    col[ey] = np.array([1.0, 0.9, 0.18])
    kind[ey] = GLOW_KIND
    for e, Rh, hh in eyes:
        S.feat["_eyes"] = [e]
        _slits(S, g, ey, Rh, hh, col)
    return d, np.clip(col, 0, 1), kind


REMAKES["hydra"] = hydra_remake


def gorilla(sp, g):
    """A silverback on its knuckles: the shoulders a mountain over the arms, the head low between
    them under the hump of its neck, the skull peaked by its crest, a shelf of brow over eyes set
    deep, a black face; arms longer and thicker than its legs down to the knuckles it walks on, the
    belly big, short bowed legs; black, the saddle of its back silver."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    _, hp, hh = K["beastHead"]
    h = float(min(hh))
    ground = float(K["legFLLo"][1][1] - K["legFLLo"][2][1])
    S = _Shape(g)
    jL = info["legFL"][3]
    sxw = abs(float(jL[0]))
    top = float(jL[1])
    # The trunk: long and deep, sloping from the shoulders down to the rump over the legs; the belly
    # hanging under it, the chest broad between the arms; the shoulders sloping down from the head
    # (the neck's muscle) to the round of the upper arms; the rump low.
    hipL = info["legBL"][3]
    rump = np.array([0.0, float(hipL[1]) + 0.05, float(hipL[2]) - 0.32])
    withers = np.array([0.0, top - 0.2, float(jL[2]) - 0.2])
    u = (withers - rump) / np.linalg.norm(withers - rump)
    side = np.array([1.0, 0.0, 0.0])
    third = np.cross(side, u)
    Rt = np.stack([side, u, third], 1)
    half_len = float(np.linalg.norm(withers - rump)) * 0.5
    S.add(ell_o(g, (rump + withers) * 0.5, Rt, (0.8 * sxw, half_len + 0.42, 0.62)))
    S.add(ell(g, (0, float(hipL[1]) + 0.18, zc + 0.12), (0.62, 0.56, 0.62)), 0.3)   # the belly
    S.add(ell(g, (0, top - 0.36, float(jL[2]) - 0.12), (0.76 * sxw, 0.44, 0.42)), 0.3)   # the chest
    S.add(ell(g, (0, float(hipL[1]) + 0.02, float(hipL[2]) - 0.38), (0.6, 0.5, 0.44)), 0.25)   # the rump
    for sx in (-1, 1):
        S.add(ell(g, (sx * 1.02 * sxw, top - 0.18, float(jL[2]) - 0.04), (0.42, 0.44, 0.42)), 0.22)   # the round of the shoulder
        S.add(cap(g, (0, float(hp[1]) - 0.2, float(hp[2]) - 0.5), (sx * 0.78 * sxw, top - 0.06, float(jL[2]) - 0.08), 0.34, 0.3), 0.25)   # the neck's muscle down to it
    S.add(ell(g, (0, top - 0.02, float(jL[2]) - 0.42), (0.62 * sxw, 0.34, 0.5)), 0.3)   # the hump behind the head
    trunk = np.array(S.d, copy=True)
    # These surfaces separate when the ape lifts a man overhead. Keep the
    # original union for colour and wound depth, and each rounded muscle
    # separately so even the insides of the arms and the armpits have fur.
    shells = {"beastBody": trunk}

    def muscle(part, shape, blend, sub=None):
        S.add(shape, blend, sub)
        if part not in shells:
            shells[part] = np.full(g.shape, INF, np.float32)
        sl = sub.sl if sub is not None else np.s_[:]
        shells[part][sl] = smin(shells[part][sl], shape, blend)

    # The arms: from the shoulders down past the elbows to the fists, the forearms as thick as the
    # upper arms; the hands knuckled under on the ground.
    for side in ("L", "R"):
        up_n, lo_n = "legF%s" % side, "legF%sLo" % side
        sh_ = info[up_n][3]
        el = info[lo_n][3]
        x = float(sh_[0])
        sx = 1.0 if x > 0 else -1.0
        r = float(K[up_n][2][0]) * 0.86
        sh2 = np.array([x * 0.96, float(sh_[1]) - 0.06, float(sh_[2]) - 0.03])
        el2 = np.array([x * 1.05, float(el[1]), float(el[2]) + 0.05])
        wr = np.array([x * 1.02, ground + 0.3, float(el[2]) + 0.1])
        sh2 = sh2 + np.array([x * 0.1, 0.0, 0.0])
        muscle(up_n, cap(g, sh2, el2, r * 1.0, r * 0.76), 0.2)
        muscle(up_n, ell(g, (x * 1.08, (sh2[1] + el2[1]) * 0.5 + 0.05, el2[2] + 0.02), (r * 0.92, r * 1.35, r * 1.0)), 0.12)
        muscle(lo_n, cap(g, el2, wr, r * 0.86, r * 0.6), 0.12)
        muscle(lo_n, ell(g, (x * 1.06, el2[1] - 0.28, el2[2] - 0.01), (r * 0.95, r * 1.15, r * 0.95)), 0.1)
        fist_c = np.array([x * 1.02, ground + 0.15, wr[2] + 0.1])
        sub = _around(g, [fist_c - 0.35, fist_c + 0.35], 0.05)
        fist = ell(sub, fist_c, (r * 0.78, r * 0.48, r * 0.76))
        for i in range(4):
            kc = np.array([x * 1.02 + (i - 1.5) * r * 0.36, ground + 0.07, fist_c[2] + r * 0.52])
            fist = smin(fist, ell(sub, kc, (r * 0.2, r * 0.2, r * 0.22)), 0.03)
        th = cap(sub, fist_c + np.array([-sx * r * 0.55, 0.04, r * 0.2]), fist_c + np.array([-sx * r * 0.62, -0.06, r * 0.5]), r * 0.17, r * 0.13)
        fist = smin(fist, th, 0.03)
        muscle(lo_n, fist, 0.1, sub)
        S.mark("hand", fist, sub)
    # The legs: short, bowed, folded under the rump; broad flat feet.
    sole_low = np.zeros(g.shape, bool)
    for side in ("L", "R"):
        up_n, lo_n = "legB%s" % side, "legB%sLo" % side
        hip = info[up_n][3]
        kn = info[lo_n][3]
        an = _limb_ends(info, lo_n)[1]
        x = float(hip[0])
        sx = 1.0 if x > 0 else -1.0
        r = float(K[up_n][2][0]) * 0.86
        muscle(up_n, cap(g, hip + np.array([x * 0.1, 0.08, -0.05]), kn + np.array([x * 0.12, 0, 0]), r * 1.0, r * 0.74), 0.22)
        muscle(up_n, ell(g, (hip + kn) * 0.5 + np.array([x * 0.1, 0.04, 0.0]), (r * 0.95, r * 0.8, r * 1.1)), 0.15)
        muscle(lo_n, cap(g, kn + np.array([x * 0.12, 0, 0]), an + np.array([x * 0.06, 0.12, 0.02]), r * 0.72, r * 0.5), 0.15)
        # The foot drawn in the shin's own frame, on the foot of its box (laid on the ground of the world at rest, where this shin lies tilted 58 degrees, it stood off the leg
        # as a leaf behind it when the ape stood up on its legs: the owner, the gorilla is hollow, from below above all).
        Rs, ps, hs = info[lo_n][0], info[lo_n][1], info[lo_n][2]

        def W(a, b, c, Rs=Rs, ps=ps):
            return ps + Rs @ np.array([a, b, c], float)
        foot_c = W(0.0, -hs[1] * 0.74, hs[2] * 0.06)
        sub = _around(g, [W(sa * hs[0] * 1.1, hs[1] * sb, hs[2] * sc) for sa in (-1, 1) for sb in (-1.3, -0.1) for sc in (-1.1, 1.6)], 0.14)
        ft = ell_o(sub, foot_c, Rs, (hs[0] * 0.88, hs[1] * 0.36, hs[2] * 1.0))
        for i in range(4):
            tc = W((i - 1.5) * hs[0] * 0.38, -hs[1] * 0.8, hs[2] * 1.05)
            ft = smin(ft, ell_o(sub, tc, Rs, (hs[0] * 0.18, hs[1] * 0.16, hs[2] * 0.21)), 0.03)
        bt = cap(sub, W(-sx * hs[0] * 0.5, -hs[1] * 0.78, hs[2] * 0.7), W(-sx * hs[0] * 0.66, -hs[1] * 0.8, hs[2] * 1.28), hs[0] * 0.21, hs[0] * 0.17)
        ft = smin(ft, bt, 0.04)
        muscle(lo_n, ft, 0.12, sub)
        S.mark("sole", ft, sub)
        sole_low = sole_low | (((g.X - ps[0]) * Rs[0, 1] + (g.Y - ps[1]) * Rs[1, 1] + (g.Z - ps[2]) * Rs[2, 1]) < -hs[1] * 0.96)
    # The fur: in clumps over all of it (long on the arms and the back), not on the face.
    clump = vnoise(np.abs(g.X), g.Y, g.Z, 0.09, 17)
    hair = 0.022 * (clump - 0.45)
    S.d = S.d - hair
    for field in shells.values():
        field -= hair

    # The head: a silverback's, low between its shoulders. The crown peaked by the crest along the
    # skull; a shelf of brow straight across over small deep-set eyes; the face bare and black under
    # it, the nose broad and flat with flared nostrils, the muzzle thrust forward, the mouth shut in
    # a hard line; the cheeks and the jowls furred; small ears close to the head.
    sub = _around(g, [hp - h * 1.4, hp + h * 1.4], 0.05)

    def P(x, y, z):
        return hp + np.array([x, y, z]) * h
    hd = ell(sub, P(0, 0.04, -0.12), (0.74 * h, 0.7 * h, 0.74 * h))
    hd = smin(hd, ell(sub, P(0, 0.46, -0.22), (0.26 * h, 0.4 * h, 0.6 * h)), 0.18 * h)   # the crest
    for sx in (-1, 1):
        hd = smin(hd, cap(sub, P(sx * 0.5, 0.18, 0.52), P(0, 0.22, 0.64), 0.16 * h, 0.15 * h), 0.06 * h)   # the brow
        hd = smin(hd, ell(sub, P(sx * 0.46, -0.24, 0.28), (0.3 * h, 0.34 * h, 0.32 * h)), 0.08 * h)   # the cheeks
        hd = smin(hd, ell(sub, P(sx * 0.76, 0.0, -0.12), (0.08 * h, 0.14 * h, 0.12 * h)), 0.04 * h)   # the ears
    hd = smin(hd, ell(sub, P(0, -0.16, 0.48), (0.54 * h, 0.48 * h, 0.4 * h)), 0.1 * h)   # the face
    hd = smin(hd, ell(sub, P(0, -0.44, 0.66), (0.46 * h, 0.3 * h, 0.36 * h)), 0.1 * h)   # the muzzle
    hd = smin(hd, ell(sub, P(0, -0.68, 0.6), (0.34 * h, 0.18 * h, 0.3 * h)), 0.08 * h)   # the chin
    hd = smin(hd, cap(sub, P(0, 0.12, 0.78), P(0, -0.04, 0.9), 0.08 * h, 0.1 * h), 0.04 * h)   # the bridge of the nose
    hd = smin(hd, ell(sub, P(0, -0.12, 0.88), (0.3 * h, 0.17 * h, 0.13 * h)), 0.04 * h)   # the nose
    for sx in (-1, 1):
        hd = smax(hd, -ell(sub, P(sx * 0.12, -0.17, 0.99), (0.08 * h, 0.065 * h, 0.08 * h)), 0.01)   # the nostrils
    hd = smax(hd, -ell(sub, P(0, -0.52, 1.0), (0.3 * h, 0.028 * h + 0.3 * g.cell, 0.1 * h)), 0.005)   # the mouth, shut
    # (The eyes to be seen: the ball bigger, the socket shallower, so the brow's shade does not bury it; a lid under it.)
    eyes = []
    for sx in (-1, 1):
        ec = P(sx * 0.25, 0.05, 0.66)
        hd = smax(hd, -ell(sub, ec + np.array([0, 0, 0.05 * h]), (0.14 * h, 0.11 * h, 0.11 * h)), 0.01)
        eye = ell(sub, ec, (0.105 * h, 0.088 * h, 0.09 * h))
        hd = np.minimum(hd, eye)
        S.mark("eye", eye, sub)
        eyes.append(ec)
        hd = smin(hd, cap(sub, P(sx * 0.12, -0.06, 0.74), P(sx * 0.39, -0.04, 0.7), 0.034 * h, 0.03 * h), 0.02 * h)   # the lower lid
    hd = smin(hd, cap(sub, P(-0.27, -0.5, 0.96), P(0.27, -0.5, 0.96), 0.055 * h, 0.055 * h), 0.03 * h)   # the lips
    muscle("beastHead", hd, 0.22 * h, sub)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    # Colours: black-brown fur in clumps, the tips lighter; the saddle of the back silver, the crown
    # a rusty brown; the face, the hands and the soles bare black skin, glossy; the eyes dark brown.
    # (Charcoal, not black: in the arena's light a coat this dark was one black shape with no
    # body in it.)
    fur = np.array([0.2, 0.19, 0.2])
    silver = np.array([0.6, 0.6, 0.62])
    col = np.zeros(g.shape + (3,))
    fine = hash3(np.floor(np.abs(g.X) / g.cell), np.floor(g.Y / g.cell), np.floor(g.Z / g.cell), 8)
    col[:] = fur
    col = col * (0.7 + 0.6 * clump[..., None] + 0.25 * fine[..., None])
    behind = np.clip((float(jL[2]) - 0.45 - g.Z) / 0.4, 0, 1)
    mid_y = rump[1] + (g.Z - rump[2]) * (withers[1] - rump[1]) / (withers[2] - rump[2])
    saddle = np.clip((g.Y - mid_y + 0.1) / 0.45, 0, 1) * behind * (trunk < 0.16) * np.clip((0.8 * sxw - np.abs(g.X)) / 0.35, 0, 1)
    streak = 0.7 + 0.5 * vnoise(np.abs(g.X), g.Y * 0.4, g.Z, 0.05, 23)
    # (Silver in streaks through the black, not one grey sheet over the back.)
    sv = (saddle * np.clip((streak - 0.75) * 2.2, 0.15, 1.0))[..., None] * 0.55
    col = col * (1 - sv) + (silver * streak[..., None]) * sv
    kind = np.full(g.shape, FUR, np.uint8)
    # (grey-black, a shade above the fur: the face, the chest and the hands stand out of the coat as
    # they do on the animal, glossy)
    # (Leather's dull sheen: wet, its face was a mirror of the sky with no feature to be seen.)
    skin = np.array([0.33, 0.31, 0.32])
    face = (np.abs(g.X - hp[0]) < 0.42 * h) & (g.Y < hp[1] + 0.24 * h) & (g.Y > hp[1] - 0.86 * h) & (g.Z > hp[2] + 0.5 * h) & (np.abs(g.X - hp[0]) < 0.42 * h - np.clip(hp[1] - 0.5 * h - g.Y, 0, None) * 0.4)
    pecs = np.minimum(ell(g, (-0.24 * sxw, top - 0.52, float(jL[2]) + 0.18), (0.3 * sxw, 0.17, 0.3)), ell(g, (0.24 * sxw, top - 0.52, float(jL[2]) + 0.18), (0.3 * sxw, 0.17, 0.3)))
    chest = (trunk < 0.6 * g.cell) & (pecs < 0.0) & (g.Z > float(jL[2]) - 0.1)
    bare = (face | chest | S.on("hand", thr_c) & (g.Y < ground + 0.16) | S.on("sole", thr_c) & sole_low) & occ
    col[bare] = skin * (0.9 + 0.2 * fine[bare])[:, None]
    col[chest & occ] = col[chest & occ] * 0.8
    kind[bare] = NOSE
    # (Its face's own lines: the nostrils and the shut mouth dark, the brow's shelf darker than
    # the cheeks under it.)
    # (The face a warm leather grey-brown, lighter than the coat: black on black in the arena's light it was a smudge with no features.)
    fk = face & occ
    col[fk] = np.array([0.46, 0.4, 0.38]) * (0.88 + 0.24 * fine[fk])[:, None]
    my = hp[1] - 0.52 * h
    lips = (np.abs(g.Y - my) < 0.1 * h) & (np.abs(g.X - hp[0]) < 0.3 * h) & (g.Z > hp[2] + 0.72 * h)
    col[lips & fk] = np.array([0.43, 0.3, 0.29]) * (0.9 + 0.2 * fine[lips & fk])[:, None]
    mouth = (np.abs(g.Y - my) < 0.6 * g.cell) & (np.abs(g.X - hp[0]) < 0.3 * h) & (g.Z > hp[2] + 0.7 * h)
    col[mouth & fk] = np.array([0.1, 0.07, 0.07])
    nose = (np.abs(g.Y - (hp[1] - 0.14 * h)) < 0.16 * h) & (np.abs(g.X - hp[0]) < 0.34 * h) & (g.Z > hp[2] + 0.82 * h)
    col[nose & fk] = col[nose & fk] * 1.12
    for sx in (-1, 1):
        nst = ell(g, P(sx * 0.12, -0.17, 0.97), (0.09 * h, 0.075 * h, 0.1 * h)) < 0.0
        col[nst & fk] = np.array([0.06, 0.05, 0.05])
    browk = fk & (g.Y > hp[1] + 0.1 * h)
    col[browk] = col[browk] * 0.75
    ey = S.on("eye", thr_c)
    col[ey] = np.array([0.7, 0.55, 0.32])
    kind[ey] = NOSE
    for ec in eyes:
        front = ey & (g.Z > ec[2] + 0.02 * h)
        r2 = ((g.X - ec[0]) / (0.105 * h)) ** 2 + ((g.Y - ec[1]) / (0.088 * h)) ** 2
        col[front & (r2 < 0.5)] = np.array([0.3, 0.17, 0.07])
        col[front & (r2 < 0.14)] = np.array([0.03, 0.02, 0.02])
        spark = front & (np.abs(g.X - (ec[0] + 0.04 * h * (1 if ec[0] > hp[0] else -1))) < 0.3 * g.cell) & (np.abs(g.Y - (ec[1] + 0.045 * h)) < 0.3 * g.cell)
        col[spark] = np.array([0.95, 0.92, 0.82])
    return d, np.clip(col, 0, 1), kind, {"shells": shells, "stiff": set(shells)}


SCULPTS["gorilla"] = gorilla


# ---------- the crocodile, the basilisk, Cerberus, the chimera and the manticore, sculpted whole ----------
#
# (The user: the kit's manticore, Cerberus, basilisk and chimera looked twisted and not whole, the
# crocodile odd and too small.) Each over its own parts as the dragon is, whole: a body in its
# masses, its head in its bones and jaws, its own hide.

def _croc_block(u, v, pu=4, pv=3, bu=3, bv=2, seed=11, slant=0, shield=False):
    """A scale as a block of whole cells: rows `pv` cells apart, in each a scale `bu` (or one less, by the scale, when `slant` is 0) cells along it and `bv` across, a cell of groove between
    them, every row shifted by a chance of its own so that no two stand over one another (`slant`: by that many cells more than the row before, scale after scale in slanting lines, the
    pattern of a coat of scales). `shield`: each scale a shield, its last row a single cell, a point down into the groove of the row below. `u`, `v`: the cells' indexes along the row and
    across it. Returns (the block's cells, a number 0..1 for each scale)."""
    row = v // pv
    if slant:
        shift = (row * slant) % pu
        wid = bu
    else:
        shift = (hash3(row, 0, 0, seed + 1) * pu).astype(np.int64)
    k = u + shift
    sid = hash3(k // pu, row, 0, seed)
    if not slant:
        wid = np.where(sid > 0.55, bu, bu - 1)
    r = v % pv
    if shield:
        blk = (((k % pu) < wid) & (r < pv - 1)) | (((k % pu) == bu // 2) & (r == pv - 1))
    else:
        blk = ((k % pu) < wid) & (r < bv)
    return blk, sid


def _hide_scales(g, d, where, amp=1.02, flank=(4, 3, 3, 2), back=(4, 4, 3, 3), end=(4, 3, 3, 2), seed=11):
    """The hide's scales standing out of its skin: blocks of whole cells, one cell proud of the grooves between them (so they are drawn, not painted: a cell is all the relief that
    is seen), in rows along a flank and the tail, across a back. `flank`, `back`, `end`: each side's pattern (pitch along, pitch across, scale along, scale across: _croc_block).
    Returns the new distance, the blocks and a tone 0..1 of each scale."""
    cell = g.cell
    gx, gy, gz = np.gradient(d, cell)
    face = np.argmax(np.stack([np.abs(gx), np.abs(gy), np.abs(gz)]), axis=0)
    iz = np.floor((g.Z - g.lo[2]) / cell).astype(np.int64)
    iy = np.floor((g.Y - g.lo[1]) / cell).astype(np.int64)
    ix = np.floor(np.abs(g.X) / cell).astype(np.int64)
    def blocks(u, v, pat, sd):
        return _croc_block(u, v, *pat[:4], seed=sd, slant=(pat[4] if len(pat) > 4 else 0), shield=(pat[5] if len(pat) > 5 else False))
    bf, sf = blocks(iz, iy, flank, seed)
    bt, st = blocks(iz, ix, back, seed + 3)
    be, se = blocks(ix, iy, end, seed + 5)
    blk = np.where(face == 0, bf, np.where(face == 1, bt, be)) & where
    tone = np.where(face == 0, sf, np.where(face == 1, st, se))
    return d - amp * cell * blk, blk, tone


def _croc_plate(S, g, c, hx, hy, hz, keel=0.0, key="scute"):
    """A bony plate of the back (a scute) with its middle on the skin at `c`: a slab of its own with its edges rounded, a keel standing up along it, higher behind. Marks `key` (the plate)
    and "keel"."""
    c = np.asarray(c, float)
    sub = _around(g, [c], max(hx, hz) * 1.8 + hy * 3.0 + keel)
    axes = (np.array([1.0, 0.0, 0.0]), np.array([0.0, 1.0, 0.0]), np.array([0.0, 0.0, 1.0]))
    pl = _rbox(sub, c + np.array([0.0, 0.3 * hy, 0.0]), axes, (hx, hy, hz), 0.5 * hy)
    S.add(pl, 0.0, sub)
    S.mark(key, pl, sub)
    if keel > 0.0:
        kl = cap(sub, c + np.array([0.0, 0.8 * hy, -0.85 * hz]), c + np.array([0.0, 0.8 * hy + keel, 0.6 * hz]), 0.46 * hx, 0.14 * hx)
        S.add(kl, 0.0, sub)
        S.mark("keel", kl, sub)


def _croc_head(S, g, R, pos, half):
    """A crocodile's head in its box, forward its +z: a flat roof of skull, broad and hard-edged behind with the jaw's muscles at its back corners and rough bone over it, the eyes
    in raised ridges of bone on the roof, a long snout in blocks narrowing to the tip with the nose a swollen knob on it, the upper jaw over the lower along a line that rises to the front
    with its teeth, real ones (_peg), the upper ones down outside the lower jaw and the lower ones up outside the snout, the fourth of them the longest; a pale throat. Returns the
    eyes' middles."""
    hx, hy, hz = (float(v) for v in half)
    ax, up, f = R[:, 0], R[:, 1], R[:, 2]
    axes = (ax, up, f)
    cell = g.cell

    def L(x, y, z):
        return pos + ax * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.4, 1.5) for z in (-1.4, 1.2)], 0.05)
    m = min(hx, hy)
    lip_y = lambda zz: -0.34 + 0.1 * (zz + 0.8) / 1.7
    # The skull: a block, its roof flat, its corners broken but not rounded away; the jaw's muscles bulging at its back corners.
    sk = _rbox(sub, L(0, 0.1, -0.55), axes, (0.92 * hx, 0.6 * hy, 0.45 * hz), 0.22 * hy)
    for s in (-1, 1):
        sk = smin(sk, _rbox(sub, L(s * 0.66, -0.18, -0.6), axes, (0.3 * hx, 0.52 * hy, 0.32 * hz), 0.16 * hy), 0.025 * hz)
    # The snout: blocks narrowing to the front, flat on top; the nose's knob at its end.
    for zz, wx, wy, yy in ((-0.16, 0.8, 0.5, 0.05), (0.14, 0.64, 0.46, 0.02), (0.42, 0.52, 0.43, 0.0), (0.7, 0.45, 0.41, 0.0), (0.9, 0.5, 0.4, 0.0)):
        sk = smin(sk, _rbox(sub, L(0, yy, zz), axes, (wx * hx, wy * hy, 0.17 * hz), 0.14 * hy), 0.018 * hz)
    sk = smin(sk, _rbox(sub, L(0, 0.34, 0.86), axes, (0.24 * hx, 0.14 * hy, 0.12 * hz), 0.1 * hy), 0.02 * hz)
    # The lower jaw under it, a little narrower, its chin squared off; the throat under the skull's back.
    for zz, wx in ((-0.5, 0.8), (-0.05, 0.68), (0.4, 0.52), (0.78, 0.44)):
        sk = smin(sk, _rbox(sub, L(0, -0.5, zz), axes, (wx * hx, 0.3 * hy, 0.24 * hz), 0.1 * hy), 0.02 * hz)
    S.mark("throat", _rbox(sub, L(0, -0.55, -0.3), axes, (0.7 * hx, 0.3 * hy, 0.6 * hz), 0.1 * hy), sub)
    # The eyes, as a crocodile's stand (the owner: they do not stand out as a real crocodile's do): the ball up out of the roof on a mound of bone, a dome seen from every side (it was a
    # knob no higher than the ridge it sat in), with a heavy brow over its front and top running back along the skull, and the cheek's row of bosses. They sit on the raised bar of the head's
    # voxels (the top row, over the skull's back), a little to each side.
    eyes = []
    for s in (-1, 1):
        sk = smin(sk, ell_o(sub, L(s * 0.52, 0.78, -0.52), R, (0.3 * hx, 0.19 * hy, 0.22 * hz)), 0.03 * hz)
        ec = L(s * 0.52, 0.95, -0.52)
        er = 0.25 * m
        eye = ell_o(sub, ec, R, (er, er * 1.02, er * 1.08))
        sk = np.minimum(sk, eye)
        S.mark("eye", eye, sub)
        S.feat["_eye_r"] = er
        eyes.append(ec)
        sk = smin(sk, cap(sub, L(s * 0.36, 0.9, -0.2), L(s * 0.56, 1.04, -0.46), 0.05 * hy, 0.06 * hy), 0.012)
        sk = smin(sk, cap(sub, L(s * 0.56, 1.04, -0.46), L(s * 0.72, 0.8, -0.82), 0.06 * hy, 0.045 * hy), 0.012)
        for zz in (-0.9, -0.66, -0.42, -0.18):
            sk = smin(sk, ell_o(sub, L(s * 0.9, -0.05, zz), R, (0.1 * hx, 0.12 * hy, 0.1 * hz)), 0.012)
    # (the bone of the roof: cross ridges and pits)
    for zz in (-0.74, -0.44, -0.14):
        sk = smin(sk, cap(sub, L(-0.55, 0.62, zz), L(0.55, 0.62, zz), 0.05 * hy, 0.05 * hy), 0.012)
    for s in (-1, 1):
        nst = ell_o(sub, L(s * 0.08, 0.5, 0.9), R, (0.05 * hx, 0.1 * hy, 0.045 * hz))
        sk = smax(sk, -nst, 0.01)
        S.mark("nostril", nst, sub)
    # The rough hide of the roof and the cheeks, knobs of it.
    rough = vnoise(np.abs(sub.X), sub.Y, sub.Z, 0.04, 41)
    sk = sk - 0.01 * (rough - 0.5)
    S.add(sk, 0.0, sub)
    S.mark("head", sk, sub)
    # The upper lip, a ridge standing out along the line of the jaws on each side, the teeth rooted in it.
    for s in (-1, 1):
        zs = np.linspace(-0.62, 0.9, 9)
        ws = np.interp(zs, [-0.62, -0.28, 0.08, 0.42, 0.7, 0.9], [0.84, 0.78, 0.62, 0.5, 0.44, 0.48])
        for z0, z1, w0, w1 in zip(zs[:-1], zs[1:], ws[:-1], ws[1:]):
            lip = cap(sub, L(s * w0, lip_y(z0) + 0.1, z0), L(s * w1, lip_y(z1) + 0.1, z1), 0.07 * hy, 0.07 * hy)
            S.add(lip, 0.01, sub)
    # The teeth, real ones (pegs of whole cells, _peg: they were capsules thinner than a cell, sampled to dots, painted white on the lips): the upper ones down outside the lower jaw, the
    # lower ones up outside the snout between them, the fourth from the front the longest.
    for s in (-1, 1):
        for i in range(14):
            zz = -0.56 + 1.5 * i / 13.0
            wx = float(np.interp(zz, [-0.62, -0.28, 0.08, 0.42, 0.7, 0.9], [0.84, 0.78, 0.62, 0.5, 0.44, 0.48]))
            big = i in (3, 10)
            lt = max((0.3 if big else 0.2) * hy, (4.0 if big else 2.4) * cell)
            a0 = L(s * (wx - 0.01), lip_y(zz) + 0.05, zz)
            _peg(S, g, sub, a0 + up * 0.06 * hy, a0 - up * lt + ax * (s * 0.015 * hx), max(0.75 * cell, 0.02 * hy), 0.3 * cell, sk)
            if i % 2 == 1:
                b0 = L(s * (wx - 0.07), lip_y(zz) - 0.12, zz + 0.05)
                _peg(S, g, sub, b0 - up * 0.04 * hy, b0 + up * lt * 0.85 + ax * (s * 0.02 * hx), 0.65 * cell, 0.3 * cell, sk)
    # (the dark seam of the shut mouth, along the line)
    lx = (sub.X - pos[0]) * ax[0] + (sub.Y - pos[1]) * ax[1] + (sub.Z - pos[2]) * ax[2]
    ly = (sub.X - pos[0]) * up[0] + (sub.Y - pos[1]) * up[1] + (sub.Z - pos[2]) * up[2]
    lz = (sub.X - pos[0]) * f[0] + (sub.Y - pos[1]) * f[1] + (sub.Z - pos[2]) * f[2]
    seam = np.abs(ly / hy - lip_y(lz / hz)) * hy - 0.3 * cell
    seam = np.where((np.abs(lx) > 0.12 * hx) & (lz > -0.9 * hz), seam, INF)
    S.mark("mouth", seam, sub)
    return eyes


def _croc_tail(g, cy):
    """The tail on the voxels' own measure (the cross-section of each layer of them): a rounded rectangle wider than it is deep, tapering to its end on the ground, a blunt point there."""
    tz = np.array([-2.72, -2.62, -2.45, -2.28, -2.1, -1.95, -1.8, -1.62, -1.45, -1.25, -1.06, -0.92, -0.78])
    thw = np.array([0.03, 0.05, 0.085, 0.105, 0.138, 0.148, 0.14, 0.135, 0.16, 0.195, 0.215, 0.245, 0.25])
    thh = np.array([0.03, 0.045, 0.055, 0.085, 0.099, 0.099, 0.085, 0.075, 0.099, 0.105, 0.145, 0.15, 0.15])
    sub = _Sub(g, (-0.4, 0.1, -2.9), (0.4, 0.9, -0.7))
    w = np.interp(sub.Z, tz, thw)
    h = np.interp(sub.Z, tz, thh)
    yc = 0.585 + (sub.Z + 1.3359) * 0.05
    n = 2.7
    sdf = (np.abs(sub.X) / w) ** n + (np.abs(sub.Y - yc) / h) ** n
    tail = (sdf ** (1.0 / n) - 1.0) * np.minimum(w, h)
    tail = smax(tail, tz[0] - sub.Z, 0.03)
    return tail, sub, yc


def _croc_leg(S, g, sx, z0, front, ground):
    """A crocodile's leg (the owner: the legs look terrible; invest in drawing them): the thigh a rounded mass that stands out of the flank's lower side, the elbow (a front leg's, pointing back
    and out) or the knee (a hind leg's, forward and out) a knob, the forearm a tapered limb down and in to the wrist, the foot a broad flat pad with its toes splayed forward, each toe a peg of whole
    cells (`_peg`: one cell across at the least, whichever way it goes: the toes of capsules thinner than a cell were dots) and a dark claw to each of the three inner ones, a web of one cell's thickness
    between them; a fringe of horny scales down the back edge of the limb. `sx` the side (+1 the right), `z0` where the limb joins the body, `front` the forelimb. Returns the limb's distance (the
    thigh, the elbow, the forearm, the pad: what is the leg's own colour); the toes are marked "toe", the claws "claw", the web "web", the fringe "fringe"."""
    cell = g.cell
    o = float(sx)
    fz = 1.0
    # (where it joins, bends and ends: the thigh over the voxels of the upper leg and the flank's lower side, the forearm and the foot over the voxels of the lower leg: the thigh is
    # inside the body's own voxels (x up to 0.47 m), the forearm and the foot in the box of the lower leg, x 0.21 to 0.38)
    thigh_c = np.array([o * 0.42, 0.445, z0 + (0.0 if front else -0.01)])
    thigh_r = np.array([0.092, 0.125, 0.135]) * (1.0 if front else 1.1)
    elbow = np.array([o * 0.53, 0.29, z0 + (-0.085 if front else 0.09)])
    wrist = np.array([o * 0.4, 0.17, z0 + (0.1 if front else 0.065)])
    foot_c = np.array([o * 0.4, ground + 0.03, z0 + (0.19 if front else 0.165)])
    sub = _around(g, [thigh_c + thigh_r * 1.1, thigh_c - thigh_r * 1.1, elbow, wrist, foot_c + np.array([o * 0.2, 0.0, 0.28]), foot_c - np.array([o * 0.2, 0.0, 0.1])], 0.08)
    thigh = ell(sub, thigh_c, tuple(thigh_r))
    # the thigh's muscle bulging forward and down, and the arm's top shouldered
    thigh = smin(thigh, ell(sub, thigh_c + np.array([o * 0.02, -0.07, 0.04 * (1.0 if front else -1.0)]), (0.1, 0.1, 0.11)), 0.04)
    arm = smin(thigh, cap(sub, thigh_c + np.array([o * 0.02, -0.04, 0.0]), elbow, 0.082, 0.07), 0.04)
    arm = smin(arm, ell(sub, elbow + np.array([o * 0.012, 0.0, 0.0]), (0.075, 0.07, 0.075)), 0.025)   # the elbow, the knee, standing out
    fore = cap(sub, elbow, wrist, 0.07, 0.05)
    limb = smin(arm, fore, 0.03)
    pad = ell(sub, foot_c, (0.1, 0.036, 0.115))
    limb = smin(limb, pad, 0.03)
    limb = smin(limb, cap(sub, wrist, foot_c + np.array([0.0, 0.02, -0.02]), 0.05, 0.046), 0.03)   # the ankle into the pad
    S.add(limb, 0.04, sub)
    S.mark("leg", limb, sub)
    S.mark("legtop", np.where(sub.Y > 0.33, limb, 1e3), sub)
    # the toes: five on a front foot, four on a hind one, splayed in a fan, the inner ones the longer; the inner three clawed
    angs = (-12.0, 15.0, 42.0, 68.0, 90.0) if front else (-8.0, 22.0, 52.0, 80.0)
    lens = (0.18, 0.19, 0.17, 0.14, 0.1) if front else (0.17, 0.19, 0.17, 0.13)
    toe_tips = []
    for i, (a, L) in enumerate(zip(angs, lens)):
        ar = math.radians(a)
        d_ = np.array([o * math.sin(ar) * 0.85, 0.0, math.cos(ar) * 0.95 + (0.0 if a < 80 else 0.0)])
        d_ = d_ / np.linalg.norm(d_)
        base = foot_c + d_ * 0.07 + np.array([0.0, 0.0, 0.0])
        tip = foot_c + d_ * (0.07 + L)
        base[1] = ground + 0.03
        tip[1] = ground + 0.024
        _peg(S, g, sub, base, tip, 0.046, 0.034, None, key="toe")
        toe_tips.append((tip, d_))
        if i < 3:
            c0 = tip + d_ * 0.005
            c1 = tip + d_ * 0.065 + np.array([0.0, -0.012, 0.0])
            c0[1] = ground + 0.03
            _peg(S, g, sub, c0, c1, 0.03, 0.014, None, key="claw")
    # the web: a single cell's thickness over the ground between the toes, three-fifths of the way out along them
    dx = sub.X - foot_c[0]
    dz = sub.Z - foot_c[2]
    rr = np.sqrt(dx * dx + dz * dz)
    ang = np.degrees(np.arctan2(o * dx, dz))
    web = (rr > 0.03) & (rr < 0.16) & (ang > -20.0) & (ang < 95.0) & (sub.Y < ground + 0.9 * cell) & (sub.Y > ground - 0.2 * cell)
    S.add(np.where(web, -0.5 * cell, 1e3), 0, sub)
    S.mark("web", np.where(web, -0.5 * cell, 1e3), sub)
    # the fringe: horny scales standing from the back edge of the limb (a hind leg's the longer), the elbow's two pointing back
    nfr = 5 if front else 6
    for k in range(nfr):
        t = k / max(1, nfr - 1)
        q = elbow + (thigh_c + np.array([o * 0.0, 0.07, 0.0]) - elbow) * (0.15 + 0.65 * t) * (1.0 if k < 3 else 0.0) + (wrist - elbow) * (t if k >= 3 else 0.0)
        out_dir = np.array([o * 0.55, 0.15, -0.8 if front else 0.8])
        out_dir = out_dir / np.linalg.norm(out_dir)
        _spike(S, g, q + out_dir * 0.03, q + out_dir * (0.085 - 0.015 * t), 0.024, key="fringe")
    return limb


def crocodile(sp, g):
    """A great crocodile, low on its legs: the body a loaf, its flanks upright, its belly flat, its back broad and flat-topped between shoulders that slope away, armoured in rows of square
    plates with a keel to each (a cluster of big ones on the nape, a row of larger along each shoulder), the hide of the flanks, the legs and the tail in scales that stand out, a cell
    proud, in staggered rows; a double crest of upright plates down the tail, one halfway to the end; the head long and flat with real teeth along the shut jaws, the eyes in ridges of
    bone and the nostrils on a knob; the legs thick, the feet broad and webbed with a claw on each inner toe; a long tail, wide and flat, its end on the ground. Olive above, banded and
    blotched darker, tan down the flanks, pale yellow under, the plates brown with pale keels; the hide dry (not wet: the plates only have a sheen)."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    ground = min(float(K[n][1][1] - K[n][2][1]) for n in K if n.startswith("leg") and n.endswith("Lo"))
    cell = g.cell
    S = _Shape(g)
    axes = (np.array([1.0, 0.0, 0.0]), np.array([0.0, 1.0, 0.0]), np.array([0.0, 0.0, 1.0]))
    # The trunk, a loaf: the back broad and flat between shoulders that slope away, the flanks fullest above the legs and drawn in under them to a belly much narrower than the back, its ends
    # rounded a little (the owner: the legs are not seen at all: the legs' voxels stand under the flanks, inside the width of a slab as broad at the belly as at the back, and the thighs
    # and the elbows were drawn inside its shade; now the legs stand out of the lower flanks).
    sec = [(-0.6 * W, cy - H), (0.6 * W, cy - H), (0.71 * W, cy - 0.78 * H), (0.83 * W, cy - 0.45 * H), (0.93 * W, cy - 0.1 * H), (W, cy + 0.4 * H), (0.9 * W, cy + 0.6 * H),
           (0.7 * W, cy + 0.8 * H), (0.5 * W, cy + H), (-0.5 * W, cy + H), (-0.7 * W, cy + 0.8 * H), (-0.9 * W, cy + 0.6 * H), (-W, cy + 0.4 * H), (-0.93 * W, cy - 0.1 * H),
           (-0.83 * W, cy - 0.45 * H), (-0.71 * W, cy - 0.78 * H)]
    trunk = smax(_poly2(g.X, g.Y, sec), np.abs(g.Z - (zc - 0.02 * Lz)) - 0.93 * Lz, 0.3 * H)
    S.add(trunk)
    # The shoulders and the hips, a swell of the flank where the legs go in.
    for sx in (-1, 1):
        S.add(ell(g, (sx * 0.72 * W, cy + 0.15 * H, zc + 0.58 * Lz), (0.18 * W, 0.5 * H, 0.18 * Lz)), 0.05)
        S.add(ell(g, (sx * 0.72 * W, cy + 0.15 * H, zc - 0.6 * Lz), (0.2 * W, 0.55 * H, 0.2 * Lz)), 0.05)
    # The neck, thick and short, into the back of the head.
    Rh, hp, hh = K["beastHead"]
    jh = info["beastHead"][3]
    S.add(_rbox(g, (0, cy + 0.08 * H, zc + 0.86 * Lz), axes, (0.6 * W, 0.7 * H, 0.2 * Lz), 0.3 * H), 0.05)
    S.add(cap(g, (0, cy + 0.08 * H, zc + 0.8 * Lz), jh + Rh[:, 2] * 0.12, 0.54 * H, 0.74 * float(hh[1])), 0.06)
    # The legs (_croc_leg): the thigh a mass out of the flank's lower side, the elbow or the knee out clear of the belly, the forearm down and in, the foot flat and broad with its toes
    # splayed, webbed, clawed; over the voxels of the legs and of the body's lower flank, as they are.
    for fb in ("F", "B"):
        for side in ("L", "R"):
            up_n, lo_n = "leg%s%s" % (fb, side), "leg%s%sLo" % (fb, side)
            if up_n not in info or lo_n not in info:
                continue
            j0, _ = _limb_ends(info, up_n)
            _croc_leg(S, g, 1.0 if j0[0] > 0 else -1.0, float(j0[2]), fb == "F", ground)
    # The tail.
    tail, tsub, _ = _croc_tail(g, cy)
    S.add(tail, 0.06, tsub)
    # The hide's scales over all of it but the head and the feet, a cell proud.
    where = (g.Z < zc + 0.7 * Lz) & (g.Y > ground + 0.07)
    legzone = S.feat["leg"] < 0.01
    S.d, blk, tone = _hide_scales(g, S.d, where & ~legzone)
    # (the legs' scales bigger: blocks of four cells by three in rows, the plates of a limb)
    S.d, blk_l, tone_l = _hide_scales(g, S.d, where & legzone, flank=(5, 4, 4, 3), back=(5, 4, 4, 3), end=(5, 4, 4, 3), seed=71)
    # The armour of the back: rows of square plates from the nape to the tail's root, six across, a keel to each; a cluster of the big ones on the nape; a row of larger along each shoulder;
    # the tail's plates in two rows, and a crest of upright ones.
    top_at = lambda x, z: _top_line(S, g, z, x)
    jz = float(jh[2])
    z_tail = float(_limb_ends(info, "tail")[0][2])
    for ri, z in enumerate(np.arange(zc + 0.78 * Lz, z_tail - 0.1, -0.1)):
        for xk, k in ((0.07, 1.0), (0.19, 0.96), (0.31, 0.86)):
            for s in (-1, 1):
                y = top_at(s * xk, float(z))
                if y is None:
                    continue
                kk = k * (1.0 if ri % 2 == 0 else 0.94)
                _croc_plate(S, g, np.array([s * xk, y - 0.004, float(z)]), 0.034 * kk, 0.016 * kk, 0.04 * kk, 0.024 * kk)
    for zz in (jz - 0.14, jz - 0.27):
        for x in (-0.15, -0.05, 0.05, 0.15):
            y = top_at(x, zz)
            if y is not None:
                _croc_plate(S, g, np.array([x, y - 0.004, zz]), 0.04, 0.02, 0.042, 0.034)
    for z in np.arange(zc + 0.76 * Lz, z_tail - 0.1, -0.12):
        for s in (-1, 1):
            y = top_at(s * 0.42, float(z))
            if y is not None:
                _croc_plate(S, g, np.array([s * 0.42, y - 0.004, float(z)]), 0.03, 0.016, 0.042, 0.03, key="scute")
    # (the tail: two rows of plates from its root, one row from halfway; the crest of upright ones along them)
    tpts, tups, tbacks, ths = [], [], [], []
    tz_all = np.arange(z_tail - 0.04, -2.62, -0.1)
    for ti, z in enumerate(tz_all):
        t = ti / max(1, len(tz_all) - 1)
        wz = float(np.interp(z, [-2.72, -2.45, -2.1, -1.8, -1.45, -1.06, -0.8], [0.03, 0.085, 0.138, 0.14, 0.16, 0.215, 0.25]))
        double = t < 0.5
        for s in ((-1, 1) if double else (0,)):
            x = s * 0.4 * wz
            y = top_at(x, float(z))
            if y is None:
                continue
            kk = 1.0 - 0.45 * t
            _croc_plate(S, g, np.array([x, y - 0.004, float(z)]), 0.03 * kk, 0.014 * kk, 0.038 * kk, 0.03 * kk)
            tpts.append(np.array([x, y - 0.02, float(z)]))
            tups.append(np.array([s * 0.1, 1.0, 0.0]) / np.linalg.norm([s * 0.1, 1.0, 0.0]))
            tbacks.append(np.array([0.0, 0.0, -1.0]))
            ths.append(max(0.045, 0.12 * (1.0 - 0.6 * t)))
    _spine_row(S, g, tpts, tups, tbacks, ths, max(0.7 * cell, 0.022), key="crest")
    # The head last, whole: it takes the hide's scales no further than the neck.
    S.feat["_eyes"] = _croc_head(S, g, Rh, hp, hh)
    # (the head's hide in small scales of its own, not on the teeth, the eyes, the nostrils and the mouth's line)
    near = np.zeros(g.shape, bool)
    for kf in ("tooth", "eye", "nostril", "mouth", "keel", "scute", "crest", "claw"):
        fd = S.feat.get(kf)
        if fd is not None:
            near |= fd < 0.1
    lxh = (g.X - hp[0]) * Rh[0, 0] + (g.Y - hp[1]) * Rh[1, 0] + (g.Z - hp[2]) * Rh[2, 0]
    lyh = (g.X - hp[0]) * Rh[0, 1] + (g.Y - hp[1]) * Rh[1, 1] + (g.Z - hp[2]) * Rh[2, 1]
    lzh = (g.X - hp[0]) * Rh[0, 2] + (g.Y - hp[1]) * Rh[1, 2] + (g.Z - hp[2]) * Rh[2, 2]
    head_zone = (np.abs(lxh) < hh[0] + 0.05) & (np.abs(lyh) < hh[1] + 0.05) & (lzh > -0.6 * hh[2]) & (lzh < hh[2] + 0.05) & (g.Y > cy + 0.15 * H)
    S.d, blk_h, tone_h = _hide_scales(g, S.d, head_zone & ~near, flank=(3, 3, 2, 2), back=(3, 3, 2, 2), end=(3, 3, 2, 2), seed=41)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * cell
    # Colours: olive above, banded and blotched darker across the back and the tail, tan down the flanks and pale yellow under; each scale a tone of its own, the grooves darker; the plates
    # brown with pale keels; the throat pale; the teeth ivory, the claws dark.
    olive = np.array([0.45, 0.47, 0.25])
    dark = np.array([0.22, 0.24, 0.12])
    tan = np.array([0.62, 0.57, 0.36])
    pale = np.array([0.9, 0.84, 0.62])
    brown = np.array([0.4, 0.33, 0.19])
    col = np.zeros(g.shape + (3,))
    col[:] = olive
    wv = vnoise(np.abs(g.X), g.Y, g.Z, 0.2, 7)
    band = (np.sin((g.Z * 3.2 + wv * 1.4) * math.pi) > 0.3) & (g.Z < zc + 0.6 * Lz)
    col[band] = col[band] * 0.5 + dark * 0.5
    blot = vnoise(np.abs(g.X), g.Y, g.Z, 0.08, 31) > 0.6
    col[blot] = col[blot] * 0.72 + dark * 0.28
    side = np.clip((cy + 0.45 * H - g.Y) / (1.4 * H), 0, 1)
    col = col * (1 - 0.3 * side[..., None]) + tan * (0.3 * side[..., None])
    # (the legs a green-olive of their own, darker than the flank's tan so that they stand out of it, banded across at the elbow and the wrist)
    leg = S.on("leg", 0.5 * cell)
    leg_olive = np.array([0.56, 0.53, 0.31])
    lmott = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 57)
    col[leg] = leg_olive * (0.96 + 0.08 * lmott[leg])[:, None]
    # (the armpit and the groin: the leg where it joins the body, in shade, and its inner side darker than its outer; the forearm's front with a lighter band of scutes)
    join = leg & (trunk < 0.03)
    col[join] = col[join] * 0.66
    inner = leg & (np.abs(g.X) < 0.36)
    col[inner] = col[inner] * 0.86
    sc_tone = (0.9 + 0.2 * tone)
    col = np.where((where & ~legzone)[..., None], col * np.where(blk, sc_tone, 0.84)[..., None], col)
    # (the legs' scales: big blocks, one tone each within a narrow range, the grooves a little darker; across the forearm and the foot's pad a band of darker scutes every few cells, as a crocodile's
    # limb is banded, so that it reads as a limb at a glance and not as mottle)
    lband = ((g.Y - ground) / (3.0 * cell)) % 1.0 < 0.34
    col = np.where((where & legzone)[..., None], col * np.where(blk_l, 0.97 + 0.12 * tone_l, 0.8)[..., None] * np.where(lband & (g.Y < 0.33), 0.84, 1.0)[..., None], col)
    col = np.where((head_zone & ~near)[..., None], col * np.where(blk_h, 0.92 + 0.16 * tone_h, 0.8)[..., None], col)
    belly = (g.Y < cy - 0.5 * H) & occ & (np.abs(g.X) < 0.8 * W) & (g.Z < zc + 0.8 * Lz)
    plates = (np.abs((g.Z / 0.06) % 1.0 - 0.5) > 0.4) | (np.abs((np.abs(g.X) / 0.06) % 1.0 - 0.5) > 0.4)
    col[belly] = pale * np.where(plates[belly], 0.82, 1.0)[:, None]
    sc = S.on("scute", thr_c)
    col[sc] = brown * (0.85 + 0.3 * wv[sc])[:, None]
    kl = S.on("keel", thr_c)
    col[kl] = np.array([0.7, 0.62, 0.4])
    cr = S.on("crest", thr_c)
    col[cr] = brown * 0.85
    kind = np.full(g.shape, 8, np.uint8)
    toe_k = S.on("toe", thr_c)
    col[toe_k] = np.array([0.52, 0.49, 0.3]) * (0.85 + 0.3 * lmott[toe_k])[:, None]
    web_k = S.on("web", thr_c)
    col[web_k] = np.array([0.26, 0.28, 0.14])
    fr_k = S.on("fringe", thr_c)
    col[fr_k] = np.array([0.5, 0.45, 0.28])
    kind[fr_k] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.13, 0.1, 0.08])
    kind[ck] = BONE
    thr_k = S.on("throat", thr_c) & occ
    col[thr_k] = pale * 0.95
    th_k = S.on("tooth", thr_c)
    col[th_k] = np.array([0.9, 0.86, 0.72])
    kind[th_k] = BONE
    mo = S.on("mouth", thr_c) & ~th_k
    col[mo] = np.array([0.08, 0.06, 0.04])
    ns = (S.feat.get("nostril", np.full(g.shape, INF)) < thr_c * 1.5) & occ & ~th_k
    col[ns] = np.array([0.05, 0.04, 0.03])
    ey = S.on("eye", thr_c)
    col[ey] = np.array([0.8, 0.68, 0.14])
    kind[ey] = NOSE
    f = Rh[:, 2]
    er = float(S.feat.get("_eye_r", 0.04))
    for c in S.feat.get("_eyes", []):
        # (the pupil: a slit, up and down, on the side of the ball that looks outward: a stripe seen from the side, a mark on the dome's flank from above; one cell wide or two)
        dz = (g.X - c[0]) * f[0] + (g.Y - c[1]) * f[1] + (g.Z - c[2]) * f[2]
        out = (g.X - c[0]) * (1.0 if c[0] > 0 else -1.0)
        side_ball = ey & (out > 0.25 * er)
        if side_ball.any():
            m0 = float(np.abs(dz[side_ball]).min())
            col[side_ball & (np.abs(dz) < m0 + 0.35 * cell)] = np.array([0.04, 0.03, 0.02])
    return d, np.clip(col, 0, 1), kind


SCULPTS["crocodile"] = crocodile


def _catmull(pts, step):
    """Points along a Catmull-Rom curve through `pts`, about `step` apart."""
    P = [np.asarray(p, float) for p in pts]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        n = max(2, int(np.linalg.norm(p2 - p1) / step))
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(P[-2])
    return out


def _tube(S, g, pts, rads, flat=1.0, k=0.0, key=None):
    """A tube along points, its radius running along `rads` (one a point), as wide as `flat` times
    its height (a serpent's, lying on its belly): one piece (its segments not blended into one
    another, which swelled it past its own marks), blended by `k` into what is there."""
    tube = np.full(g.shape, INF)
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        ra, rb = rads[i], rads[i + 1]
        sub = _around(g, [a, b], max(ra, rb) * max(flat, 1.0) + 0.05)
        ab = b - a
        L2 = float(ab @ ab)
        t = np.clip(((sub.X - a[0]) * ab[0] + (sub.Y - a[1]) * ab[1] + (sub.Z - a[2]) * ab[2]) / max(L2, 1e-9), 0, 1)
        cx, cy_, cz = a[0] + ab[0] * t, a[1] + ab[1] * t, a[2] + ab[2] * t
        rr = ra + (rb - ra) * t
        dd = (np.sqrt(((sub.X - cx) / flat) ** 2 + (sub.Y - cy_) ** 2 + ((sub.Z - cz) / flat) ** 2) - rr) * min(flat, 1.0)
        tube[sub.sl] = np.minimum(tube[sub.sl], dd)
    S.add(tube, k)
    if key:
        S.mark(key, tube)


def basilisk(sp, g):
    """The king of serpents: a great snake lying in an S of thick coils, its belly flat on the
    ground in plates; the front of it reared up, a hood spread at the top of the neck; a viper's
    head, broad behind, the brows standing up over glowing eyes, the jaws a little open on two long
    fangs and a forked tongue; on its crown a fan of spines with a red web between them. Dark green
    in scales with black bands, the belly and the throat pale gold."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    S = _Shape(g)
    # The coils: one smooth S through the body and the coils' joints to the tip of the tail, thick
    # in the middle, tapering to the tail; flat underneath.
    path = [np.array([0.0, cy, zc + 0.75 * Lz]), np.array([0.0, cy, zc])]
    for n in ("coil1", "coil2", "tailTip"):
        if n in info:
            a, b = _limb_ends(info, n)
            path.append(np.array([a[0], cy, a[2]]))
            if n == "tailTip":
                path.append(np.array([b[0], cy, b[2]]))
    # (where coil1 starts is the body's back end: one point there)
    clean = [path[0]]
    for p in path[1:]:
        if np.linalg.norm(p - clean[-1]) > 0.2:
            clean.append(p)
    curve = _catmull(clean, 0.12)
    n = len(curve)
    r0 = 0.92 * H
    rads = []
    for i in range(n):
        t = i / (n - 1)
        rads.append(r0 * (1.0 if t < 0.35 else max(0.08, 1.0 - (t - 0.35) / 0.65 * 0.95)))
    # (the belly resting on the ground: each point lowered as it thins)
    curve = [np.array([p[0], (cy - H) + r * 0.95, p[2]]) for p, r in zip(curve, rads)]
    _tube(S, g, curve, rads, flat=1.18, k=0.06)
    coils = np.array(S.d, copy=True)
    # The neck: up out of the front of the coils in a curve, back and then forward under the head.
    jn = info["neck"][3]
    Rh, hp, hh = K["beastHead"]
    jh = info["beastHead"][3]
    npts = [np.array([0.0, cy + 0.1 * H, zc + 0.7 * Lz]), np.array([0.0, jn[1] + 0.25, jn[2] + 0.02]), np.array([0.0, (jn[1] + jh[1]) * 0.5 + 0.1, (jn[2] + jh[2]) * 0.5 - 0.08]), jh + np.array([0.0, 0.05, 0.12])]
    ncurve = _catmull(npts, 0.1)
    rn = float(K["neck"][2][0])
    nrads = [rn * (0.78 - 0.2 * i / (len(ncurve) - 1)) for i in range(len(ncurve))]
    _tube(S, g, ncurve, nrads, flat=1.1, k=0.12, key="neck")
    # The hood: spread to either side over the upper neck, flat, its front the throat's.
    hood_c = ncurve[int(len(ncurve) * 0.62)]
    hood_u = ncurve[-1] - ncurve[int(len(ncurve) * 0.35)]
    hood_u = hood_u / np.linalg.norm(hood_u)
    hood_f = np.array([0.0, -hood_u[2], hood_u[1]])   # (its front, the throat's way)
    if hood_f[2] < 0:
        hood_f = -hood_f
    Rhood = np.stack([np.array([1.0, 0.0, 0.0]), hood_u, hood_f], axis=1)
    sub = _around(g, [hood_c + np.array([s * 0.75, 0.0, 0.0]) + hood_u * u for s in (-1, 1) for u in (-0.7, 0.6)], 0.15)
    hood = ell_o(sub, hood_c - hood_f * rn * 0.1, Rhood, (rn * 1.45, rn * 1.7, rn * 0.32))
    hood = smax(hood, -(ell_o(sub, hood_c - hood_f * rn * 0.7, Rhood, (rn * 0.95, rn * 1.3, rn * 0.45))), 0.05)
    S.add(hood, 0.08, sub)
    S.mark("hood", hood, sub)
    # The head: a viper's, broad behind where the poison is, the snout rounded; heavy brows over
    # the eyes; the jaw dropped a little on two long fangs.
    hx, hy, hz = (float(v) for v in hh)
    ax_, up, f = Rh[:, 0], Rh[:, 1], Rh[:, 2]

    def L(x, y, z):
        return hp + ax_ * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.5, 1.6) for z in (-1.3, 1.3)], 0.05)
    m = min(hx, hy)
    sk = ell_o(sub, L(0, 0.12, -0.42), Rh, (0.9 * hx, 0.62 * hy, 0.5 * hz))
    for s in (-1, 1):
        sk = smin(sk, ell_o(sub, L(s * 0.56, -0.06, -0.52), Rh, (0.46 * hx, 0.54 * hy, 0.44 * hz)), 0.08 * hz)
    for zz, wx, wy, yy in ((0.05, 0.68, 0.46, 0.14), (0.42, 0.54, 0.4, 0.1), (0.75, 0.4, 0.33, 0.06), (0.92, 0.3, 0.27, 0.04)):
        sk = smin(sk, ell_o(sub, L(0, yy, zz), Rh, (wx * hx, wy * hy, 0.24 * hz)), 0.1 * hz)
    # (the lower jaw, hung a little open)
    gape = 0.16
    chin = L(0, -0.5 - gape, 0.78)
    jaw = None
    for s in (-1, 1):
        j = cap(sub, L(s * 0.6, -0.36, -0.6), chin + ax_ * (s * 0.1 * hx), 0.2 * m, 0.13 * m)
        jaw = j if jaw is None else smin(jaw, j, 0.08 * m)
    jaw = smin(jaw, ell_o(sub, L(0, -0.48 - 0.5 * gape, 0.1), Rh, (0.4 * hx, 0.14 * hy, 0.56 * hz)), 0.06 * m)
    sk = smin(sk, jaw, 0.05 * m)
    mouth = ell_o(sub, L(0, -0.3 - 0.45 * gape, 0.22), Rh, (0.42 * hx, 0.1 * hy, 0.6 * hz))
    sk = smax(sk, -mouth, 0.02)
    S.mark("mouth", ell_o(sub, L(0, -0.3 - 0.45 * gape, 0.22), Rh, (0.46 * hx, 0.16 * hy, 0.64 * hz)), sub)
    # Brows standing up over the eyes, like horns laid back; the eyes under them; nostrils.
    eyes = []
    for s in (-1, 1):
        ec = L(s * 0.56, 0.3, 0.12)
        er = 0.15 * m
        sk = smax(sk, -ell_o(sub, ec, Rh, (er * 1.25, er * 1.0, er * 1.3)), 0.01)
        eye = ell_o(sub, ec - ax_ * (s * er * 0.2), Rh, (er, er * 0.85, er * 1.1))
        sk = np.minimum(sk, eye)
        S.mark("eye", eye, sub)
        eyes.append(ec)
        brow = smin(cap(sub, L(s * 0.5, 0.5, 0.36), L(s * 0.62, 0.66, -0.12), 0.12 * m, 0.1 * m), cap(sub, L(s * 0.62, 0.66, -0.12), L(s * 0.7, 0.98, -0.5), 0.1 * m, 0.02), 0.04)
        S.add(brow, 0.03, sub)
        S.mark("brow", brow, sub)
        nst = ell_o(sub, L(s * 0.16, 0.14, 0.98), Rh, (0.05 * hx, 0.05 * hy, 0.05 * hz))
        sk = smax(sk, -nst, 0.01)
    S.add(sk, 0.0, sub)
    S.mark("head", sk, sub)
    S.feat["_eyes"] = eyes
    # The fangs: two long ones down from the front of the upper jaw, curved back a little; small
    # teeth along it.
    for s in (-1, 1):
        a0 = L(s * 0.3, -0.22, 0.6)
        l1 = max(0.32 * hy, 3.0 * g.cell)
        mid = a0 - up * l1 + f * 0.02 * hz
        # (real teeth, pegs of whole cells: _peg)
        _peg(S, g, sub, a0 + up * 0.05 * hy, mid, max(0.9 * g.cell, 0.06 * m), max(0.55 * g.cell, 0.035 * m), sk)
        _peg(S, g, sub, mid, mid - up * max(0.18 * hy, 2.5 * g.cell) - f * 0.05 * hz, max(0.55 * g.cell, 0.035 * m), 0.3 * g.cell, sk)
        for i in range(4):
            zz = 0.36 - 0.22 * i
            t0 = L(s * (0.42 + 0.06 * i), -0.25, zz)
            _peg(S, g, sub, t0 + up * 0.04 * hy, t0 - up * max(0.13 * hy, 2.0 * g.cell), max(0.55 * g.cell, 0.03 * m), 0.3 * g.cell, sk)
    # The crown: a fan of spines up from the top of the head, raked back, the tallest behind the
    # eyes; a web between them, its edge scalloped.
    Rc, cp, chh = K["crest"]
    top_y = float(L(0, 0.62, 0)[1])
    zs = np.linspace(float(L(0, 0, 0.55)[2]), float(L(0, 0, -0.85)[2]), 6)
    hs = [0.45, 0.75, 1.0, 1.0, 0.8, 0.55]
    tips = []
    spines = None
    for z, hk in zip(zs, hs):
        base = np.array([0.0, top_y - 0.04, float(z)])
        tip = base + np.array([0.0, chh[1] * 1.6 * hk, -0.22 * hk])
        tips.append(tip)
        sub2 = _around(g, [base, tip], 0.12)
        spn = cap(sub2, base, tip, 0.75 * g.cell, 0.5 * g.cell)
        S.add(spn, 0.02, sub2)
        S.mark("spine", spn, sub2)
    # (the web: between the spines, as high as each and dipping between them)
    sub2 = _around(g, [np.array([0.0, top_y, zs[0] + 0.1]), np.array([0.0, top_y, zs[-1] - 0.1])] + tips, 0.08)
    zz_ = sub2.Z
    tip_z = np.array([t[2] for t in tips])[::-1]
    tip_y = np.array([t[1] for t in tips])[::-1]
    edge = np.interp(zz_, tip_z, tip_y)
    # scallops: lower between the tips
    span = (tip_z[-1] - tip_z[0]) / (len(tip_z) - 1)
    ph = ((zz_ - tip_z[0]) / span) % 1.0
    edge = edge - 0.22 * np.sin(ph * math.pi) * (edge - top_y) * 0.6
    web = np.maximum(np.maximum(np.abs(sub2.X) - max(0.035, 0.45 * g.cell), sub2.Y - edge), top_y - 0.05 - sub2.Y)
    web = np.maximum(web, np.maximum(zz_ - (zs[0] + 0.06), (zs[-1] - 0.06) - zz_))
    S.add(web, 0.02, sub2)
    S.mark("web", web, sub2)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    # Colours: dark green scales, black bands across the coils (wider on top), a paler stripe low
    # on each flank; the belly in pale gold plates; the throat and the hood's front pale with dark
    # bars; the web red; spines, brows and fangs bone; the eyes glowing.
    green = np.array([0.1, 0.26, 0.12])
    black = np.array([0.03, 0.05, 0.03])
    gold = np.array([0.82, 0.7, 0.36])
    col = np.zeros(g.shape + (3,))
    col[:] = green
    # (bands along the coils: by the distance along the curve)
    cz = np.array([p[2] for p in curve])
    cx = np.array([p[0] for p in curve])
    seg = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(np.array(curve), axis=0), axis=1))])
    s_al = np.interp(g.Z, cz[::-1], seg[::-1]) if np.all(np.diff(cz) <= 0) else None
    if s_al is None:
        # (the curve doubles back in z: the nearest of its points)
        flat_idx = np.argmin((g.Z[..., None] - cz) ** 2 + (g.X[..., None] - cx) ** 2, axis=-1)
        s_al = seg[flat_idx]
    wv = vnoise(np.abs(g.X), g.Y, g.Z, 0.25, 3)
    band = ((s_al / 0.55 + wv * 0.6) % 1.0) < 0.28
    col[band & (coils < 0.5 * g.cell)] = black * 1.4
    col = _scales(g, col, 0.07)
    low = (g.Y < cy - 0.35 * H) & (coils < 0.5 * g.cell)
    col[low] = gold * 0.62
    belly = (g.Y < cy - 0.72 * H) & (coils < 0.5 * g.cell)
    plates = np.abs((s_al / 0.09) % 1.0 - 0.5) > 0.4
    col[belly] = gold * np.where(plates[belly], 0.78, 1.0)[:, None]
    # (the throat: the front of the neck and the hood)
    nk = S.on("neck", thr_c)
    rx = g.Z - np.interp(g.Y, [p[1] for p in ncurve], [p[2] for p in ncurve])
    throat = nk & (rx > 0.4 * rn)
    hd = S.on("hood", thr_c)
    hood_front = hd & (((g.X - hood_c[0]) * hood_f[0] + (g.Y - hood_c[1]) * hood_f[1] + (g.Z - hood_c[2]) * hood_f[2]) > -rn * 0.1)
    tf = throat | hood_front
    bars = np.abs(((g.Y - hood_c[1]) / 0.16) % 1.0 - 0.5) > 0.36
    col[tf] = gold * np.where(bars[tf], 0.4, 0.95)[:, None]
    # (the back of the hood: a pale ring on the dark, the king's mark)
    hb_ = hd & ~hood_front
    ring = np.abs(np.sqrt((g.X / (rn * 1.0)) ** 2 + ((g.Y - hood_c[1]) / (rn * 1.2)) ** 2) - 1.0) < 0.18
    col[hb_ & ring] = gold * 0.9
    kind = np.full(g.shape, SCALE_KIND, np.uint8)
    wb = S.on("web", thr_c)
    vein = vnoise(np.abs(g.X), g.Y, g.Z, 0.08, 6)
    col[wb] = np.array([0.62, 0.06, 0.05]) * (0.8 + 0.4 * vein[wb])[:, None]
    for key, c_ in (("spine", (0.86, 0.72, 0.36)), ("brow", (0.5, 0.44, 0.3))):
        km = S.on(key, thr_c)
        col[km] = np.array(c_)
        kind[km] = BONE
    th_k = S.on("tooth", thr_c)
    col[th_k] = np.array([0.93, 0.9, 0.8])
    kind[th_k] = BONE
    mo = S.on("mouth", thr_c) & ~th_k
    col[mo] = np.array([0.55, 0.12, 0.14])
    kind[mo] = MOIST
    # (the head: a dark band back from each eye, the lips and the jaw under them pale)
    hd_ = S.on("head", thr_c)
    lx = (g.X - hp[0]) * ax_[0] + (g.Y - hp[1]) * ax_[1] + (g.Z - hp[2]) * ax_[2]
    ly = (g.X - hp[0]) * up[0] + (g.Y - hp[1]) * up[1] + (g.Z - hp[2]) * up[2]
    lz = (g.X - hp[0]) * f[0] + (g.Y - hp[1]) * f[1] + (g.Z - hp[2]) * f[2]
    col[hd_ & (ly < -0.2 * hy)] = gold * 0.85
    stripe = hd_ & (np.abs(ly - (0.3 * hy + (0.12 - lz / hz) * 0.25 * hy)) < 0.09 * hy) & (lz < 0.12 * hz) & (np.abs(lx) > 0.4 * hx)
    col[stripe] = black * 1.2
    ey = S.on("eye", thr_c)
    col[ey] = np.array([0.95, 0.85, 0.15])
    kind[ey] = GLOW_KIND
    _slits(S, g, ey, Rh, hh, col)
    return d, np.clip(col, 0, 1), kind


SCULPTS["basilisk"] = basilisk


def _cat_k(sp, g, P, k, drop=()):
    """A big cat (cat()'s, the lion's own sculpt) over parts `k` times a lion's size: sculpted at
    the lion's size and scaled up, so its skull, its muzzle, its paws and its mane are as the
    lion's are. Returns (distance, colour, kind) and where its head is (hc, mz, hs: the skull's
    middle, the muzzle's, the head's size, in the beast's own metres)."""
    sp2 = {"parts": []}
    for p in sp["parts"]:
        if p["name"] in drop:
            continue
        q = dict(p)
        q["pos"] = [float(v) / k for v in p["pos"]]
        q["scale"] = float(p["scale"]) / k
        sp2["parts"].append(q)
    g2 = Grid(g.lo / k, g.shape, g.cell / k)
    d, col, kind = cat(sp2, g2, P)
    K = parts_of(sp2)
    head = K["beastHead"][1]
    hs = P["head"]
    hc = np.array([0.0, head[1] + 0.07, head[2] + 0.06])
    mz = hc + np.array([0.0, -0.15, 0.25]) * hs
    return d * k, col, kind, hc * k, mz * k, hs * k


def _goat_head(S, g, R, pos, half):
    """A goat's head in its box, forward its +z: a long face to a narrow muzzle, the jaw under it
    and a beard from the chin; ears out flat to the sides; eyes on the sides of the skull (their
    pupils bars across). Returns the eyes' middles."""
    hx, hy, hz = (float(v) for v in half)
    ax, up, f = R[:, 0], R[:, 1], R[:, 2]

    def L(x, y, z):
        return pos + ax * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.6, 1.2) for z in (-1.2, 1.2)], 0.05)
    m = min(hx, hy)
    sk = ell_o(sub, L(0, 0.3, -0.35), R, (0.62 * hx, 0.52 * hy, 0.44 * hz))
    sk = smin(sk, cap(sub, L(0, 0.2, -0.12), L(0, -0.22, 0.78), 0.44 * hx, 0.28 * hx), 0.08 * hz)
    sk = smin(sk, ell_o(sub, L(0, -0.3, 0.74), R, (0.3 * hx, 0.28 * hy, 0.24 * hz)), 0.05 * hz)
    sk = smin(sk, cap(sub, L(0, -0.46, -0.12), L(0, -0.5, 0.64), 0.22 * hx, 0.15 * hx), 0.05 * hz)
    eyes = []
    for s in (-1, 1):
        ec = L(s * 0.56, 0.34, 0.02)
        er = 0.13 * m
        sk = smax(sk, -ell_o(sub, ec, R, (er * 1.2, er * 1.0, er * 1.2)), 0.01)
        eye = ell_o(sub, ec - ax * (s * er * 0.2), R, (er, er * 0.85, er))
        sk = np.minimum(sk, eye)
        S.mark("goat_eye", eye, sub)
        eyes.append(ec)
        ear = cap(sub, L(s * 0.5, 0.28, -0.38), L(s * 1.08, 0.06, -0.5), 0.15 * hx, 0.07 * hx)
        ear = smax(ear, np.abs((sub.X - ec[0]) * up[0] + (sub.Y - ec[1]) * up[1] + (sub.Z - ec[2]) * up[2] + 0.06 * hy) - 0.07 * hy, 0.02)
        sk = smin(sk, ear, 0.03)
    S.add(sk, 0.0, sub)
    S.mark("goat", sk, sub)
    # (the beard: in a point down from the chin, in locks)
    lock = vnoise(np.abs(sub.X), sub.Y, sub.Z, 0.03, 17)
    beard = cap(sub, L(0, -0.62, 0.42), L(0, -1.4, 0.2), 0.2 * hx, 0.03) - 0.03 * (lock - 0.5)
    S.add(beard, 0.02, sub)
    S.mark("beard", beard, sub)
    for s in (-1, 1):
        nst = ell_o(sub, L(s * 0.1, -0.2, 0.98), R, (0.05 * hx, 0.05 * hy, 0.04 * hz))
        S.mark("goat_nose", nst, sub)
    return eyes


def _snake_head(S, g, R, pos, half, gape=0.3, key="snake"):
    """A viper's head in its box, forward its +z, the jaws open on two fangs."""
    hx, hy, hz = (float(v) for v in half)
    ax, up, f = R[:, 0], R[:, 1], R[:, 2]

    def L(x, y, z):
        return pos + ax * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.6, 1.4) for z in (-1.3, 1.3)], 0.05)
    m = min(hx, hy)
    sk = ell_o(sub, L(0, 0.1, -0.35), R, (0.92 * hx, 0.6 * hy, 0.52 * hz))
    for zz, wx, wy in ((0.1, 0.7, 0.46), (0.5, 0.52, 0.38), (0.85, 0.36, 0.3)):
        sk = smin(sk, ell_o(sub, L(0, 0.12, zz), R, (wx * hx, wy * hy, 0.26 * hz)), 0.1 * hz)
    chin = L(0, -0.5 - gape, 0.75)
    jaw = None
    for s in (-1, 1):
        j = cap(sub, L(s * 0.6, -0.3, -0.55), chin + ax * (s * 0.1 * hx), 0.22 * m, 0.13 * m)
        jaw = j if jaw is None else smin(jaw, j, 0.08 * m)
    sk = smin(sk, jaw, 0.05 * m)
    mouth = ell_o(sub, L(0, -0.25 - 0.5 * gape, 0.2), R, (0.45 * hx, 0.14 * hy + 0.3 * gape * hy, 0.62 * hz))
    sk = smax(sk, -mouth, 0.02)
    S.mark(key + "_mouth", ell_o(sub, L(0, -0.25 - 0.5 * gape, 0.2), R, (0.5 * hx, 0.2 * hy + 0.3 * gape * hy, 0.66 * hz)), sub)
    eyes = []
    for s in (-1, 1):
        ec = L(s * 0.6, 0.32, 0.05)
        er = 0.16 * m
        eye = ell_o(sub, ec - ax * (s * er * 0.2), R, (er, er * 0.85, er * 1.1))
        sk = np.minimum(sk, eye)
        S.mark(key + "_eye", eye, sub)
        eyes.append(ec)
    S.add(sk, 0.0, sub)
    S.mark(key, sk, sub)
    for s in (-1, 1):
        a0 = L(s * 0.32, -0.18, 0.62)
        # (a real fang, a peg of whole cells: _peg)
        _peg(S, g, sub, a0 + up * 0.05 * hy, a0 - up * max((0.45 + gape) * hy, 4.0 * g.cell) - f * 0.08 * hz, max(0.8 * g.cell, 0.07 * m), 0.3 * g.cell, sk)
    return eyes


def chimera(sp, g):
    """The chimera: a lion (the lion's own sculpt, its mane, larger) with a goat's neck and head
    rising from the middle of its back, black-haired with great ridged horns swept back, and for a
    tail a serpent, scaled, its head poised over the lion's back with its jaws open."""
    info = _part_info(sp)
    K = parts_of(sp)
    k = float(K["beastBody"][2][1]) / 0.499   # (the lion's trunk is 0.499 high: a lion that much larger)
    # (Its legs as a lion's are for its size: the parts that carry them are a fifth wider than a
    # lion's would be, and by their width its hind legs were hams on thick stumps; user.)
    P = dict(CATS["lion"], mane=0x6a3214, mane2=0x3a1a0a, head=1.24, leg=0.9)
    d, col, kind, hc, mz, hs = _cat_k(sp, g, P, k, drop=("tail", "tail2"))
    S = _Shape(g)
    S.d = d
    # The goat's neck out of the middle of the back, and its head.
    a, b = _limb_ends(info, "goatNeck")
    Rg, gp, gh = K["goatHead"]
    _, body, bh = K["beastBody"]
    base = np.array([0.0, float(body[1] + bh[1]) - 0.12, float(a[2]) + 0.05])
    npts = _catmull([base, a + (b - a) * 0.5 + np.array([0, 0, 0.04]), b + np.array([0.0, 0.02, 0.02])], 0.08)
    rn = float(K["goatNeck"][2][0])
    _tube(S, g, npts, [rn * (1.25 - 0.35 * i / (len(npts) - 1)) for i in range(len(npts))], 1.0, 0.1, key="goat_neck")
    geyes = _goat_head(S, g, Rg, gp, gh)
    # Its horns: from the crown back over the neck, thick and ridged, curling down at their tips.
    for n in ("goatHornL", "goatHornR"):
        h0, h1 = _limb_ends(info, n)
        sx = 1.0 if h0[0] > 0 else -1.0
        mid = h1 + np.array([sx * 0.05, 0.02, -0.18])
        tip = mid + np.array([sx * 0.1, -0.24, -0.2])
        rh = float(K[n][2][0])
        sub = _around(g, [h0, h1, mid, tip], rh * 1.8 + 0.05)
        hn = smin(cap(sub, h0 - (h1 - h0) * 0.2, h1, rh * 1.25, rh * 0.95), cap(sub, h1, mid, rh * 0.95, rh * 0.62), 0.03)
        hn = smin(hn, cap(sub, mid, tip, rh * 0.62, 0.01), 0.02)
        S.add(hn, 0.04, sub)
        S.mark("horn", hn, sub)
    # The serpent: out of the root of the tail, scaled, reared up over the rump as a cobra rears,
    # its head raised and turned on the foe (user: it hung limp behind: as it is modelled now, and
    # held up, Beast._animate). One curve through the joints of the parts that carry it.
    t0, t1 = _limb_ends(info, "tail")
    _, t2 = _limb_ends(info, "tail2")
    Rs, spos, sh_ = K["snakeHead"]
    js = info["snakeHead"][3]
    rt = float(K["tail"][2][0])
    tpts = _catmull([t0 + np.array([0, -0.08, 0.14]), t0 + (t1 - t0) * 0.5, t1, t1 + (t2 - t1) * 0.5, js], 0.08)
    trad = [rt * (0.9 + 0.35 * min(1.0, 3.0 * i / (len(tpts) - 1)) - 0.2 * i / (len(tpts) - 1)) for i in range(len(tpts))]
    _tube(S, g, tpts, trad, 1.0, 0.05, key="serpent")
    seyes = _snake_head(S, g, Rs, spos + Rs[:, 2] * float(sh_[2]) * 0.15, sh_ * np.array([1.25, 1.2, 1.1]), 0.35, "snake")
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    col = np.array(col, copy=True)
    kind = np.array(kind, copy=True)
    # Colours: the goat black-haired, its muzzle and beard grey; the horns ridged horn; the serpent
    # dark green in scales with a pale belly; eyes.
    fine = hash3(np.floor(np.abs(g.X) / g.cell), np.floor(g.Y / g.cell), np.floor(g.Z / g.cell), 31)
    goat = (S.on("goat", thr_c) | S.on("goat_neck", 0.03) | S.on("beard", thr_c)) & occ
    col[goat] = np.array([0.13, 0.11, 0.1]) * (0.85 + 0.35 * fine[goat])[:, None]
    kind[goat] = FUR
    lx = g.Z - gp[2]
    muz = S.on("goat", thr_c) & (((g.X - gp[0]) * Rg[0, 2] + (g.Y - gp[1]) * Rg[1, 2] + (g.Z - gp[2]) * Rg[2, 2]) > 0.55 * float(gh[2]))
    col[muz] = np.array([0.36, 0.33, 0.3])
    bd = S.on("beard", thr_c)
    col[bd] = np.array([0.42, 0.4, 0.38]) * (0.85 + 0.3 * fine[bd])[:, None]
    gn = (S.feat.get("goat_nose", np.full(g.shape, INF)) < thr_c * 1.5) & occ
    col[gn] = np.array([0.04, 0.03, 0.03])
    hk = S.on("horn", thr_c)
    if hk.any():
        rings = np.abs(((g.Y + 0.6 * np.abs(g.X) - 0.4 * g.Z) / 0.06) % 1.0 - 0.5) > 0.36
        col[hk] = np.array([0.5, 0.44, 0.34]) * np.where(rings[hk], 0.62, 1.0)[:, None]
        kind[hk] = BONE
    ge = S.on("goat_eye", thr_c)
    col[ge] = np.array([0.9, 0.62, 0.1])
    kind[ge] = NOSE
    for c in geyes:
        bar = ge & (np.abs(g.Y - c[1]) < 0.4 * g.cell + 0.01) & (np.abs(g.Z - c[2]) < 0.05)
        col[bar] = np.array([0.03, 0.02, 0.02])
    sn = (S.on("serpent", 0.03) | S.on("snake", thr_c)) & occ & ~hk
    green = np.array([0.12, 0.3, 0.14])
    scol = np.zeros(g.shape + (3,))
    scol[:] = green
    scol = _scales(g, scol, 0.05)
    col[sn] = scol[sn]
    kind[sn] = SCALE_KIND
    # (Its belly pale: the side of it that faces forward where it stands up, down where it lies.)
    best = np.full(g.shape, INF)
    side_in = np.zeros(g.shape)
    for i in range(len(tpts) - 1):
        a_, b_ = tpts[i], tpts[i + 1]
        u_ = (b_ - a_) / max(np.linalg.norm(b_ - a_), 1e-9)
        m_ = (a_ + b_) * 0.5
        dd_ = (g.X - m_[0]) ** 2 + (g.Y - m_[1]) ** 2 + (g.Z - m_[2]) ** 2
        nearer = dd_ < best
        best[nearer] = dd_[nearer]
        side_in[nearer] = (-(g.Y - m_[1]) * u_[2] + (g.Z - m_[2]) * u_[1])[nearer]
    under = sn & ~S.on("snake", thr_c) & (side_in > 0.35 * rt)
    col[under] = np.array([0.78, 0.7, 0.4])
    smo = S.on("snake_mouth", thr_c) & occ
    col[smo] = np.array([0.55, 0.12, 0.14])
    kind[smo] = MOIST
    th = S.on("tooth", thr_c)
    col[th] = np.array([0.93, 0.9, 0.8])
    kind[th] = BONE
    se = S.on("snake_eye", thr_c)
    col[se] = np.array([0.95, 0.8, 0.12])
    kind[se] = GLOW_KIND
    return d, np.clip(col, 0, 1), kind


SCULPTS["chimera"] = chimera


def _man_face(S, g, hc, hs):
    """The manticore's face, as the old books give it: a man's, framed in the lion's mane. The
    lion's face taken away; a man's head in its place, forward its +z: a high brow, the ridges
    over deep eyes (whites, and pale irises that glow), a heavy nose, cheekbones, a wide mouth
    drawn back in a grin on rows of sharp teeth, a jaw and a beard into the mane; a man's ears
    under the mane. Marks: face, lips, face_mouth, eye_white, iris, beard, tooth."""
    u = hs
    c = np.array(hc, float)

    def P(x, y, z):
        return c + np.array([x, y, z]) * u
    sub = _around(g, [P(-0.45, -0.62, -0.35), P(0.45, 0.45, 0.6)], 0.05)
    # (the lion's face taken away: its muzzle, its cheeks, its chin)
    S.cut(ell(sub, P(0, -0.06, 0.2), np.array([0.3, 0.32, 0.28]) * u), 0.02, sub)
    # the cranium, behind the face; the forehead; the cheekbones; the jaw; the mouth's mound; the chin
    sk = ell(sub, P(0, 0.08, -0.05), np.array([0.21, 0.23, 0.24]) * u)
    sk = smin(sk, ell(sub, P(0, 0.11, 0.07), np.array([0.17, 0.11, 0.11]) * u), 0.03 * u)
    for s in (-1, 1):
        sk = smin(sk, ell(sub, P(s * 0.115, -0.04, 0.115), np.array([0.07, 0.06, 0.075]) * u), 0.035 * u)
        sk = smin(sk, cap(sub, P(s * 0.16, -0.05, -0.03), P(s * 0.07, -0.235, 0.13), 0.06 * u, 0.05 * u), 0.04 * u)
    sk = smin(sk, ell(sub, P(0, -0.15, 0.135), np.array([0.115, 0.08, 0.09]) * u), 0.03 * u)
    sk = smin(sk, ell(sub, P(0, -0.25, 0.14), np.array([0.085, 0.065, 0.075]) * u), 0.03 * u)
    # the ridges of the brow, the sockets under them
    for s in (-1, 1):
        sk = smin(sk, cap(sub, P(s * 0.03, 0.065, 0.19), P(s * 0.145, 0.06, 0.155), 0.03 * u, 0.026 * u), 0.02 * u)
    eyes = []
    for s in (-1, 1):
        ec = P(s * 0.078, 0.012, 0.165)
        sk = smax(sk, -ell(sub, ec + np.array([0, 0, 0.012]) * u, np.array([0.05, 0.034, 0.04]) * u), 0.008 * u)
        eyes.append(ec)
    # the nose: the bridge from between the brows to a heavy tip, the wings of the nostrils
    nose = smin(cap(sub, P(0, 0.035, 0.2), P(0, -0.065, 0.245), 0.024 * u, 0.034 * u), ell(sub, P(0, -0.082, 0.24), np.array([0.046, 0.034, 0.04]) * u), 0.02 * u)
    for s in (-1, 1):
        nose = smin(nose, ell(sub, P(s * 0.034, -0.09, 0.218), np.array([0.024, 0.022, 0.024]) * u), 0.01 * u)
    sk = smin(sk, nose, 0.012 * u)
    # the mouth: wide, its lips drawn back in a grin, open a little on the teeth
    lips = cap(sub, P(-0.1, -0.152, 0.2), P(0.1, -0.152, 0.2), 0.024 * u, 0.024 * u)
    sk = smin(sk, lips, 0.012 * u)
    mouth = ell(sub, P(0, -0.153, 0.215), np.array([0.095, 0.016, 0.05]) * u)
    sk = smax(sk, -mouth, 0.004 * u)
    # a man's ears at the sides of the head (in the mane)
    for s in (-1, 1):
        sk = smin(sk, ell(sub, P(s * 0.212, 0.0, -0.02), np.array([0.035, 0.068, 0.05]) * u), 0.015 * u)
    S.add(sk, 0.02 * u, sub)
    S.mark("face", sk, sub)
    S.mark("lips", lips, sub)
    S.mark("face_mouth", ell(sub, P(0, -0.153, 0.215), np.array([0.1, 0.024, 0.055]) * u), sub)
    for ec in eyes:
        eb = ell(sub, ec, np.array([0.04, 0.027, 0.03]) * u)
        S.add(eb, 0, sub)
        S.mark("eye_white", eb, sub)
        S.mark("iris", ell(sub, ec + np.array([0, -0.002, 0.022]) * u, np.array([0.026, 0.026, 0.014]) * u), sub)
        sx_ = 1.0 if ec[0] > c[0] else -1.0
        S.mark("brow_hair", cap(sub, ec + np.array([-sx_ * 0.045, 0.052, 0.03]) * u, ec + np.array([sx_ * 0.06, 0.042, 0.012]) * u, 0.016 * u, 0.012 * u), sub)
        S.mark("socket", ell(sub, ec + np.array([0, 0, 0.01]) * u, np.array([0.062, 0.046, 0.05]) * u), sub)
    # the teeth: rows of them, sharp, along both lips and a third behind the upper row
    for row, (yy, zz, dy) in enumerate(((-0.144, 0.205, -1.0), (-0.162, 0.203, 1.0), (-0.146, 0.185, -1.0))):
        n = 9 if row < 2 else 7
        for i in range(n):
            x = -0.084 + 0.168 * i / (n - 1)
            if row == 2:
                x *= 0.8
            a0 = P(x, yy, zz - 1.6 * x * x)
            # (real teeth, pegs of whole cells: _peg; the two at the corners of the grin, the eye teeth, longer than the rest)
            eye_tooth = row < 2 and i in (1, n - 2)
            lt = max((0.05 if eye_tooth else 0.028) * u, (3.5 if eye_tooth else 2.0) * g.cell)
            _peg(S, g, sub, a0 - np.array([0, dy * 0.012, 0]) * u, a0 + np.array([0, dy * 1.0, 0.0]) * lt, max(0.6 * g.cell, 0.008 * u), 0.3 * g.cell, sk)
    # the beard: from the jaw and the chin down, in locks, into the mane
    lock = vnoise(np.abs(sub.X), sub.Y, sub.Z, 0.035, 47)
    beard = ell(sub, P(0, -0.31, 0.1), np.array([0.19, 0.15, 0.12]) * u)
    beard = smin(beard, cap(sub, P(0, -0.3, 0.13), P(0, -0.5, 0.05), 0.09 * u, 0.02 * u), 0.04 * u)
    beard = smax(beard, -ell(sub, P(0, -0.1, 0.26), np.array([0.13, 0.12, 0.12]) * u), 0.02 * u)
    beard = beard - 0.025 * u * (lock - 0.5)
    S.add(beard, 0.02 * u, sub)
    S.mark("beard", beard, sub)
    S.feat["_face_c"] = c
    S.feat["_face_u"] = u
    return eyes


def manticore(sp, g):
    """The manticore: a great red lion (the lion's own sculpt), its mane black, two sabre fangs down
    over its lip and short horns back from its brow; a bat's wings from its shoulders; for a tail
    a scorpion's, in blocks of black-red shell curled up over its back, the sting at its end."""
    info = _part_info(sp)
    K = parts_of(sp)
    k = float(K["beastBody"][2][1]) / 0.499
    # (Its legs as a lion's are for its size, not by the width of the parts that carry them, a
    # fifth wider than a lion's would be: its hind legs were hams on thick stumps, out of all
    # proportion; user.)
    P = dict(CATS["lion"], fur=0xa3361f, light=0xd9935c, dark=0x5e180e, mane=0x2a0c08, mane2=0x120404, nose=0x2a0e0c, eye=0xf2c41a, ear=0x4a160c, head=1.24, leg=0.9)
    d, col, kind, hc, mz, hs = _cat_k(sp, g, P, k, drop=("tail", "tail2", "tail3", "stinger"))
    S = _Shape(g)
    S.d = d
    # A man's face, as the old books have it (user: more human, as in the legends), in the mane.
    face_eyes = _man_face(S, g, hc, hs)
    # Short horns back from the brow, curving up at their tips.
    for n in ("hornL", "hornR"):
        if n not in info:
            continue
        h0, h1 = _limb_ends(info, n)
        tip = h1 + (h1 - h0) * 0.3 + np.array([0.0, 0.12, -0.12])
        rh = float(min(K[n][2][0], K[n][2][2]))
        sub = _around(g, [h0, h1, tip], rh * 2.0 + 0.05)
        hn = smin(cap(sub, h0 - (h1 - h0) * 0.25, h1, rh * 1.3, rh * 0.9), cap(sub, h1, tip, rh * 0.9, 0.01), 0.03)
        S.add(hn, 0.03, sub)
        S.mark("horn", hn, sub)
    # The wings: a bat's (the dragon's), from the shoulders.
    for n in ("wingL", "wingR"):
        if n not in info:
            continue
        R, pos, half, j, s_, par, kids = info[n]
        th = int(np.argmin(half))
        spn = int(np.argmax(half))
        chd = 3 - spn - th
        sv = pos - j
        sv = sv - R[:, chd] * float(sv @ R[:, chd])
        sv = sv / max(np.linalg.norm(sv), 1e-9)
        cv = R[:, chd] if float(R[:, chd][2]) >= 0 else -R[:, chd]
        Ls = float(np.linalg.norm(pos - j)) + float(half[spn])
        _wing_full(S, g, j, sv, cv, Ls * 1.04, float(half[chd]) * 1.05, max(g.cell * 0.6, float(half[th]) * 0.4))
    # The scorpion's tail: out of the rump, curled up over its back in blocks of shell, the bulb and
    # the sting hanging over its shoulders toward its foe (user: the manticore's tail looked bad
    # and odd, a glossy tube; a scorpion's tail is curled in toward its foe: the scorpion's own).
    blocks, sting_tip = _sting_tail(S, g, info, [(0.17, 0.145), (0.168, 0.143), (0.162, 0.14), (0.156, 0.135), (0.148, 0.128), (0.14, 0.122)],
        bulb=(0.13, 0.12, 0.17), root_in=0.12, sting_k=1.25)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    col = np.array(col, copy=True)
    kind = np.array(kind, copy=True)
    # Colours: the tail's shell black-red, its keels lighter, its joints black, the bulb dark red,
    # the sting black at its point; the wings' membranes dark red, their bones darker; fangs and horns.
    sheen = vnoise(np.abs(g.X), g.Y, g.Z, 0.08, 19)
    _sting_tail_paint(S, g, col, kind, blocks, sting_tip, thr_c, sheen, (0.3, 0.105, 0.085), (0.44, 0.17, 0.12), (0.09, 0.035, 0.035), (0.42, 0.12, 0.08), (0.3, 0.07, 0.05), (0.07, 0.03, 0.03))
    if "membrane" in S.feat:
        wg = S.on("membrane", thr_c)
        vein = vnoise(np.abs(g.X), g.Y, g.Z, 0.12, 5)
        col[wg] = np.array([0.3, 0.06, 0.05]) * (0.8 + 0.4 * vein[wg])[:, None]
        kind[wg] = 2   # (leather, matte: glossy, it shone the sky's blue)
    wb = (S.feat.get("membrane", np.full(g.shape, INF)) >= thr_c) & occ & (np.abs(g.X) > float(K["beastBody"][2][0]) * 1.15) & (g.Y > float(K["beastBody"][1][1]))
    col[wb] = np.array([0.14, 0.04, 0.03])
    kind[wb] = 2
    hk = S.on("horn", thr_c)
    col[hk] = np.array([0.18, 0.14, 0.12])
    kind[hk] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.1, 0.08, 0.07])
    kind[ck] = BONE
    # The face: a man's skin, weathered, ruddy; the lips darker; the beard as black as the mane;
    # the whites of the eyes, the irises pale gold and glowing; the mouth dark inside.
    fc0 = S.on("face", 0.02) & occ
    fcc, fu = S.feat["_face_c"], S.feat["_face_u"]
    hair = fc0 & ((g.Y > fcc[1] + 0.16 * fu) | (g.Z < fcc[2] + 0.04 * fu) | ((g.Y > fcc[1] + 0.1 * fu) & (np.abs(g.X - fcc[0]) > 0.15 * fu)))
    fc = fc0 & ~hair
    shade = vnoise(np.abs(g.X), g.Y, g.Z, 0.06, 53)
    skin = np.array([0.66, 0.4, 0.3])
    col[fc] = skin * (0.86 + 0.24 * shade[fc])[:, None]
    kind[fc] = 0
    sock = S.on("socket", thr_c) & fc
    col[sock] = col[sock] * 0.62
    bh_ = S.on("brow_hair", thr_c) & fc
    col[bh_] = np.array([0.1, 0.035, 0.025])
    lp = S.on("lips", thr_c) & fc
    col[lp] = np.array([0.42, 0.16, 0.13])
    bd = (S.on("beard", 0.02) & occ & ~fc) | hair
    mn = vnoise(np.abs(g.X), g.Y, g.Z, 0.035, 7)
    col[bd] = np.array([0.1, 0.035, 0.025]) * (0.8 + 0.5 * mn[bd])[:, None]
    kind[bd] = FUR
    fm = S.on("face_mouth", thr_c) & occ
    col[fm] = np.array([0.22, 0.04, 0.04])
    kind[fm] = MOIST
    ew = S.on("eye_white", thr_c)
    col[ew] = np.array([0.88, 0.84, 0.74])
    kind[ew] = NOSE
    ir = ew & (S.feat["iris"] < thr_c)
    col[ir] = np.array([1.0, 0.78, 0.2])
    kind[ir] = GLOW_KIND
    for ec in face_eyes:
        pupil = ir & (np.abs(g.X - ec[0]) < 0.5 * g.cell) & (np.abs(g.Y - ec[1]) < 0.5 * g.cell)
        col[pupil] = np.array([0.05, 0.02, 0.01])
        kind[pupil] = NOSE
    th_k = S.on("tooth", thr_c)
    col[th_k] = np.array([0.94, 0.9, 0.8])
    kind[th_k] = BONE
    return d, np.clip(col, 0, 1), kind


SCULPTS["manticore"] = manticore


def _hound_head(S, g, R, pos, half, gape=0.3, key="hound"):
    """A hellhound's head in its box, forward its +z: a broad skull with the brow heavy over deep
    eyes (they glow), the muzzle long and deep, wrinkled back in a snarl, the jaws open on a row of
    teeth with long fangs; the ears pricked and laid back. Returns the eyes' middles."""
    hx, hy, hz = (float(v) for v in half)
    ax, up, f = R[:, 0], R[:, 1], R[:, 2]

    def L(x, y, z):
        return pos + ax * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.6, 1.8) for z in (-1.3, 1.25)], 0.05)
    m = min(hx, hy)
    sk = ell_o(sub, L(0, 0.2, -0.32), R, (0.64 * hx, 0.56 * hy, 0.5 * hz))
    for s in (-1, 1):
        sk = smin(sk, ell_o(sub, L(s * 0.42, -0.08, -0.22), R, (0.34 * hx, 0.42 * hy, 0.42 * hz)), 0.06 * hz)
    # the muzzle: long and deep, a little down to the nose; its top wrinkled back
    sk = smin(sk, cap(sub, L(0, 0.05, -0.05), L(0, -0.06, 0.82), 0.42 * hx, 0.28 * hx), 0.08 * hz)
    for s in (-1, 1):
        sk = smin(sk, ell_o(sub, L(s * 0.2, -0.16, 0.5), R, (0.2 * hx, 0.26 * hy, 0.32 * hz)), 0.04 * hz)
    lz = (sub.X - pos[0]) * f[0] + (sub.Y - pos[1]) * f[1] + (sub.Z - pos[2]) * f[2]
    ly = (sub.X - pos[0]) * up[0] + (sub.Y - pos[1]) * up[1] + (sub.Z - pos[2]) * up[2]
    wr = np.where((ly > 0.1 * hy) & (lz > 0.1 * hz) & (lz < 0.6 * hz), np.abs(np.sin(lz / hz * math.pi * 6.0)) * 0.012, 0.0)
    sk = sk + wr
    nose = ell_o(sub, L(0, 0.02, 0.9), R, (0.18 * hx, 0.13 * hy, 0.1 * hz))
    sk = smin(sk, nose, 0.02)
    S.mark(key + "_nose", nose, sub)
    # the lower jaw hung open, the mouth between: ONE jaw, a broad bar from the throat to the chin (it was two rods splayed apart and an ellipsoid between them, and a head read as having three
    # jaws: user, the Cerberus)
    chin = L(0, -0.52 - gape, 0.66)
    jaw = cap(sub, L(0, -0.32, -0.3), chin, 0.28 * m, 0.2 * m)
    jaw = smin(jaw, ell_o(sub, L(0, -0.46 - 0.5 * gape, 0.22), R, (0.3 * hx, 0.13 * hy, 0.5 * hz)), 0.05 * m)
    sk = smin(sk, jaw, 0.05 * m)
    mouth = ell_o(sub, L(0, -0.3 - 0.5 * gape, 0.3), R, (0.3 * hx, 0.1 * hy + 0.3 * gape * hy, 0.56 * hz))
    sk = smax(sk, -mouth, 0.02)
    S.mark(key + "_mouth", ell_o(sub, L(0, -0.3 - 0.5 * gape, 0.3), R, (0.34 * hx, 0.14 * hy + 0.3 * gape * hy, 0.6 * hz)), sub)
    # brows heavy over the eyes, the eyes deep in under them
    eyes = []
    for s in (-1, 1):
        ec = L(s * 0.34, 0.22, 0.2)
        er = 0.13 * m
        sk = smax(sk, -ell_o(sub, ec, R, (er * 1.3, er * 0.95, er * 1.25)), 0.01)
        eye = ell_o(sub, ec - f * er * 0.25, R, (er, er * 0.7, er))
        sk = np.minimum(sk, eye)
        S.mark(key + "_eye", eye, sub)
        eyes.append(ec)
        sk = smin(sk, cap(sub, L(s * 0.5, 0.42, 0.04), L(s * 0.18, 0.36, 0.32), 0.12 * m, 0.08 * m), 0.04 * m)
        # the ears: pricked, laid back
        ear = cap(sub, L(s * 0.4, 0.55, -0.45), L(s * 0.55, 1.2, -0.85), 0.22 * hx, 0.02)
        ear = smax(ear, np.abs((sub.X - pos[0]) * f[0] + (sub.Y - pos[1]) * f[1] + (sub.Z - pos[2]) * f[2] + 0.62 * hz) - 0.09 * hz, 0.03)
        sk = smin(sk, ear, 0.04)
    S.add(sk, 0.0, sub)
    S.mark(key, sk, sub)
    # teeth: the fangs long, up and down; a row between. Real ones, pegs of whole cells (_peg: a fang five or six cells long and two across at its root, narrowing to one cell at the
    # point, the others two or three long): they were capsules thinner than a cell, sampled to specks, and what showed of them was white paint on the lips (user: instead of teeth drawn
    # on the monster, real fangs).
    for s in (-1, 1):
        a0 = L(s * 0.26, -0.24, 0.66)
        _peg(S, g, sub, a0 + up * 0.06 * hy, a0 - up * max((0.32 + 0.4 * gape) * hy, 5.0 * g.cell) + f * 0.03 * hz, max(0.8 * g.cell, 0.06 * m), 0.3 * g.cell, sk)
        b0 = L(s * 0.22, -0.46 - gape * 0.9, 0.56)
        _peg(S, g, sub, b0 - up * 0.06 * hy, b0 + up * max((0.22 + 0.3 * gape) * hy, 4.0 * g.cell) + f * 0.02 * hz, max(0.7 * g.cell, 0.05 * m), 0.3 * g.cell, sk)
        for i in range(4):
            zz = 0.42 - 0.2 * i
            t0 = L(s * (0.3 + 0.03 * i), -0.25, zz)
            _peg(S, g, sub, t0 + up * 0.04 * hy, t0 - up * max(0.14 * hy, 2.5 * g.cell), 0.55 * g.cell, 0.3 * g.cell, sk)
    return eyes


def cerberus(sp, g):
    """The hound of the underworld: a great hound, deep in the chest, its haunches heavy; three
    heads on three thick necks out of its shoulders, each snarling, its jaws open on long fangs,
    its eyes glowing red; a collar of iron spikes round the three; a ridge of black bristles down
    its back; for a tail a serpent. Black, its chest and legs rust-dark."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    ground = min(float(K[n][1][1] - K[n][2][1]) for n in K if n.startswith("leg") and n.endswith("Lo"))
    S = _Shape(g)
    # The trunk: the chest deep and broad, the waist tucked up, the haunches heavy.
    S.add(ell(g, (0, cy - 0.04 * H, zc + 0.45 * Lz), (0.84 * W, 0.92 * H, 0.56 * Lz)))
    S.add(ell(g, (0, cy + 0.14 * H, zc - 0.12 * Lz), (0.7 * W, 0.7 * H, 0.6 * Lz)), 0.28)
    S.add(ell(g, (0, cy + 0.08 * H, zc - 0.62 * Lz), (0.76 * W, 0.78 * H, 0.4 * Lz)), 0.28)
    for sx in (-1, 1):
        S.add(ell(g, (sx * 0.5 * W, cy + 0.3 * H, zc + 0.55 * Lz), (0.34 * W, 0.5 * H, 0.32 * Lz)), 0.18)
        S.add(ell(g, (sx * 0.5 * W, cy - 0.02 * H, zc - 0.62 * Lz), (0.4 * W, 0.66 * H, 0.36 * Lz)), 0.2)
    trunk = np.array(S.d, copy=True)
    # The legs: a hound's, long and muscled, the hind bent at the hock, broad paws with claws.
    for fb in ("F", "B"):
        for side in ("L", "R"):
            up_n, lo_n = "leg%s%s" % (fb, side), "leg%s%sLo" % (fb, side)
            if up_n not in info or lo_n not in info:
                continue
            ja = info[up_n][3]
            _, foot_end = _limb_ends(info, lo_n)
            x, zj = float(ja[0]), float(ja[2])
            sx = 1.0 if x > 0 else -1.0
            r = float(min(K[up_n][2][0], K[up_n][2][2])) * 0.8
            if fb == "F":
                sh_ = np.array([x * 0.98, cy + 0.05 * H, zj - 0.05])
                el = np.array([x * 1.04, ground + 0.62 * (cy - ground), zj - 0.12])
                wr = np.array([x * 1.0, ground + 0.24, zj + 0.06])
                S.add(cap(g, sh_, el, r * 1.15, r * 0.8), 0.2)
                S.add(ell(g, (x * 1.04, (sh_[1] + el[1]) * 0.5, zj - 0.02), (r * 0.9, r * 1.5, r * 1.0)), 0.18)
                S.add(cap(g, el, wr, r * 0.72, r * 0.5), 0.12)
            else:
                hp_ = np.array([x * 0.96, cy, zj + 0.04])
                kn = np.array([x * 1.04, ground + 0.62 * (cy - ground), zj + 0.14])
                hk = np.array([x * 1.0, ground + 0.36, zj - 0.16])
                wr = np.array([x * 1.0, ground + 0.24, zj - 0.12])
                S.add(ell(g, (x * 1.0, cy - 0.3 * H, zj + 0.06), (r * 1.15, r * 1.55, r * 1.3)), 0.22)
                S.add(cap(g, hp_, kn, r * 1.1, r * 0.75), 0.2)
                S.add(cap(g, kn, hk, r * 0.72, r * 0.48), 0.12)
                S.add(cap(g, hk, wr, r * 0.5, r * 0.5), 0.08)
            # the paw: a pad and four toes, a claw on each
            pc = np.array([x, ground + r * 0.42, wr[2] + 0.05])
            sub = _around(g, [pc - np.array([r * 1.5, r, r * 1.5]), pc + np.array([r * 1.5, r * 1.2, r * 2.6])], 0.05)
            paw = ell(sub, pc, (r * 0.95, r * 0.5, r * 1.15))
            S.add(cap(g, wr, pc + np.array([0, r * 0.2, 0]), r * 0.5, r * 0.6), 0.08)
            for tx in (-0.6, -0.2, 0.2, 0.6):
                tc = pc + np.array([tx * r * 1.05, -r * 0.08, r * 0.8 * (1.0 - 0.25 * abs(tx))])
                paw = smin(paw, ell(sub, tc, (r * 0.3, r * 0.34, r * 0.38)), 0.03)
                cl = cap(sub, tc + np.array([0, 0.0, r * 0.25]), tc + np.array([0, -r * 0.3, r * 0.62]), r * 0.13, 0.006)
                S.add(cl, 0, sub)
                S.mark("claw", cl, sub)
            S.add(paw, 0.05, sub)
    # The necks: the middle one out of the chest, the outer two out of the shoulders, thick.
    heads = []
    for nk, hd in (("neckL", "headL"), ("neckR", "headR"), ("neckM", "beastHead")):
        Rh, hp, hh = K[hd]
        jh = info[hd][3]
        if nk is not None:
            jn = info[nk][3]
            base = np.array([jn[0] * 0.8, jn[1] - 0.15, jn[2] - 0.1])
        else:
            base = np.array([0.0, cy + 0.2 * H, zc + 0.72 * Lz])
        mid = (base + jh) * 0.5 + np.array([0.0, 0.08, -0.04])
        pts = _catmull([base, mid, jh + Rh[:, 2] * 0.1], 0.08)
        # (Thick as the neck's own box and no thicker: a neck drawn wider than it, a blade went
        # through its drawing and met nothing, user.)
        rn = float(hh[0]) * 0.5
        _tube(S, g, pts, [rn * (1.12 - 0.22 * i / (len(pts) - 1)) for i in range(len(pts))], 1.0, 0.12, key="neck")
        heads.append((Rh, hp, hh))
    eyes = []
    for Rh, hp, hh in heads:
        eyes += _hound_head(S, g, Rh, hp, hh, 0.32)
    # The collar: a band of iron round the roots of the three necks, spiked. It lies ON the chest, as a hound's collar lies on the neck it is put round (it was a hoop a third of a metre and more in
    # front of the chest, right under the three heads' jaws: it read as a third jaw to each, user, the Cerberus, "three jaws"): the chest's own outline at the collar's height, a little proud of it.
    Rc, cpos, chalf = K["collar"]
    cy0 = float(cpos[1]) + 0.04
    chc = np.array([0.0, cy - 0.04 * H, zc + 0.45 * Lz])        # (the middle of the chest the trunk's ellipsoid is laid on, above)
    sq = math.sqrt(max(0.0, 1.0 - ((cy0 - chc[1]) / (0.92 * H)) ** 2))
    rx, rz = 0.84 * W * sq + 0.035, 0.56 * Lz * sq + 0.035
    cc = np.array([0.0, cy0, chc[2]])
    sub = _around(g, [cc - np.array([rx + 0.2, 0.3, rz + 0.2]), cc + np.array([rx + 0.2, 0.3, rz + 0.2])], 0.1)
    band = smax(np.abs(ell(sub, cc, (rx, 0.34, rz))) - 0.03, np.abs(sub.Y - cy0) - chalf[1] * 0.55, 0.02)
    S.add(band, 0.0, sub)
    S.mark("collar", band, sub)
    for i in range(9):
        a = -1.25 + 2.5 * i / 8
        nrm = np.array([math.sin(a) / rx, 0.0, math.cos(a) / rz])
        nrm = nrm / np.linalg.norm(nrm)
        p0 = cc + np.array([rx * math.sin(a), 0.0, rz * math.cos(a)])
        sub2 = _around(g, [p0, p0 + nrm * 0.12], 0.08)
        spk = cap(sub2, p0 - nrm * 0.02, p0 + nrm * 0.09, 0.04, 0.008)
        S.add(spk, 0.0, sub2)
        S.mark("spike", spk, sub2)
    # The ridge of bristles down the back from the withers, in tufts.
    tuft = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 29)
    rg = cap(g, (0, cy + 0.82 * H, zc + 0.55 * Lz), (0, cy + 0.72 * H, zc - 0.55 * Lz), 0.16 * W, 0.08 * W) - 0.08 * (tuft - 0.3)
    rg = np.maximum(rg, np.abs(g.X) - 0.12 * W)
    S.add(rg, 0.04)
    S.mark("ridge", rg)
    # A ruff of bristles round the roots of the three necks, where they come out of the chest:
    # the three one beast (user: it looked incomplete), shaggy, in tufts, over the collar's band.
    ruff = None
    roots = [np.array([0.0, cy + 0.42 * H, zc + 0.78 * Lz])]
    for nk in ("neckL", "neckR"):
        jn = info[nk][3]
        roots.append(np.array([jn[0] * 0.95, jn[1] + 0.04, jn[2] + 0.02]))
    shag = vnoise(np.abs(g.X), g.Y, g.Z, 0.035, 31)
    for rp in roots:
        r_ = ell(g, rp, (0.36 * W, 0.34 * H, 0.2 * Lz)) - 0.07 * (shag - 0.35)
        ruff = r_ if ruff is None else smin(ruff, r_, 0.08)
    S.add(ruff, 0.06)
    S.mark("ruff", ruff)
    # The tail: a serpent out of the rump down the tail's own length, a little to one side and the
    # other, its head the tail's end, the jaws open at whatever comes at the hound from behind.
    # (Within the tail's own box: raised out past it, a blade through the snake met nothing, user.)
    ta, tb = _limb_ends(info, "tail")
    u = (tb - ta) / np.linalg.norm(tb - ta)
    rt = float(K["tail"][2][0]) * 0.6
    sh_ = np.array([rt * 1.3, rt * 1.05, rt * 1.8])
    fwd = u + np.array([0.0, 0.18, 0.0])
    fwd = fwd / np.linalg.norm(fwd)
    hc = tb - u * sh_[2] * 1.35
    end = hc - fwd * sh_[2] * 0.55
    side = np.array([1.0, 0.0, 0.0])
    tpts = _catmull([ta + u * 0.03, ta + (end - ta) * 0.36 + side * 0.045, ta + (end - ta) * 0.72 - side * 0.045, end], 0.05)
    _tube(S, g, tpts, [rt * (1.25 - 0.45 * i / (len(tpts) - 1)) for i in range(len(tpts))], 1.0, 0.05, key="serpent")
    upv = np.cross(fwd, side)
    if upv[1] < 0:
        upv = -upv
    Rs = np.stack([side, upv, fwd], axis=1)
    _snake_head(S, g, Rs, hc, sh_, 0.3, "snake")
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    # Colours: a black hound marked in tan as the war dogs were (the points: the muzzles, a spot
    # over each eye, the chest, the legs from the knee down, the belly), so its shape reads on the
    # sand (all black, it was a blot with red eyes: user, it should look better); the bristles
    # tipped red; the eyes glowing red; the mouths dark red; the teeth; the iron collar, its
    # spikes bright; the serpent dark green.
    black = np.array([0.16, 0.13, 0.115])
    rust = np.array([0.66, 0.34, 0.13])
    col = np.zeros(g.shape + (3,))
    clump = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 41)
    fine = hash3(np.floor(np.abs(g.X) / g.cell), np.floor(g.Y / g.cell), np.floor(g.Z / g.cell), 43)
    col[:] = black
    col = col * (0.78 + 0.5 * clump[..., None] + 0.25 * fine[..., None])
    under = np.clip((cy - 0.3 * H - g.Y) / (0.6 * H), 0, 1) * (trunk < 0.4)
    inner = np.clip(1.0 - np.abs(g.X) / (0.75 * W), 0, 1) * (g.Y < cy - 0.2 * H)
    chest = np.clip(((g.Z - (zc + 0.5 * Lz)) / (0.5 * Lz)), 0, 1) * np.clip((cy + 0.2 * H - g.Y) / H, 0, 1)
    shins = np.clip((ground + 0.55 - g.Y) / 0.2, 0, 1) * (trunk > 0.0)
    rk = np.clip(np.maximum(np.maximum(np.maximum(under, inner * 0.6), chest * 0.9), shins), 0, 1)
    # The points on the three heads: the muzzle below the line of the mouth's top, the spots
    # over the eyes.
    for Rh, hp, hh in heads:
        ax_, up_, f_ = Rh[:, 0], Rh[:, 1], Rh[:, 2]
        rx = ((g.X - hp[0]) * ax_[0] + (g.Y - hp[1]) * ax_[1] + (g.Z - hp[2]) * ax_[2]) / float(hh[0])
        ry = ((g.X - hp[0]) * up_[0] + (g.Y - hp[1]) * up_[1] + (g.Z - hp[2]) * up_[2]) / float(hh[1])
        rz = ((g.X - hp[0]) * f_[0] + (g.Y - hp[1]) * f_[1] + (g.Z - hp[2]) * f_[2]) / float(hh[2])
        muzzle = np.clip((rz - 0.28) / 0.2, 0, 1) * np.clip((0.02 - ry) / 0.12, 0, 1) * (np.abs(rx) < 1.4) * (np.abs(ry) < 1.6) * (rz < 1.4)
        spot = ((((np.abs(rx) - 0.36) / 0.13) ** 2 + ((ry - 0.44) / 0.09) ** 2 + ((rz - 0.22) / 0.2) ** 2) < 1.0)
        cheek = np.clip((0.15 - ry) / 0.2, 0, 1) * np.clip((rz + 0.05) / 0.25, 0, 1) * (np.abs(rx) > 0.42) * (np.abs(rx) < 1.4) * (np.abs(ry) < 1.6) * (rz < 1.0) * (rz > -0.6)
        rk = np.maximum(rk, np.maximum(np.maximum(muzzle, spot * 1.0), cheek * 0.8))
    rk = rk[..., None] * 0.85
    col = col * (1 - rk) + rust * (0.75 + 0.45 * clump[..., None]) * rk
    kind = np.full(g.shape, FUR, np.uint8)
    rgm = (S.on("ridge", 0.02) | S.on("ruff", 0.02)) & occ
    col[rgm] = black * 0.75
    tips = rgm & ((tuft > 0.62) | (shag > 0.66))
    col[tips] = np.array([0.5, 0.11, 0.05])
    sn = (S.on("serpent", 0.03) | S.on("snake", thr_c)) & occ
    scol = np.zeros(g.shape + (3,))
    scol[:] = np.array([0.1, 0.18, 0.1])
    scol = _scales(g, scol, 0.05)
    col[sn] = scol[sn]
    kind[sn] = SCALE_KIND
    cm = S.on("collar", thr_c)
    col[cm] = np.array([0.2, 0.19, 0.18])
    kind[cm] = 3
    stud = cm & (np.abs(((np.arctan2(g.X - cpos[0], g.Z - cpos[2] + 0.12) / 0.35) % 1.0) - 0.5) > 0.38)
    col[stud] = np.array([0.62, 0.45, 0.22])
    kind[stud] = 4
    sk_ = S.on("spike", thr_c)
    col[sk_] = np.array([0.55, 0.55, 0.56])
    kind[sk_] = 3
    for key in ("hound_mouth", "snake_mouth"):
        mo = S.on(key, thr_c) & occ
        col[mo] = np.array([0.42, 0.06, 0.06])
        kind[mo] = MOIST
    ns = (S.feat.get("hound_nose", np.full(g.shape, INF)) < thr_c) & occ
    col[ns] = np.array([0.03, 0.025, 0.025])
    kind[ns] = NOSE
    th = S.on("tooth", thr_c)
    col[th] = np.array([0.92, 0.88, 0.76])
    kind[th] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.12, 0.1, 0.09])
    kind[ck] = BONE
    for key in ("hound_eye", "snake_eye"):
        ey = S.on(key, thr_c)
        col[ey] = np.array([1.0, 0.22, 0.05]) if key == "hound_eye" else np.array([0.95, 0.8, 0.12])
        kind[ey] = GLOW_KIND
    return d, np.clip(col, 0, 1), kind


SCULPTS["cerberus"] = cerberus


def python(sp, g):
    """A giant python: one long body of muscle lying in an S of coils, round and heavy, flat on its
    belly; its neck a little raised under a wedge of a head, broad behind, the snout rounded, the
    mouth shut on its long line, pits along the lip, eyes at the sides; its forked tongue out. Tan
    with dark blotches edged in black down its length, an arrow on its crown, the belly cream."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    S = _Shape(g)
    # The coils: one smooth S through the body and the coils' joints to the tip of the tail.
    path = [np.array([0.0, cy, zc + 0.85 * Lz]), np.array([0.0, cy, zc])]
    for n in ("coil1", "coil2", "tailTip"):
        if n in info:
            a, b = _limb_ends(info, n)
            path.append(np.array([a[0], cy, a[2]]))
            if n == "tailTip":
                path.append(np.array([b[0], cy, b[2]]))
    clean = [path[0]]
    for p in path[1:]:
        if np.linalg.norm(p - clean[-1]) > 0.15:
            clean.append(p)
    curve = _catmull(clean, 0.08)
    n = len(curve)
    r0 = 0.9 * H
    rads = [r0 * (1.0 if i / (n - 1) < 0.45 else max(0.1, 1.0 - (i / (n - 1) - 0.45) / 0.55 * 0.92)) for i in range(n)]
    curve = [np.array([p[0], (cy - H) + r * 0.95, p[2]]) for p, r in zip(curve, rads)]
    _tube(S, g, curve, rads, flat=1.15, k=0.05, key="coils")
    coils = np.array(S.d, copy=True)
    # The neck, a little raised, into the back of the head.
    Rh, hp, hh = K["beastHead"]
    jh = info["beastHead"][3]
    npts = _catmull([np.array([0.0, cy, zc + 0.75 * Lz]), np.array([0.0, (cy + jh[1]) * 0.5 + 0.03, (zc + 0.75 * Lz + jh[2]) * 0.5]), jh + Rh[:, 2] * 0.06], 0.06)
    _tube(S, g, npts, [r0 * (1.0 - 0.22 * i / (len(npts) - 1)) for i in range(len(npts))], 1.1, 0.08, key="neck")
    # The head: a wedge, broad behind where the jaws hinge, the snout rounded; the mouth shut.
    hx, hy, hz = (float(v) for v in hh)
    ax_, up, f = Rh[:, 0], Rh[:, 1], Rh[:, 2]

    def L(x, y, z):
        return hp + ax_ * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.4, 1.4) for z in (-1.3, 1.3)], 0.05)
    m = min(hx, hy)
    sk = ell_o(sub, L(0, 0.04, -0.4), Rh, (0.82 * hx, 0.7 * hy, 0.52 * hz))
    for zz, wx, wy in ((0.05, 0.66, 0.6), (0.45, 0.52, 0.5), (0.78, 0.4, 0.42), (0.92, 0.34, 0.36)):
        sk = smin(sk, ell_o(sub, L(0, 0.0, zz), Rh, (wx * hx, wy * hy, 0.26 * hz)), 0.1 * hz)
    for s in (-1, 1):
        sk = smin(sk, ell_o(sub, L(s * 0.5, -0.2, -0.55), Rh, (0.36 * hx, 0.44 * hy, 0.36 * hz)), 0.06 * hz)
    eyes = []
    for s in (-1, 1):
        ec = L(s * 0.6, 0.24, 0.12)
        er = 0.14 * m
        eye = ell_o(sub, ec - ax_ * (s * er * 0.25), Rh, (er, er * 0.85, er * 1.05))
        sk = np.minimum(sk, eye)
        S.mark("eye", eye, sub)
        eyes.append(ec)
        # (the pits along the upper lip)
        for i in range(4):
            pit = ell_o(sub, L(s * (0.5 - 0.06 * i), -0.18, 0.72 - 0.16 * i), Rh, (0.06 * hx, 0.05 * hy, 0.05 * hz))
            sk = smax(sk, -pit, 0.005)
            S.mark("pit", pit, sub)
    S.add(sk, 0.04, sub)
    S.mark("head", sk, sub)
    S.feat["_eyes"] = eyes
    lx = (sub.X - hp[0]) * ax_[0] + (sub.Y - hp[1]) * ax_[1] + (sub.Z - hp[2]) * ax_[2]
    ly = (sub.X - hp[0]) * up[0] + (sub.Y - hp[1]) * up[1] + (sub.Z - hp[2]) * up[2]
    lz = (sub.X - hp[0]) * f[0] + (sub.Y - hp[1]) * f[1] + (sub.Z - hp[2]) * f[2]
    seam = np.abs(ly / hy + 0.28 - 0.06 * lz / hz) * hy - 0.35 * g.cell
    seam = np.where((lz > -0.75 * hz) & ((np.abs(lx) > 0.2 * hx) | (lz > 0.75 * hz)), seam, INF)
    S.mark("mouth", seam, sub)
    # The tongue: out along its own part, forked at the end, dark.
    if "tongue" in info:
        t0, t1 = _limb_ends(info, "tongue")
        tr = max(0.55 * g.cell, 0.03 * m)
        sub2 = _around(g, [t0, t1], 0.12)
        u = (t1 - t0) / max(np.linalg.norm(t1 - t0), 1e-6)
        side = np.cross(up, u)
        side = side / max(np.linalg.norm(side), 1e-6)
        tg = cap(sub2, t0 - u * 0.05, t1 - u * 0.03, tr, tr)
        for s in (-1, 1):
            tg = np.minimum(tg, cap(sub2, t1 - u * 0.04, t1 + u * 0.05 + side * (s * 0.05), tr, tr * 0.8))
        S.add(tg, 0.0, sub2)
        S.mark("tongue", tg, sub2)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    # Colours: tan, the blotches dark brown edged in black (by the noise of its length), the belly
    # cream; the head's arrow; eyes amber with a slit; the tongue dark.
    tan = np.array([0.62, 0.5, 0.3])
    brown = np.array([0.28, 0.18, 0.09])
    black = np.array([0.06, 0.045, 0.03])
    cream = np.array([0.86, 0.8, 0.62])
    col = np.zeros(g.shape + (3,))
    col[:] = tan
    bl = vnoise(np.abs(g.X) * 0.6, g.Y, g.Z, 0.16, 61)
    blot = bl > 0.56
    edge = (bl > 0.5) & ~blot
    col[blot] = brown
    col[edge] = black
    col = _scales(g, col, 0.045)
    belly = (g.Y < cy - 0.55 * H) & (coils < 0.5 * g.cell)
    col[belly] = cream * (0.9 + 0.1 * vnoise(g.X, g.Y, g.Z, 0.05, 3)[belly])[:, None]
    hd = S.on("head", 0.02) & occ
    hcol = np.where(((np.abs((g.X - hp[0])) < 0.18 * hx + 0.3 * np.clip((hp[2] - g.Z) / hz, 0, 1) * hx) & (g.Y > hp[1] + 0.2 * hy))[..., None], brown, tan)
    col[hd] = hcol[hd] * (0.92 + 0.12 * vnoise(g.X, g.Y, g.Z, 0.04, 9)[hd])[:, None]
    under = hd & (g.Y < hp[1] - 0.3 * hy)
    col[under] = cream
    kind = np.full(g.shape, SCALE_KIND, np.uint8)
    pt = S.on("pit", thr_c) & occ
    col[pt] = black
    mo = S.on("mouth", thr_c) & occ
    col[mo] = np.array([0.12, 0.07, 0.05])
    tg_ = S.on("tongue", thr_c)
    col[tg_] = np.array([0.18, 0.06, 0.07])
    kind[tg_] = MOIST
    ey = S.on("eye", thr_c)
    col[ey] = np.array([0.78, 0.5, 0.12])
    kind[ey] = NOSE
    _slits(S, g, ey, Rh, hh, col)
    return d, np.clip(col, 0, 1), kind


SCULPTS["python"] = python


def ostrich(sp, g):
    """An ostrich: the body a deep egg of black plumage, the wings' white plumes drooped over its
    sides and a white plume for a tail; a long bare neck in a curve to a small head, great dark
    eyes under lashes, a broad flat beak; the drumsticks bare and thick, the shins long and scaled,
    two toes to a foot, the inner one great with a hoof of a claw."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    ground = min(float(K[n][1][1] - K[n][2][1]) for n in K if n.startswith("leg") and n.endswith("Lo"))
    S = _Shape(g)
    fluff = vnoise(np.abs(g.X), g.Y, g.Z, 0.035, 71)
    fluff2 = vnoise(np.abs(g.X), g.Y, g.Z, 0.016, 73)
    # The body: an egg, its breast forward and high, its rump round; the plumage in loose tufts.
    bd = ell(g, (0, cy + 0.02, zc + 0.04), (1.1 * W, 1.0 * H, 1.08 * Lz))
    bd = smin(bd, ell(g, (0, cy + 0.06, zc + 0.5 * Lz), (0.85 * W, 0.85 * H, 0.6 * Lz)), 0.06)
    bd = smin(bd, ell(g, (0, cy - 0.02, zc - 0.55 * Lz), (0.95 * W, 0.9 * H, 0.55 * Lz)), 0.06)
    bd = bd - 0.035 * (fluff - 0.5) - 0.018 * (fluff2 - 0.5)
    S.add(bd)
    S.mark("plumage", bd)
    # The wings' plumes, drooped over the sides; the tail's plume behind.
    for n in ("wingL", "wingR"):
        if n not in info:
            continue
        a, b = _limb_ends(info, n)
        sx = 1.0 if a[0] > 0 else -1.0
        c = (a + b) * 0.5 + np.array([sx * 0.0, -0.04, -0.08])
        sub = _around(g, [c], 0.42)
        # (plumes hanging in strands: the noise long up and down)
        strands = vnoise(np.abs(sub.X) * 1.0, sub.Y * 0.35, sub.Z, 0.022, 75)
        wp = ell(sub, c, (0.075, 0.17, 0.34)) - 0.04 * (strands - 0.5)
        wp = smax(wp, -ell(sub, c + np.array([-sx * 0.12, 0.0, 0.0]), (0.12, 0.3, 0.45)), 0.02)
        S.add(wp, 0.04, sub)
        S.mark("plume", wp, sub)
    if "plume" in info:
        a, b = _limb_ends(info, "plume")
        c = (a + b) * 0.5 + np.array([0.0, -0.04, -0.06])
        sub = _around(g, [c], 0.42)
        strands = vnoise(np.abs(sub.X), sub.Y * 0.4, sub.Z, 0.022, 77)
        tp = ell(sub, c, (0.17, 0.15, 0.13)) - 0.04 * (strands - 0.5)
        S.add(tp, 0.05, sub)
        S.mark("plume", tp, sub)
    # The neck: bare, long, in a curve forward and up to the head; a ruff of white at its root.
    jn0, jn1 = _limb_ends(info, "neck")
    Rh, hp, hh = K["beastHead"]
    jh = info["beastHead"][3]
    npts = _catmull([np.array([0.0, cy + 0.12, zc + 0.62 * Lz]), jn0 + np.array([0.0, 0.18, 0.06]), (jn0 + jh) * 0.5 + np.array([0.0, 0.05, 0.06]), jh - np.array([0.0, 0.03, 0.0])], 0.04)
    rr = float(K["neck"][2][0])
    _tube(S, g, npts, [rr * (1.15 - 0.45 * i / (len(npts) - 1)) for i in range(len(npts))], 1.0, 0.04, key="neck")
    sub = _around(g, [npts[0]], 0.3)
    ruff = ell(sub, npts[0] + np.array([0.0, 0.06, 0.02]), (0.13, 0.11, 0.12)) - 0.03 * (vnoise(np.abs(sub.X), sub.Y, sub.Z, 0.02, 79) - 0.5)
    S.add(ruff, 0.03, sub)
    S.mark("plume", ruff, sub)
    # The head: small and round, great eyes, the beak broad and flat.
    hx, hy, hz = (float(v) for v in hh)
    ax_, up, f = Rh[:, 0], Rh[:, 1], Rh[:, 2]

    def L(x, y, z):
        return hp + ax_ * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.3, 1.3) for y in (-1.3, 1.3) for z in (-1.3, 1.8)], 0.04)
    sk = ell_o(sub, L(0, 0.1, -0.25), Rh, (0.72 * hx, 0.72 * hy, 0.6 * hz))
    beak = ell_o(sub, L(0, -0.12, 0.62), Rh, (0.5 * hx, 0.2 * hy, 0.62 * hz))
    beak = smax(beak, -ell_o(sub, L(0, -0.12, 1.32), Rh, (0.8 * hx, 0.5 * hy, 0.12 * hz)), 0.01)
    sk = smin(sk, beak, 0.03)
    S.mark("beak", beak, sub)
    eyes = []
    for s in (-1, 1):
        ec = L(s * 0.55, 0.22, -0.02)
        er = 0.24 * min(hx, hy)
        eye = ell_o(sub, ec, Rh, (er * 0.8, er, er))
        sk = np.minimum(sk, eye)
        S.mark("eye", eye, sub)
        eyes.append(ec)
    S.add(sk, 0.02, sub)
    S.mark("head", sk, sub)
    # The legs: the drumstick bare and thick out of the plumage, bending back at the ankle; the
    # shin long and scaled; two toes, the inner great with its claw, the outer small.
    for side in ("L", "R"):
        up_n, lo_n = "legF%s" % side, "legF%sLo" % side
        if up_n not in info or lo_n not in info:
            continue
        j0, j1 = _limb_ends(info, up_n)
        _, j2 = _limb_ends(info, lo_n)
        sx = 1.0 if j0[0] > 0 else -1.0
        r = float(K[up_n][2][0])
        hip = np.array([j0[0] * 1.05, cy - 0.12, zc - 0.02])
        ank = np.array([j1[0], j1[1], j1[2] - 0.05])
        foot = np.array([j2[0], ground + 0.05, j2[2] + 0.02])
        S.add(ell(g, (j0[0] * 1.05, (hip[1] + ank[1]) * 0.5 + 0.12, zc - 0.03), (r * 1.25, r * 2.6, r * 1.45)), 0.08)
        S.add(cap(g, hip, ank, r * 1.0, r * 0.5), 0.06)
        S.mark("thigh", cap(g, hip, ank, r * 1.25, r * 0.55))
        S.add(ell(g, ank, (r * 0.55, r * 0.6, r * 0.6)), 0.03)
        shin = cap(g, ank, foot, r * 0.42, r * 0.36)
        S.add(shin, 0.03)
        S.mark("shin", shin)
        sub = _around(g, [foot + np.array([0, 0, 0.1])], 0.25)
        big = cap(sub, foot, foot + np.array([sx * -0.015, -0.03, 0.17]), r * 0.42, r * 0.3)
        small = cap(sub, foot + np.array([sx * 0.03, 0.0, 0.0]), foot + np.array([sx * 0.07, -0.03, 0.11]), r * 0.3, r * 0.2)
        S.add(np.minimum(big, small), 0.02, sub)
        S.mark("shin", np.minimum(big, small), sub)
        cl = cap(sub, foot + np.array([sx * -0.015, -0.03, 0.16]), foot + np.array([sx * -0.015, -0.05, 0.22]), r * 0.3, r * 0.08)
        S.add(cl, 0.0, sub)
        S.mark("claw", cl, sub)
    d = S.d
    occ = d < 0
    thr_c = 0.4 * g.cell
    # Colours: the plumage black with a brown sheen in its tufts; the plumes white; the neck and
    # head grey with pink under the down; the thighs and shins pink, the shins scaled; the beak
    # horn; the eyes dark brown with lashes over them.
    col = np.zeros(g.shape + (3,))
    col[:] = np.array([0.075, 0.065, 0.06]) * (0.75 + 0.5 * fluff2[..., None])
    kind = np.full(g.shape, FUR, np.uint8)
    pl = S.on("plume", 0.025) & occ
    col[pl] = np.array([0.93, 0.92, 0.88]) * (0.85 + 0.2 * fluff2[pl])[:, None]
    tips = pl & (fluff2 > 0.78)
    col[tips] = np.array([0.55, 0.52, 0.5])
    bare = (S.on("neck", 0.02) | S.on("head", 0.02)) & occ & ~pl
    col[bare] = np.array([0.66, 0.56, 0.54]) * (0.9 + 0.15 * fluff[bare])[:, None]
    kind[bare] = 0
    th = S.on("thigh", 0.02) & occ & ~pl
    col[th] = np.array([0.82, 0.56, 0.5])
    kind[th] = 0
    sh = S.on("shin", thr_c) & occ & ~th
    scl = np.abs(((g.Y) / 0.035) % 1.0 - 0.5) > 0.38
    col[sh] = np.array([0.74, 0.58, 0.52]) * np.where(scl[sh], 0.8, 1.0)[:, None]
    kind[sh] = SCALE_KIND
    bk = S.on("beak", thr_c) & occ
    col[bk] = np.array([0.8, 0.68, 0.56])
    kind[bk] = BONE
    ck = S.on("claw", thr_c)
    col[ck] = np.array([0.22, 0.2, 0.18])
    kind[ck] = BONE
    ey = S.on("eye", thr_c)
    # (A great brown eye with its pupil, the lashes over it: all one dark brown, it was a hole in
    # the side of the head.)
    col[ey] = np.array([0.42, 0.26, 0.12])
    kind[ey] = NOSE
    for ec in eyes:
        pupil = ey & (np.abs(g.Y - ec[1] + 0.3 * g.cell) < 0.52 * g.cell) & (np.abs(g.Z - ec[2]) < 0.52 * g.cell)
        col[pupil] = np.array([0.03, 0.02, 0.02])
        lash = ey & (g.Y > ec[1] + 0.012) & (np.abs(g.Z - ec[2]) < 0.025)
        col[lash] = np.array([0.03, 0.02, 0.02])
    return d, np.clip(col, 0, 1), kind


SCULPTS["ostrich"] = ostrich


def _feather(u, v, w, b, t, rb, rt, th):
    """One flight feather lying flat in a wing's plane: a quill from b to t (in the plane's u, v),
    as wide as rb at its root and rt at its tip, its vane th thick."""
    e = (t[0] - b[0], t[1] - b[1])
    L2 = e[0] * e[0] + e[1] * e[1]
    k = np.clip(((u - b[0]) * e[0] + (v - b[1]) * e[1]) / max(L2, 1e-9), 0.0, 1.0)
    du = u - (b[0] + e[0] * k)
    dv = v - (b[1] + e[1] * k)
    r = rb + (rt - rb) * k
    return np.maximum(np.sqrt(du * du + dv * dv) - r, np.abs(w) - th)


def _feather_wing(S, g, J, s, c, Ls, Hc, thick, ns=9, npf=7, taper=0.0, reach=0.0):
    """A bird's wing (a griffin's) from its root J out along s (its span Ls), its chord along c
    (front +, half Hc): the arm along the front edge to the wrist and the hand beyond it; the
    coverts laid over the front of it; behind them the flight feathers one by one, the
    secondaries along the arm with their round tips in a scallop and the primaries fanned long
    from the hand, their tips apart (the fingers). `taper`: how much shorter the secondaries get
    toward the wrist (0 all alike), `reach`: how much longer the outer primaries are drawn (0 as
    they were): a swept, pointed wing. Marked: wingarm, covert, second, primary (and each
    feather's own number in `quill`, for its bars)."""
    n = np.cross(s, c)
    n = n / max(np.linalg.norm(n), 1e-9)
    if n[1] < 0.0:
        n = -n   # (its top face up on either side: the two wings each other's mirror)
    corners = [J + s * a + c * b for a in (-0.05 * Ls, 1.05 * Ls) for b in (-1.15 * Hc, 1.0 * Hc)]
    sub = _around(g, corners, thick * 3 + 0.04)
    rx, ry, rz = sub.X - J[0], sub.Y - J[1], sub.Z - J[2]
    u = rx * s[0] + ry * s[1] + rz * s[2]
    v = rx * c[0] + ry * c[1] + rz * c[2]
    w = rx * n[0] + ry * n[1] + rz * n[2]

    def at(a, b_):
        return J + s * a + c * b_
    root, wrist, hand = (0.0, 0.5 * Hc), (0.42 * Ls, 0.72 * Hc), (0.7 * Ls, 0.5 * Hc)
    rb = max(thick * 1.7, 0.045)
    arm = smin(cap(sub, at(*root), at(*wrist), rb * 1.35, rb * 1.05), cap(sub, at(*wrist), at(*hand), rb * 1.05, rb * 0.7), rb * 0.5)
    # The coverts: a plate over the front of the wing, thickest at the arm.
    hull = _ccw([(0.0, 0.62 * Hc), wrist, (0.6 * Ls, 0.7 * Hc), (0.72 * Ls, 0.5 * Hc), (0.7 * Ls, 0.18 * Hc), (0.45 * Ls, 0.0), (0.0, -0.08 * Hc)])
    plate = _poly2(u, v, hull) + 0.025 * Hc * np.abs(np.sin(u / max(Ls, 1e-6) * math.pi * 11.0)) * (v < 0.25 * Hc)
    cov = np.maximum(plate, np.abs(w - thick * 0.35) - thick * (0.8 + 0.5 * np.clip(v / Hc, 0.0, 1.0)))
    # The secondaries along the arm, their round tips scalloped along the trailing edge.
    sec = np.full(sub.shape, INF)
    quill = np.full(sub.shape, -1, np.int16)
    best = np.full(sub.shape, INF)
    for i in range(ns):
        a = 0.03 * Ls + (0.47 * Ls) * i / (ns - 1)
        b0 = (a, 0.1 * Hc)
        t0 = (a + 0.06 * Ls, -0.98 * Hc * (1.0 - taper * i / max(1, ns - 1)) + 0.05 * Hc * math.sin(i * 1.7))
        f = _feather(u, v, w + thick * 0.15 * (i % 2), b0, t0, 0.034 * Ls, 0.025 * Ls, thick * 0.5)
        sec = np.minimum(sec, f)
        nb = f < best
        best[nb] = f[nb]
        quill[nb] = i
    # The primaries fanned from the hand, the outer ones longest, their tips apart.
    pri = np.full(sub.shape, INF)
    for i in range(npf):
        q = i / (npf - 1)   # 0 the innermost, 1 the outermost
        b0 = (0.5 * Ls + 0.2 * Ls * q, 0.42 * Hc - 0.12 * Hc * q)
        ang = math.radians(-78.0 + 84.0 * q)   # from back (-v) round to out along the span
        Lf = (0.95 * Hc + (0.3 * Ls - 0.95 * Hc) * q) * (1.0 + 0.08 * math.sin(i * 2.3)) * (1.0 + reach * q)
        t0 = (b0[0] + math.cos(ang) * Lf, b0[1] + math.sin(ang) * Lf)
        f = _feather(u, v, w - thick * 0.1 * (i % 2), b0, t0, 0.034 * Ls, 0.021 * Ls, thick * 0.5)
        pri = np.minimum(pri, f)
        nb = f < best
        best[nb] = f[nb]
        quill[nb] = 20 + i
    wing = smin(np.minimum(np.minimum(cov, sec), pri), arm, rb * 0.6)
    S.add(wing, 0.05, sub)
    S.mark("wingarm", arm, sub)
    S.mark("covert", cov, sub)
    # (the coverts in rows, each row's edge scalloped by its feathers' round ends)
    row = ((v / (0.13 * Hc)) + 0.3 * np.abs(np.sin(u / max(0.045 * Ls, 1e-6) * math.pi))) % 1.0
    if "covrow" not in S.feat:
        S.feat["covrow"] = np.zeros(g.shape, np.float32)
    S.feat["covrow"][sub.sl] = np.maximum(S.feat["covrow"][sub.sl], ((row < 0.16) & (v < 0.55 * Hc)).astype(np.float32))
    S.mark("second", sec, sub)
    S.mark("primary", pri, sub)
    if "quill" not in S.feat:
        S.feat["quill"] = np.full(g.shape, -1, np.int16)
    S.feat["quill"][sub.sl] = np.where(quill >= 0, quill, S.feat["quill"][sub.sl])
    # (each cell's place along its feather, root 0 to tip 1, for the dark tips and the bars)
    if "along" not in S.feat:
        S.feat["along"] = np.zeros(g.shape, np.float32)
    S.feat["along"][sub.sl] = np.maximum(S.feat["along"][sub.sl], np.clip(-v / Hc, 0.0, 1.0) * (quill >= 0) * (quill < 20) + np.clip((u - 0.5 * Ls) / (0.5 * Ls), 0.0, 1.0) * (quill >= 20))


def _eagle_head(S, g, R, pos, half):
    """An eagle's head in its box (forward its +z): a flat-topped skull, a jutting shelf of bone
    over each eye that gives it its glare, the eyes gold under it; the beak great and hooked, the
    upper mandible curving down over the lower to its point, the cere at its root with the
    nostril in it, the gape a dark line back under the eye. Marks: head, brow, beak, cere, eye;
    returns the eyes' middles."""
    hx, hy, hz = (float(v) for v in half)
    ax_, up, f = R[:, 0], R[:, 1], R[:, 2]

    def L(x, y, z):
        return pos + ax_ * (x * hx) + up * (y * hy) + f * (z * hz)
    sub = _around(g, [L(x, y, z) for x in (-1.2, 1.2) for y in (-1.2, 1.2) for z in (-1.2, 1.2)], 0.04)
    sk = ell_o(sub, L(0, 0.05, -0.3), R, (0.72 * hx, 0.68 * hy, 0.66 * hz))
    sk = smin(sk, ell_o(sub, L(0, -0.05, 0.05), R, (0.6 * hx, 0.56 * hy, 0.46 * hz)), 0.05)
    # (the crown flat and the forehead low: an eagle's skull runs straight into its beak)
    sk = smax(sk, (sub.Y - L(0, 0.6, 0)[1]) - 0.0, 0.1)
    brow = None
    eyes = []
    for sx in (-1, 1):
        b = ell_o(sub, L(sx * 0.46, 0.34, 0.14), R, (0.3 * hx, 0.13 * hy, 0.34 * hz))
        brow = b if brow is None else np.minimum(brow, b)
        eyes.append(L(sx * 0.55, 0.15, 0.18))
    sk = smin(sk, brow, 0.03)
    # The eyes set into the head under the brow.
    er = 0.17 * hx
    eye = None
    for ec in eyes:
        sk = smax(sk, -ell_o(sub, ec + ax_ * np.sign((ec - pos) @ ax_) * er * 0.4, R, (er * 1.1, er * 1.0, er * 1.15)), 0.01)
        e = ell_o(sub, ec, R, (er * 0.8, er * 0.95, er * 0.95))
        eye = e if eye is None else np.minimum(eye, e)
    # The beak: the upper mandible down a curve to its hooked point; the lower under it.
    path = _catmull([L(0, 0.18, 0.22), L(0, 0.16, 0.55), L(0, 0.02, 0.84), L(0, -0.24, 1.0), L(0, -0.48, 0.9)], 0.02)
    rads = np.linspace(0.34, 0.04, len(path)) * hy
    upper = np.full(sub.shape, INF)
    for p_, r_ in zip(path, rads):
        upper = np.minimum(upper, ell_o(sub, p_, R, (0.62 * r_, r_, r_ * 1.05)))
    lower = cap(sub, L(0, -0.18, 0.25), L(0, -0.26, 0.72), 0.19 * hy, 0.07 * hy)
    lower = smax(lower, (sub.Y - L(0, -0.12, 0)[1]), 0.01)
    beak = smin(upper, lower, 0.02)
    cere = ell_o(sub, L(0, 0.15, 0.3), R, (0.25 * hx, 0.22 * hy, 0.14 * hz))
    head = smin(sk, np.minimum(beak, cere), 0.04)
    head = np.minimum(head, eye)
    S.add(head, 0.04, sub)
    S.mark("head", sk, sub)
    S.mark("brow", brow, sub)
    S.mark("beak", beak, sub)
    S.mark("cere", cere, sub)
    S.mark("eye", eye, sub)
    return eyes, er, L


def griffin(sp, g):
    """The griffin: an eagle before and a lion behind. A white eagle's head with a shelf of bone
    over each gold eye, its beak great and hooked and yellow; a thick neck in hackles, the breast
    deep in white feathers; the forelegs an eagle's, feathered to the knee, the shanks yellow and
    scaled, four toes to a foot and a black talon on each; great wings of feathers, white coverts
    over golden flight feathers that darken to their tips, barred; behind the shoulders the lion
    (the lion's own sculpt), its hind legs and its paws, the tail with its tuft."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    k = H / 0.499
    P = dict(CATS["lion"], fur=0xc39446, light=0xe6cc94, dark=0x8a6228, mane2=0x4a2a12, mane_on=False)
    dc, colc, kindc, _hc, _mz, _hs = _cat_k(sp, g, P, k, drop=("wingL", "wingR", "ruff"))
    # The lion from behind the shoulders back.
    zcut = zc + 0.05 * Lz
    S = _Shape(g)
    S.d = smax(dc, g.Z - zcut, 0.08)
    lion = S.d.copy()
    fl = vnoise(np.abs(g.X), g.Y, g.Z, 0.03, 81)
    fl2 = vnoise(np.abs(g.X), g.Y * 0.6, g.Z, 0.05, 83)
    # The breast and the shoulders: deep, feathered, swelling into the lion's flanks.
    br = ell(g, (0, cy - 0.04 * H, zc + 0.42 * Lz), (0.98 * W, 1.02 * H, 0.62 * Lz))
    br = smin(br, ell(g, (0, cy + 0.12 * H, zc + 0.12 * Lz), (0.9 * W, 0.9 * H, 0.5 * Lz)), 0.1)
    for sx in (-1, 1):
        br = smin(br, ell(g, (sx * 0.5 * W, cy + 0.4 * H, zc + 0.3 * Lz), (0.45 * W, 0.42 * H, 0.32 * Lz)), 0.08)
    br = br - 0.02 * (fl - 0.5)
    S.add(br, 0.12)
    S.mark("breast", br)
    # The neck rising to the head, its hackles thrown up round it (the ruff).
    Rh, hp, hh = K["beastHead"]
    neck_a = np.array([0.0, cy + 0.35 * H, zc + 0.62 * Lz])
    neck_b = hp + Rh @ np.array([0.0, -0.3 * hh[1], -0.55 * hh[2]])
    nk = cap(g, neck_a, neck_b, 0.52 * W, 0.4 * hh[0])
    hk = vnoise(np.abs(g.X) * 1.0, g.Y * 0.4, g.Z * 0.4, 0.022, 85)
    nk = nk - 0.05 * (hk - 0.5)
    S.add(nk, 0.1)
    S.mark("breast", nk)
    if "ruff" in K:
        _, rp, rh = K["ruff"]
        rf = ell(g, rp + np.array([0.0, 0.0, -0.04]), (rh[0] * 0.8, rh[1] * 0.78, rh[2] * 1.4)) - 0.06 * (hk - 0.5)
        S.add(rf, 0.06)
        S.mark("breast", rf)
    eyes, er, Lh = _eagle_head(S, g, Rh, hp, hh)
    # The forelegs: an eagle's, feathered to the knee, the shank bare and scaled, a foot of four
    # toes (three forward, one back) and a talon on each.
    for side in ("L", "R"):
        up_n, lo_n = "legF%s" % side, "legF%sLo" % side
        if up_n not in info or lo_n not in info:
            continue
        j0, j1 = _limb_ends(info, up_n)
        _, j2 = _limb_ends(info, lo_n)
        r = float(K[up_n][2][0])
        thigh = smin(ell(g, (j0[0], (j0[1] + j1[1]) * 0.5 + 0.1, j0[2] - 0.02), (r * 0.9, (j0[1] - j1[1]) * 0.62, r * 1.0)),
                     cap(g, j0 + np.array([0, 0.1, 0]), j1 + np.array([0, 0.04, 0.02]), r * 0.85, r * 0.62), 0.06)
        thigh = thigh - 0.03 * (fl2 - 0.5)
        S.add(thigh, 0.08)
        S.mark("trouser", thigh)
        F = np.array([j2[0], j2[1], j2[2] - 0.02])
        shank = cap(g, j1 + np.array([0, 0.02, 0.02]), F + np.array([0, 0.06, 0.0]), r * 0.4, r * 0.34)
        S.add(shank, 0.04)
        S.mark("shank", shank)
        sub = _around(g, [F], r * 5.5)
        before = S.d[sub.sl].copy()
        _clawed_foot(S, g, F, np.array([0.0, 0.0, 1.0]), r * 0.52, (-0.55, 0.0, 0.55, math.pi), claw_k=1.6)
        S.mark("shank", np.where(S.d[sub.sl] < before - 1e-6, S.d[sub.sl], INF), sub)
    # The wings, a bird's.
    for n in ("wingL", "wingR"):
        if n not in info:
            continue
        R, pos, half, j, s_, par, kids = info[n]
        th = int(np.argmin(half))
        spn = int(np.argmax(half))
        chd = 3 - spn - th
        sv = pos - j
        sv = sv - R[:, chd] * float(sv @ R[:, chd])
        sv = sv / max(np.linalg.norm(sv), 1e-9)
        cv = R[:, chd] if float(R[:, chd][2]) >= 0 else -R[:, chd]
        Ls = float(np.linalg.norm(pos - j)) + float(half[spn])
        _feather_wing(S, g, j, sv, cv, Ls * 1.02, float(half[chd]), max(g.cell * 0.7, float(half[th]) * 0.36))
    d = S.d
    occ = d < 0
    thr = 0.4 * g.cell
    # Colours: the lion's own behind; the eagle white, its feathers each a shade of its own with a
    # darker edge; the flight feathers gold darkening to brown at their tips, barred.
    col = colc.copy()
    kind = kindc.copy()
    eagle = occ & ~((lion < 0.02) & (S.feat["breast"] > 0.03))
    white = np.array([0.95, 0.94, 0.9])
    fw = _scales(g, np.broadcast_to(white, g.shape + (3,)).copy(), 0.06, seed=87)
    front = eagle & (S.on("breast", 0.05) | S.on("head", 0.03) | S.on("brow", 0.02) | S.on("trouser", 0.04) | S.on("covert", 0.03) | S.on("wingarm", 0.03))
    # (the white runs into the lion's gold at the shoulders in a ragged line)
    seam = (g.Z - (zcut - 0.12) - 0.1 * (fl2 - 0.5)) / 0.18
    gold = np.clip(1.0 - seam, 0.0, 1.0)[..., None]
    col[front] = (fw * (1 - gold) + colc * gold)[front]
    kind[front] = FUR
    flight = occ & (S.on("second", thr) | S.on("primary", thr)) & ~S.on("covert", 0.0)
    q = S.feat.get("quill")
    al = S.feat.get("along")
    if q is not None:
        a = al[flight]
        base = np.array([0.86, 0.68, 0.36])[None, :] * (1 - a[:, None]) + np.array([0.3, 0.2, 0.12])[None, :] * a[:, None]
        sh = 0.9 + 0.2 * hash3(q[flight].astype(float), 0.0, 0.0, 89)
        bar = (np.sin(a * math.pi * 9.0) > 0.55) & (a > 0.15) & (a < 0.85)
        col[flight] = base * sh[:, None] * np.where(bar, 0.72, 1.0)[:, None]
        kind[flight] = FUR
    cov = occ & S.on("covert", thr) & ~flight
    col[cov] = fw[cov] * np.where(S.feat["covrow"][cov] > 0.5, 0.8, 1.0)[:, None]
    sh_ = occ & S.on("shank", thr)
    scl = (np.abs(((g.Y) / 0.04) % 1.0 - 0.5) > 0.36)
    col[sh_] = np.array([0.93, 0.74, 0.22]) * np.where(scl[sh_], 0.8, 1.0)[:, None]
    kind[sh_] = SCALE_KIND
    cl = S.on("claw", thr)
    col[cl] = np.array([0.1, 0.09, 0.08])
    kind[cl] = BONE
    bk = S.on("beak", thr) | S.on("cere", 0.0)
    col[bk] = np.array([0.95, 0.76, 0.2])
    tipz = (g.Y < Lh(0, -0.18, 0)[1]) & (g.Z > Lh(0, 0, 0.85)[2])
    col[bk & tipz] = np.array([0.55, 0.42, 0.2])
    kind[bk] = BONE
    gape = bk & (np.abs(g.Y - Lh(0, -0.14, 0)[1]) < 0.012) & (g.Z < Lh(0, 0, 0.72)[2])
    col[gape] = np.array([0.2, 0.12, 0.08])
    nost = S.on("cere", thr) & (np.abs(np.abs(g.X) - 0.05) < 0.016) & (np.abs(g.Y - Lh(0, 0.2, 0)[1]) < 0.016)
    col[nost] = np.array([0.15, 0.1, 0.06])
    ey = S.on("eye", thr)
    col[ey] = np.array([0.95, 0.68, 0.12])
    kind[ey] = NOSE
    for ec in eyes:
        pu = ey & (np.sqrt((g.Y - ec[1]) ** 2 + (g.Z - ec[2] - er * 0.3) ** 2) < er * 0.45)
        col[pu] = np.array([0.03, 0.02, 0.02])
    br_ = S.on("brow", 0.01) & ~ey
    col[br_] = col[br_] * 0.93
    return d, np.clip(col, 0, 1), kind


SCULPTS["griffin"] = griffin


# ---------- the Phoenix ----------

# The flame, root to tip: crimson, scarlet, orange, amber, gold, and the pale gold of a tip.
FLAME = [(0.0, (0.55, 0.05, 0.04)), (0.25, (0.86, 0.14, 0.05)), (0.5, (1.0, 0.42, 0.07)), (0.74, (1.0, 0.64, 0.14)),
         (0.9, (1.0, 0.82, 0.3)), (1.0, (1.0, 0.94, 0.62))]


def _flame(t):
    """The flame's colour for each of an array of t, 0 (the root: crimson) to 1 (the tip: pale gold)."""
    t = np.clip(np.asarray(t, float), 0.0, 1.0)
    out = np.zeros(t.shape + (3,))
    for (t0, c0), (t1, c1) in zip(FLAME[:-1], FLAME[1:]):
        m = (t >= t0) & (t <= t1)
        w = ((t - t0) / (t1 - t0))[m]
        out[m] = np.array(c0)[None, :] * (1 - w[:, None]) + np.array(c1)[None, :] * w[:, None]
    return out


def _plumage(g, cs, seed):
    """Feathers laid over one another like tiles, their tips pointing back: for every cell where it
    lies along its feather (0 at the root, 1 at the tip), a shade of its own feather's, and how near
    the feather's side edge it is (0 the middle .. 1 the edge)."""
    ax = np.abs(g.X)
    row = g.Z / cs
    r0 = np.floor(row)
    along = row - r0
    cx = ax / cs + 0.5 * (r0 % 2)
    ci = np.floor(cx)
    lat = cx - ci - 0.5
    rnd = hash3(ci, np.floor(g.Y / cs), r0, seed)
    rim = np.clip((np.abs(lat) - 0.36) / 0.14, 0.0, 1.0)
    return 1.0 - along, rnd, rim


def _streamer(S, g, pts, wmax, th, key, vertical=False, roll=0.0):
    """A long feather along the points (a streamer, a crest's plume): a ribbon th thick lying flat
    (its width across, or up and down if `vertical`), narrow at its root, widest about half way, drawn
    out to a point, turned `roll` degrees about its length. Marks `key`; S.feat[key + "_t"] says where along
    its feather each cell is (0 root .. 1 tip)."""
    path = _catmull(pts, g.cell * 1.4)
    n = len(path)
    seg = g.cell * 1.4
    rib = np.full(g.shape, INF, np.float32)
    tt = np.zeros(g.shape, np.float32)
    for i, p_ in enumerate(path):
        t = i / max(1, n - 1)
        w = wmax * (0.3 + 0.7 * math.sin(math.pi * min(1.0, t * 1.05) ** 0.85)) * (1.0 - 0.75 * max(0.0, t - 0.88) / 0.12)
        w = max(w, th * 1.1)
        sub = _around(g, [p_], w + seg * 1.6 + th)
        r = (th, w, seg * 1.7) if vertical else (w, th, seg * 1.7)
        if roll:
            gm = math.radians(roll)
            Rr = np.array([[math.cos(gm), -math.sin(gm), 0.0], [math.sin(gm), math.cos(gm), 0.0], [0.0, 0.0, 1.0]])
            dd = ell_o(sub, p_, Rr, r)
        else:
            dd = ell(sub, p_, r)
        cur = rib[sub.sl]
        better = dd < cur
        rib[sub.sl] = np.where(better, dd, cur)
        tt[sub.sl] = np.where(better, t, tt[sub.sl])
    old = S.feat.get(key)
    mask = rib < (old if old is not None else INF)
    tkey = key + "_t"
    if tkey not in S.feat:
        S.feat[tkey] = np.zeros(g.shape, np.float32)
    S.feat[tkey][mask] = tt[mask]
    S.add(rib)
    S.mark(key, rib)


def phoenix(sp, g):
    """The Phoenix: a great bird of fire on two legs. A deep egg of a body, its breast high and
    its feathers laid like tiles, crimson on the back burning through scarlet and orange to gold on
    the breast; a long neck in a curve to a small eagle's head, a hooked golden beak, a crest of
    plumes swept back from the crown; the thighs feathered, the shanks bare and scaled gold, four
    toes and a dark talon to a foot; two great wings of feathers, crimson coverts over flight
    feathers that run from orange to pale gold at their tips, which glow; and a tail that trails
    behind it in long streamers, five of them, crimson at the root and gold at the tip."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    W, H, Lz = (float(v) for v in bh)
    cy, zc = float(body[1]), float(body[2])
    S = _Shape(g)
    fl = vnoise(np.abs(g.X), g.Y, g.Z, 0.03, 91)
    fl2 = vnoise(np.abs(g.X), g.Y * 0.6, g.Z, 0.05, 93)
    tilt = math.radians(13.0)
    Rt = np.array([[1.0, 0.0, 0.0], [0.0, math.cos(tilt), math.sin(tilt)], [0.0, -math.sin(tilt), math.cos(tilt)]])
    # The body: an egg tipped up in front, the breast deep, the rump tapering to the tail.
    bd = ell_o(g, (0.0, cy + 0.02, zc + 0.04), Rt, (0.34, 0.40, 0.74))
    bd = smin(bd, ell_o(g, (0.0, cy + 0.10, zc + 0.40), Rt, (0.31, 0.38, 0.42)), 0.12)
    bd = smin(bd, ell(g, (0.0, cy - 0.10, zc - 0.45), (0.27, 0.28, 0.42)), 0.12)
    bd = bd - 0.012 * (fl - 0.5)
    S.add(bd)
    S.mark("body", bd)
    # The neck: up from the breast and arched back a little, the head carried forward on it.
    Rh, hp, hh = K["beastHead"]
    jn0, _ = _limb_ends(info, "neck")
    jh = info["beastHead"][3]
    mid = jn0 * 0.5 + jh * 0.5
    npts = _catmull([np.array([0.0, cy + 0.22, zc + 0.30]), jn0 + np.array([0.0, 0.06, 0.0]), mid + np.array([0.0, 0.02, -0.07]), jh + np.array([0.0, 0.0, 0.02])], 0.04)
    nr = [0.17 - 0.085 * i / (len(npts) - 1) for i in range(len(npts))]
    _tube(S, g, npts, nr, 1.0, 0.05, key="neck")
    # The hackles: long pointed feathers thrown back from the base of the neck over the shoulders.
    for sx in (-1.0, 0.0, 1.0):
        a = jn0 + np.array([sx * 0.09, 0.16, 0.06])
        b = jn0 + np.array([sx * 0.22, -0.02, -0.26])
        S.add(cap(g, a, b, 0.045, 0.01), 0.04)
        S.mark("body", cap(g, a, b, 0.045, 0.01))
    # The head: an eagle's, small, the beak hooked.
    eyes, er, Lh = _eagle_head(S, g, Rh, hp, hh)
    # The crest: three long plumes from the crown swept back, a flat ribbon each.
    ax_, up_, f_ = Rh[:, 0], Rh[:, 1], Rh[:, 2]

    def hpt(a, b, c):
        return hp + ax_ * a + up_ * b + f_ * c
    for sx, ln, up in ((0.0, 1.0, 1.0), (-1.0, 0.85, 0.8), (1.0, 0.85, 0.8), (-2.0, 0.6, 0.6), (2.0, 0.6, 0.6)):
        pl = [hpt(sx * 0.035, 0.17, -0.12), hpt(sx * 0.06, 0.30 + 0.06 * up, -0.28), hpt(sx * 0.09, 0.42 * up + 0.1, -0.58 * ln), hpt(sx * 0.12, 0.44 * up + 0.08, -0.95 * ln), hpt(sx * 0.15, 0.32 * up, -1.28 * ln)]
        _streamer(S, g, pl, 0.07, 0.016, "crest", vertical=True)
    # The legs: an eagle's, the thigh in long feathers to the knee, the shank bare and scaled, the foot four toes (three before, one behind) and a talon on each.
    for side in ("L", "R"):
        up_n, lo_n = "legF%s" % side, "legF%sLo" % side
        j0, j1 = _limb_ends(info, up_n)
        _, j2 = _limb_ends(info, lo_n)
        r = float(K[up_n][2][0])
        thigh = smin(ell(g, (j0[0], (j0[1] + j1[1]) * 0.5 + 0.1, j0[2] - 0.02), (r * 0.9, (j0[1] - j1[1]) * 0.62, r * 1.0)),
                     cap(g, j0 + np.array([0, 0.1, 0]), j1 + np.array([0, 0.04, 0.02]), r * 0.85, r * 0.62), 0.06)
        thigh = thigh - 0.03 * (fl2 - 0.5)
        S.add(thigh, 0.08)
        S.mark("trouser", thigh)
        F = np.array([j2[0], j2[1], j2[2] - 0.02])
        shank = cap(g, j1 + np.array([0, 0.02, 0.02]), F + np.array([0, 0.06, 0.0]), r * 0.4, r * 0.34)
        S.add(shank, 0.04)
        S.mark("shank", shank)
        sub = _around(g, [F], r * 5.5)
        before = S.d[sub.sl].copy()
        _clawed_foot(S, g, F, np.array([0.0, 0.0, 1.0]), r * 0.52, (-0.55, 0.0, 0.55, math.pi), claw_k=1.6)
        S.mark("shank", np.where(S.d[sub.sl] < before - 1e-6, S.d[sub.sl], INF), sub)
    # The wings, a bird's, broad, the flight feathers many.
    for n in ("wingL", "wingR"):
        R, pos, half, j, s_, par, kids = info[n]
        th = int(np.argmin(half))
        spn = int(np.argmax(half))
        chd = 3 - spn - th
        sv = pos - j
        sv = sv - R[:, chd] * float(sv @ R[:, chd])
        sv = sv / max(np.linalg.norm(sv), 1e-9)
        cv = R[:, chd] if float(R[:, chd][2]) >= 0 else -R[:, chd]
        Ls = float(np.linalg.norm(pos - j)) + float(half[spn])
        _feather_wing(S, g, j, sv, cv, Ls * 1.02, float(half[chd]), max(g.cell * 0.7, float(half[th]) * 0.36), ns=11, npf=9, taper=0.38, reach=0.55)
    # The tail: five streamers from the rump, the middle one the longest, the others fanned out and drooping, the outer pair flicked up at their ends.
    root = np.array([0.0, cy - 0.10, zc - 0.74])
    plan = [(0.0, [(0.0, 0.0, 0.0), (0.0, -0.10, -0.75), (0.0, -0.32, -1.55), (0.0, -0.50, -2.30), (0.0, -0.50, -2.80)], 0.15, 38.0),
            (1.0, [(0.05, 0.0, 0.0), (0.15, -0.10, -0.70), (0.32, -0.30, -1.35), (0.46, -0.42, -1.95), (0.54, -0.40, -2.40)], 0.13, 58.0),
            (-1.0, [(-0.05, 0.0, 0.0), (-0.15, -0.10, -0.70), (-0.32, -0.30, -1.35), (-0.46, -0.42, -1.95), (-0.54, -0.40, -2.40)], 0.13, -58.0),
            (1.0, [(0.08, 0.0, 0.0), (0.24, -0.06, -0.58), (0.42, -0.12, -1.08), (0.55, -0.10, -1.50), (0.62, 0.0, -1.80)], 0.11, 78.0),
            (-1.0, [(-0.08, 0.0, 0.0), (-0.24, -0.06, -0.58), (-0.42, -0.12, -1.08), (-0.55, -0.10, -1.50), (-0.62, 0.0, -1.80)], 0.11, -78.0)]
    for _, pts, wmax, roll in plan:
        _streamer(S, g, [root + np.array(p) for p in pts], wmax, 0.02, "tail", roll=roll)
    d = S.d
    occ = d < 0
    thr = 0.4 * g.cell
    # Colours. Feathers like tiles over the body, each its own shade and lighter at its tip; the back crimson, the flanks orange, the breast gold.
    along, rnd, rim = _plumage(g, 0.085, 95)
    col = np.zeros(g.shape + (3,))
    kind = np.full(g.shape, FUR, np.uint8)
    tb = 0.26 + 0.62 * np.clip((cy + 0.38 - g.Y) / 0.85, 0.0, 1.0) ** 0.9          # (the back's crimson down to the breast's gold)
    tb = tb + 0.14 * (g.Z - zc) / Lz * np.clip((g.Z - zc) / Lz, 0.0, 1.0)             # (and the forward breast a little brighter)
    tcell = np.clip(tb + 0.30 * (along - 0.5) + 0.16 * (rnd - 0.5), 0.0, 1.0)
    fall = _flame(tcell) * (1.0 - 0.38 * rim)[..., None]
    col[:] = fall
    # The neck and the head: orange to gold, the crown gold.
    nk = occ & S.on("neck", 0.03)
    col[nk] = _flame(np.clip(0.50 + 0.30 * (g.Y[nk] - (cy + 0.3)) / 0.7 + 0.2 * (along[nk] - 0.5) + 0.12 * (rnd[nk] - 0.5), 0, 1)) * (1.0 - 0.3 * rim[nk])[:, None]
    hd = occ & (S.on("head", 0.03) | S.on("brow", 0.02))
    col[hd] = _flame(np.clip(0.72 + 0.15 * (g.Y[hd] - hp[1]) / 0.3 + 0.1 * (rnd[hd] - 0.5), 0, 1))
    br_ = occ & S.on("brow", 0.01)
    col[br_] = col[br_] * 0.9
    bk = occ & (S.on("beak", thr) | S.on("cere", 0.0))
    col[bk] = np.array([1.0, 0.86, 0.34])
    tipz = (g.Y < Lh(0, -0.18, 0)[1]) & (g.Z > Lh(0, 0, 0.85)[2])
    col[bk & tipz] = np.array([0.62, 0.32, 0.1])
    kind[bk] = BONE
    gape = bk & (np.abs(g.Y - Lh(0, -0.14, 0)[1]) < 0.012) & (g.Z < Lh(0, 0, 0.72)[2])
    col[gape] = np.array([0.35, 0.1, 0.05])
    nost = occ & S.on("cere", thr) & (np.abs(np.abs(g.X) - 0.05) < 0.016) & (np.abs(g.Y - Lh(0, 0.2, 0)[1]) < 0.016)
    col[nost] = np.array([0.25, 0.06, 0.03])
    ey = occ & S.on("eye", thr)
    col[ey] = np.array([1.0, 0.8, 0.25])
    kind[ey] = GLOW_KIND
    for ec in eyes:
        pu = ey & (np.sqrt((g.Y - ec[1]) ** 2 + (g.Z - ec[2] - er * 0.3) ** 2) < er * 0.45)
        col[pu] = np.array([0.1, 0.02, 0.01])
        kind[pu] = NOSE
    # The crest: from crimson at its root to pale gold at its tip, the very tips alight.
    cr = occ & S.on("crest", thr)
    ct = S.feat["crest_t"]
    col[cr] = _flame(0.35 + 0.65 * ct[cr])
    kind[cr & (ct > 0.86)] = GLOW_KIND
    # The thighs in feathers that burn to gold at their ends; the shanks bare, scaled gold; the talons dark.
    th_ = occ & S.on("trouser", 0.04)
    col[th_] = _flame(np.clip(0.42 + 0.3 * (along[th_] - 0.5) + 0.14 * (rnd[th_] - 0.5) + 0.35 * np.clip((1.1 - g.Y[th_]) / 0.5, 0, 1), 0, 1)) * (1.0 - 0.3 * rim[th_])[:, None]
    sh_ = occ & S.on("shank", thr) & ~th_
    scl = (np.abs(((g.Y) / 0.04) % 1.0 - 0.5) > 0.36)
    col[sh_] = np.array([1.0, 0.78, 0.22]) * np.where(scl[sh_], 0.78, 1.0)[:, None]
    kind[sh_] = SCALE_KIND
    cl = occ & S.on("claw", thr)
    col[cl] = np.array([0.16, 0.05, 0.03])
    kind[cl] = BONE
    # The wings: the arm and the coverts crimson to scarlet (the rows scalloped), the flight feathers orange at their roots and pale gold at their tips, barred, the tips alight.
    q = S.feat.get("quill")
    al = S.feat.get("along")
    cov = occ & S.on("covert", thr)
    wr = occ & S.on("wingarm", 0.03)
    col[wr] = _flame(0.22 + 0.1 * fl2[wr])
    col[cov] = _flame(0.28 + 0.26 * np.clip((g.Y[cov] - 2.0) / 1.0, 0, 1) + 0.1 * (rnd[cov] - 0.5)) * np.where(S.feat["covrow"][cov] > 0.5, 0.82, 1.0)[:, None]
    flight = occ & (S.on("second", thr) | S.on("primary", thr)) & ~S.on("covert", 0.0)
    if q is not None:
        a = al[flight]
        sh = 0.92 + 0.16 * hash3(q[flight].astype(float), 0.0, 0.0, 97)
        bar = (np.sin(a * math.pi * 8.0) > 0.6) & (a > 0.12) & (a < 0.85)
        col[flight] = _flame(0.40 + 0.58 * a) * sh[:, None] * np.where(bar, 0.8, 1.0)[:, None]
        kind[flight] = FUR
        kind[flight & (al > 0.96)] = GLOW_KIND
    # The tail's streamers: crimson at the root, orange and amber along them, pale gold at the tips, which are alight.
    tl = occ & S.on("tail", thr)
    tt = S.feat["tail_t"]
    col[tl] = _flame(0.1 + 0.9 * tt[tl]) * (0.92 + 0.12 * fl[tl])[:, None]
    kind[tl & (tt > 0.9)] = GLOW_KIND
    # The emissive shader adds over twice the base colour. Reserve the full
    # glow for the eyes and give flight tips the colour of hot amber.
    lit = (kind == GLOW_KIND) & ~ey
    col[lit] *= np.array([.53, .255, .112])
    return d, np.clip(col, 0, 1), kind


SCULPTS["phoenix"] = phoenix


def spider(sp, g):
    """A great spider, a widow: all of it gleaming black chitin. The carapace domed and narrowing
    to the head, a pit at its middle and grooves running out from it; eight eyes on the brow, the
    two great ones in front a dull red; the jaws two swollen bulbs over the fangs, which curve in
    under them, black to their pale points, a feeler beside each. The legs jointed, thick at the
    thigh and tapering to the foot, each joint a knuckle, bristling; the waist a stalk; the belly a
    great gleaming egg, a red streak down its back and the red hourglass under it, the spinnerets
    at its end."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    _, hp, hh = K["beastHead"]
    _, ap, ah = K["abdomen"]
    S = _Shape(g)
    hair = vnoise(np.abs(g.X), g.Y, g.Z, 0.012, 91)
    # The carapace: a dome over the body, narrowing forward into the head.
    cb = ell(g, (0, body[1] + 0.02, body[2] - 0.02), (bh[0] * 0.98, bh[1] * 0.78, bh[2] * 1.0))
    ch = ell(g, (0, hp[1] - 0.04, hp[2] - 0.06), (hh[0] * 0.78, hh[1] * 0.78, hh[2] * 0.95))
    car = smin(cb, ch, 0.12)
    pit = ell(g, (0, body[1] + bh[1] * 0.8, body[2] - 0.05), (0.04, 0.03, 0.06))
    car = smax(car, -pit, 0.02)
    S.add(car)
    S.mark("carapace", car)
    # The eyes: two great ones in front, two over them, two pairs out at the sides.
    eye_d = None
    glow = None
    top = hp[1] - 0.04 + hh[1] * 0.78
    front = hp[2] - 0.06 + hh[2] * 0.95
    for sx in (-1, 1):
        for ex, ey, ez, er, big in ((0.075, -0.07, -0.02, 0.055, True), (0.07, 0.0, -0.09, 0.035, False), (0.16, -0.06, -0.08, 0.04, False), (0.18, 0.0, -0.17, 0.03, False)):
            c = np.array([sx * ex, top + ey - 0.04, front + ez])
            e = ell(g, c, (er, er, er))
            eye_d = e if eye_d is None else np.minimum(eye_d, e)
            if big:
                glow = e if glow is None else np.minimum(glow, e)
    S.add(eye_d, 0.0)
    S.mark("eye", eye_d)
    S.mark("glow", glow)
    # The jaws over the fangs, the fangs curving in under them, a feeler beside each.
    jaw_d = None
    fang_d = None
    for n in ("fangL", "fangR"):
        if n not in info:
            continue
        a, b = _limb_ends(info, n)
        sx = 1.0 if a[0] > 0 else -1.0
        jc = np.array([sx * 0.085, hp[1] - 0.1, hp[2] + hh[2] * 0.62])
        jw = smin(ell(g, jc, (0.085, 0.12, 0.1)), cap(g, jc, a + np.array([0, 0.02, 0.0]), 0.08, 0.06), 0.03)
        jaw_d = jw if jaw_d is None else np.minimum(jaw_d, jw)
        pts = _catmull([a, a + (b - a) * 0.5 + np.array([sx * 0.02, 0.0, 0.05]), b + np.array([-sx * 0.04, 0.04, 0.0])], 0.015)
        fr = np.linspace(0.042, 0.006, len(pts))
        sub = _around(g, pts, 0.08)
        fg = np.full(sub.shape, INF)
        for p_, r_ in zip(pts, fr):
            fg = np.minimum(fg, ell(sub, p_, (r_, r_, r_)))
        S.add(fg, 0.0, sub)
        S.mark("fang", fg, sub)
        S.feat.setdefault("fangtip", np.full(g.shape, INF, np.float32))
        S.feat["fangtip"][sub.sl] = np.minimum(S.feat["fangtip"][sub.sl], np.where(fg < 0.004, np.sqrt((sub.X - pts[-1][0]) ** 2 + (sub.Y - pts[-1][1]) ** 2 + (sub.Z - pts[-1][2]) ** 2), INF))
        # (the feeler: a short leg of its own out beside the jaw)
        p0 = np.array([sx * 0.17, hp[1] - 0.08, hp[2] + hh[2] * 0.45])
        p1 = p0 + np.array([sx * 0.1, 0.06, 0.16])
        p2 = p1 + np.array([sx * 0.02, -0.16, 0.08])
        pal = smin(cap(g, p0, p1, 0.04, 0.032), cap(g, p1, p2, 0.032, 0.03), 0.015)
        pal = smin(pal, ell(g, p2, (0.04, 0.035, 0.045)), 0.01)
        S.add(pal, 0.02)
        S.mark("leg", pal)
    S.add(jaw_d, 0.03)
    S.mark("jaw", jaw_d)
    # The waist and the belly: a great egg, high and round, drawn to a point at the spinnerets.
    S.add(cap(g, (0, body[1] + 0.02, body[2] - bh[2] * 0.9), (0, ap[1] - 0.08, ap[2] + ah[2] * 0.85), 0.07, 0.08), 0.04)
    belly = ell(g, (0, ap[1] + 0.02, ap[2] + 0.02), (ah[0] * 0.98, ah[1] * 1.0, ah[2] * 0.98))
    belly = smin(belly, ell(g, (0, ap[1] - 0.04, ap[2] - ah[2] * 0.62), (ah[0] * 0.55, ah[1] * 0.55, ah[2] * 0.45)), 0.1)
    S.add(belly, 0.06)
    S.mark("belly", belly)
    spin = None
    for sx in (-1, 0, 1):
        c = np.array([sx * 0.035, ap[1] - ah[1] * 0.35, ap[2] - ah[2] * 1.02])
        s_ = ell(g, c, (0.03, 0.03, 0.045))
        spin = s_ if spin is None else np.minimum(spin, s_)
    S.add(spin, 0.01)
    S.mark("spin", spin)
    # The legs: from the side of the body up to the knee and down to the foot, each joint a
    # knuckle; thick at the thigh, tapering to the foot; bristling.
    for n in [p["name"] for p in sp["parts"]]:
        if not (n.startswith("leg") and len(n) == 5 and n + "Lo" in info):
            continue
        j0, j1 = _limb_ends(info, n)
        _, j2 = _limb_ends(info, n + "Lo")
        sx = 1.0 if j1[0] > 0 else -1.0
        r = float(K[n][2][0]) * 1.05
        hip = np.array([sx * bh[0] * 0.82, j0[1] + 0.02, j0[2]])
        knee = j1 + np.array([0.0, 0.03, 0.0])
        mid = knee + (j2 - knee) * 0.52 + np.array([sx * 0.04, 0.0, 0.0])
        foot = j2 + np.array([sx * 0.02, -0.01, 0.0])
        coxa = ell(g, hip + np.array([sx * 0.02, 0.0, 0.0]), (r * 1.25, r * 1.1, r * 1.1))
        femur = cap(g, hip, knee, r * 1.1, r * 0.95)
        tib = cap(g, knee, mid, r * 0.85, r * 0.7)
        meta = cap(g, mid, foot, r * 0.62, r * 0.42)
        kn = np.minimum(ell(g, knee, (r * 1.15, r * 1.15, r * 1.15)), ell(g, mid, (r * 0.85, r * 0.85, r * 0.85)))
        lg = smin(smin(smin(coxa, femur, 0.03), tib, 0.03), meta, 0.02)
        lg = smin(lg, kn, 0.02)
        # (bristles: short spikes over the leg)
        lg = lg - 0.012 * np.clip((hair - 0.62) / 0.38, 0.0, 1.0)
        S.add(lg, 0.04)
        S.mark("leg", lg)
        S.mark("joint", kn)
        cl = cap(g, foot, foot + np.array([sx * 0.04, -0.03, 0.0]), r * 0.3, 0.006)
        S.add(cl, 0.0)
        S.mark("claw", cl)
    d = S.d
    occ = d < 0
    thr = 0.4 * g.cell
    # Colours: gleaming black, a little brown in the legs' joints and the bristles; the red streak
    # and the hourglass; the great eyes a dull red glow, the rest gleaming black beads.
    col = np.zeros(g.shape + (3,))
    sh = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 93)
    col[:] = np.array([0.095, 0.088, 0.1]) * (0.85 + 0.3 * sh[..., None])
    kind = np.full(g.shape, CHITIN_KIND, np.uint8)
    lgm = S.on("leg", thr)
    br = lgm & (hair > 0.8)
    col[br] = np.array([0.13, 0.11, 0.1])
    kind[br] = FUR
    jn = S.on("joint", -0.01) & occ & lgm
    col[jn] = col[jn] * 1.35
    bl = S.on("belly", thr)
    # the red streak down its back, broken into spots
    zs = (g.Z - ap[2]) / ah[2]
    spots = (np.sin(zs * 9.0) > -0.35)
    streak = bl & (np.abs(g.X) < (0.055 + 0.05 * np.clip(1.0 - np.abs(zs + 0.15), 0, 1)) * (0.75 + 0.5 * spots)) & (g.Y > ap[1] + ah[1] * 0.35) & (zs > -0.95) & (zs < 0.8)
    col[streak] = np.array([0.74, 0.07, 0.04])
    # the hourglass underneath
    yb = ap[1] - ah[1] * 0.55
    zz = (g.Z - ap[2]) / (ah[2] * 0.55)
    hg = bl & (g.Y < yb) & (np.abs(zz) < 1.0) & (np.abs(g.X) < 0.05 + 0.2 * np.abs(zz) ** 1.5)
    col[hg] = np.array([0.82, 0.08, 0.05])
    sp_ = S.on("spin", thr)
    col[sp_] = np.array([0.2, 0.12, 0.1])
    gr = S.on("carapace", thr) & ~S.on("eye", thr)
    # (grooves out from the pit over the carapace)
    ang = np.arctan2(g.X, g.Z - (body[2] - 0.05))
    groove = gr & (np.abs(((ang / (2 * math.pi)) * 8.0) % 1.0 - 0.5) > 0.44) & (g.Y > body[1])
    col[groove] = col[groove] * 0.55
    ey = S.on("eye", thr)
    col[ey] = np.array([0.02, 0.02, 0.025])
    kind[ey] = NOSE
    gl = S.on("glow", thr)
    col[gl] = np.array([0.6, 0.06, 0.04])
    kind[gl] = GLOW_KIND
    fg = S.on("fang", thr)
    col[fg] = np.array([0.08, 0.06, 0.05])
    kind[fg] = BONE
    tip = fg & (S.feat["fangtip"] < 0.07)
    col[tip] = np.array([0.82, 0.76, 0.64])
    cl = S.on("claw", thr)
    col[cl] = np.array([0.12, 0.1, 0.08])
    kind[cl] = BONE
    return d, np.clip(col, 0, 1), kind


SCULPTS["spider"] = spider


def _rbox(g, c, ax, half, r):
    """A box with rounded edges: its middle, its three axes (unit), its half sizes along them and
    its edges' radius."""
    dx, dy, dz = g.X - c[0], g.Y - c[1], g.Z - c[2]
    q = [np.abs(dx * a[0] + dy * a[1] + dz * a[2]) - (h - r) for a, h in zip(ax, half)]
    out = np.sqrt(np.maximum(q[0], 0.0) ** 2 + np.maximum(q[1], 0.0) ** 2 + np.maximum(q[2], 0.0) ** 2)
    return out + np.minimum(np.maximum(q[0], np.maximum(q[1], q[2])), 0.0) - r


def _bez(p0, p1, p2, n):
    """Points along a curve from p0 to p2, drawn toward p1."""
    return [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2 for t in np.linspace(0.0, 1.0, n)]


def _sting_tail(S, g, info, sizes, bulb=(0.126, 0.116, 0.15), root_in=0.09, sting_k=1.0):
    """A scorpion's tail on the three parts that carry it and the sting (tail, tail2, tail3 and
    stinger, as they are at rest: curled up over the back toward its foe): two blocks of shell to
    each part, the joint between the two a little out of line so the arch runs round and not in
    three straight lengths; each block rounded at every edge, a little full in its middle, keeled
    along its four edges, a deep crease between it and the next with the joint in it (shallower,
    the smooth skin closed the creases and the tail was a sausage; user). The bulb of venom hangs
    from the last, the sting curving on down and in from it. `sizes`: each block's half width and
    half depth (six). Marks "tail", "keel", "joint", "bulb", "sting"; gives the blocks [(middle,
    way, half length)] and the sting's point."""
    ex = np.array([1.0, 0.0, 0.0])
    def out_of(u):       # (the outside of the curl: the way a block's back faces)
        return np.array([0.0, u[2], -u[1]])
    J0, e1 = _limb_ends(info, "tail")
    _, e2 = _limb_ends(info, "tail2")
    _, e3 = _limb_ends(info, "tail3")
    uA, uB, uC = (e1 - J0) / np.linalg.norm(e1 - J0), (e2 - e1) / np.linalg.norm(e2 - e1), (e3 - e2) / np.linalg.norm(e3 - e2)
    m1 = (J0 + e1) * 0.5 + out_of(uA) * 0.036
    m2 = (e1 + e2) * 0.5 + out_of(uB) * 0.03
    m3 = (e2 + e3) * 0.5 + out_of(uC) * 0.027
    chain = [J0 - uA * root_in, m1, e1, m2, e2, m3, e3]
    NECK = 0.05          # half the gap between two blocks: a crease three cells wide, the joint deep in it
    blocks = []
    for i in range(len(sizes)):
        p0, p1 = chain[i], chain[i + 1]
        u = (p1 - p0) / np.linalg.norm(p1 - p0)
        L = float(np.linalg.norm(p1 - p0))
        nn = out_of(u)
        a, b = sizes[i]
        hl = L * 0.5 - NECK
        mid_ = (p0 + p1) * 0.5
        sub = _around(g, [p0, p1], a + 0.1)
        dx, dy, dz = sub.X - mid_[0], sub.Y - mid_[1], sub.Z - mid_[2]
        qa = dx / a
        qb = (dy * nn[1] + dz * nn[2]) / b
        qc = (dy * u[1] + dz * u[2]) / hl
        blk = ((np.abs(qa) ** 3.4 + np.abs(qb) ** 3.4 + np.abs(qc) ** 3.4) ** (1.0 / 3.4) - 1.0) * min(a, b, hl) * 0.82
        for sa in (-1.0, 1.0):
            for sb in (-1.0, 1.0):
                o = ex * sa * a * 0.7 + nn * sb * b * 0.7
                kl = cap(sub, mid_ - u * hl * 0.55 + o, mid_ + u * hl * 0.55 + o, 0.05, 0.05)
                blk = np.minimum(blk, kl)
                S.mark("keel", kl - 0.006, sub)
        S.add(blk, 0.0, sub)
        S.mark("tail", blk, sub)
        if i > 0:
            ball = ell(sub, p0, (a * 0.5, b * 0.56, b * 0.56))
            S.add(ball, 0.0, sub)
            S.mark("joint", ball, sub)
        blocks.append((mid_, u, hl))
    R_, sp_pos, sh_half, sj, _, _, _ = info["stinger"]
    far = sp_pos + (sp_pos - sj)
    uS = (far - sj) / np.linalg.norm(far - sj)
    thS = math.degrees(math.atan2(uS[1], -uS[2]))
    way = lambda deg: np.array([0.0, math.sin(math.radians(deg)), -math.cos(math.radians(deg))])
    b0 = sj + uS * (bulb[2] * 2.0)
    b1 = b0 + way(thS + 14.0) * 0.12 * sting_k
    b2 = b1 + way(thS + 40.0) * 0.115 * sting_k
    sub = _around(g, [sj, b0, b1, b2], 0.22)
    ballS = ell(sub, sj, (0.078, 0.074, 0.074))
    bl = ell_o(sub, sj + uS * (bulb[2] + 0.04), np.stack([ex, out_of(uS), uS], 1), bulb)
    sting = _chain(sub, [b0 - uS * 0.05, b0, b1, b2], [0.07, 0.06, 0.045, 0.035])
    S.add(ballS, 0.0, sub)
    S.mark("joint", ballS, sub)
    S.add(smin(bl, sting, 0.03), 0.0, sub)
    S.mark("bulb", bl, sub)
    S.mark("sting", sting, sub)
    return blocks, b2


def _sting_tail_paint(S, g, col, kind, blocks, tip, thr, grain, shell, keel, joint, bulb, sting, point, k=SCALE_KIND):
    """A sting's tail's colours (see _sting_tail): its blocks `shell`, darker toward each one's
    two ends where it turns in to its joints, their keels `keel`, the joints `joint`; the bulb;
    the sting `sting` darkening to `point` at its end. A satin sheen (scales'), not a mirror: as
    glass it showed the sky, blue, and the sand."""
    tl = S.on("tail", thr)
    col[tl] = np.array(shell) * (0.94 + 0.12 * grain[tl])[:, None]
    kl_ = S.on("keel", thr) & tl
    col[kl_] = np.array(keel)
    for mid_, u_, hl_ in blocks:
        t_ = np.abs((g.Y - mid_[1]) * u_[1] + (g.Z - mid_[2]) * u_[2]) / hl_
        near_ = tl & (np.sqrt((g.X - mid_[0]) ** 2 + (g.Y - mid_[1]) ** 2 + (g.Z - mid_[2]) ** 2) < hl_ + 0.2) & (t_ > 0.62) & (t_ < 1.3)
        col[near_] = col[near_] * (1.0 - 0.45 * np.clip((t_[near_] - 0.62) / 0.38, 0.0, 1.0))[:, None]
    jn = S.on("joint", thr) & ~tl
    col[jn] = np.array(joint)
    bu = S.on("bulb", thr)
    col[bu] = np.array(bulb) * (0.9 + 0.2 * grain[bu])[:, None]
    st = S.on("sting", thr) & ~bu
    dts = np.sqrt((g.X - tip[0]) ** 2 + (g.Y - tip[1]) ** 2 + (g.Z - tip[2]) ** 2)
    ks = np.clip(1.0 - dts[st] / 0.26, 0.0, 1.0)[:, None] ** 0.6
    col[st] = np.array(sting) * (1 - ks) + np.array(point) * ks
    for m in (tl, jn, bu, st):
        kind[m] = k


def scorpion(sp, g):
    """A great scorpion as it stands to fight (user: it has to look like a scorpion, and its tail
    is curled in toward its foe). Flat and broad: the head shield with its two eyes on a knob, the
    back in seven plates each over the next, a notch at its side between every two. The tail thick,
    five blocks of shell with a joint between each, keeled along their edges, arched up over the
    back and forward, the bulb of venom hanging from the last over the head and the sting curving
    on down and in from it. The arms in two joints out to the claws: a slim hand and two long
    fingers bowed toward each other, toothed inside, dark at their points. Eight thin legs the
    colour of sand spread out to its sides, each up to a knee and down to the ground in joints:
    drawn on the two parts that are the leg (data/beasts.json: its thigh from the hip up and out
    to the knee, its shin from there down to the sand), so what is struck there is the leg."""
    info = _part_info(sp)
    K = parts_of(sp)
    _, body, bh = K["beastBody"]
    _, hp, hh = K["beastHead"]
    W, H, Lz = (float(v) for v in bh)
    S = _Shape(g)
    ex = np.array([1.0, 0.0, 0.0])
    up = np.array([0.0, 1.0, 0.0])
    cell = g.cell
    # --- the body: a low dome over a flat belly, widest behind its middle ---
    yc = float(body[1]) - 0.005
    zr, zf = float(body[2] - Lz) - 0.03, float(hp[2] + hh[2]) - 0.02
    zc0 = float(hp[2] - hh[2]) - 0.02                 # the head shield's rear edge: the back's plates from here
    zt = float(body[2] - Lz) + 0.02                   # ... to here, where the tail begins
    kz = [zr, zr + 0.19, zr + 0.49, zr + 0.84, 0.40, zc0, 0.85, 1.02, zf]
    Wz = np.interp(g.Z, kz, [0.22, 0.37, 0.47, 0.50, 0.49, 0.46, 0.42, 0.37, 0.30])
    HU = [0.14, 0.18, 0.20, 0.20, 0.20, 0.21, 0.235, 0.165, 0.085]     # (the shield low at its front edge)
    Hu = np.interp(g.Z, kz, HU)
    Hd = np.interp(g.Z, kz, [0.10, 0.125, 0.13, 0.13, 0.13, 0.13, 0.12, 0.09, 0.07])
    nplate = 7
    Lp = (zc0 - zt) / nplate
    sp_ = (zc0 - g.Z) / Lp
    on_back = (sp_ > -0.02) & (sp_ < nplate)
    frac = sp_ - np.floor(sp_)
    edge_d = np.minimum(frac, 1.0 - frac) * Lp        # how far from the line between two plates (metres)
    # (each plate rises to its rear edge, over the next one's front; a notch at the side between them)
    Hu = Hu + np.where(on_back, 0.032 * (frac - 0.55), 0.0)
    Wz = Wz - np.where(on_back, 0.04 * np.exp(-(edge_d / 0.03) ** 2), 0.0)
    hh_ = np.where(g.Y > yc, Hu, Hd)
    pw = np.where(g.Y > yc, 2.7, 2.2)
    rho = (np.abs(g.X / Wz) ** pw + np.abs((g.Y - yc) / hh_) ** pw) ** (1.0 / pw)
    trunk = (rho - 1.0) * np.minimum(Wz, hh_) * 0.85
    trunk = smax(trunk, np.abs(g.Z - (zr + zf) * 0.5) - (zf - zr) * 0.5, 0.07)
    S.add(trunk)
    S.mark("trunk", trunk)
    # The knob on the head shield, its two eyes on it.
    ey_z = float(hp[2]) + 0.0
    y_top = yc + float(np.interp(ey_z, kz, HU))
    S.add(ell(g, (0.0, y_top - 0.012, ey_z), (0.085, 0.04, 0.09)), 0.03)
    eyes = np.minimum(ell(g, (0.048, y_top + 0.01, ey_z + 0.015), (0.033, 0.03, 0.033)), ell(g, (-0.048, y_top + 0.01, ey_z + 0.015), (0.033, 0.03, 0.033)))
    S.add(eyes)
    S.mark("eye", eyes)
    # Its jaws under the shield's front edge: two short pincers.
    jaws = None
    for sx in (-1.0, 1.0):
        j_ = cap(g, (sx * 0.088, yc - 0.01, zf - 0.09), (sx * 0.078, yc - 0.045, zf + 0.085), 0.062, 0.044)
        jaws = j_ if jaws is None else np.minimum(jaws, j_)
    S.add(jaws, 0.02)
    S.mark("jaw", jaws)
    # --- the arms and the claws ---
    tips = []
    for side in ("L", "R"):
        an, cn = "arm" + side, "claw" + side
        if an not in info or cn not in info:
            continue
        a0, a1 = _limb_ends(info, an)
        c0, c1 = _limb_ends(info, cn)
        sx = 1.0 if a1[0] > 0 else -1.0
        da = (a1 - a0) / max(np.linalg.norm(a1 - a0), 1e-9)
        outw = np.cross(up, da) * sx
        el = (a0 + a1) * 0.5 + outw * 0.07
        sub = _around(g, [a0, el, a1], 0.2)
        arm = smin(cap(sub, a0, el, 0.08, 0.088), cap(sub, el, a1, 0.09, 0.08), 0.02)
        arm = np.minimum(arm, np.minimum(ell(sub, a0, (0.092, 0.092, 0.092)), ell(sub, el, (0.1, 0.1, 0.1))))
        arm = np.minimum(arm, ell(sub, a1, (0.086, 0.086, 0.086)))
        S.add(arm, 0.03, sub)
        S.mark("arm", arm, sub)
        S.mark("ball", np.minimum(ell(sub, el, (0.1, 0.1, 0.1)), ell(sub, a1, (0.086, 0.086, 0.086))), sub)
        Lc = float(np.linalg.norm(c1 - c0))
        dc = (c1 - c0) / max(Lc, 1e-9)
        inn = -np.cross(up, dc) * sx
        Rm = np.stack([inn, up, dc], 1)
        sub = _around(g, [c0, c1, c0 + inn * 0.24, c0 - inn * 0.26, c1 + inn * 0.24, c1 - inn * 0.26], 0.12)
        hand = ell_o(sub, c0 + dc * 0.19, Rm, (0.14, 0.104, 0.235))
        # (the fingers bowed apart and in again to their points: a slot between them the whole way)
        fx = _bez(c0 + dc * 0.3 + inn * 0.085, c0 + dc * 0.6 + inn * 0.22, c0 + dc * (Lc - 0.01) + inn * 0.055, 11)
        mv = _bez(c0 + dc * 0.28 - inn * 0.095, c0 + dc * 0.58 - inn * 0.235, c0 + dc * (Lc - 0.03) - inn * 0.055, 11)
        rr = [0.058 - 0.024 * (i / 10.0) ** 1.1 for i in range(11)]
        fingers = np.minimum(_chain(sub, fx, rr), _chain(sub, mv, rr))
        claw = smin(hand, fingers, 0.035)
        S.add(claw, 0.0, sub)
        S.mark("hand", hand, sub)
        S.mark("finger", fingers, sub)
        tips += [fx[-1], mv[-1]]
    # --- the legs: thin, in joints, spread out to its sides ---
    stiff = []
    for n in [p["name"] for p in sp["parts"]]:
        if not (n.startswith("leg") and len(n) == 5 and n + "Lo" in info):
            continue
        j0, k1 = _limb_ends(info, n)            # its hip, its knee
        _, f1 = _limb_ends(info, n + "Lo")      # the end of its shin
        sx = 1.0 if j0[0] > 0 else -1.0
        # The sand it stands on: the lowest of its shin's box (the body rides so high: Beast, ride_adj).
        Rl, pl, hl = info[n + "Lo"][:3]
        ground = float(pl[1] - (np.abs(Rl[1, :]) * hl * 0.95).sum())
        along = (f1 - k1) / np.linalg.norm(f1 - k1)
        side = np.cross(np.cross(along, up), along)       # out of the shin's line, upward: its ankle stands out of it
        side /= np.linalg.norm(side)
        r0 = j0 + np.array([-sx * 0.02, -0.02, 0.0])      # (its root in the body's side: cut off, the end of the stump)
        r1 = j0 + (k1 - j0) * 0.2 + np.array([0.0, -0.027, 0.0])
        an_ = k1 + (f1 - k1) * 0.5 + side * 0.045
        ft = np.array([f1[0], ground + 0.036, f1[2]])
        sub = _around(g, [r0, k1, an_, ft], 0.12)
        thigh = np.minimum(cap(sub, r0, r1, 0.066, 0.06), cap(sub, r1, k1, 0.057, 0.048))
        thigh = np.minimum(thigh, ell(sub, k1, (0.056, 0.056, 0.056)))
        shin = np.minimum(cap(sub, k1, an_, 0.047, 0.04), cap(sub, an_, ft, 0.04, 0.035))
        shin = np.minimum(shin, ell(sub, an_, (0.045, 0.045, 0.045)))
        S.add(np.minimum(thigh, shin), 0.0, sub)
        S.mark("leg", np.minimum(thigh, shin), sub)
        S.mark("knee", np.minimum(ell(sub, k1, (0.056, 0.056, 0.056)), ell(sub, an_, (0.045, 0.045, 0.045))), sub)
        S.mark("toe", ell(sub, ft, (0.05, 0.05, 0.05)), sub)
        # (Hard shell in joints: each piece turns stiff on the next, no skin run on over the joint.)
        stiff += [n, n + "Lo"]
    # --- the tail: six blocks of shell arched up over the back, the bulb and the sting ---
    blocks, b2 = _sting_tail(S, g, info, [(0.18, 0.152), (0.178, 0.15), (0.174, 0.147), (0.168, 0.143), (0.16, 0.137), (0.152, 0.131)])
    d = S.d
    occ = d < 0
    thr = 0.5 * cell
    # --- its colours (after the animal: a dark shell, the claws redder, the legs the colour of
    # sand): the back grey-brown, each plate's rear edge and the notches dark, a paler line down
    # its middle; the head shield darker; pale under it; the tail dark chestnut, its keels
    # lighter and beaded, its joints nearly black; the bulb red-brown, the sting black at its
    # point; the hands red, the fingers darker to black points, their teeth pale. A satin sheen
    # (scales'), not a mirror (as glass it showed the sky and the sand, a balloon); the legs dull.
    grain = vnoise(np.abs(g.X), g.Y, g.Z, 0.05, 95)
    col = np.zeros(g.shape + (3,))
    kind = np.full(g.shape, SCALE_KIND, np.uint8)
    back_c = np.array([0.45, 0.335, 0.24])
    col[:] = back_c * (0.92 + 0.16 * grain[..., None])
    tr = S.on("trunk", thr * 3.0)
    kind[tr] = FUR      # (the back and the shield dull, grained: only the tail and the claws shine)
    topside = tr & (g.Y > yc - 0.02)
    shield = topside & (g.Z > zc0)
    col[shield] = np.array([0.37, 0.255, 0.18]) * (0.92 + 0.16 * grain[shield])[:, None]
    seam = topside & on_back & (edge_d < 0.02)
    col[seam] = col[seam] * 0.45
    rim = topside & on_back & (frac > 0.72) & ~seam
    col[rim] = col[rim] * 1.12
    mid = topside & (np.abs(g.X) < 0.03) & (g.Z < zc0 - 0.02) & ~seam
    col[mid] = col[mid] * 1.22
    groove = shield & (np.abs(g.X) < 0.02) & (g.Z > ey_z + 0.1)
    col[groove] = col[groove] * 0.6
    under = tr & (g.Y < yc - 0.07)
    col[under] = np.array([0.46, 0.35, 0.24]) * (0.92 + 0.16 * grain[under])[:, None]
    # (three small eyes at each front corner of the shield)
    for sx in (-1.0, 1.0):
        for k_ in range(3):
            wz = zf - 0.075 - 0.045 * k_
            wx = float(np.interp(wz, kz, [0.22, 0.37, 0.47, 0.50, 0.49, 0.46, 0.42, 0.37, 0.30])) * 0.86
            dot = occ & (np.abs(g.X - sx * wx) < cell * 0.55) & (np.abs(g.Z - wz) < cell * 0.55) & (g.Y > yc + 0.06) & (d > -cell * 0.9) & (g.Y < yc + 0.06 + cell * 1.2)
            col[dot] = np.array([0.03, 0.03, 0.03])
            kind[dot] = NOSE
    jw = S.on("jaw", thr) & (g.Y < yc + 0.01) & (g.Z > zf - 0.07)
    col[jw] = np.array([0.5, 0.25, 0.14]) * (0.9 + 0.2 * grain[jw])[:, None]
    jt = jw & (g.Z > zf + 0.03)
    col[jt] = np.array([0.2, 0.1, 0.07])
    am = S.on("arm", thr)
    col[am] = np.array([0.43, 0.215, 0.14]) * (0.9 + 0.2 * grain[am])[:, None]
    bl_ = S.on("ball", thr) & am
    col[bl_] = col[bl_] * 0.72
    hd = S.on("hand", thr)
    col[hd] = np.array([0.6, 0.26, 0.14]) * (0.9 + 0.2 * grain[hd])[:, None]
    fg = S.on("finger", thr) & ~hd
    col[fg] = np.array([0.5, 0.2, 0.115]) * (0.9 + 0.2 * grain[fg])[:, None]
    for tp in tips:
        dtp = np.sqrt((g.X - tp[0]) ** 2 + (g.Y - tp[1]) ** 2 + (g.Z - tp[2]) ** 2)
        nearm = fg & (dtp < 0.2)
        k_ = np.clip(1.0 - dtp[nearm] / 0.2, 0.0, 1.0)[:, None] ** 0.7
        col[nearm] = col[nearm] * (1 - k_) + np.array([0.13, 0.06, 0.05]) * k_
    lg = S.on("leg", thr)
    col[lg] = np.array([0.8, 0.66, 0.38]) * (0.93 + 0.14 * grain[lg])[:, None]
    kn = S.on("knee", thr) & lg
    col[kn] = np.array([0.62, 0.47, 0.25])
    to = S.on("toe", thr) & lg
    col[to] = np.array([0.5, 0.36, 0.2])
    kind[lg] = NOSE
    _sting_tail_paint(S, g, col, kind, blocks, b2, thr, grain, (0.44, 0.225, 0.15), (0.58, 0.32, 0.2), (0.13, 0.075, 0.06), (0.56, 0.27, 0.13), (0.42, 0.18, 0.1), (0.09, 0.045, 0.04))
    ey = S.on("eye", thr)
    col[ey] = np.array([0.03, 0.03, 0.03])
    kind[ey] = NOSE
    return d, np.clip(col, 0, 1), kind, {"stiff": stiff}


SCULPTS["scorpion"] = scorpion
