#!/usr/bin/env python3
"""Flesh under every creature's drawn body (user: no part of a creature may be hollow, inside or
out). A creature is drawn by its sculpt (tools/beast_sculpts.py, laid on its voxels by
tools/gen_fine_beasts.py) and struck and cut by its voxels (data/beasts.json); where the sculpt
draws a body the voxels do not fill, its skin is a shell over nothing: a gorilla's trunk was
drawn 16 to 50 cm beyond its flesh over half its skin, its rump, its belly, its shoulders; a
wolf's, a hyena's, a goat's a fifth or more of theirs. A blade went through that into the air, and
a wound under it bared a void with the hide hanging over it.

For every sculpted species and every fleshy part of it: each empty cell of the part's own grid
whose centre lies inside the body the sculpt draws, and which the part's voxels are nearer to than
any other part's, gets a voxel of flesh, if it joins the part's voxels (a chain of such cells,
six neighbours); the beast's own voxels are never moved or taken away, the new ones are appended
after them, so every index (a scar, a wound, a save) stays. What they bury is flesh as the rest
under the skin is (the colours of tools/gen_beast_bones.py: a surface voxel of fur buried under the
new ones becomes muscle; a bone, an eye, a tooth keeps its own), and the new voxels on the
surface wear the nearest surface voxel's colour. Horns, tusks, spines, stingers, fangs, claws and
what is only hair (a beard, a tuft, a plume, a crest, a ruff) are left as they are. Two passes: a cell
nearer the voxels of the first pass is given on the second. A trunk's rows that had no voxel at all
(a gorilla's rump: seven rows, and three at its chest) have none of the skeleton the other rows have
(tests/test_beast_anatomy.gd wants bone in half of a trunk's rows): the spine and the pelvis the rule of
tools/gen_beast_bones.py gives them is laid on the new voxels of those rows, and on no other.

    python3 tools/grow_beasts.py [--check] species [species ...]      (rewrites data/beasts.json, data/beasts_myth.json)

Then the sculpts are laid on the new voxels: python3 tools/gen_fine_beasts.py data/fine_beasts species ...
A species is named, never "all": growing every creature at once (6d541a2) was taken back whole (the owner's wounds
and the multi-headed creatures: README, "Nothing hollow, taken back whole"), and a species is grown again only
when it has been looked at walking, biting and turned, from every side, before and after. Grown so far: the lion (the gorilla was grown too, and taken back to its model as it was before #439, at the owner's word).
numpy."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beast_sculpts as BS
import gen_beast_bones as GB
import gen_fine_beasts as G

FLESH = 0x9E1B1B
FLESH2 = 0x6E0F0F
BONE = 0xE8E0C8
SKIP = ("horn", "tusk", "spines", "stinger", "fang", "claw", "beard", "tuft", "plume", "ruff", "crest", "tongue", "tailfin", "collar")
DEPTH = 0.1          # how far inside the sculpt (of a voxel) the middle of an empty cell lies to be filled
PASSES = 2
STEPS6 = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]


def skipped(p):
    n = p["name"].lower()
    return any(s in n for s in SKIP)


def occupancy(p):
    gp = np.array(p["grid"], int)
    occ = np.zeros(tuple(gp), bool)
    for q in p["voxels"]:
        occ[q[0], q[1], q[2]] = True
    return occ


def _shift(a, d):
    out = np.zeros_like(a)
    src = [slice(None)] * 3
    dst = [slice(None)] * 3
    for ax in range(3):
        k = d[ax]
        if k > 0:
            src[ax] = slice(0, -k)
            dst[ax] = slice(k, None)
        elif k < 0:
            src[ax] = slice(-k, None)
            dst[ax] = slice(0, k)
    out[tuple(dst)] = a[tuple(src)]
    return out


def buried(occ):
    """Which cells of `occ` have a voxel on all six sides."""
    b = occ.copy()
    for st in STEPS6:
        b &= _shift(occ, st)
    return b


def contains(q, w):
    """Which of the world points `w` [n, 3] lie in the box of part `q` (its grid)."""
    gq = np.array(q["grid"], float)
    vq = 0.0275 * float(q["scale"])
    loc = (w - np.array(q["pos"], float)) @ BS.quat_m(q["rot"])
    return np.all(np.abs(loc) < gq * vq * 0.5, axis=1)


def candidates(sp, g, d, own, pi):
    """The empty cells of part `pi`'s grid to give flesh: the middle inside the sculpt, some of it this part's (the nearest part's: or a part's whose own box does not reach it,
    where this part's does: the shoulders' caps, over the arms' boxes and out of the trunk's), and joined to what it has."""
    p = sp["parts"][pi]
    gp = np.array(p["grid"], int)
    v = 0.0275 * float(p["scale"])
    h = v / 2
    R = BS.quat_m(p["rot"])
    pos = np.array(p["pos"], float)
    occ = occupancy(p)
    n2 = gp * 2
    ii = np.stack(np.meshgrid(*[np.arange(k) for k in n2], indexing="ij"), -1).reshape(-1, 3)
    w = pos + ((ii + 0.5 - n2 * 0.5) * h) @ R.T
    dd = G.sample(d, g, w).reshape(tuple(n2))
    ni = G.nearest(g, w)
    ow = own[ni[:, 0], ni[:, 1], ni[:, 2]]
    # (a half-cell the nearest part's box does not reach is this part's if its box does)
    mineflat = ow == pi
    for qi in np.unique(ow):
        if qi == pi or qi < 0:
            continue
        sel = ow == qi
        mineflat[sel] = ~contains(sp["parts"][qi], w[sel])
    ow = ow.reshape(tuple(n2))
    mineflat = mineflat.reshape(tuple(n2))
    eight = lambda a: a.reshape(gp[0], 2, gp[1], 2, gp[2], 2)
    mid = eight(dd).mean(axis=(1, 3, 5))
    mine = eight((dd < 0) & mineflat).sum(axis=(1, 3, 5))
    cand = (mid < -DEPTH * v) & (mine >= 1) & ~occ
    # joined to the voxels it has (a chain of such cells, six neighbours)
    reach = occ.copy()
    for _ in range(80):
        nxt = reach.copy()
        for st in STEPS6:
            nxt |= _shift(reach, st) & cand
        if (nxt == reach).all():
            break
        reach = nxt
    return reach & ~occ


def mates(sp):
    """Each part's pair on the other side (the same place mirrored, the same grid), or itself."""
    parts = sp["parts"]
    out = []
    for i, p in enumerate(parts):
        m = i
        for j, q in enumerate(parts):
            if abs(q["pos"][0] + p["pos"][0]) < 1e-3 and abs(q["pos"][1] - p["pos"][1]) < 1e-3 and abs(q["pos"][2] - p["pos"][2]) < 1e-3 and q["grid"] == p["grid"]:
                m = j
                break
        out.append(m)
    return out


