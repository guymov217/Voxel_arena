#!/usr/bin/env python3
"""The Phoenix's body (data/beasts_myth.json, "phoenix"): a firebird, not a griffin in red. A great
bird of prey that stands on two taloned legs, a long neck in a curve to a small crested head with a
hooked beak, two great feathered wings raised in a V, a long tail that trails behind it in streamers.
Parts follow the ostrich's layout (a bird on two legs: beastBody, neck, beastHead, legFL/FR with
legFLLo/FRLo the shins) and the griffin's wings and tail, so Beast's gait, flight, necks, wings and
tails work unchanged. Its voxels (hit, wound and cut as any beast's) are only a flame-coloured
body, laid with the skeleton (tools/gen_beast_bones.py); how it is drawn is its sculpt
(tools/beast_sculpts.py, phoenix -> data/fine_beasts/phoenix.json).

    python3 tools/gen_phoenix.py            (rewrites the Phoenix in data/beasts_myth.json)

numpy."""
import json
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_beast_bones as GB

SCALE = 2.2
V = 0.0275 * SCALE          # one voxel of a part's grid, metres
rng = random.Random(11)

# The stats it had as a griffin's body in another colour (the entry's, kept); what is new is its body.
STATS = {"name": "The Phoenix", "scale": SCALE, "grow": 1.2, "height": 0.727, "ai": "hunter", "speed": 8.5, "bite": 28, "lunge": 7.0,
         "lungeUp": 2.2, "stalkRadius": 3.2, "cooldown": 1.7, "maul": False, "flies": True, "breath": "fire", "breathRange": 5.0,
         "harmless": False, "multiHead": False, "mult": 0.6, "fur": 0xD9501C, "toughness": 1.35, "rebirth": True, "voice": "griffin", "bleeds": "fire", "bloodless": True}


def quat_x(deg):
    a = math.radians(deg) / 2
    return [math.sin(a), 0, 0, math.cos(a)]


def quat_z(deg):
    a = math.radians(deg) / 2
    return [0, 0, math.sin(a), math.cos(a)]


