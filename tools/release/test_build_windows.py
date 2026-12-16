"""Offline checks for the release staging and audit policy (no Godot needed)."""
import hashlib
from pathlib import Path
import tempfile
import unittest
import zipfile

from build_windows import LAB, CHARACTER_RUNTIME, LIVE_JSON, REQUIRED, audit_zip, runtime_path, stage_source, source_name
from check_foundation import inspect_source


class ReleasePolicyTests(unittest.TestCase):
    def test_runtime_allowlist(self):
        for name in REQUIRED | {"game/presentation/mvp/mvp_main.gd",
                                 "assets/characters/rig/warrior.png", "assets/ui/theme/void_theme.tres",
                                 CHARACTER_RUNTIME + "rig/stickman.gd.uid"}:
            self.assertTrue(runtime_path(name), name)
        for name in ("docs/review/evidence.mp4", "tests/smoke.gd", "addons/gut/gut.gd",
                     "assets/characters/rig/ASSET.md", "tools/release/build_windows.py",
                     LAB + "equipment_v08/equipment_lab.tscn",
                     LAB + "motion_v05/stickman.gd",
                     LAB + "motion_v07/library.json",
                     LAB + "equipment_v08/base_lock_smoke.gd",
                     LAB + "weapon_silhouette/weapon_rig.gd",
                     "game/presentation/debug/first_combat/first_combat.tscn",
                     "game/presentation/fx/fx_preview.gd.uid"):
            self.assertFalse(runtime_path(name), name)

    def test_application_icon_inputs(self):
        for name in ("assets/branding/kane.png", "assets/branding/kane.ico"):
            self.assertIn(name, REQUIRED)
            self.assertTrue(runtime_path(name))
        self.assertFalse(runtime_path("assets/branding/other.ico"))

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

    def test_generated_import_metadata_for_selected_assets_is_accepted(self):
        # Exact paths from the failed native V1 RC audit.
        assets = {
            "assets/characters/production_core/run_v04/weapon_preview.svg",
            "assets/characters/production_core/core_atlas.webp",
            "assets/characters/production_core/profile_head.webp",
        }
        selected = {name: hashlib.sha256(b"{}").hexdigest() for name in LIVE_JSON | assets}
        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / "audit.zip"
            with zipfile.ZipFile(archive, "w") as z:
                z.writestr("project.binary", "example")
                for name in LIVE_JSON:
                    z.writestr(name, "{}")
                for name in assets:
                    z.writestr(name + ".import", "generated metadata")
            result = audit_zip(archive, selected)
            self.assertEqual(result["file_count"], 1 + len(LIVE_JSON) + len(assets))
            self.assertEqual(result["live_motion_sha256"], {p: selected[p] for p in LIVE_JSON})

    def test_import_metadata_cannot_bypass_source_allowlist(self):
        selected_asset = "assets/characters/production_core/core_atlas.webp"
        orphan = "assets/characters/production_core/orphan.webp.import"
        excluded = "docs/visual/review.png"
        script = "game/presentation/mvp/mvp_main.gd"
        selected = {name: hashlib.sha256(b"{}").hexdigest()
                    for name in LIVE_JSON | {selected_asset, orphan, excluded, script}}
        for name in (orphan, selected_asset.upper() + ".import",
                     "assets/other/core_atlas.webp.import", excluded + ".import",
                     "tests/fixture.png.import", script + ".import",
                     sorted(LIVE_JSON)[0] + ".import"):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as temp:
                archive = Path(temp) / "audit.zip"
                with zipfile.ZipFile(archive, "w") as z:
                    z.writestr("project.binary", "example")
                    for motion in LIVE_JSON:
                        z.writestr(motion, "{}")
                    z.writestr(name, "unapproved metadata")
                with self.assertRaisesRegex(ValueError, "Unapproved exported resource:"):
                    audit_zip(archive, selected)

    def test_foundation_rejects_runtime_lab_and_controller_host_access(self):
        lab_path = LAB + "motion_v07/library.json"
        self.assertTrue(inspect_source("game/presentation/live.gd", 'const X = "res://' + lab_path + '"'))
        self.assertTrue(inspect_source("game/controllers/manual.gd", "func produce(host: SimulationHost): pass"))
        self.assertTrue(inspect_source("game/domain/rule.gd", 'var x = load("res://game/presentation/arena.gd")'))
        self.assertFalse(inspect_source("game/controllers/idle.gd", "func produce(query: ControllerTargetQuery): pass"))
        self.assertFalse(inspect_source("game/presentation/characters/production_lab/demo.gd", 'const X = "res://game/presentation/characters/runtime/data/library.json"'))

    def test_foundation_blocks_direct_global_class_dependencies(self):
        for name, code in (
            ("game/presentation/view.gd", "var host = SimulationHost.new()"),
            ("game/application/projector.gd", "func attach(view: ArenaView): pass"),
            ("game/domain/rule.gd", "var host: SimulationHost"),
            ("game/controllers/idle.gd", "var view = EnemyLayer.new()"),
            ("game/application/session.gd", "var adapter = DesktopInputAdapter.new()"),
        ):
            with self.subTest(name=name, code=code):
                self.assertTrue(inspect_source(name, code))
        self.assertFalse(inspect_source("game/presentation/view.gd", "var snapshot: SimulationSnapshot"))
        self.assertFalse(inspect_source("game/application/projection.gd", "var snapshot: SimulationSnapshot"))
        self.assertFalse(inspect_source("game/application/projection.gd", 'print("ArenaView") # SimulationHost'))
        self.assertFalse(inspect_source("game/controllers/idle.gd", "var query: ControllerTargetQuery"))

    def test_export_remaps(self):
        self.assertEqual(source_name("game/foo.gd.remap"), "game/foo.gd")
        self.assertEqual(source_name("game/foo.gdc"), "game/foo.gd")
        self.assertEqual(source_name("game/foo.gd.uid"), "game/foo.gd.uid")


if __name__ == "__main__":
    unittest.main()