def turned_like_world(p):
    """Whether the part's own x runs along the world's (its mirror is the world's)."""
    R = BS.quat_m(p["rot"])
    return abs(abs(R[0, 0]) - 1.0) < 1e-3


def lum(c):
    return (0.2126 * (c >> 16 & 255) + 0.7152 * (c >> 8 & 255) + 0.0722 * (c & 255)) / 255.0


def colour_in(p, add, old_occ):
    """The new voxels of part `p` ([x, y, z, colour, bone]) and the recolouring of what they bury (in place)."""
    new_occ = old_occ | add
    was = buried(old_occ)
    now = buried(new_occ)
    head = "head" in p["name"].lower()
    # the surface the part had: its colours, the nearest of them to a new voxel on the outside
    outer = [q for q in p["voxels"] if not was[q[0], q[1], q[2]] and not q[4] and q[3] not in (FLESH, FLESH2, BONE) and not (head and lum(q[3]) < 0.06)]
    for q in p["voxels"]:
        if now[q[0], q[1], q[2]] and not was[q[0], q[1], q[2]] and not q[4] and q[3] not in (FLESH, FLESH2, BONE) and not (head and lum(q[3]) < 0.06):
            q[3] = FLESH if (q[0] + q[1] * 3 + q[2] * 5) % 3 else FLESH2
    pts = np.argwhere(add)
    oc = np.array([[q[0], q[1], q[2]] for q in outer], float) if outer else None
    news = []
    for x, y, z in pts:
        if now[x, y, z] or oc is None:
            c = FLESH if (x + y * 3 + z * 5) % 3 else FLESH2
        else:
            j = int(((oc - np.array([x, y, z], float)) ** 2).sum(1).argmin())
            c = outer[j][3]
        news.append([int(x), int(y), int(z), int(c), 0])
    return news