def quat_m(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def sd_ell(W, c, r):
    d = (W - np.array(c)) / np.array(r)
    return (np.sqrt((d * d).sum(1)) - 1.0) * min(r)


def sd_cap(W, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    a = np.array(a, float)
    b = np.array(b, float)
    ab = b - a
    t = np.clip(((W - a) @ ab) / float(ab @ ab), 0.0, 1.0)
    p = a + t[:, None] * ab
    return np.sqrt(((W - p) ** 2).sum(1)) - (ra + (rb - ra) * t)


def lerp(c0, c1, t):
    t = np.clip(t, 0.0, 1.0)[:, None]
    return np.array(c0)[None, :] * (1 - t) + np.array(c1)[None, :] * t


# The flame: from a crimson mantle through scarlet and orange to the gold of the tips.
CRIMSON = (0.62, 0.06, 0.04)
SCARLET = (0.86, 0.14, 0.05)
ORANGE = (1.0, 0.42, 0.07)
AMBER = (1.0, 0.62, 0.12)
GOLD = (1.0, 0.82, 0.28)
PALE = (1.0, 0.93, 0.6)


def pack(rgb):
    out = []
    for c in rgb:
        r, g, b = (min(255, max(0, int(round(v * 255)))) for v in c)
        out.append((r << 16) | (g << 8) | b)
    return out


class Part:
    def __init__(self, name, label, grid, pos, rot=(0, 0, 0, 1), mass=1.0, mult=1.0, parent=None, joint=None, leg=False, lower=False,
                 head=False, bite=False, jaw=None, wing=0, root=False):
        self.d = {"name": name, "label": label, "dims": [g // 2 for g in grid], "mass": mass, "mult": mult, "parent": parent,
                  "pos": [round(float(v), 4) for v in pos], "rot": [round(float(v), 4) for v in rot], "pa": None, "ca": None,
                  "leg": leg, "lower": lower, "head": head, "bite": bite, "jaw": jaw, "wing": wing, "point": False,
                  "grid": list(grid), "scale": SCALE, "splay": 0, "root": None, "voxels": []}
        self.grid = grid
        self.pos = np.array(pos, float)
        self.R = quat_m(rot)
        self.joint = joint
        self.root = root

    def centres(self):
        g = np.array(self.grid)
        idx = np.indices(self.grid).reshape(3, -1).T
        local = (idx + 0.5 - g / 2.0) * V
        return idx, self.pos + local @ self.R.T

    def fill(self, inside, colour):
        idx, W = self.centres()
        m = inside(W)
        cols = colour(W[m], idx[m])
        vox = []
        for (i, j, k), c in zip(idx[m], pack(cols)):
            vox.append([int(i), int(j), int(k), c, 0])
        self.d["voxels"] = vox

    def hang(self, parent):
        """Its joint (world) laid as the parent's anchor and its own."""
        J = np.array(self.joint, float)
        self.d["pa"] = [round(float(v), 4) for v in (parent.R.T @ (J - parent.pos)) / SCALE]
        self.d["ca"] = [round(float(v), 4) for v in (self.R.T @ (J - self.pos)) / SCALE]
        if self.root:
            self.d["root"] = list(self.d["ca"])


def noise(idx, amp=0.07):
    return np.array([1.0 + amp * (rng.random() * 2 - 1) for _ in range(len(idx))])[:, None]


def build():
    parts = []
    # ---- the body: a deep egg, the breast forward and high, the rump tapering to the tail ----
    B = np.array([0.0, 1.60, 0.0])
    body = Part("beastBody", "Phoenix body", [16, 18, 28], B, mass=140, mult=0.6)

    def body_in(W):
        e1 = sd_ell(W, (0, 1.62, 0.02), (0.40, 0.44, 0.72))
        e2 = sd_ell(W, (0, 1.68, 0.40), (0.37, 0.42, 0.42))
        e3 = sd_ell(W, (0, 1.50, -0.42), (0.30, 0.30, 0.40))
        return np.minimum(np.minimum(e1, e2), e3) <= 0

    def body_col(W, idx):
        t = (W[:, 1] - 1.2) / 0.9
        c = lerp(AMBER, SCARLET, t) * noise(idx)
        return np.clip(c, 0, 1)
    body.fill(body_in, body_col)
    parts.append(body)

    # ---- the neck: up and forward from the breast ----
    d_n = np.array([0.0, math.cos(math.radians(35)), math.sin(math.radians(35))])
    Jn = np.array([0.0, 1.90, 0.44])
    Ln = 16 * V
    Jh = Jn + d_n * Ln
    neck = Part("neck", "Phoenix neck", [6, 16, 6], Jn + d_n * Ln / 2, quat_x(35), mass=8, joint=Jn, root=True)

    def neck_in(W):
        return sd_cap(W, Jn - d_n * 0.08, Jh, 0.17, 0.125) <= 0

    def neck_col(W, idx):
        t = (W[:, 1] - Jn[1]) / (Ln * d_n[1])
        return np.clip(lerp(ORANGE, AMBER, t) * noise(idx), 0, 1)
    neck.fill(neck_in, neck_col)
    parts.append(neck)

    # ---- the head: small, an eagle's, the beak hooked; the crest is its sculpt's ----
    Hc = Jh + np.array([0.0, 0.08, 0.36])
    head = Part("beastHead", "Phoenix head", [8, 8, 14], Hc, mass=16, mult=1.2, parent="neck", joint=Jh, head=True, bite=True,
                jaw={"from": 0.7, "y": 0.36})

    def head_in(W):
        sk = sd_ell(W, Hc + np.array([0, 0.02, -0.12]), (0.20, 0.20, 0.27))
        face = sd_ell(W, Hc + np.array([0, -0.02, 0.1]), (0.15, 0.15, 0.22))
        beak = sd_cap(W, Hc + np.array([0, 0.0, 0.2]), Hc + np.array([0, -0.1, 0.40]), 0.085, 0.02)
        return np.minimum(np.minimum(sk, face), beak) <= 0

    def head_col(W, idx):
        t = (W[:, 2] - (Hc[2] - 0.4)) / 0.8
        return np.clip(lerp(AMBER, GOLD, t) * noise(idx, 0.05), 0, 1)
    head.fill(head_in, head_col)
    parts.append(head)

    # ---- the legs: an eagle's, long, feathered thighs and bare shanks, a foot of toes ----
    legs = []
    for side, sx in (("L", -1.0), ("R", 1.0)):
        H = np.array([sx * 0.22, 1.24, 0.06])
        K = np.array([sx * 0.22, 0.64, 0.10])
        F = np.array([sx * 0.22, 0.04, 0.14])
        up = Part("legF" + side, "Phoenix %s thigh" % ("left" if sx < 0 else "right"), [6, 10, 6], (H + K) / 2, mass=4.5, leg=True, joint=H)

        def up_in(W, H=H, K=K):
            return sd_cap(W, H + np.array([0, 0.02, 0]), K, 0.17, 0.12) <= 0

        def up_col(W, idx):
            return np.clip(lerp(AMBER, ORANGE, (W[:, 1] - 0.64) / 0.6) * noise(idx), 0, 1)
        up.fill(up_in, up_col)
        lo = Part("legF" + side + "Lo", "Phoenix %s shin" % ("left" if sx < 0 else "right"), [4, 10, 6], (K + F) / 2, mass=3.5, leg=True, lower=True, parent="legF" + side, joint=K)

        def lo_in(W, K=K, F=F, sx=sx):
            shank = sd_cap(W, K, F + np.array([0, 0.03, -0.02]), 0.085, 0.065)
            toes = None
            for dx, dz in ((0.0, 0.30), (-0.09, 0.24), (0.09, 0.24), (0.0, -0.14)):
                t = sd_cap(W, F + np.array([0, 0.03, 0]), F + np.array([dx, 0.015, dz]), 0.04, 0.025)
                toes = t if toes is None else np.minimum(toes, t)
            return np.minimum(shank, toes) <= 0

        def lo_col(W, idx):
            return np.clip(np.array(GOLD)[None, :] * noise(idx, 0.06), 0, 1)
        lo.fill(lo_in, lo_col)
        legs += [(up, lo)]
    # ---- the wings: raised in a V, broad, the leading edge along the arm ----
    wings = []
    half = 18 * V
    for side, sx in (("L", -1.0), ("R", 1.0)):
        Jw = np.array([sx * 0.28, 1.98, 0.22])
        tilt = 43.0
        c = Jw + half * np.array([sx * math.cos(math.radians(tilt)), math.sin(math.radians(tilt)), 0.0])
        w = Part("wing" + side, "Phoenix %s wing" % ("left" if sx < 0 else "right"), [36, 4, 20], c, quat_z(sx * tilt), mass=8,
                 parent="beastBody", joint=Jw, wing=int(sx), root=True)

        def w_in(W, w=w, sx=sx):
            # (its own frame: u out from the root along the span, v along the chord, front +, y through the plane)
            loc = (W - w.pos) @ w.R
            u = half + sx * loc[:, 0]
            v = loc[:, 2]
            y = loc[:, 1]
            L = 2 * half
            t = np.clip(u / L, 0, 1)
            front = 0.28 - 0.21 * t
            back = -0.50 + 0.42 * t ** 1.4
            thick = 0.11 - 0.05 * t
            return (u >= 0) & (u <= L) & (v <= front) & (v >= back) & (np.abs(y) <= thick)

        def w_col(W, idx, w=w, sx=sx):
            loc = (W - w.pos) @ w.R
            t = (half + sx * loc[:, 0]) / (2 * half)
            v = loc[:, 2]
            base = lerp(SCARLET, GOLD, t * 1.2)
            base = np.where((v < -0.2)[:, None], lerp(ORANGE, PALE, t * 1.1), base)
            return np.clip(base * noise(idx), 0, 1)
        w.fill(w_in, w_col)
        wings.append(w)
    # ---- the tail: it trails behind in streamers (the sculpt's), the parts only the quill of them ----
    Rt = np.array([0.0, 1.52, -0.72])
    a1, a2 = math.radians(20), math.radians(8)
    t1 = np.array([0.0, -math.sin(a1), -math.cos(a1)])
    L1 = 16 * V
    tail = Part("tail", "Phoenix tail", [8, 6, 16], Rt + t1 * L1 / 2, quat_x(-20), mass=8, parent="beastBody", joint=Rt)
    T1 = Rt + t1 * L1
    t2 = np.array([0.0, -math.sin(a2), -math.cos(a2)])
    L2 = 22 * V
    tail2 = Part("tail2", "Phoenix tail streamers", [12, 6, 22], T1 + t2 * L2 / 2, quat_x(-8), mass=5, parent="tail", joint=T1, root=True)

    def tail_in(W, T=tail):
        loc = (W - T.pos) @ T.R
        z = loc[:, 2]
        t = (T.grid[2] * V / 2 - z) / (T.grid[2] * V)         # 0 at the root end, 1 at the far end
        wd = 0.05 + 0.13 * t
        return (np.abs(loc[:, 0]) <= wd) & (np.abs(loc[:, 1]) <= 0.07)

    def tail_col(W, idx):
        return np.clip(lerp(CRIMSON, ORANGE, (idx[:, 2] * -1.0 + 16.0) / 16.0) * noise(idx), 0, 1)
    tail.fill(tail_in, tail_col)

    def tail2_in(W, T=tail2):
        loc = (W - T.pos) @ T.R
        z = loc[:, 2]
        t = (T.grid[2] * V / 2 - z) / (T.grid[2] * V)
        # (three quills fanned: the middle one and one a side, a few voxels thick)
        mid = np.abs(loc[:, 0]) <= 0.06
        side = np.abs(np.abs(loc[:, 0]) - (0.07 + 0.20 * t)) <= 0.05
        return (mid | side) & (np.abs(loc[:, 1]) <= 0.05)

    def tail2_col(W, idx):
        return np.clip(lerp(ORANGE, PALE, (-idx[:, 2] + 22.0) / 22.0) * noise(idx), 0, 1)
    tail2.fill(tail2_in, tail2_col)

    order = [body, neck, head]
    for up, lo in legs:
        order += [up, lo]
    order += wings + [tail, tail2]
    parents = {"neck": body, "beastHead": neck, "tail": body, "tail2": tail, "wingL": body, "wingR": body}
    for up, lo in legs:
        parents[up.d["name"]] = body
        parents[lo.d["name"]] = up
    for p in order[1:]:
        par = parents[p.d["name"]]
        p.d["parent"] = par.d["name"]
        p.hang(par)
    return [p.d for p in order]


def main():
    entry = dict(STATS)
    entry["parts"] = build()
    # The skeleton and the muscle, as every other beast's (tools/gen_beast_bones.py).
    GB.lay({"phoenix": entry})
    path = "data/beasts_myth.json"
    myth = json.load(open(path))
    myth["phoenix"] = entry
    rows = []
    for key, e in myth.items():
        flat = ", ".join("%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in e.items() if k != "parts")
        txt = "\t%s: {\n\t\t%s" % (json.dumps(key), flat)
        if "parts" in e:
            txt += ",\n\t\t\"parts\": " + json.dumps(e["parts"], separators=(",", ":"))
        rows.append(txt + "\n\t}")
    with open(path, "w") as fh:
        fh.write("{\n" + ",\n".join(rows) + "\n}\n")
    n = sum(len(p["voxels"]) for p in entry["parts"])
    print("phoenix: %d parts, %d voxels" % (len(entry["parts"]), n))
    for p in entry["parts"]:
        print("  %-10s %5d voxels  pos %s  pa %s ca %s" % (p["name"], len(p["voxels"]), p["pos"], p["pa"], p["ca"]))


if __name__ == "__main__":
    main()
