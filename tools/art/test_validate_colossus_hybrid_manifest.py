"""Adversarial structural fixtures; do not create textures, scenes or real assets."""
import copy
import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import validate_colossus_hybrid_manifest as target

SHA = "64b6c861745ee860b4890f9016b7bb99973ae9d2"
HERE = Path(__file__).resolve().parent
# Paintable rows in serialized traversal order, including ordinals occupied by preserved nodes.
P = "Body/Pelvis"
T = P + "/Torso"
ROWS = [
    (P, "BackThigh", 0), (P+"/BackThigh", "BackCalf", 0), (P+"/BackThigh/BackCalf", "BackFoot", 0),
    (P, "FrontThigh", 1), (P+"/FrontThigh", "FrontCalf", 0), (P+"/FrontThigh/FrontCalf", "FrontFoot", 0),
    (P, "Hips", 2), (P, "Torso", 3),
    *[(T+"/Scaffold", "Beam"+str(i), i) for i in range(4)],
    (T, "BackArm", 1), (T+"/BackArm", "BackFore", 0), (T+"/BackArm/BackFore", "BackFist", 0),
    (T, "ChestBlock", 2), (T, "Head", 6), (T+"/Head", "Brow", 0), (T+"/Head", "Jaw", 1),
    (T, "ShoulderRock", 7), (T, "ShoulderShard", 8), (T, "NearArm", 9),
    (T+"/NearArm", "NearFore", 0), (T+"/NearArm/NearFore", "NearFist", 0)]
