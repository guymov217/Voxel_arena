"""Bake playable human cut faces in *sculpt* coordinates, after FineBody.k_at.

Run from the project root with numpy and scipy. The native sub-voxels are
radially warped onto the sculpt, whereas surface cells already inhabit it.
Rasterize the actual boxes before checking for air under the skin. Store only
faces that can become visible when two damage cells separate.
"""
import argparse
import json

import numpy as np
from scipy import ndimage as nd

from beast_tissue import ROOT, encode, lattice
from gen_fine_body import FV, _k_at
from gladiator_head_tissue import bake as heads

DEST = ROOT / "gladiator_tissue.json"


def volume(part, data):
    cells = np.array(data["cells"]).reshape(-1, 9)
    low, size, at, owner, raw = lattice(part, cells, 2, data)
    grid = np.array(part["grid"])
    surface = owner >= 0
    # Match the rounded profile stored in the shipped data. Each level is
    # one fine cell high. Only horizontal axes expand radially.
    local = at + .5 - grid
    k = _k_at(np.array(data["k"]), -(grid[1] + data["lo"][1]) * FV, *(local.T * FV))
    scale = np.stack((k, np.ones(len(k)), k), axis=1)
    inverse = np.floor((local / scale + grid) / 2).astype(int).clip(0, grid - 1)
    index = np.full(grid, -1, int)
    index[tuple(np.array(part["voxels"], int)[:, :3].T)] = np.arange(len(part["voxels"]))
    parent = index[tuple(inverse.T)]
    native = np.zeros(size, bool)
    src = at[raw]
    projected = local[raw] * scale[raw] + grid
    code = np.array(data["sub"]).reshape(grid)[tuple((src // 2).T)]
    layer = (code >> ((src % 2) @ [2, 4, 8])) & 3
    extent = scale[raw] * np.where(layer == 1, .485, .5)[:, None]
    base = np.floor(projected).astype(int)
    # k is clamped to [0.25, 3]. Rounding to the nearest cell leaves
    # at most two additional candidate centers on either side.
    for dx in range(-2, 3):
        for dz in range(-2, 3):
            q = base + (dx, 0, dz)
            ok = (np.abs(q + .5 - projected) <= extent + 1e-7).all(1)
            ok &= ((q >= low) & (q < low + size)).all(1)
            native[tuple((q[ok] - low).T)] = True
            # The actual supporting voxel wins over an inverse estimate.
            parent[np.ravel_multi_index((q[ok] - low).T, size)] = index[tuple((src[ok] // 2).T)]
    native = native.ravel()
    solid = (surface | native).reshape(size)
    extra = nd.binary_fill_holes(solid).ravel() & ~solid.ravel()
    layer = np.where(nd.distance_transform_edt((~surface).reshape(size)).ravel() <= 2, 2, 3)
    mask = (extra | native) & ~surface
    owner[mask] = parent[mask]
    assert (owner[mask] >= 0).all()
    assert not (nd.binary_fill_holes((owner >= 0).reshape(size)).ravel() & (owner < 0)).any()
    return low, size, at, owner, native, extra, layer, surface


def bake():
    result = heads()
    builds = json.loads((ROOT / "fine_body.json").read_text())["builds"]
    parts = json.loads((ROOT / "body.json").read_text())["parts"]
    for build in ("hero", "champion", "brute"):
        result["body_" + build] = tables = {}
        for part in parts:
            name = part["name"]
            if name == "head":
                continue
            vol = volume(part, builds[build]["parts"][name])
            encoded = encode(part, vol, 2, mapped=True)
            if encoded:
                tables[name] = encoded
            print(build, name, "surface", vol[-1].sum(), "added", vol[5].sum())
    return json.dumps(result, separators=(",", ":")) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    if parser.parse_args().check:
        assert bake() == DEST.read_text(), "stale cut faces, run tools/gladiator_tissue.py"
    else:
        DEST.write_text(bake())
