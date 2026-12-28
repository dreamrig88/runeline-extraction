"""Regression checks for M15 Campaign Stages, Module Tiers, and Unlock Curve."""
from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_data


class M15StagesValidationTest(unittest.TestCase):
    def setUp(self) -> None:
        self.modules = json.loads((validate_data.DATA_DIR / "modules.json").read_text(encoding="utf-8"))["modules"]
        self.loadout_doc = json.loads((validate_data.DATA_DIR / "loadout.json").read_text(encoding="utf-8"))
        self.enemies = json.loads((validate_data.DATA_DIR / "waves.json").read_text(encoding="utf-8"))["enemies"]
        self.stages_doc = json.loads((validate_data.DATA_DIR / "stages.json").read_text(encoding="utf-8"))

    def _run(self, stages_doc: dict | None = None, modules: list | None = None) -> list[str]:
        errors: list[str] = []
        validate_data.validate_m15_stages(
            self.stages_doc if stages_doc is None else stages_doc,
            self.modules if modules is None else modules,
            self.loadout_doc,
            self.enemies,
            errors,
        )
        return errors

    def test_baseline_stages_and_module_tiers_valid(self) -> None:
        self.assertEqual(self._run(), [])
        starters = [m for m in self.modules if m["unlock_stage"] == 0]
        self.assertEqual(len(starters), 6)
        t2 = [m for m in self.modules if m["tier"] == 2]
        t3 = [m for m in self.modules if m["tier"] == 3]
        self.assertEqual(len(t2), 6)
        self.assertEqual(len(t3), 4)
        self.assertEqual([m["unlock_stage"] for m in sorted(t2, key=lambda x: x["unlock_stage"])], [1, 2, 3, 4, 5, 6])
        self.assertEqual([m["unlock_stage"] for m in sorted(t3, key=lambda x: x["unlock_stage"])], [7, 8, 9, 10])
        self.assertEqual(self.stages_doc["endless"]["stage_id"], 99)
        self.assertTrue(self.stages_doc["endless"]["unlock_requires_all_weapons"])

    def test_power_rating_strict_tier_separation_and_loadout_rarity_parity(self) -> None:
        loadout_map = {
            e["template_id"]: e["rarity"]
            for e in self.loadout_doc["catalog"]
            if e["item_kind"] == "MODULE"
        }
        for m in self.modules:
            self.assertEqual(m["rarity"], loadout_map[m["id"]])
        bad_rating = copy.deepcopy(self.modules)
        next(m for m in bad_rating if m["tier"] == 1)["power_rating"] = 80
        self.assertTrue(any("T1 < T2 < T3" in e for e in self._run(modules=bad_rating)))

        bad_rarity = copy.deepcopy(self.modules)
        next(m for m in bad_rarity if m["id"] == 200001)["rarity"] = "GOLD"
        self.assertTrue(any("不匹配" in e or "不一致" in e for e in self._run(modules=bad_rarity)))

    def test_stage_unlock_chain_and_endless_guards(self) -> None:
        bad_rec = copy.deepcopy(self.stages_doc)
        bad_rec["stages"][0]["recommended_module_id"] = 200104
        self.assertTrue(any("进关前已解锁" in e for e in self._run(stages_doc=bad_rec)))

        bad_unlock = copy.deepcopy(self.stages_doc)
        bad_unlock["stages"][0]["unlock_module_id"] = 200203
        self.assertTrue(any("unlock_stage 不匹配" in e for e in self._run(stages_doc=bad_unlock)))

        bad_endless = copy.deepcopy(self.stages_doc)
        bad_endless["endless"]["unlock_requires_all_weapons"] = False
        self.assertTrue(any("endless 配置非法" in e for e in self._run(stages_doc=bad_endless)))

        bad_waves = copy.deepcopy(self.stages_doc)
        bad_waves["stages"][4]["wave_count"] = 2
        self.assertTrue(any("wave_count" in e for e in self._run(stages_doc=bad_waves)))


if __name__ == "__main__":
    unittest.main()
