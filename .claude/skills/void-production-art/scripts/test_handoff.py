#!/usr/bin/env python3
"""Synthetic artifact/negative tests; no real art, Godot or remote delivery claims."""
import copy
import json
import tempfile
import unittest
import zipfile
from pathlib import Path
from PIL import Image, ImageDraw
from pack_asset import pack, digest
from validate_handoff import validate
from zip_handoff import archive
from check_weapon_lock import check as check_weapon_lock


class HandoffTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.refs = self.root / "refs"
        self.base = "a" * 40
        self.lock = self.refs / "docs/v1.0.1/contracts/LOCK_V1.json"
        self.lock.parent.mkdir(parents=True)
        self.write(self.lock, {"class_ids": ["base", "warrior", "wizard"], "equipment_slots": ["weapon", "helmet"], "quality_affix_counts": {"bronze": 1, "silver": 2}, "trial_weapon_families": ["sword", "wand"], "weapon_families": {"warrior": ["sword"], "wizard": ["wand"]}, "base_tier": 1})
        self.references = []
        for kind, path in (("rig_or_gear", "assets/rig.png"), ("gameplay", "docs/visual/game.png")):
            p = self.refs / path
            p.parent.mkdir(parents=True, exist_ok=True)
            self.image(p, (64, 64))
            self.references.append({"kind": kind, "path": path, "sha256": digest(p)})

    def write(self, p, value):
        p.write_text(json.dumps(value, indent=2), encoding="utf-8")

    def image(self, p, size=(128, 128)):
        im = Image.new("RGBA", size)
        ImageDraw.Draw(im).rectangle((16, 16, size[0]-17, size[1]-17), fill=(150, 105, 55, 255))
        im.save(p)

    def fixture(self, kind="equipment", style=False, icon=True):
        source = self.root / "input"
        source.mkdir()
        parts = []
        if kind != "icon":
            self.image(source / "cell.png")
            part = {"part_id": "part", "role": "gear" if kind == "equipment" else "vfx", "file": "cell.png", "size": [128, 128], "pivot_px": [64, 64], "mount_id": "main_hand", "rotation_deg": 0, "scale": [0.32, 0.32], "layer_role": "weapon_front", "mirror_policy": "rig_once"}
            if kind == "equipment":
                part["grip_required"] = True
            else:
                part.update(cue_key="impact", frame_index=0, duration_ms=50)
            parts.append(part)
        if icon:
            self.image(source / "icon.png")
            parts.append({"part_id": "icon", "role": "icon", "file": "icon.png", "size": [128, 128]})
        reg = {"schema_version": 1, "asset_id": "fixture", "kind": kind, "registration_status": "candidate", "registration_basis": "Synthetic only", "provenance": "Synthetic test", "parts": parts}
        self.write(source / "reg.json", reg)
        out = self.root / "candidate"
        pack(source / "reg.json", out)
        meta = {"schema_version": 1, "asset_id": "fixture", "kind": kind, "revision": "r01", "class_id": "warrior" if kind == "equipment" else None, "tier": 1 if kind == "equipment" else None, "family_id": "sword" if kind == "equipment" else None, "slot_id": "weapon" if kind == "equipment" else None, "quality_id": None, "material_label": "Synthetic", "base_sha": self.base if style else None, "rights_status": "original_candidate", "style": {"status": "PASS" if style else "NOT_RUN", "references": copy.deepcopy(self.references) if style else [], "notes": "Synthetic, not art proof"}}
        if kind == "equipment":
            meta["weapon_geometry"] = {"route": "NEW_GEOMETRY", "rationale": "Synthetic fixture", "legacy_deviation": True}
        self.write(out / "handoff.json", meta)
        for name in ("README.md", "PROVENANCE.md", "prompt.md", "VALIDATION_REPORT.md"):
            (out / name).write_text("Synthetic fixture only\n", encoding="utf-8")
        if style:
            self.image(out / "style_preview.png")
            (out / "style_review.md").write_text("Synthetic fixture only\n", encoding="utf-8")
        return out

    def publish(self, out):
        return validate(out, True, reference_root=self.refs, base_sha=self.base)

    def change(self, out, name, field, value):
        path = out / name
        data = json.loads(path.read_text(encoding="utf-8"))
        data[field] = value
        self.write(path, data)

    def test_equipment_and_repeat(self):
        out = self.fixture()
        self.assertEqual(validate(out), validate(out))
        self.assertIn("SHA256SUMS.txt", validate(out))

    def test_icon_only(self):
        self.assertNotIn("atlas.png", validate(self.fixture("icon")))

    def test_vfx_without_icon(self):
        self.assertNotIn("icon.png", validate(self.fixture("vfx", icon=False)))

    def test_publish_with_pinned_refs(self):
        self.assertIn("style_preview.png", self.publish(self.fixture(style=True)))

    def test_no_style_can_publish_candidate(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.assertIn("atlas.png", self.publish(out))

    def test_weapon_geometry_route_required(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.change(out, "handoff.json", "weapon_geometry", {})
        with self.assertRaisesRegex(ValueError, "geometry route"):
            self.publish(out)

    def test_legacy_deviation_must_be_explicit(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.change(out, "handoff.json", "weapon_geometry", {"route": "NEW_GEOMETRY", "rationale": "Synthetic"})
        with self.assertRaisesRegex(ValueError, "explicit geometry deviation"):
            self.publish(out)

    def test_exact_sword_registration_gate(self):
        # Synthetic master, not the actual VOID PNG; exercises the same pinned-lock checks.
        out = self.fixture()
        lock_dir = self.refs / "tools/visual/warrior_atlas_pilot/lock"
        (lock_dir / "templates").mkdir(parents=True)
        self.image(lock_dir / "templates/sword.png")
        self.write(lock_dir / "gear_lock.json", {
            "items": {"sword": {"rect": [0, 0, 128, 128], "grip": [64, 64], "rotation": 90, "scale": [0.32, 0.523]}},
            "criteria": {"alpha_silhouette_threshold": 64, "max_bbox_delta_px": 5, "min_alpha_iou": 0.78}
        })
        reg = json.loads((out / "registration.json").read_text())
        reg["parts"][0].update(part_id="sword", rotation_deg=90, scale=[0.32, 0.523])
        self.write(out / "registration.json", reg)
        evidence = check_weapon_lock(out, lock_dir)
        self.assertEqual(evidence["parts"][0]["iou"], 1.0)
        for field, value in (("pivot_px", [64, 65]), ("size", [128, 127]), ("scale", [0.5, 0.5]), ("rotation_deg", 0)):
            changed = copy.deepcopy(reg)
            changed["parts"][0][field] = value
            self.write(out / "registration.json", changed)
            with self.assertRaisesRegex(ValueError, "registration mismatch"):
                check_weapon_lock(out, lock_dir)
        self.write(out / "registration.json", reg)
        im = Image.new("RGBA", (128, 128))
        ImageDraw.Draw(im).rectangle((62, 16, 66, 111), fill=(150, 105, 55, 255))
        im.save(out / "sprites/part.png")
        with self.assertRaisesRegex(ValueError, "alpha silhouette mismatch"):
            check_weapon_lock(out, lock_dir)

    def test_no_pinned_lock_no_publish(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.lock.unlink()
        with self.assertRaises(ValueError):
            self.publish(out)

    def test_owner_approval_requires_evidence_and_matching_preview(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.change(out, "validation.json", "visual_approval", "PASS")
        with self.assertRaises(ValueError):
            self.publish(out)
        self.change(out, "handoff.json", "owner_visual_approval", {"status": "PASS", "evidence": "Synthetic explicit owner approval", "preview_sha256": "0" * 64})
        with self.assertRaises(ValueError):
            self.publish(out)
        self.change(out, "handoff.json", "owner_visual_approval", {"status": "PASS", "evidence": "Synthetic explicit owner approval", "preview_sha256": digest(out / "preview.png")})
        self.assertIn("atlas.png", self.publish(out))

    def test_structure_failure_blocks_candidate(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.change(out, "validation.json", "structure", "FAIL")
        with self.assertRaises(ValueError):
            self.publish(out)

    def test_missing_icon(self):
        with self.assertRaises(ValueError):
            validate(self.fixture(icon=False))

    def test_missing_sprite(self):
        out = self.fixture()
        (out / "sprites/part.png").unlink()
        with self.assertRaises(ValueError):
            validate(out)

    def test_missing_atlas(self):
        out = self.fixture()
        (out / "atlas.png").unlink()
        with self.assertRaises(ValueError):
            validate(out)

    def test_wrong_manifest_hash(self):
        out = self.fixture()
        self.change(out, "manifest.json", "atlas_sha256", "0" * 64)
        with self.assertRaises(ValueError):
            validate(out)

    def test_changed_atlas_even_with_updated_hash(self):
        out = self.fixture()
        with Image.open(out / "atlas.png") as im:
            changed = im.copy()
        changed.putpixel((40, 40), (1, 2, 3, 255))
        changed.save(out / "atlas.png")
        self.change(out, "manifest.json", "atlas_sha256", digest(out / "atlas.png"))
        with self.assertRaises(ValueError):
            validate(out)

    def test_unknown_family(self):
        out = self.fixture(style=True)
        self.change(out, "handoff.json", "family_id", "wand")
        with self.assertRaises(ValueError):
            self.publish(out)

    def test_bad_reference_hash(self):
        out = self.fixture(style=True)
        self.image(self.refs / "assets/rig.png", (96, 96))
        with self.assertRaises(ValueError):
            self.publish(out)

    def test_wrong_base(self):
        out = self.fixture(style=True)
        self.change(out, "handoff.json", "base_sha", "b" * 40)
        with self.assertRaises(ValueError):
            self.publish(out)

    def test_style_failed(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.change(out, "handoff.json", "style", {"status": "FAIL", "notes": "Synthetic style failure; not promotable"})
        self.assertIn("atlas.png", self.publish(out))

    def test_failed_fit(self):
        out = self.fixture()
        self.change(out, "handoff.json", "base_sha", self.base)
        self.change(out, "validation.json", "rig_fit", "FAIL")
        self.assertIn("atlas.png", self.publish(out))

    def test_unresolved_rights(self):
        out = self.fixture(style=True)
        self.change(out, "handoff.json", "rights_status", "unresolved")
        with self.assertRaises(ValueError):
            self.publish(out)

    def test_unexpected_file(self):
        out = self.fixture()
        for name in ("old.zip", ".env", "cache.pyc", "script.py"):
            with self.subTest(name=name):
                p = out / name
                p.write_text("synthetic", encoding="utf-8")
                with self.assertRaises(ValueError):
                    validate(out)
                p.unlink()

    def test_symlink(self):
        out = self.fixture()
        try:
            (out / "extra").symlink_to(out / "icon.png")
        except (OSError, NotImplementedError):
            self.skipTest("symlinks unavailable")
        with self.assertRaises(ValueError):
            validate(out)

    def test_stale_checksum(self):
        out = self.fixture()
        validate(out)
        (out / "README.md").write_text("Changed\n", encoding="utf-8")
        with self.assertRaises(ValueError):
            validate(out)

    def test_explicit_zip(self):
        out = self.fixture()
        files = validate(out)
        dest = self.root / "optional.zip"
        archive(out, dest)
        with zipfile.ZipFile(dest) as z:
            self.assertEqual(set(z.namelist()), {f"candidate/{name}" for name in files})
            self.assertIsNone(z.testzip())
        with self.assertRaises(ValueError):
            archive(out, dest)


if __name__ == "__main__":
    unittest.main(verbosity=2)
