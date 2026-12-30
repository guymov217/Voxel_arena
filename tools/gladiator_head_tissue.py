"""Bake concealed anatomy under each playable face, independently of cosmetics."""
import json

from beast_tissue import ROOT, encode, head


def bake():
    """Return cut-face tables keyed by the nose selected in FineHead._nose_for."""
    body = json.loads((ROOT / "body.json").read_text())["parts"]
    skull = next(p for p in body if p["name"] == "head")
    data = json.loads((ROOT / "fine_head.json").read_text())
    assert data["grid"] == skull["grid"] and data["res"] == 3
    # A beard, a braid or hair under a helmet should never grow tissue.
    # Start from the bare face and apply the same cell deltas as FineHead.
    result = {}
    for name, change in {"broad": {"drop": [], "add": []}, **data["noses"]}.items():
        drop = {tuple(xyz) for xyz in change["drop"]}
        cells = [c for c in data["cells"] if tuple(c[:3]) not in drop] + change["add"]
        volume = head(skull, {"cells": cells, "keep": data["keep"]})
        records = encode(skull, volume, data["res"])
        assert records and records[0] == len(skull["voxels"])
        result["head_" + name] = {"head": records}
    return result