# Disabled in ordinary mode. Text evidence, not PNGs; dimensions/format are declarations only.
def fixture(folder):
    files = {}
    for name in ["source", "atlas"]:
        data = ("Synthetic test bytes: " + name).encode()
        filename = name + ".fixture"
        (folder / filename).write_bytes(data)
        files[name] = {"file":filename, "sha256":hashlib.sha256(data).hexdigest()}
    parts = []
    for i, (parent, name, order) in enumerate(ROWS):
        parts.append({"id":name, "mount":parent+"/"+name, "order":order, "behind":name=="BackArm",
                      "fallback":"original_part", "rect":[2+i%12*24,2+i//12*24,16,16],
                      "trim":[1,2], "untrimmed":[20,21], "pivot":[8,8], "scale":[1,1]})
    return {"version":1, "profile":"quarry_colossus", "visual":"quarry_colossus_hybrid_p01",
            "mode":"synthetic_fixture", "provenance":{"origin":"synthetic", "rights":"test_only",
            "approval":"not_for_promotion", "base":SHA}, **files, "page":[1024,1024], "size_exception":None,
            "format":"RGBA8_sRGB_straight", "source_margin":4, "gutter":2,
            "coordinates":"forward_x_down_y_distal_y_clockwise", "mirror":"rig_once",
            "bounds":"original_visible_silhouette", "hp_anchor":"original_enemy_view",
            "protected":"retain_all_unpainted_and_dynamic_channels", "fallback":{"off":"existing_off_path",
            "on_invalid":"current_colossus_clarity", "default":"unchanged"}, "parts":parts}

class ManifestTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.m = fixture(self.folder)

    def valid(self, m=None, **kwargs):
        return target.validate(self.m if m is None else m, self.folder, synthetic=True, **kwargs)

    def test_complete_fixture(self):
        self.assertEqual(24, self.valid())

    def test_page_override_is_external_and_pinned(self):
        self.m["page"] = [2048]*2
        with self.assertRaises(ValueError):
            self.valid()
        sha = hashlib.sha256(b"synthetic exception receipt").hexdigest()
        self.m["size_exception"] = sha
        with self.assertRaises(ValueError):
            self.valid()
        self.assertEqual(24, self.valid(size_exception=sha))

    def test_fail_closed_contract(self):
        changes = {
            "version":[True,1.0,2], "profile":["grunt"], "visual":["other"],
            "mode":["production"],"format":["RGB","premultiplied"],"source_margin":[3,True,1000],
            "gutter":[1,True,1024], "page":[[512,1024],[1024.0,1024]],
            "mirror":["twice"],"coordinates":["+Y up"],"hp_anchor":["atlas"],
            "bounds":["replace"],"protected":[False],"extra":[None]}
        for field, values in changes.items():
            for value in values:
                with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                    self.valid(self.m | {field:value})
        with self.assertRaises(ValueError):
            self.valid(self.m | {"fallback":dict(self.m["fallback"], on_invalid="r01")})
        for k, v in [("base","0"*40),("rights","unresolved"),("origin","imagegen"),("approval","owner-approved")]:
            with self.subTest(k=k), self.assertRaises(ValueError):
                self.valid(self.m | {"provenance":self.m["provenance"]|{k:v}})
        self.m.pop("fallback")
        with self.assertRaises(ValueError):
            self.valid()

    def test_bad_part(self):
        changes = {"id":["Fake","CrackA","CoreGlow","Eye","NearSeam2"], "mount":["Body/Torso","../BackThigh"],
                   "order":[1,False], "behind":[True,0], "fallback":["none"],
                   "rect":[[2,2,0,16],[-1,2,16,16],[1015,10,16,16],[1,True,16,16],[2,2,8,16]],
                   "pivot":[[-1,8],[16,4],[float("nan"),8],[False,8],[1e300,8]],
                   "trim":[[5,2],[-1,2],[True,1]],"untrimmed":[[15,21]],"scale":[[-1,1],[1,0],[True,1],[1,float("inf")]],
                   "z_index":[0],"visible":[False]}
        for field,values in changes.items():
            for value in values:
                m = copy.deepcopy(self.m)
                m["parts"][0][field] = value
                with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                    self.valid(m)

    def test_scale_preserves_aspect_and_projects_to_bounded_nonempty_extent(self):
        for scale in ([1e308, 1e308], [1, 2], [1e-300, 1e-300], [64, 64]):
            with self.subTest(scale=scale), self.assertRaises(ValueError):
                self.m["parts"][0]["scale"] = scale
                self.valid()

    def test_missing_duplicate_order_and_clearance(self):
        parts=self.m["parts"]
        for alternate in [parts[1:], parts+[parts[0]], parts[:1]+parts[:1]+parts[2:], parts[::-1]]:
            with self.subTest(count=len(alternate)), self.assertRaises(ValueError):
                self.valid(self.m | {"parts":alternate})
        for x in (2,19): # overlaps, or one-texel separation
            with self.subTest(x=x), self.assertRaises(ValueError):
                self.valid(self.m | {"parts":[parts[0], parts[1]|{"rect":[x,2,16,16]}, *parts[2:]]})

    def test_paths_and_digests(self):
        for p in ("../source.fixture","/source.fixture","C:\\source.fixture","./source.fixture","art//file",
                  "https://host/file","missing.fixture","", "not-a-path\0"):
            with self.subTest(p=p), self.assertRaises(ValueError):
                self.valid(self.m | {"source":self.m["source"]|{"file":p}})
        for sha in ("bad","0"*64):
            with self.assertRaises(ValueError):
                self.valid(self.m | {"atlas":self.m["atlas"]|{"sha256":sha}})
        with self.assertRaises(ValueError):
            self.valid(self.m | {"atlas":self.m["source"]})
        link = self.folder/"symlink.fixture"
        try:
            link.symlink_to(self.folder/"source.fixture")
        except OSError:
            self.skipTest("host cannot create symlinks")
        with self.assertRaises(ValueError):
            self.valid(self.m | {"source":self.m["source"]|{"file":link.name}})

    def test_cli(self):
        p=self.folder/"manifest.json"
        p.write_text(json.dumps(self.m))
        args=[sys.executable,str(HERE/"validate_colossus_hybrid_manifest.py"),str(p)]
        def run(*extra): return subprocess.run(args+list(extra),capture_output=True,text=True)
        self.assertNotEqual(0,run().returncode)
        result=run("--synthetic-fixture")
        self.assertEqual(0,result.returncode,result.stderr)
        self.assertIn("SYNTHETIC",result.stdout)
        for raw,term in [('{"x":1,"x":2}',"duplicate"), ('{"x":NaN}',"finite")]:
            p.write_text(raw)
            result=run("--synthetic-fixture")
            self.assertNotEqual(0,result.returncode)
            self.assertIn(term,result.stderr.lower())
        self.assertEqual({"manifest.json","source.fixture","atlas.fixture"},{x.name for x in self.folder.iterdir()})

if __name__ == "__main__":
    unittest.main()
