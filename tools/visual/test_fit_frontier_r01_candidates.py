"""Checks for review-only fit packer; no native claims."""
import unittest
from pathlib import Path
from fit_frontier_r01_candidates import fit, PROFILES


class FitTests(unittest.TestCase):
    def test_exact_counts_and_nonoverlap(self):
        expected={"phaser":22,"rift_keeper":17,"lesson_rift":3,"herald_of_the_void":22,"encounter_rift":3}
        for profile in PROFILES:
            manifest=fit(profile,output=False)
            self.assertEqual(len(manifest["parts"]),expected[profile])
            self.assertTrue(manifest["not_runtime"])
            boxes=[]
            for row in manifest["parts"].values():
                x,y,w,h,*_=row
                self.assertTrue(w>0 and h>0 and x>=0 and y>=0)
                self.assertTrue(all(x+w<=a or a+c<=x or y+h<=b or b+d<=y for a,b,c,d in boxes))
                boxes.append((x,y,w,h))
    def test_preserved_cue_and_root_contract(self):
        for profile in PROFILES:
            m=fit(profile,output=False)
            self.assertFalse(set(m["parts"])&set(m["live_parts"]))
            self.assertFalse(set(m["parts"])&set(m["conditional_stock_paint"]))
            if profile.endswith("_rift"):
                self.assertEqual(len(m["parts"]),3)
                self.assertTrue(all(not row["host_path"].startswith("Body") for row in m["registrations"]))
                self.assertEqual(m["conditional_stock_paint"],[])
    def test_rift_keeper_spare_not_runtime(self):
        m=fit("rift_keeper",output=False)
        self.assertNotIn("Haft",m["parts"])
        self.assertNotIn("MaulHead",m["parts"])
        self.assertNotIn("Boss",m["parts"])
        self.assertEqual(m["held_source_components"],[4,18])
        self.assertEqual(set(m["optional_fit"]),{"Haft","MaulHead"})
    def test_deterministic_bytes(self):
        for profile in PROFILES:
            self.assertEqual(fit(profile,output=False),fit(profile,output=False))


if __name__=="__main__":
    unittest.main()
