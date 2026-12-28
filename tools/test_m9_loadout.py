"""Regression checks for M9 Pre-Dive Armory & Extraction Loadout constraints."""
from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_data


class M9LoadoutValidationTest(unittest.TestCase):
    def setUp(self) -> None:
        self.modules = json.loads((validate_data.DATA_DIR / "modules.json").read_text(encoding="utf-8"))["modules"]
        self.cards_doc = json.loads((validate_data.DATA_DIR / "cards.json").read_text(encoding="utf-8"))
        self.upgrades = json.loads((validate_data.DATA_DIR / "meta_upgrades.json").read_text(encoding="utf-8"))["upgrades"]
        self.currencies = {c["id"] for c in json.loads((validate_data.DATA_DIR / "currencies.json").read_text(encoding="utf-8"))["currencies"]}
        self.loadout_doc = json.loads((validate_data.DATA_DIR / "loadout.json").read_text(encoding="utf-8"))
        self.save_doc = json.loads((validate_data.CONTRACTS_DIR / "save_v1.schema.json").read_text(encoding="utf-8"))

    def _run(self, doc: dict) -> list[str]:
        errors: list[str] = []
        seen: dict[int, str] = {}
        validate_data.validate_m9_loadout(
            doc, self.modules, self.cards_doc, self.upgrades, self.currencies, seen, errors
        )
        return errors

    def test_baseline_m9_loadout_valid_and_complete(self) -> None:
        self.assertEqual(self._run(self.loadout_doc), [])
        catalog = self.loadout_doc["catalog"]
        self.assertEqual(len(catalog), 31)
        self.assertEqual(sum(1 for e in catalog if e["item_kind"] == "MODULE"), 16)
        self.assertEqual(sum(1 for e in catalog if e["item_kind"] == "CARD"), 15)
        self.assertEqual(sum(1 for e in catalog if e["rarity"] == "WHITE"), 12)
        self.assertEqual(sum(1 for e in catalog if e["rarity"] == "PURPLE"), 11)
        self.assertEqual(sum(1 for e in catalog if e["rarity"] == "GOLD"), 8)

    def test_rules_guard_insurance_no_lossless_budget_and_shelf(self) -> None:
        bad_ins = copy.deepcopy(self.loadout_doc)
        bad_ins["loadout_rules"]["insurance_refund_milli"] = 1000
        self.assertTrue(any("insurance_refund_milli" in e for e in self._run(bad_ins)))

        bad_budget = copy.deepcopy(self.loadout_doc)
        bad_budget["loadout_rules"]["budget_by_grid_level"]["3"] = 7
        errs = self._run(bad_budget)
        self.assertTrue(any("budget_by_grid_level" in e or "双曜金" in e for e in errs))

        bad_shelf = copy.deepcopy(self.loadout_doc)
        bad_shelf["loadout_rules"]["shelf_slots"][2]["rarity"] = "GOLD"
        self.assertTrue(any("3W/2P/1G" in e for e in self._run(bad_shelf)))

        bad_cards_cap = copy.deepcopy(self.loadout_doc)
        bad_cards_cap["loadout_rules"]["max_equipped_cards"] = 5
        self.assertTrue(any("max_equipped_cards" in e for e in self._run(bad_cards_cap)))

    def test_catalog_guards_price_bounds_no_duplicate_stats_and_coverage(self) -> None:
        dup_stat = copy.deepcopy(self.loadout_doc)
        dup_stat["catalog"][0]["base_damage"] = 99
        self.assertTrue(any("冗余或重复属性" in e for e in self._run(dup_stat)))

        bad_price = copy.deepcopy(self.loadout_doc)
        bad_price["catalog"][0]["price"] = 160
        self.assertTrue(any("合法区间" in e for e in self._run(bad_price)))

        bad_card_tier = copy.deepcopy(self.loadout_doc)
        first_card = next(e for e in bad_card_tier["catalog"] if e["item_kind"] == "CARD")
        first_card["rarity"] = "GOLD"
        first_card["budget_cost"] = 3
        first_card["unlock_best_wave"] = 5
        first_card["price"] = 1800
        self.assertTrue(any("cards.json" in e for e in self._run(bad_card_tier)))

        missing_item = copy.deepcopy(self.loadout_doc)
        missing_item["catalog"].pop()
        self.assertTrue(any("未覆盖全部未弃用策令" in e for e in self._run(missing_item)))

    def test_save_example_armory_and_checksum_guards(self) -> None:
        errors: list[str] = []
        validate_data.validate_save_example_armory(self.save_doc, self.loadout_doc, errors)
        self.assertEqual(errors, [])

        body = {k: v for k, v in self.save_doc["example"].items() if k != "checksum"}
        self.assertEqual(self.save_doc["example"]["checksum"], validate_data.fnv1a64_json(body))

        bad_save = copy.deepcopy(self.save_doc)
        bad_save["example"]["armory"]["stash"][0]["equipped"] = False
        bad_errs: list[str] = []
        validate_data.validate_save_example_armory(bad_save, self.loadout_doc, bad_errs)
        self.assertTrue(any("未装配不可投保" in e for e in bad_errs))

        bad_budget_save = copy.deepcopy(self.save_doc)
        bad_budget_save["example"]["armory"]["stash"].append(
            {"stash_uid": 2, "catalog_id": 800115, "equipped": True, "insured": False}
        )
        bad_budget_save["example"]["armory"]["stash"][-1]["stash_uid"] = 3
        bad_budget_save["example"]["armory"]["next_stash_uid"] = 4
        b_errs: list[str] = []
        validate_data.validate_save_example_armory(bad_budget_save, self.loadout_doc, b_errs)
        self.assertTrue(any("budget_max" in e for e in b_errs))


if __name__ == "__main__":
    unittest.main()
