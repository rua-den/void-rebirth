import unittest
from audit_campaign import AREAS, GEAR, JOBS, audit, compare

SHA = "1" * 40


def matrix():
    return [dict(sha=SHA, dirty="False", job=j, area=a, seed=s, level=level,
                 gear_variant="default", gear_set=GEAR[level], outcome="death",
                 wave=14, ticks=15000, boss_ticks=-1, duplicate_receipts=0, loot_errors=0)
            for a in AREAS for j in JOBS for s in (11, 23) for level in (a*10-10, a*10)]


class Audit(unittest.TestCase):
    def test_deaths_remain_in_denominator_and_only_clears_count_for_time(self):
        rows = matrix()
        rows[-1].update(outcome="clear", wave=21, boss_ticks=7200)
        rows[-2].update(wave=21, boss_ticks=600)
        result = audit(SHA, rows)
        self.assertTrue(result["matrix_valid"])
        self.assertEqual(result["observed"], 100)
        self.assertEqual(result["areas"][8]["outcomes"], {"death": 19, "clear": 1})
        self.assertEqual(result["areas"][8]["clear_boss_median_seconds"], 120)
        self.assertEqual(result["areas"][8]["outside_proposed_boss_range"], 0)
        rows[-1]["boss_ticks"] = 7199
        self.assertEqual(audit(SHA, rows)["areas"][8]["outside_proposed_boss_range"], 1)
        self.assertIsNone(result["areas"][7]["clear_boss_median_seconds"])

    def test_comparison_does_not_turn_deaths_into_fast_clears(self):
        old, new = matrix(), matrix()
        for row in old[:3]:
            row.update(outcome="clear", wave=21, boss_ticks=60, ticks=10000)
        new[1].update(old[1] | {"ticks": 11500})
        result = compare(old, new)
        self.assertEqual(len(result["new_deaths"]), 2)
        self.assertFalse(result["paired_median_change"][4]["investigate"])
        new[1]["ticks"] += 1
        self.assertTrue(compare(old, new)["paired_median_change"][4]["investigate"])

    def test_incomplete_or_faulting_runs_are_flagged(self):
        rows = matrix()[1:]
        for row, issue in zip(rows, [dict(duplicate_receipts=1), dict(loot_errors=1),
                                     dict(outcome="tick_limit"), dict(outcome="unexpected_stop")]):
            row.update(issue)
        report = audit(SHA, rows)
        self.assertFalse(report["matrix_valid"])
        self.assertEqual(len(report["missing"]), 1)
        self.assertEqual(len(report["issues"]), 4)
        self.assertEqual(report["observed"], 99)

    def test_reject_incomparable_rows_and_duplicates(self):
        for change in [dict(sha="2"*40), dict(gear_set="rust_t3"), dict(dirty="True"),
                       dict(seed=37), dict(gear_variant="abbey"), dict(outcome="clear"),
                       dict(wave=22), dict(ticks=0), dict(outcome="unknown")]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                audit(SHA, [matrix()[0] | change])
        with self.assertRaises(ValueError):
            audit(SHA, matrix() * 2)


if __name__ == "__main__":
    unittest.main()
