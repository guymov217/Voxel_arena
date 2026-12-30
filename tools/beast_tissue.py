"""Bake the cut faces of the fine tissue between each sculpt and its damage grid.

Run from the repository root with numpy and scipy. Keep the shipped skin, its
attachment points and every combat index. A cell follows its nearest damage
voxel. Only faces between DIFFERENT owners can ever be exposed in a cut.
"""
import argparse
import base64
import csv
import json
import zlib
from pathlib import Path

import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import beast_sculpts as BS
import gen_fine_beasts as G

ROOT = Path("data")
DEST = ROOT / "beast_tissue.json"


def world(p, xyz):
    return (np.array(p["pos"]) + ((xyz - np.array(p["grid"])) *
            (.01375 * p["scale"])) @ BS.quat_m(p["rot"]).T)


def volumes(name, sp):
    grid = G.world_grid(sp)
    shape = BS.SCULPTS[name](sp, grid)
    field = shape[0]
    shells = shape[3].get("shells", {}) if len(shape) > 3 else {}
    drawing = json.loads((ROOT / "fine_beasts" / (name + ".json")).read_text())["parts"]
    # Don't give one limb the insides of a different limb in the same box.
    points, owners = [], []
    for i, p in enumerate(sp["parts"]):
        xyz = np.array(p["voxels"], int)[:, :3]
        points.append(world(p, 2 * xyz + 1))
        owners.extend([i] * len(xyz))
    tree = cKDTree(np.concatenate(points))
    owners = np.array(owners)
    for i, p in enumerate(sp["parts"]):
        part = p["name"]
        pd = drawing[part]
        skin = np.array(pd["cells"]).reshape(-1, G.CELL)
        low, size, at, owner, native = lattice(p, skin, 2, pd)
        surface = owner >= 0
        pos = world(p, at + .5)
        signed = G.sample(shells.get(part, field), grid, pos) / (.01375 * p["scale"])
        # Erosion excludes the outermost layer including hair, teeth and
        # ornamental ridges. Enclosed cavities use the shipped skin as truth.
        deep = nd.binary_erosion((signed < 0).reshape(size)).ravel()
        inside = nd.binary_fill_holes(surface.reshape(size)).ravel() & ~surface
        if part not in shells:
            idx = np.flatnonzero(deep & ~inside & ~native & ~surface)
            deep[idx] &= owners[tree.query(pos[idx])[1]] == i
        extra = (inside | deep) & ~native & ~surface
        depth = np.where(signed > -2.6, 2, 3)
        yield p, (low, size, at, owner, native, extra, depth, surface)


def lattice(p, skin, res, pd):
    dims = np.array(p["grid"])
    low = np.minimum(0, skin[:, :3].min(0)) - 1
    high = np.maximum(dims * res, skin[:, :3].max(0) + 1) + 1
    size = tuple(high-low)
    at = np.indices(size).reshape(3, -1).T + low
    vox = np.array(p["voxels"], int)[:, :3]
    index = np.full(tuple(dims), -1, int)
    index[tuple(vox.T)] = np.arange(len(vox))
    owner = np.full(size, -1, int)
    owner[tuple((skin[:, :3]-low).T)] = index[tuple(skin[:, 3:6].T)]
    coarse = at // res
    ok = ((coarse >= 0) & (coarse < dims)).all(1)
    sub = np.array(pd["sub"]).reshape(dims)
    native = np.zeros(len(at), bool)
    if res == 2:
        bit = (at[ok] % 2) @ [2, 4, 8]
        native[ok] = ((sub[tuple(coarse[ok].T)] >> bit) & 3) != 0
    else:
        native[ok] = sub[tuple(coarse[ok].T)] != 0
    return low, size, at, owner.ravel(), native


def head(p, data):
    cells = np.array(data["cells"], int)
    skin = cells[:, [0, 1, 2, 6, 7, 8]]
    keep = np.zeros(p["grid"], int)
    keep[tuple(np.array(data["keep"]).T)] = 1
    low, size, at, owner, native = lattice(p, skin, 3, {"sub": keep})
    surface = owner >= 0
    inside = nd.binary_fill_holes((surface | native).reshape(size)).ravel()
    extra = inside & ~surface & ~native
    return low, size, at, owner, native, extra, np.full(len(at), 3), surface