def skeleton_in_new_rows(p, n_old):
    """The bones tools/gen_beast_bones.py lays in a trunk, on the voxels grown into rows the trunk had none in (in place); how many."""
    vox = p["voxels"]
    old_rows = {v[2] for v in vox[:n_old]}
    dep = GB.depth_of(vox, p["grid"])
    bones = GB.trunk_bones(vox, dep)
    n = 0
    for v in vox[n_old:]:
        key = (v[0], v[1], v[2])
        if v[2] in old_rows or key not in bones:
            continue
        v[4] = 1
        if dep[key] > 0:
            v[3] = GB.BONE
        n += 1
    return n


def grow(name, sp, check=False):
    """`sp`'s parts grown in place; the report [(part, voxels before, added)]."""
    parts = sp["parts"]
    g = G.world_grid(sp)
    d, col, kind = BS.SCULPTS[name](sp, g)[:3]
    before = [len(p["voxels"]) for p in parts]
    for _ in range(PASSES):
        own, vid = G.labels(sp, g)
        if name in G.ADOPT_ISLANDS:
            own, vid, _m = G.adopt_islands(sp, g, d, own, vid, *G.ADOPT_ISLANDS[name])
        add = []
        for pi, p in enumerate(parts):
            add.append(None if skipped(p) else candidates(sp, g, d, own, pi))
        # the two sides alike, and a part on the beast's middle alike across it
        mate = mates(sp)
        sym = []
        for pi, p in enumerate(parts):
            a = add[pi]
            if a is None:
                sym.append(None)
                continue
            m = mate[pi]
            if m != pi and add[m] is not None:
                a = a | add[m][::-1, :, :]
            elif m == pi and abs(p["pos"][0]) < 1e-3 and turned_like_world(p):
                a = a | a[::-1, :, :]
            sym.append(a & ~occupancy(p))
        total = 0
        for pi, p in enumerate(parts):
            a = sym[pi]
            if a is None or not a.any():
                continue
            news = colour_in(p, a, occupancy(p))
            total += len(news)
            p["voxels"].extend(news)
        if total == 0:
            break
    for i, p in enumerate(parts):
        if p.get("parent") is None and p["name"].lower() == "beastbody" and len(p["voxels"]) > before[i]:
            n = skeleton_in_new_rows(p, before[i])
            if n:
                print("     %s: %d voxels of bone in the rows grown" % (p["name"], n))
    return [(p["name"], before[i], len(p["voxels"]) - before[i]) for i, p in enumerate(parts)]


def write_myth(path, myth):
    rows = []
    for key, e in myth.items():
        flat = ", ".join("%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in e.items() if k != "parts")
        txt = "\t%s: {\n\t\t%s" % (json.dumps(key), flat)
        if "parts" in e:
            txt += ",\n\t\t\"parts\": " + json.dumps(e["parts"], separators=(",", ":"))
        rows.append(txt + "\n\t}")
    with open(path, "w") as fh:
        fh.write("{\n" + ",\n".join(rows) + "\n}\n")


def main(args):
    check = "--check" in args
    only = [a for a in args if not a.startswith("--")]
    if not only:
        print("name the species to grow (python3 tools/grow_beasts.py lion): not every creature at once, see the docstring")
        return
    raw = json.load(open("data/beasts.json"))
    myth = json.load(open("data/beasts_myth.json"))
    beasts = dict(raw)   # (the same species dicts: grown in place, written back where they came from)
    for name, e in myth.items():
        if "parts" in e:
            beasts[name] = e
    for name, sp in beasts.items():
        if name not in BS.SCULPTS or (only and name not in only):
            continue
        rep = grow(name, sp, check)
        tot = sum(r[1] for r in rep)
        add = sum(r[2] for r in rep)
        print("== %s: %d voxels + %d (%.0f%%)" % (name, tot, add, 100.0 * add / max(1, tot)), flush=True)
        for r in rep:
            if r[2]:
                print("     %-12s %5d + %4d" % (r[0], r[1], r[2]))
    if check:
        return
    with open("data/beasts.json", "w") as fh:
        fh.write(json.dumps(raw, separators=(",", ":")))
    write_myth("data/beasts_myth.json", myth)
    print("written data/beasts.json, data/beasts_myth.json")


if __name__ == "__main__":
    main(sys.argv[1:])
