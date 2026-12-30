"""Geometry checks on the shipped dragon. No renderer or NumPy required."""
import base64
import itertools
import json
import unittest
from pathlib import Path


DATA = Path(__file__).resolve().parents[1] / "data"
OFFSETS = list(itertools.product((-1, 0, 1), repeat=3))


def components(points):
    """Count islands of fine cells, including edge and corner contacts."""
    todo = set(points)
    count = 0
    while todo:
        count += 1
        stack = [todo.pop()]
        while stack:
            x, y, z = stack.pop()
            for dx, dy, dz in OFFSETS:
                other = (x + dx, y + dy, z + dz)
                if other in todo:
                    todo.remove(other)
                    stack.append(other)
    return count


class DragonSculpt(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.parts = json.loads((DATA / "fine_beasts/dragon.json").read_text())["parts"]
        cls.cells = {name: list(zip(*[iter(part["cells"])] * 9, strict=True))
                     for name, part in cls.parts.items()}

    def test_each_part_has_one_skin_with_real_damage_parents(self):
        rig = json.loads((DATA / "beasts.json").read_text())["dragon"]["parts"]
        self.assertEqual(set(self.parts), {p["name"] for p in rig})
        for part in rig:
            name = part["name"]
            with self.subTest(part=name):
                cells = self.cells[name]
                self.assertEqual(components(c[:3] for c in cells), 1)
                parents = {tuple(v[:3]) for v in part["voxels"]}
                self.assertTrue(all(c[3:6] in parents for c in cells))

    def test_hinged_chin_and_skull_are_whole_and_fangs_are_separate(self):
        head = self.cells["beastHead"]
        jaw = base64.b64decode(self.parts["beastHead"]["jaw"])
        self.assertEqual(len(jaw), len(head))
        for moving in (0, 1):
            self.assertEqual(components(c[:3] for c, j in zip(head, jaw) if j == moving), 1)
        # Bone above the eyes is the root of each horn.
        fangs = [c[:3] for c in head if (c[8] >> 24) & 63 == 6 and c[1] < 12]
        self.assertEqual(components(fangs), 4)
        chin = {c[:3] for c, moving in zip(head, jaw) if moving}
        # The idle pose must leave daylight under each upper tooth.
        # Otherwise the tip looks glued to the chin and moves with it.
        for x, y, z in fangs:
            self.assertNotIn((x, y - 1, z), chin)
