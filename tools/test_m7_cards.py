"""Regression checks for M7 directive draft & 3-tier rarity constraints."""
from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_data


class M7CardsValidationTest(unittest.TestCase):
    def setUp(self) -> None:
        self.rules = json.loads((validate_data.DATA_DIR / "rules.json").read_text(encoding="utf-8"))
        self.modules = json.loads((validate_data.DATA_DIR / "modules.json").read_text(encoding="utf-8"))["modules"]
        self.cards_doc = json.loads((validate_data.DATA_DIR / "cards.json").read_text(encoding="utf-8"))

    def _run(self, doc: dict) -> list[str]:
        errors: list[str] = []
        seen: dict[int, str] = {}
        validate_data.validate_m7_cards(doc, self.modules, self.rules, seen, errors)
        return errors

    def test_baseline_m7_cards_valid(self) -> None:
        self.assertEqual(self._run(self.cards_doc), [])
        rarities = [c["rarity"] for c in self.cards_doc["cards"]]
        self.assertEqual(rarities.count("WHITE"), 6)
        self.assertEqual(rarities.count("PURPLE"), 5)
        self.assertEqual(rarities.count("GOLD"), 4)
        self.assertEqual(len(rarities), 15)

    def test_odds_sum_and_wave_continuity_guarded(self) -> None:
        bad = copy.deepcopy(self.cards_doc)
        bad["card_rules"]["rarity_odds_by_wave"][0]["gold_milli"] += 1
        self.assertTrue(any("1000" in e for e in self._run(bad)))

        gap = copy.deepcopy(self.cards_doc)
        gap["card_rules"]["rarity_odds_by_wave"][1]["min_wave"] = 5
        self.assertTrue(any("不连续" in e for e in self._run(gap)))

        ext = copy.deepcopy(self.cards_doc)
        ext["card_rules"]["extraction_rarity_odds"]["white_milli"] -= 10
        self.assertTrue(any("1000" in e for e in self._run(ext)))

    def test_rarity_emblem_and_gold_exclusive_effect_guards(self) -> None:
        bad_rarity = copy.deepcopy(self.cards_doc)
        bad_rarity["cards"][0]["rarity"] = "MYTHIC"
        self.assertTrue(any("rarity" in e for e in self._run(bad_rarity)))

        bad_emblem = copy.deepcopy(self.cards_doc)
        bad_emblem["cards"][0]["emblem"] = "unknown_slug"
        self.assertTrue(any("emblem" in e for e in self._run(bad_emblem)))

        dup_emblem = copy.deepcopy(self.cards_doc)
        dup_emblem["cards"][1]["emblem"] = dup_emblem["cards"][0]["emblem"]
        self.assertTrue(any("emblem 重复" in e for e in self._run(dup_emblem)))

        apex_white = copy.deepcopy(self.cards_doc)
        apex_white["cards"][0]["effects"] = [{"kind": "APEX_D2_MULT", "value_milli": 500, "param": 0}]
        self.assertTrue(any("GOLD" in e for e in self._run(apex_white)))

        bad_lock = copy.deepcopy(self.cards_doc)
        bad_lock["cards"][-1]["effects"][0] = {"kind": "HEAT_LOCK", "value_milli": 1000, "param": 250}
        self.assertTrue(any("HEAT_LOCK" in e for e in self._run(bad_lock)))


if __name__ == "__main__":
    unittest.main()
