"""Offline checks for the shipped Hydra and Cerberus. No artist tools, Git or renderer needed."""
import base64
import hashlib
import itertools
import json
import math
import struct
import unittest
from pathlib import Path

if __package__:
    from .test_dragon_sculpt import components
else:
    from test_dragon_sculpt import components


DATA = Path(__file__).resolve().parents[1] / "data"
HEADS = {
    "cerberus": {"beastHead", "headL", "headR"},
    "hydra": {"beastHead", "head1", "head2", "head3", "head4"},
}

# Physical reference from 800aff7, keyed by part name. The old files had no
# contact field: reproduce FineBody._mask_for on the OLD skin before hashing.
# Set a byte for each nonzero sub voxel (xyz // 2) and each in-bounds skin
# cell (xyz // 4), flatten with x fastest, then encode the bytes as base64.
# Do not recompute contacts from the new visual shells.
REFERENCE = {
    "cerberus": {
        "sub": "ad548677b37350b7ca08257ee2bf08c6aa51e9b777a6f5751d6b6504ced6d8c6",
        "contact": "2800c8ef4322a1bd5c1e56b1fe9ce920180812545cf5d9c06dc62803fe1763e6",
        "owners": "ea6561cdae40dfe23d3668352c6d840024b6c0b00d624313bb821398de0fc8ff",
    },
    "hydra": {
        "sub": "e9de417162dbee2fd7ee6c7969ec9036350958ba5c2566039cffe1b549d249b8",
        "contact": "194db5a2365d83e713359b3bd646c8b3652091e97fdff3449dd09c8f2ac1e40f",
        "owners": "0836141103b2e0180f1e56a482e262daecd423ce2e045eb807f1228d13378440",
    },
}


def digest(fields):
    canonical = json.dumps(fields, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode("ascii")).hexdigest()


def raw(layer, key):
    return base64.b64decode(layer[key], validate=True)


class PackSculpt(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        beasts = json.loads((DATA / "beasts.json").read_text())
        cls.rigs, cls.parts, cls.cells = {}, {}, {}
        for species in HEADS:
            cls.rigs[species] = {p["name"]: p for p in beasts[species]["parts"]}
            parts = json.loads((DATA / f"fine_beasts/{species}.json").read_text())["parts"]
            cls.parts[species] = parts
            cls.cells[species] = {name: list(zip(*[iter(p["cells"])] * 9, strict=True))
                                  for name, p in parts.items()}

    def test_damage_and_contacts_match_original_rigs(self):
        for species, parts in self.parts.items():
            rig = self.rigs[species]
            with self.subTest(species=species):
                self.assertEqual(set(parts), set(rig))
                # Preserve voxel order, coordinates and kind, while allowing recoloring.
                owners = {name: [v[:3] + v[4:] for v in p["voxels"]] for name, p in rig.items()}
                self.assertEqual(digest(owners), REFERENCE[species]["owners"])
                for field in ("sub", "contact"):
                    self.assertEqual(digest({n: p[field] for n, p in parts.items()}),
                                     REFERENCE[species][field], field)

    def test_each_surface_is_connected_and_attached_to_damage_voxels(self):
        for species, parts in self.cells.items():
            for name, cells in parts.items():
                with self.subTest(species=species, part=name):
                    rig = self.rigs[species][name]
                    parents = {tuple(v[:3]) for v in rig["voxels"]}
                    self.assertTrue(all(c[3:6] in parents for c in cells))
                    points = {c[:3] for c in cells}
                    self.assertEqual(len(points), len(cells))
                    # The two collar clasps may meet over the breast. Each
                    # half must be whole, whether joined or drawn separately.
                    if species == "cerberus" and name == "collar":
                        self.assertIn(components(points), (1, 2))
                        for left in (True, False):
                            self.assertEqual(components(p for p in points if (p[0] < rig["grid"][0]) == left), 1)
                    else:
                        self.assertEqual(components(points), 1)

    def test_each_hinge_keeps_a_whole_chin_and_two_stationary_eyes(self):
        for species, heads in HEADS.items():
            parts = self.parts[species]
            self.assertEqual({n for n, p in parts.items() if "jaw" in p}, heads)
            for name in sorted(heads):
                with self.subTest(species=species, part=name):
                    cells = self.cells[species][name]
                    jaw = raw(parts[name], "jaw")
                    self.assertEqual(len(jaw), len(cells))
                    self.assertEqual(set(jaw), {0, 1})
                    for moving in (0, 1):
                        self.assertEqual(components(c[:3] for c, j in zip(cells, jaw) if j == moving), 1)
                    eyes = [c[:3] for c in cells if (c[8] >> 24) & 63 == 12]
                    self.assertEqual(components(eyes), 2)
                    middle = self.rigs[species][name]["grid"][0]
                    for left in (True, False):
                        self.assertEqual(components(p for p in eyes if (p[0] < middle) == left), 1)
                    self.assertFalse(any(j for c, j in zip(cells, jaw) if (c[8] >> 24) & 63 == 12))
                    # The hound has lower canines. The viper's teeth and horns stay on the skull.
                    tooth_slots = {j for c, j in zip(cells, jaw) if (c[8] >> 24) & 63 == 6}
                    self.assertEqual(tooth_slots, {0, 1} if species == "cerberus" else {0})

    def test_coats_contacts_and_smooth_corners_follow_their_own_grids(self):
        offsets = tuple(itertools.product((0, 1), repeat=3))
        for species, parts in self.parts.items():
            for name, part in parts.items():
                with self.subTest(species=species, part=name):
                    rig = self.rigs[species][name]
                    cells = self.cells[species][name]
                    self.assertEqual(rig["grid"], [2 * d for d in rig["dims"]])
                    self.assertEqual(len(part["sub"]), math.prod(rig["grid"]))
                    contact = raw(part, "contact")
                    self.assertEqual(len(contact), math.prod(rig["dims"]))
                    self.assertTrue(set(contact) <= {0, 1})
                    fine, classic = raw(part, "scales"), raw(part, "classic_scales")
                    self.assertEqual(len(fine), 4 * len(cells))
                    self.assertEqual(len(classic), 4 * len(part["sub"]))
                    self.assertFalse(any(fine[3::4]) or any(classic[3::4]))
                    for cell, (rgb,) in zip(cells, struct.iter_unpack("<I", fine)):
                        if (cell[8] >> 24) & 63 in (6, 7, 9, 12):
                            self.assertEqual(rgb, cell[8] & 0xffffff)
                    self.assertEqual(len(raw(part, "sw")), 2 * len(cells))
                    self.assertEqual(len(raw(part, "st")), len(cells))
                    corners = {(x + dx, y + dy, z + dz)
                               for x, y, z, *_ in cells for dx, dy, dz in offsets}
                    flags = raw(part, "sn")
                    self.assertEqual(len(flags), (len(corners) + 7) // 8)
                    self.assertLessEqual(int.from_bytes(flags, "little").bit_length(), len(corners))
                    self.assertEqual(len(raw(part, "sv")), 5 * sum(b.bit_count() for b in flags))


if __name__ == "__main__":
    unittest.main()
