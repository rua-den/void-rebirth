"""Offline checks for the release staging and audit policy (no Godot needed)."""
import hashlib
from pathlib import Path
import tempfile
import unittest
import zipfile

from build_windows import LAB, LIVE_JSON, REQUIRED, audit_zip, runtime_path, stage_source, source_name


class ReleasePolicyTests(unittest.TestCase):
    def test_runtime_allowlist(self):
        for name in REQUIRED | {"game/presentation/mvp/mvp_main.gd",
                                 "assets/characters/rig/warrior.png", "assets/ui/theme/void_theme.tres",
                                 LAB + "motion_v05/stickman.gd.uid"}:
            self.assertTrue(runtime_path(name), name)
        for name in ("docs/review/evidence.mp4", "tests/smoke.gd", "addons/gut/gut.gd",
                     "assets/characters/rig/ASSET.md", "tools/release/build_windows.py",
                     LAB + "equipment_v08/equipment_lab.tscn",
                     LAB + "equipment_v08/base_lock_smoke.gd",
                     LAB + "weapon_silhouette/weapon_rig.gd",
                     "game/presentation/debug/first_combat/first_combat.tscn",
                     "game/presentation/fx/fx_preview.gd.uid"):
            self.assertFalse(runtime_path(name), name)

    def test_stage_and_audit_require_both_live_json(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "source.zip"
            with zipfile.ZipFile(archive, "w") as z:
                for name in REQUIRED | {"docs/review/evidence.zip", "tests/qa.gd"}:
                    z.writestr(name, "{}")
            selected = stage_source(archive, root / "stage")
            self.assertEqual(set(selected), REQUIRED)
            with zipfile.ZipFile(root / "audit.zip", "w") as z:
                z.writestr("project.binary", "example")
                for name in LIVE_JSON:
                    z.writestr(name, "{}")
            result = audit_zip(root / "audit.zip", selected)
            self.assertEqual(result["live_motion_sha256"],
                             {p: hashlib.sha256(b"{}").hexdigest() for p in LIVE_JSON})
            with zipfile.ZipFile(root / "audit.zip", "a") as z:
                z.writestr("docs/review/evidence.zip", "forbidden")
            with self.assertRaises(ValueError):
                audit_zip(root / "audit.zip", selected)

    def test_missing_json_and_excluded_static_reference_fail_closed(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "source.zip"
            missing = sorted(LIVE_JSON)[0]
            with zipfile.ZipFile(archive, "w") as z:
                for name in REQUIRED - {missing}:
                    z.writestr(name, "{}")
            with self.assertRaises(ValueError):
                stage_source(archive, root / "stage")
            with zipfile.ZipFile(archive, "w") as z:
                for name in REQUIRED:
                    z.writestr(name, "res://tests/qa.gd" if name == "project.godot" else "{}")
                z.writestr("tests/qa.gd", "{}")
            with self.assertRaises(ValueError):
                stage_source(archive, root / "stage2")

    def test_export_remaps(self):
        self.assertEqual(source_name("game/foo.gd.remap"), "game/foo.gd")
        self.assertEqual(source_name("game/foo.gdc"), "game/foo.gd")
        self.assertEqual(source_name("game/foo.gd.uid"), "game/foo.gd.uid")


if __name__ == "__main__":
    unittest.main()
