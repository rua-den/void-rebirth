"""Negative controls for the exact, order-preserving rename oracle."""
import unittest
from compare_native import compare_pose, ALLOWED

def row(paths):
    return [0, 0, "caster", 0, 1, 0, 0, 1, 0, 0, False, 0, False, 0, 1, [],
            [[p, 1, 0, 0, 1, 0, 0] for p in paths], [False, False, None]]

class ComparePose(unittest.TestCase):
    def setUp(self):
        prefix = "Body/Pelvis/Torso/Neck/Head/"
        self.old = row(["Body/Pelvis/Torso", prefix+"@Node2D@9/@Node2D@10",
                        prefix+"@Node2D@9/@Node2D@11"])
        self.new = row(["Body/Pelvis/Torso", *ALLOWED["caster"]])

    def test_exact_ordered_name_change_passes(self):
        compare_pose(self.old,self.new, "caster",{},{})

    def test_static_name_change_is_refused(self):
        self.new[16][0][0] = "Body/Pelvis/Repainted"
        with self.assertRaises(AssertionError):
            compare_pose(self.old,self.new,"caster",{},{})

    def test_motion_and_mode_drift_are_refused(self):
        self.new[16][1][6] = 1
        with self.assertRaises(AssertionError):
            compare_pose(self.old,self.new,"caster",{},{})

    def test_swapped_sides_are_refused(self):
        self.new[16][1],self.new[16][2] = self.new[16][2],self.new[16][1]
        with self.assertRaises(AssertionError):
            compare_pose(self.old,self.new,"caster",{},{})

    def test_wrapper_alias_is_refused(self):
        self.old[16][2][0] = self.old[16][2][0].replace("@Node2D@9","@Node2D@12")
        with self.assertRaises(AssertionError):
            compare_pose(self.old,self.new,"caster",{},{})

    def test_missing_named_part_is_refused(self):
        self.old[16].pop()
        self.new[16].pop()
        with self.assertRaises(AssertionError):
            compare_pose(self.old,self.new,"caster",{},{})

if __name__ == "__main__":
    unittest.main()
