"""Offline source gate: no product/runtime claims."""
import unittest
import tempfile
from pathlib import Path
from PIL import Image
import numpy as np
from prepare_frontier_r01_candidates import ROOT, SPECS, prepare, digest

class FrontierSourceTests(unittest.TestCase):
    def test_exact_reproducible_manifest_and_cutouts(self):
        for n in SPECS:
            with self.subTest(n=n):
                r=prepare(n,output=False)
                folder=ROOT/"docs/visual/art_candidates/enemy"/n/"r01"
                import json
                self.assertEqual(r,json.loads((folder/"frontier_manifest.json").read_text()))
                with Image.open(folder/"frontier_cutouts.png") as im:
                    a=np.array(im)
                self.assertEqual(digest(a.tobytes()),r["cutout_atlas_rgba_sha256"])
                occupied=np.zeros(a.shape[:2],dtype=bool)
                src=np.array(Image.open(folder/"source.png"))
                for part in r["components"]:
                    x,y,w,h=part["cutout_rect_xywh"]
                    self.assertFalse(occupied[y:y+h,x:x+w].any())
                    occupied[y:y+h,x:x+w]=True
                    region=a[y:y+h,x:x+w]
                    if part.get("flip_x_before_host"):
                        region=region[:,::-1]
                    self.assertEqual(digest(region.tobytes()),part["isolated_rgba_sha256"])
                    sx,sy,ex,ey=part["source_rect_xyxy"]
                    mask=region[:,:,3]>0
                    self.assertEqual(int(mask.sum()),part["pixels_retained"])
                    self.assertTrue((region[mask]==src[sy:ey,sx:ex][mask]).all())
                    self.assertFalse(region[~mask].any())
                self.assertFalse(a[~occupied].any())
                self.assertTrue(r["not_runtime"])

    def test_stationary_root_only(self):
        for n in ("lesson_rift","encounter_rift"):
            r=prepare(n,output=False)
            self.assertEqual(r["component_count"],3)
            self.assertEqual(r["proposed_mount_count"],3)
            for p in r["components"]:
                self.assertFalse(p["host_path"].startswith("Body/"))
                self.assertEqual(p["flip_x_before_host"],p["mount_proposal"].endswith("Left"))

    def test_mutated_source_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            folder=root/"docs/visual/art_candidates/enemy/phaser/r01"
            folder.mkdir(parents=True)
            original=ROOT/"docs/visual/art_candidates/enemy/phaser/r01/source.png"
            (folder/"source.png").write_bytes(original.read_bytes()+b"alteration")
            with self.assertRaisesRegex(ValueError,"digest mismatch"):
                prepare("phaser",root,output=False)

if __name__=="__main__": unittest.main()
