"""Regenerate and check the optional coats without running any physics."""
import base64
import json
from pathlib import Path
import unittest

import numpy as np

import beast_coats
import mammal_coats
import mythic_coats


class TestCoats(unittest.TestCase):
    def test_coats_follow_the_original_cells(self):
        root = Path(__file__).resolve().parents[1] / 'data'
        beasts = json.loads((root/'beasts.json').read_text())
        beasts.update(json.loads((root/'beasts_myth.json').read_text()))
        roster = mammal_coats.SPECIES | mythic_coats.SPECIES | {
            'spider', 'scorpion', 'crocodile', 'ostrich', 'python'}
        self.assertEqual(roster, set(beasts)-{'dragon'})
        for species in sorted(roster):
            sp = beasts[beasts[species].get('as', species)]
            rig = {p['name']: p for p in sp['parts']}
            parts = json.loads((root/'fine_beasts'/(species+'.json')).read_text())['parts']
            # Regen is additive. Neither the source sculpture nor tissue, joint,
            # damage depth and smoothing tables may be changed by the artist.
            new = {name: {'cells': p['cells'].copy()} for name, p in parts.items()}
            beast_coats.bake(species, new, sp)
            changed = 0
            for name, p in parts.items():
                with self.subTest(species=species, part=name):
                    for key in ('cells','scales','classic_scales'):
                        self.assertTrue(p[key] == new[name][key], key)
                    fine = np.frombuffer(base64.b64decode(p['scales'], validate=True), '<u4')
                    coarse = np.frombuffer(base64.b64decode(p['classic_scales'], validate=True), '<u4')
                    self.assertEqual(len(coarse), np.prod(rig[name]['grid']))
                    original = np.array(p['cells']).reshape(-1,9)[:,8]
                    self.assertEqual(len(fine), len(original))
                    self.assertLess(max(fine.max(),coarse.max()), 1<<24)
                    keep = np.isin((original>>24)&63, [7,9,12])
                    self.assertTrue(np.all(fine[keep] == original[keep]&0xffffff))
                    changed += np.count_nonzero(fine != original&0xffffff)
            self.assertGreater(changed, 0, species)


if __name__ == '__main__':
    unittest.main()