def encode(p, volume, res, *, mapped=False):
    low, size, at, owner, native, extra, depth, surface = volume
    vox = np.array(p["voxels"], int)[:, :3]
    n = len(vox)
    use = (native | extra) & ~surface
    if not mapped:
        owner[use] = cKDTree((vox + .5) * res).query(at[use] + .5)[1]
    assert (owner[extra] >= 0).all()
    # The same cut read in reverse gives the surface of a detached piece.
    # Store the disjoint boundary of each damage voxel, keyed by the voxel
    # removed. The game needn't visit hidden tissue on an intact creature.
    records = []
    ix = np.arange(len(at)).reshape(size)
    for axis in range(3):
        for step in [-1, 1]:
            nb = np.roll(ix, step, axis).ravel()
            hit = ((extra | extra[nb]) & ~surface & (owner != owner[nb]) &
                   (owner >= 0) & (owner[nb] >= 0))
            a = at[hit] + 64
            assert ((a >= 0) & (a < 256)).all()
            # Layer 0 = original cell next to the new tissue, usually already
            # drawn by FineBody. Never substitute a new layer for an organ.
            layer = np.where(extra[hit], depth[hit], 0)
            packed = a @ [1, 256, 65536] + (layer << 24)
            records.append(np.stack((owner[nb[hit]], owner[hit], packed), axis=1))
    rows = np.unique(np.concatenate(records), axis=0)
    if not len(rows):
        return None
    # Reverse links, complemented to distinguish them, are for cut-off
    # pieces. They allow the same lookup without scanning the entire limb.
    rev = rows[rows[:, 2] >= (1 << 24)][:, [1, 0, 2]]
    rev[:, 2] = ~rev[:, 2]
    rows = np.concatenate([rows, rev])
    rows = rows[np.argsort(rows[:, 0], kind="stable")]
    starts = n + 1 + 2 * np.r_[0, np.cumsum(np.bincount(rows[:, 0], minlength=n))]
    raw = np.r_[starts, rows[:, 1:].ravel()].astype("<i4").tobytes()
    return [n, len(raw), base64.b64encode(zlib.compress(raw, 6)).decode()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.report:
        args.report.mkdir(parents=True, exist_ok=True)
    beasts = json.loads((ROOT / "beasts.json").read_text())
    beasts.update(json.loads((ROOT / "beasts_myth.json").read_text()))
    output, report = {}, []

    def bake(key, p, volume, res):
        low, size, at, owner, native, extra, depth, surface = volume
        encoded = encode(p, volume, res)
        if encoded:
            output.setdefault(key, {})[p["name"]] = encoded
        report.append([key, p["name"], len(p["voxels"]), int(surface.sum()),
                       int(extra.sum()), int((extra & (owner < 0)).sum())])
        if args.report and p["name"] in ("beastBody", "head"):
            np.savez_compressed(args.report / (key + ".npz"), at=at, owner=owner,
                                native=native, extra=extra, depth=depth, skin=surface)

    for name in ["bull"] + [k for k in beasts if k != "bull"]:
        sp = beasts[name]
        for p, volume in volumes(name, beasts[sp.get("as", name)]):
            bake(name, p, volume, 2)
        print(name, sum(r[4] for r in report if r[0] == name), flush=True)
    body = json.loads((ROOT / "body.json").read_text())["parts"]
    skull = next(p for p in body if p["name"] == "head")
    builds = json.loads((ROOT / "fine_body.json").read_text())["builds"]
    for f in sorted(ROOT.glob("fine_head_*.json")):
        key = f.stem.removeprefix("fine_head_")
        data = json.loads(f.read_text())
        assert data["grid"] == skull["grid"] and data["res"] == 3
        bake(key, skull, head(skull, data), 3)
        build = builds[{"medusa": "champion", "talos": "titan"}.get(key, key)]
        for p in body:
            if p is skull:
                continue
            pd = build["parts"][p["name"]]
            skin = np.array(pd["cells"], int).reshape(-1, G.CELL)
            low, size, at, owner, native = lattice(p, skin, 2, pd)
            surface = owner >= 0
            solid = (surface | native).reshape(size)
            extra = nd.binary_fill_holes(solid).ravel() & ~solid.ravel()
            depth = np.where(nd.distance_transform_edt((~surface).reshape(size)).ravel() < 2.6, 2, 3)
            bake(key, p, (low, size, at, owner, native, extra, depth, surface), 2)
    if args.report:
        with (args.report / "audit.csv").open("w") as out:
            writer = csv.writer(out)
            writer.writerow(["model", "part", "damage_voxels", "skin", "new_tissue", "unassigned"])
            writer.writerows(report)
    result = json.dumps(output, separators=(",", ":")) + "\n"
    if args.check:
        assert result == DEST.read_text(), "stale tissue, regenerate with tools/beast_tissue.py"
    else:
        DEST.write_text(result)


if __name__ == "__main__":
    main()
