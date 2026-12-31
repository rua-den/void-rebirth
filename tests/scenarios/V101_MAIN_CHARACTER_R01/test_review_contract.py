import importlib.util
import pathlib
import json
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[3]
PATH = ROOT / "tools/visual/main_character_r01/review_contract.py"

class ReviewContract(unittest.TestCase):
    def _module(self):
        self.assertTrue(PATH.exists(), "review harness must declare exact legal matrix")
        spec = importlib.util.spec_from_file_location("review_contract", PATH)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_legal_matrix(self):
        pairs = self._module().matrix()
        self.assertEqual(len(pairs), 35)
        self.assertEqual(len(set(pairs)), 35)
        self.assertNotIn(("bow", 1), pairs)
        self.assertIn(("dual_blades", 3), pairs)
        self.assertEqual(len({family for family, tier in pairs}), 15)

    def test_refuses_unpinned_source(self):
        module = self._module()
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / "evidence.json").write_text(json.dumps({
                "family":"sword","tier":1,"mode":"LOGIC_ONLY",
                "engine":"4.8-stable","rows":[]
            }))
            with self.assertRaises((AssertionError, KeyError)):
                module.validate_receipt(root, "sword", 1, "LOGIC_ONLY",
                    expected_commit="1"*40, expected_tree="2"*40, registry={})

    def test_rejects_unrelated_action_at_real_contact(self):
        module=self._module()
        row={"actor_id":1,"generation":1,"attempt":1,"tick":45,
             "event":{"family":"bow","type":"attack_hit","actor":1,"generation":1,
                      "attempt":1,"tick":45,"id":4,"sequence":1,"action":"w1_sword_active","damage":40}}
        with self.assertRaises(AssertionError):
            module._event(row,"bow","attack_hit",{"w9_bow_normal","w9_bow_active"})

    def test_rejects_contact_before_first_projectile_release(self):
        module=self._module()
        with self.assertRaises(AssertionError):
            module._ranged_chronology({"actual-release":{"tick":13},"actual-contact":{"tick":0}})
        # Same tick is legal for an immediate contact.
        module._ranged_chronology({"actual-release":{"tick":13},"actual-contact":{"tick":13}})

if __name__ == "__main__":
    unittest.main()
