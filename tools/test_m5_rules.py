"""Regression checks for the numeric constraints shared with the M5 sim."""
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_data


class M5RulesTest(unittest.TestCase):
    def check(self, **changes):
        rules = json.loads((validate_data.DATA_DIR / "rules.json").read_text(encoding="utf-8"))
        errors = []
        validate_data.validate_m5_rules(rules | changes, errors)
        return errors

    def test_positive_integer_timers(self):
        self.assertFalse(self.check())
        for invalid in ("60", None, False, 0):
            with self.subTest(invalid=invalid):
                self.assertIn("overload_duration_ticks 须为正整数", self.check(overload_duration_ticks=invalid))
        self.assertTrue(self.check(overload_cooldown_ticks=59))

    def test_first_tap_safe_and_third_rapid_tap_overheats(self):
        self.assertTrue(self.check(overload_heat_gain_milli=1000))
        self.assertTrue(self.check(overload_heat_gain_milli=600))
        self.assertTrue(self.check(overload_heat_decay_milli=4))
        self.assertTrue(self.check(overload_dmg_mult_milli=1000))

    def test_beacon_and_tempo(self):
        self.assertTrue(self.check(extract_window_waves=[1, 4, 6, 8, 10]))
        self.assertTrue(self.check(endless_extract_interval=1))
        self.assertTrue(self.check(extraction_duration_ticks=399))
        self.assertTrue(self.check(extraction_interval_ticks=[16, 15, 13, 0]))
