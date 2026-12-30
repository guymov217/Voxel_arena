"""Offline checks for the shipped multi-part sculpts. No artist tools, Git or renderer needed."""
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
    "manticore": {"beastHead"},
}

# Physical references from 800aff7 (Cerberus, Hydra) and 79da37c (Griffin,
# Manticore, Chimera), keyed by part name. The original files had no
# contact field: reproduce FineBody._mask_for on the OLD skin before hashing.
# Set a byte for each nonzero sub voxel (xyz // 2) and each in-bounds skin
# cell (xyz // 4), flatten with x fastest, then encode the bytes as base64.
# Do not recompute contacts from the new visual shells.
REFERENCE = {
    "griffin": {
        "sub": "8f378b98b8ef2c4b9e1e99289fd390b8bb388179c2f052dfc1b53cd261d61591",
        "contact": "c6d8acae6c406e1e5eb7a4e83d14fe63df4366b68659a80815151d43391a7064",
        "owners": "06c36fe255a6ba48ccb7e527faf4bbde99bfaf51020fab9da9f6f3735d2a18cd",
    },
    "manticore": {
        "sub": "a474032cc079e240483f40f198cccb399af703cc871902aa41d6b546c6191ac8",
        "contact": "ce169414f2acf5cac8aa7a599a7ca3649a1214083823cd22c66624a3e01bd680",
        "owners": "723c2b0f18203c8ca50b8aa63d620f4fb139887cf2967e738ce5de5aa9fcfe62",
    },
    "chimera": {
        "sub": "6aebf1d764b2542254b2e974f57520d05de073edab1b7e90625aa43c9007cc60",
        "contact": "0de1d187cf7c85bff06bf20366cbf93ef692d80887e73dba73f50211c0031cb8",
        "owners": "90708bf0859f3c8d298411cc8917b0708082c8abc37d164ca3c558a73fa16f0c",
    },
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
        for species in REFERENCE:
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

    def test_tusker_tails_reach_their_brush_without_changing_contacts(self):
        # The 79da37c tail + brush solids, contact_mask on their original
        # skin, and the rig's ordered damage voxels (including materials).
        reference = {
            "elephant": "8a62e492448efacae65e2ab54a62484b556f96b5a8525cb2340db0d4cd88d43a",
            "mammoth": "513ec69e209f5161a227cfa2008eaf56592fddc1e3cc5f5642db5217045775e3",
        }
        beasts = json.loads((DATA / "beasts.json").read_text())
        for species, expected in reference.items():
            with self.subTest(species=species):
                rig = {p["name"]: p for p in beasts[species]["parts"]}
                parts = json.loads((DATA / f"fine_beasts/{species}.json").read_text())["parts"]
                physical, points = {}, {}
                for name in ("tail", "tuft"):
                    part, bone = parts[name], rig[name]
                    physical[name] = [part["sub"], part["contact"], bone["voxels"]]
                    cells = list(zip(*[iter(part["cells"])] * 9, strict=True))
                    owners = {tuple(v[:3]) for v in bone["voxels"]}
                    self.assertTrue(all(c[3:6] in owners for c in cells))
                    self.assertEqual(components(c[:3] for c in cells), 1)
                    self.assertEqual(len(raw(part, "sw")), 2 * len(cells))
                    self.assertEqual(len(raw(part, "scales")), 4 * len(cells))
                    self.assertEqual(len(raw(part, "st")), len(cells))
                    # Both pieces share an axis. Shift the brush by the
                    # distance between their centres in their rest pose.
                    offset = 0 if name == "tail" else sum(rig[n]["grid"][2] for n in ("tail", "tuft"))
                    a, b, c = bone["grid"]
                    points[name] = {(x-a, y-b, z-c-offset) for x, y, z, *_ in cells}
                self.assertEqual(digest(physical), expected)
                self.assertEqual(components(points["tail"] | points["tuft"]), 1)
                length = rig["tail"]["grid"][2]
                self.assertTrue(set(range(-length, length)) <= {z for _, _, z in points["tail"]})

    def test_griffin_keeps_a_broad_fan_at_both_viewing_angles(self):
        # Project the wing onto its local span and thickness plane (a
        # head-on view) and onto its span and chord plane (from above).
        # Exclude the shoulder where the breast meets the wing.
        for name in ("wingL", "wingR"):
            with self.subTest(wing=name):
                cells = self.cells["griffin"][name]
                span = self.rigs["griffin"][name]["grid"][0] * 2
                points = [(span - x - 1 if name == "wingL" else x, y, z)
                          for x, y, z, *_ in cells]
                outside = [(x, y, z) for x, y, z in points if 8 <= x < span]
                # At least eight projected rows per column on average and
                # a twenty-cell average chord, including the tapered tips.
                self.assertGreaterEqual(len({(x, y) for x, y, _ in outside}), 8 * (span - 8))
                self.assertGreaterEqual(len({(x, z) for x, _, z in outside}), 20 * (span - 8))
                # The long primaries overlap through the outer fifth.
                tips = {(x, z) for x, _, z in outside if 5 * x >= 4 * span}
                self.assertGreaterEqual(len(tips), 10 * (span // 5))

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
                    # Only the hound has lower canines. The viper's teeth,
                    # cat's sabres and horns stay on the skull.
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
                        # A wash on the eagle's bill, the goat's ridged
                        # horns and the serpent's teeth is deliberate.
                        material = (cell[8] >> 24) & 63
                        wash = (species == "griffin" and name == "beastHead" or
                                species == "chimera" and (name.startswith("goatHorn") or
                                                           name == "snakeHead"))
                        if material in (7, 9, 12) or (material == 6 and not wash):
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
