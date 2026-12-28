#!/usr/bin/env python3
"""
SSOT 配置表与契约自动化检验脚本（v2.5.0 — Phase 2A 全量强检，含 M7 策令征调与 M9 深渊军械库局前战备）
检查项：
1. JSON 语法与 data_version / contract_version 一致性
2. 6 位分段 ID 合规与全局主键唯一（永不冲突，含 70xxxx 策令、80xxxx 军械库战备目录与 600001..600003 规则表）
3. 严禁在仿真数值字段中出现浮点数（强制整数/千分位定点数）
4. 主外键存在性校验（模块/货币/奇物/奇物池/敌人/波次/双升级线/15张3阶策令全覆盖16模块/31项战备全覆盖16模块+15策令零冗余属性）
5. 契约结构强约束校验（命令枚举与定义对齐、allOf 写命令 seq>=1、事件与拒发码、SaveV3 兼容 V1/V2/2.1/2.2/2.3/2.4 与 example FNV-1a64 校验和）
6. 空间扩容严格超集单调性（3x3 ⊂ 5x3 ⊂ 7x4 ⊂ 8x6）与波次/无尽/M5/M7/M9 规则不变量
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
CONTRACTS_DIR = ROOT / "contracts"

ID_RANGES = {
    "currency": (100001, 109999),
    "module": (200001, 209999),
    "relic": (300001, 309999),
    "enemy_or_wave": (400001, 409999),
    "upgrade": (500001, 509999),
    "rule": (600001, 609999),
    "card": (700001, 709999),
    "loadout_item": (800001, 809999),
}

CARD_RARITIES = ("WHITE", "PURPLE", "GOLD")
CARD_RARITY_SET = frozenset(CARD_RARITIES)
CARD_CATEGORIES = frozenset({"HEAT_DAG", "TURRET", "FIELD", "RELIC_GAMBIT"})
CARD_TARGET_TYPES = frozenset({"TURRET", "CELL", "GRID_ANY", "ENEMY", "GLOBAL"})
CARD_SCOPES = frozenset({"SINGLE", "ADJ", "BRANCH", "AREA_3X3", "ALL_ACTIVE", "LANE_WINDOW"})
CARD_EFFECT_KINDS = frozenset({
    "SLOW_ZONE",
    "RELOAD_NOW",
    "HASTE",
    "D2_MULT",
    "RETARGET_MARK",
    "CRIT_FORCE_NEXT",
    "ARMOR_PEN_ADD",
    "SPLASH_ADD",
    "WALL_COST",
    "ECHO_SPLIT",
    "HEAT_CONVERT",
    "KEEP_REDLINE_NEXT",
    "PHANTOM_LINK",
    "ON_KILL_PULSE",
    "CRIT_RATE_ADD",
    "REFINE_BOOST",
    "APEX_D2_MULT",
    "CRIT_ALL",
    "ARMOR_IGNORE",
    "FUNNEL_ALL",
    "STASIS_RECORD",
    "HEAT_LOCK",
    "DOUBLE_NEXT_CARD",
})
CARD_EMBLEMS = frozenset({
    "cryo_vent",
    "relay_arc",
    "overclock_coil",
    "focus_reticle",
    "prism_split",
    "breach_spear",
    "echo_fork",
    "thermal_arc",
    "phantom_bridge",
    "resonance_sigil",
    "forge_crucible",
    "apex_railgun",
    "astral_bus",
    "stasis_hedron",
    "ember_halo",
})
CARD_DOMAINS = frozenset({"c", "cs", "s"})
M7_COMMANDS = (
    "CMD_DRAFT_OPEN",
    "CMD_DRAFT_PICK",
    "CMD_DRAFT_SKIP",
    "CMD_PLAY_CARD",
)
CARD_REJECT_CODES = (
    "DRAFT_ACTIVE",
    "DRAFT_NOT_OPEN",
    "DRAFT_NO_CHARGES",
    "DRAFT_BAD_SLOT",
    "DRAFT_HAND_FULL",
    "DRAFT_BAD_REPLACE_SLOT",
    "CARD_LOCKED",
    "CARD_NOT_IN_HAND",
    "CARD_TARGET_MISMATCH",
    "CARD_BAD_TARGET",
    "CARD_NO_TARGET",
    "CARD_SOURCE_OFFLINE",
    "CARD_OVERHEAT",
    "CARD_NOTHING_TO_VENT",
    "CARD_WALL_TOO_LOW",
    "CARD_WAVE_LIMIT",
    "CARD_RECYCLE_COOLDOWN",
    "CARD_GCD",
)
CARD_EVENTS = (
    "EVT_DRAFT_OFFERED",
    "EVT_DRAFT_PICKED",
    "EVT_DRAFT_SKIPPED",
    "EVT_CARD_PLAYED",
    "EVT_CARD_EFFECT_ENDED",
    "EVT_CARD_SHATTER",
    "EVT_CARD_KILL_PULSE",
    "EVT_CARD_HAND_CLEARED",
)
M9_COMMANDS = (
    "CMD_LOADOUT_BUY",
    "CMD_LOADOUT_REROLL",
    "CMD_LOADOUT_EQUIP",
    "CMD_LOADOUT_UNEQUIP",
    "CMD_LOADOUT_INSURE",
    "CMD_LOADOUT_SELL",
)
LOADOUT_EVENTS = (
    "EVT_LOADOUT_BOUGHT",
    "EVT_LOADOUT_REROLLED",
    "EVT_LOADOUT_EQUIPPED",
    "EVT_LOADOUT_UNEQUIPPED",
    "EVT_LOADOUT_INSURED",
    "EVT_LOADOUT_SOLD",
    "EVT_LOADOUT_SETTLED",
)
LOADOUT_REJECT_CODES = (
    "LOADOUT_TIER_LOCKED",
    "LOADOUT_SOLD_OUT",
    "LOADOUT_NO_FUNDS",
    "LOADOUT_STASH_FULL",
    "LOADOUT_BUDGET_EXCEEDED",
    "LOADOUT_BAD_ITEM",
    "LOADOUT_ALREADY_EQUIPPED",
    "LOADOUT_INSURE_LIMIT",
    "LOADOUT_NOT_EQUIPPED",
    "LOADOUT_REROLL_UNAVAILABLE",
)
LOADOUT_ITEM_KINDS = frozenset({"MODULE", "CARD"})
LOADOUT_SHELF_FILTERS = frozenset({"MODULE", "CARD", "ANY"})
LOADOUT_CATALOG_KEYS = frozenset({
    "id",
    "item_kind",
    "template_id",
    "rarity",
    "budget_cost",
    "price",
    "unlock_best_wave",
    "deprecated",
})
LOADOUT_PRICE_BOUNDS: dict[tuple[str, str], tuple[int, int]] = {
    ("WHITE", "MODULE"): (80, 150),
    ("WHITE", "CARD"): (70, 110),
    ("PURPLE", "MODULE"): (450, 820),
    ("PURPLE", "CARD"): (360, 600),
    ("GOLD", "MODULE"): (2200, 3800),
    ("GOLD", "CARD"): (1600, 2400),
}


def fnv1a64_json(obj: dict[str, Any]) -> str:
    canonical = json.dumps(obj, separators=(",", ":"), sort_keys=True, ensure_ascii=False)
    h = 0xCBF29CE484222325
    mask = (1 << 64) - 1
    for b in canonical.encode("utf-8"):
        h = ((h ^ b) * 0x100000001B3) & mask
    return f"fnv1a64:{h:016x}"


def fail(errors: list[str], msg: str) -> None:
    errors.append(msg)


def check_no_floats(obj: Any, path: str, errors: list[str]) -> None:
    if isinstance(obj, float):
        fail(errors, f"禁止浮点数值：{path} = {obj}")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            check_no_floats(v, f"{path}.{k}", errors)
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            check_no_floats(v, f"{path}[{i}]", errors)


def register_id(seen: dict[int, str], item_id: int, category: str, source: str, errors: list[str]) -> None:
    lo, hi = ID_RANGES[category]
    if not isinstance(item_id, int) or isinstance(item_id, bool):
        fail(errors, f"{source}: ID 非整数 ({item_id!r})")
        return
    if not (lo <= item_id <= hi):
        fail(errors, f"{source}: ID {item_id} 超出 {category} 分段 [{lo}, {hi}]")
    if item_id in seen:
        fail(errors, f"{source}: 主键冲突 ID {item_id} 已存在于 {seen[item_id]}")
    seen[item_id] = source


def load_json(path: Path, errors: list[str]) -> dict[str, Any]:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:
        fail(errors, f"读取 JSON 失败 {path.name}: {exc}")
        return {}


def validate_contracts(contracts: dict[str, dict[str, Any]], errors: list[str]) -> None:
    cmd_doc = contracts.get("commands.schema.json", {})
    evt_doc = contracts.get("events.schema.json", {})
    save_doc = contracts.get("save_v1.schema.json", {})

    if cmd_doc.get("contract_version") != evt_doc.get("contract_version"):
        fail(errors, "commands.schema.json 与 events.schema.json 的 contract_version 不一致")

    enum_cmds = set(cmd_doc.get("properties", {}).get("type", {}).get("enum", []))
    defined_cmds = set(cmd_doc.get("commands", {}).keys())
    if enum_cmds != defined_cmds:
        fail(errors, f"命令枚举与定义不一致: enum-def={sorted(enum_cmds - defined_cmds)}, def-enum={sorted(defined_cmds - enum_cmds)}")

    all_of = cmd_doc.get("allOf", [])
    has_write_seq_rule = any(
        isinstance(rule, dict)
        and rule.get("else", {}).get("properties", {}).get("seq", {}).get("minimum") == 1
        and rule.get("if", {}).get("properties", {}).get("type", {}).get("const") == "CMD_PREVIEW_PLACEMENT"
        for rule in all_of
    )
    if not has_write_seq_rule:
        fail(errors, "commands.schema.json 缺少强制写命令 seq >= 1 的 allOf Schema 约束")

    for cname, cdef in cmd_doc.get("commands", {}).items():
        if "example" not in cdef or cdef["example"].get("type") != cname:
            fail(errors, f"命令 {cname} 缺少匹配的 example")
        if cdef.get("mutates_state", True) and cdef.get("example", {}).get("seq", 0) < 1:
            fail(errors, f"写命令 {cname} 的 example.seq 必须 >= 1")
        if "allowed_phases" not in cdef or not cdef["allowed_phases"]:
            fail(errors, f"命令 {cname} 缺少 allowed_phases")
        for req_f in cdef.get("required_fields", []):
            if req_f not in cdef.get("field_constraints", {}):
                fail(errors, f"命令 {cname} 必选字段 {req_f} 缺少 field_constraints")
            if req_f not in cdef.get("example", {}).get("payload", {}):
                fail(errors, f"命令 {cname} example.payload 缺少必选字段 {req_f}")

    rejected = evt_doc.get("events", {}).get("EVT_COMMAND_REJECTED", {})
    for code in (
        ("DUPLICATE_SEQ", "CELL_LOCKED", "INVALID_PHASE", "VAULT_FULL", "RELIC_NOT_INSURABLE", "BLUEPRINT_EMPTY")
        + CARD_REJECT_CODES
        + LOADOUT_REJECT_CODES
    ):
        if code not in rejected.get("codes", []):
            fail(errors, f"EVT_COMMAND_REJECTED 缺少必选错误码 {code}")
    for evt_name in CARD_EVENTS + LOADOUT_EVENTS:
        if evt_name not in evt_doc.get("events", {}):
            fail(errors, f"events.schema.json 缺少必选事件 {evt_name}")
    run_ended_fields = evt_doc.get("events", {}).get("EVT_RUN_ENDED", {}).get("required_fields", [])
    if "loadout_settlement" not in run_ended_fields:
        fail(errors, "EVT_RUN_ENDED 缺少必选字段 loadout_settlement")
    for cmd_name in M7_COMMANDS + M9_COMMANDS:
        if cmd_name not in defined_cmds:
            fail(errors, f"commands.schema.json 缺少必选命令 {cmd_name}")
    for cmd_name in M9_COMMANDS:
        cdef = cmd_doc.get("commands", {}).get(cmd_name, {})
        if cdef and cdef.get("allowed_phases") != ["HUB"]:
            fail(errors, f"M9 军械库命令 {cmd_name} 的 allowed_phases 必须为 ['HUB']")

    if save_doc.get("save_version") != 3 or save_doc.get("properties", {}).get("save_version", {}).get("enum") != [1, 2, 3]:
        fail(errors, "save_v1.schema.json save_version 必须为 3，并支持 V1/V2 迁移")
    if not save_doc.get("validation_rules"):
        fail(errors, "save_v1.schema.json 缺少 validation_rules")
    save_ex = save_doc.get("example", {})
    for req_k in save_doc.get("required", []):
        if req_k not in save_ex:
            fail(errors, f"save example 缺少必选顶层字段 {req_k}")
    if isinstance(save_ex, dict) and isinstance(save_ex.get("checksum"), str):
        body = {k: v for k, v in save_ex.items() if k != "checksum"}
        expected_ck = fnv1a64_json(body)
        if save_ex["checksum"] != expected_ck:
            fail(errors, f"save_v1.schema.json example.checksum 不匹配: 实际={save_ex['checksum']}, 期望={expected_ck}")


def validate_m5_rules(rules: dict[str, Any], errors: list[str]) -> None:
    if (rules.get("extract_window_waves") != list(range(2, rules["campaign_waves"] + 1, 2))
            or rules.get("endless_extract_interval") != 2
            or rules.get("extraction_duration_ticks") != 20 * rules["tick_hz"]):
        fail(errors, "撤离信标须在偶数波开启，归航时间须为 20 秒")
    intervals = rules.get("extraction_interval_ticks")
    if not isinstance(intervals, list) or len(intervals) != 4 or not all(type(i) is int and i > 0 for i in intervals):
        fail(errors, "归航四段刷怪间隔须为正整数")
    numeric = ("extraction_speed_bonus_milli", "extraction_load_step_milli", "extraction_load_cap_milli",
                "extraction_hp_milli", "extraction_hp_step_milli", "overload_duration_ticks", "overload_dmg_mult_milli",
                "overload_cooldown_ticks", "overload_heat_gain_milli", "overload_heat_decay_milli", "overload_max_charges_per_wave")
    valid = True
    for key in numeric:
        if type(rules.get(key)) is not int or rules[key] <= 0:
            fail(errors, f"{key} 须为正整数")
            valid = False
    if not valid:
        return
    if (rules.get("overload_max_charges_per_wave") != 3 or
            rules.get("overload_duration_ticks", 0) > rules.get("overload_cooldown_ticks", 0)):
        fail(errors, "每场三次过载，持续时间不可超过冷却")
    gain = rules["overload_heat_gain_milli"]
    decay = rules["overload_cooldown_ticks"] * rules["overload_heat_decay_milli"]
    if not (gain < 1000 and 2 * gain - decay < 1000 <= 3 * gain - 2 * decay):
        fail(errors, "按冷却连续触发时，前两次须安全，第三次须达到熔断阈值")
    if rules["overload_dmg_mult_milli"] <= rules["fixed_scale"]:
        fail(errors, "过载须提升伤害")


def _is_int(val: Any) -> bool:
    return type(val) is int


def _validate_odds_triple(obj: Any, label: str, errors: list[str]) -> tuple[int, int, int] | None:
    if not isinstance(obj, dict):
        fail(errors, f"{label} 须为对象")
        return None
    vals: list[int] = []
    for k in ("white_milli", "purple_milli", "gold_milli"):
        v = obj.get(k)
        if not _is_int(v) or v < 0 or v > 1000:
            fail(errors, f"{label}.{k} 须为 0..1000 整数，实际={v!r}")
            return None
        vals.append(v)
    if sum(vals) != 1000:
        fail(errors, f"{label} 三阶权重总和必须等于 1000，实际={sum(vals)}")
        return None
    return (vals[0], vals[1], vals[2])


def validate_m7_cards(
    cards_doc: dict[str, Any],
    modules: list[dict[str, Any]],
    rules: dict[str, Any],
    seen_ids: dict[int, str],
    errors: list[str],
) -> int:
    cr = cards_doc.get("card_rules")
    if not isinstance(cr, dict):
        fail(errors, "cards.json 缺少 card_rules 对象")
        return 0
    if cr.get("id") != 600002:
        fail(errors, f"cards.json card_rules.id 必须为 600002，实际={cr.get('id')!r}")
    else:
        register_id(seen_ids, cr["id"], "rule", "cards.json:card_rules", errors)
    if cr.get("domain") not in CARD_DOMAINS:
        fail(errors, f"cards.json card_rules.domain 非法: {cr.get('domain')!r}")

    pos_int_keys = (
        "unlock_wave",
        "hand_max",
        "draft_offers_count",
        "draft_charges_per_wave",
        "gold_pity_threshold",
        "skip_vent_milli",
        "skip_resonance_milli",
        "resonance_step_milli",
        "resonance_cap_milli",
        "resonance_purple_shift_milli",
        "resonance_gold_shift_milli",
        "pull2_purple_shift_milli",
        "pull2_gold_shift_milli",
        "card_gcd_ticks",
        "surge_cap_milli",
        "apex_surge_cap_milli",
        "max_splash_bonus",
        "redline_heat_milli",
        "vent_min_heat_milli",
        "aim_time_scale_milli",
        "aim_max_real_ms",
    )
    cr_ok = True
    for k in pos_int_keys:
        if not _is_int(cr.get(k)) or cr[k] <= 0:
            fail(errors, f"card_rules.{k} 须为正整数")
            cr_ok = False
    if cr_ok:
        if cr["draft_offers_count"] != 3:
            fail(errors, "card_rules.draft_offers_count 须为 3（三选一征调）")
        if cr["draft_charges_per_wave"] != 2:
            fail(errors, "card_rules.draft_charges_per_wave 须为 2（每波两次征调）")
        if cr["hand_max"] < 3:
            fail(errors, "card_rules.hand_max 不可小于 3")
        if cr["resonance_cap_milli"] < cr["resonance_step_milli"] or cr["resonance_cap_milli"] % cr["resonance_step_milli"] != 0:
            fail(errors, "card_rules.resonance_cap_milli 须为 resonance_step_milli 的正整数倍")
        if not (0 < cr["vent_min_heat_milli"] < cr["redline_heat_milli"] < 1000):
            fail(errors, "card_rules 须满足 0 < vent_min_heat_milli < redline_heat_milli < 1000")
        if cr["surge_cap_milli"] < rules["overload_dmg_mult_milli"]:
            fail(errors, "card_rules.surge_cap_milli 不可低于过载伤害倍率")
        if cr["apex_surge_cap_milli"] < cr["surge_cap_milli"]:
            fail(errors, "card_rules.apex_surge_cap_milli 不可低于 surge_cap_milli")
        if not (0 < cr["aim_time_scale_milli"] < 1000):
            fail(errors, "card_rules.aim_time_scale_milli 须位于 (0, 1000)")
        if cr["aim_max_real_ms"] > 5000:
            fail(errors, "card_rules.aim_max_real_ms 不可超过 5000ms")

    if cr.get("rarity_tiers") != list(CARD_RARITIES):
        fail(errors, f"card_rules.rarity_tiers 必须为 {list(CARD_RARITIES)}，实际={cr.get('rarity_tiers')!r}")

    bands = cr.get("rarity_odds_by_wave")
    if not isinstance(bands, list) or not bands:
        fail(errors, "card_rules.rarity_odds_by_wave 须为非空波次概率表")
    else:
        expected_min = 1
        prev_gold = -1
        for idx, band in enumerate(bands):
            blabel = f"card_rules.rarity_odds_by_wave[{idx}]"
            if not isinstance(band, dict):
                fail(errors, f"{blabel} 须为对象")
                continue
            mn, mx = band.get("min_wave"), band.get("max_wave")
            if not _is_int(mn) or not _is_int(mx) or mn > mx:
                fail(errors, f"{blabel} 波次区间非法: [{mn!r}, {mx!r}]")
            elif mn != expected_min:
                fail(errors, f"{blabel} 波次区间不连续: 期望 min_wave={expected_min}, 实际={mn}")
            else:
                expected_min = mx + 1
            triple = _validate_odds_triple(band, blabel, errors)
            if triple is not None:
                if triple[2] < prev_gold:
                    fail(errors, f"{blabel} gold_milli 不可随波次下降 ({triple[2]} < {prev_gold})")
                prev_gold = triple[2]
        if expected_min <= rules["campaign_waves"]:
            fail(errors, f"card_rules.rarity_odds_by_wave 未覆盖至第 {rules['campaign_waves']} 波及无尽")

    _validate_odds_triple(cr.get("extraction_rarity_odds"), "card_rules.extraction_rarity_odds", errors)

    cards = cards_doc.get("cards")
    if not isinstance(cards, list) or not cards:
        fail(errors, "cards.json 缺少非空 cards 列表")
        return 0

    active_module_ids = {m["id"] for m in modules if not m.get("deprecated", False)}
    seen_codes: set[str] = set()
    seen_emblems: set[str] = set()
    covered_modules: dict[int, int] = {}
    rarity_counts: dict[str, int] = {r: 0 for r in CARD_RARITIES}

    for card in cards:
        if not isinstance(card, dict):
            fail(errors, "cards.json cards 元素必须为对象")
            continue
        cid = card.get("id")
        code = card.get("code")
        label = f"cards.json:{code or cid}"
        register_id(seen_ids, cid, "card", label, errors)
        if not isinstance(code, str) or not code:
            fail(errors, f"{label}: code 须为非空字符串")
        elif code in seen_codes:
            fail(errors, f"{label}: code 重复 ({code})")
        else:
            seen_codes.add(code)

        for forbidden_key in ("delay_ticks", "redline_band_max_milli", "glyph"):
            if forbidden_key in card:
                fail(errors, f"{label}: 禁止出现已废除字段 {forbidden_key}")

        rarity = card.get("rarity")
        if rarity not in CARD_RARITY_SET:
            fail(errors, f"{label}: rarity 非法 ({rarity!r})")
        elif not card.get("deprecated", False):
            rarity_counts[rarity] += 1

        emblem = card.get("emblem")
        if emblem not in CARD_EMBLEMS:
            fail(errors, f"{label}: emblem 非法 ({emblem!r})")
        elif emblem in seen_emblems:
            fail(errors, f"{label}: emblem 重复 ({emblem})")
        else:
            seen_emblems.add(emblem)

        if card.get("domain") not in CARD_DOMAINS:
            fail(errors, f"{label}: domain 非法 ({card.get('domain')!r})")
        if card.get("category") not in CARD_CATEGORIES:
            fail(errors, f"{label}: category 非法 ({card.get('category')!r})")
        if card.get("target_type") not in CARD_TARGET_TYPES:
            fail(errors, f"{label}: target_type 非法 ({card.get('target_type')!r})")
        if card.get("scope") not in CARD_SCOPES:
            fail(errors, f"{label}: scope 非法 ({card.get('scope')!r})")
        if not isinstance(card.get("finale_allowed"), bool):
            fail(errors, f"{label}: finale_allowed 须为布尔值")
        if not isinstance(card.get("deprecated"), bool):
            fail(errors, f"{label}: deprecated 须为布尔值")

        src_ids = card.get("source_template_ids")
        if not isinstance(src_ids, list) or not src_ids:
            fail(errors, f"{label}: source_template_ids 须为非空模块 ID 列表")
        else:
            local_seen: set[int] = set()
            for mid in src_ids:
                if not _is_int(mid) or mid not in active_module_ids:
                    fail(errors, f"{label}: source_template_ids 引用不存在或已弃用模块 {mid!r}")
                elif mid in local_seen:
                    fail(errors, f"{label}: source_template_ids 存在重复模块 {mid}")
                else:
                    local_seen.add(mid)
                    if mid in covered_modules:
                        fail(errors, f"{label}: 模块 {mid} 已被卡牌 {covered_modules[mid]} 映射")
                    elif _is_int(cid):
                        covered_modules[mid] = cid

        for heat_key in ("heat_delta_milli", "redline_heat_delta_milli"):
            hv = card.get(heat_key)
            if not _is_int(hv) or not (-1000 < hv < 1000):
                fail(errors, f"{label}: {heat_key} 须为满足 -1000 < x < 1000 的整数，实际={hv!r}")

        for dur_key in ("duration_ticks", "redline_duration_ticks"):
            dv = card.get(dur_key)
            if not _is_int(dv) or dv <= 0:
                fail(errors, f"{label}: {dur_key} 须为正整数，实际={dv!r}")

        for nonneg_key in ("wall_cost", "max_plays_per_wave"):
            nv = card.get(nonneg_key)
            if not _is_int(nv) or nv < 0:
                fail(errors, f"{label}: {nonneg_key} 须为非负整数，实际={nv!r}")

        max_splash = cr.get("max_splash_bonus", 3) if cr_ok else 3
        redline_heat = cr.get("redline_heat_milli", 550) if cr_ok else 550
        for fx_field in ("effects", "redline_effects"):
            fx_list = card.get(fx_field)
            if not isinstance(fx_list, list) or not fx_list:
                fail(errors, f"{label}: {fx_field} 须为非空列表")
                continue
            for idx, fx in enumerate(fx_list):
                fx_lbl = f"{label}.{fx_field}[{idx}]"
                if not isinstance(fx, dict) or set(fx.keys()) != {"kind", "value_milli", "param"}:
                    fail(errors, f"{fx_lbl}: 必须严格包含 {{kind, value_milli, param}}")
                    continue
                kind = fx["kind"]
                if kind not in CARD_EFFECT_KINDS:
                    fail(errors, f"{fx_lbl}: kind 非法 ({kind!r})")
                    continue
                val, par = fx["value_milli"], fx["param"]
                if not _is_int(val) or not _is_int(par):
                    fail(errors, f"{fx_lbl}: value_milli 与 param 须为整数")
                    continue
                if kind == "SLOW_ZONE" and not (0 < val <= rules["max_slow_milli"] and par > 0):
                    fail(errors, f"{fx_lbl}: SLOW_ZONE 参数越界")
                elif kind == "ARMOR_PEN_ADD" and not (0 < val <= rules["max_armor_pen_milli"]):
                    fail(errors, f"{fx_lbl}: ARMOR_PEN_ADD 超出 max_armor_pen_milli")
                elif kind == "SPLASH_ADD" and not (1 <= par <= max_splash):
                    fail(errors, f"{fx_lbl}: SPLASH_ADD param 超出 [1, {max_splash}]")
                elif kind == "ECHO_SPLIT" and not (0 < val <= 1000 and par >= 1):
                    fail(errors, f"{fx_lbl}: ECHO_SPLIT 参数越界")
                elif kind == "HEAT_CONVERT" and not (val > 0 and par > 0):
                    fail(errors, f"{fx_lbl}: HEAT_CONVERT 参数须为正整数")
                elif kind == "ON_KILL_PULSE" and not (0 < val <= 1000 and par > 0):
                    fail(errors, f"{fx_lbl}: ON_KILL_PULSE 参数越界")
                elif kind == "CRIT_RATE_ADD" and not (0 < val <= 1000):
                    fail(errors, f"{fx_lbl}: CRIT_RATE_ADD value_milli 须位于 (0, 1000]")
                elif kind == "REFINE_BOOST" and par < 1:
                    fail(errors, f"{fx_lbl}: REFINE_BOOST param 须 >= 1")
                elif kind in ("APEX_D2_MULT", "FUNNEL_ALL"):
                    if rarity != "GOLD":
                        fail(errors, f"{fx_lbl}: {kind} 仅允许用于 GOLD 曜金策令")
                    if val <= 0 or (kind == "FUNNEL_ALL" and par < 1):
                        fail(errors, f"{fx_lbl}: {kind} 参数越界")
                elif kind == "ARMOR_IGNORE" and val != 1000:
                    fail(errors, f"{fx_lbl}: ARMOR_IGNORE value_milli 必须为 1000")
                elif kind == "STASIS_RECORD" and not (val >= 1000 and par > 0):
                    fail(errors, f"{fx_lbl}: STASIS_RECORD 参数越界")
                elif kind == "HEAT_LOCK" and not (redline_heat <= val < 1000 and 0 <= par < redline_heat):
                    fail(errors, f"{fx_lbl}: HEAT_LOCK 须满足 redline <= value_milli < 1000 且 0 <= param < redline")
                elif kind == "DOUBLE_NEXT_CARD" and par < 1:
                    fail(errors, f"{fx_lbl}: DOUBLE_NEXT_CARD param 须 >= 1")

    min_per_tier = cr.get("draft_offers_count", 3) if cr_ok else 3
    for tier, count in rarity_counts.items():
        if count < min_per_tier:
            fail(errors, f"cards.json 稀有度 {tier} 有效卡数({count}) 少于单次征调数({min_per_tier})")

    uncovered = sorted(active_module_ids - set(covered_modules.keys()))
    if uncovered:
        fail(errors, f"cards.json 未覆盖全部未弃用模块: 缺失 {uncovered}")
    return len(cards)


def validate_m9_loadout(
    loadout_doc: dict[str, Any],
    modules: list[dict[str, Any]],
    cards_doc: dict[str, Any],
    upgrades: list[dict[str, Any]],
    currency_ids: set[int],
    seen_ids: dict[int, str],
    errors: list[str],
) -> int:
    lr = loadout_doc.get("loadout_rules")
    if not isinstance(lr, dict):
        fail(errors, "loadout.json 缺少 loadout_rules 对象")
        return 0
    if lr.get("id") != 600003:
        fail(errors, f"loadout.json loadout_rules.id 必须为 600003，实际={lr.get('id')!r}")
    else:
        register_id(seen_ids, lr["id"], "rule", "loadout.json:loadout_rules", errors)
    if lr.get("domain") not in CARD_DOMAINS:
        fail(errors, f"loadout.json loadout_rules.domain 非法: {lr.get('domain')!r}")
    if lr.get("currency_id") not in currency_ids:
        fail(errors, f"loadout.json loadout_rules.currency_id 不存在: {lr.get('currency_id')!r}")

    pos_keys = (
        "stash_max",
        "shelf_size",
        "max_insured",
        "max_equipped_cards",
        "reroll_cost",
        "max_rerolls_per_cycle",
        "maintenance_fee_milli",
        "insurance_premium_milli",
        "insurance_refund_milli",
        "sellback_milli",
    )
    lr_ok = True
    for k in pos_keys:
        if not _is_int(lr.get(k)) or lr[k] <= 0:
            fail(errors, f"loadout_rules.{k} 须为正整数")
            lr_ok = False

    hand_max = cards_doc.get("card_rules", {}).get("hand_max", 4)
    if lr_ok:
        if lr["stash_max"] != 16:
            fail(errors, f"loadout_rules.stash_max 须为 16，实际={lr['stash_max']}")
        if lr["shelf_size"] != 6:
            fail(errors, f"loadout_rules.shelf_size 须为 6，实际={lr['shelf_size']}")
        if lr["max_insured"] != 1:
            fail(errors, f"loadout_rules.max_insured 须为 1（单局至多投保 1 件），实际={lr['max_insured']}")
        if lr["max_equipped_cards"] != hand_max:
            fail(errors, f"loadout_rules.max_equipped_cards({lr['max_equipped_cards']}) 须等于 card_rules.hand_max({hand_max})")
        if lr["reroll_cost"] != 60:
            fail(errors, f"loadout_rules.reroll_cost 须为 60，实际={lr['reroll_cost']}")
        if lr["maintenance_fee_milli"] != 150:
            fail(errors, f"loadout_rules.maintenance_fee_milli 须为 150 (15%)，实际={lr['maintenance_fee_milli']}")
        if lr["insurance_premium_milli"] != 120:
            fail(errors, f"loadout_rules.insurance_premium_milli 须为 120 (12%)，实际={lr['insurance_premium_milli']}")
        if not (0 < lr["insurance_refund_milli"] < 1000) or lr["insurance_refund_milli"] != 700:
            fail(errors, f"loadout_rules.insurance_refund_milli 须为 700 (70%，严禁 100% 无损保装备)，实际={lr['insurance_refund_milli']}")
        if lr["sellback_milli"] != 500:
            fail(errors, f"loadout_rules.sellback_milli 须为 500 (50%)，实际={lr['sellback_milli']}")

    if lr.get("rarity_tiers") != list(CARD_RARITIES):
        fail(errors, f"loadout_rules.rarity_tiers 须为 {list(CARD_RARITIES)}")

    budget_by_rarity = lr.get("budget_cost_by_rarity")
    expected_budget_cost = {"WHITE": 1, "PURPLE": 2, "GOLD": 3}
    if budget_by_rarity != expected_budget_cost:
        fail(errors, f"loadout_rules.budget_cost_by_rarity 须为 {expected_budget_cost}，实际={budget_by_rarity!r}")

    unlock_by_rarity = lr.get("unlock_best_wave_by_rarity")
    expected_unlock = {"WHITE": 0, "PURPLE": 2, "GOLD": 5}
    if unlock_by_rarity != expected_unlock:
        fail(errors, f"loadout_rules.unlock_best_wave_by_rarity 须为 {expected_unlock}，实际={unlock_by_rarity!r}")

    grid_upgrade = next((u for u in upgrades if u.get("id") == 500002), None)
    max_grid_lv = grid_upgrade["max_level"] if isinstance(grid_upgrade, dict) else 3
    budget_by_grid = lr.get("budget_by_grid_level")
    expected_grid_budget = {"0": 3, "1": 4, "2": 5, "3": 6}
    if not isinstance(budget_by_grid, dict):
        fail(errors, "loadout_rules.budget_by_grid_level 须为对象")
    else:
        prev_b = 0
        for lv in range(0, max_grid_lv + 1):
            val = budget_by_grid.get(str(lv))
            if not _is_int(val) or val < prev_b:
                fail(errors, f"loadout_rules.budget_by_grid_level['{lv}'] 非法或非单调递增: {val!r}")
            else:
                prev_b = val
        if budget_by_grid != expected_grid_budget:
            fail(errors, f"loadout_rules.budget_by_grid_level 须为 {expected_grid_budget}，实际={budget_by_grid!r}")
        if isinstance(budget_by_rarity, dict) and _is_int(budget_by_rarity.get("GOLD")):
            if prev_b > 2 * budget_by_rarity["GOLD"]:
                fail(errors, "最高预算上限不可超过双曜金（须 <= 2 * GOLD budget_cost 以防三金碾压）")

    shelf_slots = lr.get("shelf_slots")
    if not isinstance(shelf_slots, list) or len(shelf_slots) != lr.get("shelf_size", 6):
        fail(errors, "loadout_rules.shelf_slots 长度必须等于 shelf_size (6)")
    else:
        tier_counts = {"WHITE": 0, "PURPLE": 0, "GOLD": 0}
        kind_filters: set[str] = set()
        for idx, slot in enumerate(shelf_slots):
            slabel = f"loadout_rules.shelf_slots[{idx}]"
            if not isinstance(slot, dict) or set(slot.keys()) != {"slot_index", "rarity", "kind_filter"}:
                fail(errors, f"{slabel} 须严格包含 {{slot_index, rarity, kind_filter}}")
                continue
            if slot["slot_index"] != idx:
                fail(errors, f"{slabel} slot_index 必须连续递增: 期望 {idx} 实际 {slot['slot_index']!r}")
            if slot["rarity"] not in CARD_RARITY_SET:
                fail(errors, f"{slabel} rarity 非法: {slot['rarity']!r}")
            else:
                tier_counts[slot["rarity"]] += 1
            if slot["kind_filter"] not in LOADOUT_SHELF_FILTERS:
                fail(errors, f"{slabel} kind_filter 非法: {slot['kind_filter']!r}")
            else:
                kind_filters.add(slot["kind_filter"])
        if tier_counts != {"WHITE": 3, "PURPLE": 2, "GOLD": 1}:
            fail(errors, f"loadout_rules.shelf_slots 稀有度配比必须为 3W/2P/1G，实际={tier_counts}")
        if "MODULE" not in kind_filters or "CARD" not in kind_filters:
            fail(errors, "loadout_rules.shelf_slots 须同时包含 MODULE 与 CARD 保底槽位")

    catalog = loadout_doc.get("catalog")
    if not isinstance(catalog, list) or not catalog:
        fail(errors, "loadout.json 缺少非空 catalog 列表")
        return 0

    active_module_ids = {m["id"] for m in modules if not m.get("deprecated", False)}
    active_cards = {c["id"]: c for c in cards_doc.get("cards", []) if not c.get("deprecated", False)}
    seen_targets: dict[tuple[str, int], int] = {}
    covered_modules: set[int] = set()
    covered_cards: set[int] = set()
    pool_counts: dict[tuple[str, str], int] = {}

    for entry in catalog:
        if not isinstance(entry, dict):
            fail(errors, "loadout.json catalog 元素必须为对象")
            continue
        cid = entry.get("id")
        label = f"loadout.json:catalog:{cid}"
        register_id(seen_ids, cid, "loadout_item", label, errors)
        extra_keys = sorted(set(entry.keys()) - LOADOUT_CATALOG_KEYS)
        missing_keys = sorted(LOADOUT_CATALOG_KEYS - set(entry.keys()))
        if extra_keys:
            fail(errors, f"{label}: 禁止冗余或重复属性字段 {extra_keys}")
        if missing_keys:
            fail(errors, f"{label}: 缺少必选字段 {missing_keys}")
            continue
        kind = entry["item_kind"]
        tid = entry["template_id"]
        rarity = entry["rarity"]
        bcost = entry["budget_cost"]
        price = entry["price"]
        uwave = entry["unlock_best_wave"]
        if not isinstance(entry["deprecated"], bool):
            fail(errors, f"{label}: deprecated 须为布尔值")
        if kind not in LOADOUT_ITEM_KINDS:
            fail(errors, f"{label}: item_kind 非法 ({kind!r})")
            continue
        if not _is_int(tid):
            fail(errors, f"{label}: template_id 须为整数")
            continue
        if rarity not in CARD_RARITY_SET:
            fail(errors, f"{label}: rarity 非法 ({rarity!r})")
            continue
        if kind == "MODULE":
            if tid not in active_module_ids:
                fail(errors, f"{label}: 引用不存在或已弃用 module_id={tid}")
            elif not entry["deprecated"]:
                covered_modules.add(tid)
        else:
            if tid not in active_cards:
                fail(errors, f"{label}: 引用不存在或已弃用 card_id={tid}")
            else:
                if active_cards[tid]["rarity"] != rarity:
                    fail(errors, f"{label}: 策令 {tid} rarity({rarity}) 与 cards.json({active_cards[tid]['rarity']}) 不一致")
                if not entry["deprecated"]:
                    covered_cards.add(tid)

        tkey = (kind, tid)
        if tkey in seen_targets:
            fail(errors, f"{label}: 重复映射 {kind}:{tid}（已存在于 {seen_targets[tkey]}）")
        elif _is_int(cid):
            seen_targets[tkey] = cid

        if isinstance(budget_by_rarity, dict) and bcost != budget_by_rarity.get(rarity):
            fail(errors, f"{label}: budget_cost({bcost!r}) 与 rarity({rarity}) 规则不符")
        if isinstance(unlock_by_rarity, dict) and uwave != unlock_by_rarity.get(rarity):
            fail(errors, f"{label}: unlock_best_wave({uwave!r}) 与 rarity({rarity}) 规则不符")
        lo, hi = LOADOUT_PRICE_BOUNDS[(rarity, kind)]
        if not _is_int(price) or not (lo <= price <= hi):
            fail(errors, f"{label}: price({price!r}) 超出 {rarity} {kind} 合法区间 [{lo}, {hi}]")
        if not entry["deprecated"]:
            pool_counts[(rarity, kind)] = pool_counts.get((rarity, kind), 0) + 1

    missing_mods = sorted(active_module_ids - covered_modules)
    if missing_mods:
        fail(errors, f"loadout.json 未覆盖全部未弃用模块: 缺失 {missing_mods}")
    missing_cards = sorted(set(active_cards.keys()) - covered_cards)
    if missing_cards:
        fail(errors, f"loadout.json 未覆盖全部未弃用策令: 缺失 {missing_cards}")
    for tier in CARD_RARITIES:
        for kind in ("MODULE", "CARD"):
            if pool_counts.get((tier, kind), 0) < 1:
                fail(errors, f"loadout.json 缺少 {tier}/{kind} 可售条目")
    return len(catalog)


def validate_save_example_armory(
    save_doc: dict[str, Any],
    loadout_doc: dict[str, Any],
    errors: list[str],
) -> None:
    ex = save_doc.get("example", {})
    armory = ex.get("armory")
    if not isinstance(armory, dict):
        fail(errors, "save_v1.schema.json example 缺少 M9 armory 字段")
        return
    lr = loadout_doc.get("loadout_rules", {})
    catalog_map = {e["id"]: e for e in loadout_doc.get("catalog", []) if isinstance(e, dict) and "id" in e}
    rng_str = armory.get("armory_rng_state")
    if not isinstance(rng_str, str) or not rng_str.lstrip("-").isdigit() or rng_str in ("", "-"):
        fail(errors, f"save example armory.armory_rng_state 须为有符号十进制字符串: {rng_str!r}")
    shelf = armory.get("shelf")
    slots_cfg = lr.get("shelf_slots", [])
    if not isinstance(shelf, list) or len(shelf) != len(slots_cfg):
        fail(errors, "save example armory.shelf 长度与 loadout_rules.shelf_slots 不一致")
    else:
        seen_cids: set[int] = set()
        for idx, slot in enumerate(shelf):
            cfg = slots_cfg[idx]
            cid = slot.get("catalog_id")
            spec = catalog_map.get(cid)
            if slot.get("slot_index") != idx or spec is None or cid in seen_cids:
                fail(errors, f"save example armory.shelf[{idx}] 无效或重复 catalog_id={cid!r}")
                continue
            seen_cids.add(cid)
            if spec["rarity"] != cfg["rarity"] or (cfg["kind_filter"] != "ANY" and spec["item_kind"] != cfg["kind_filter"]):
                fail(errors, f"save example armory.shelf[{idx}] 不符合槽位配方 {cfg}")
    stash = armory.get("stash", [])
    next_uid = armory.get("next_stash_uid", 0)
    grid_lv = str(ex.get("meta", {}).get("upgrades", {}).get("500002", 0))
    budget_max = lr.get("budget_by_grid_level", {}).get(grid_lv, 3)
    budget_used = 0
    insured_cnt = 0
    card_cnt = 0
    seen_uids: set[int] = set()
    for item in stash:
        uid = item.get("stash_uid")
        spec = catalog_map.get(item.get("catalog_id"))
        if not _is_int(uid) or uid < 1 or uid >= next_uid or uid in seen_uids or spec is None:
            fail(errors, f"save example armory.stash 条目无效: {item!r}")
            continue
        seen_uids.add(uid)
        if item.get("insured") and not item.get("equipped"):
            fail(errors, f"save example armory.stash uid={uid} 未装配不可投保")
        if item.get("insured"):
            insured_cnt += 1
        if item.get("equipped"):
            budget_used += spec["budget_cost"]
            if spec["item_kind"] == "CARD":
                card_cnt += 1
    if len(stash) > lr.get("stash_max", 16):
        fail(errors, "save example armory.stash 超出 stash_max")
    if insured_cnt > lr.get("max_insured", 1):
        fail(errors, "save example armory.stash 投保件数超出 max_insured")
    if budget_used > budget_max:
        fail(errors, f"save example armory.stash 已装配预算({budget_used}) 超出 budget_max({budget_max})")
    if card_cnt > lr.get("max_equipped_cards", 4):
        fail(errors, "save example armory.stash 已装配策令数超出 max_equipped_cards")


def validate_m15_stages(
    stages_doc: dict[str, Any],
    modules: list[dict[str, Any]],
    loadout_doc: dict[str, Any],
    enemies: list[dict[str, Any]],
    errors: list[str],
) -> int:
    tier_to_rarity = {1: "WHITE", 2: "PURPLE", 3: "GOLD"}
    loadout_mod_rarity = {
        e["template_id"]: e["rarity"]
        for e in loadout_doc.get("catalog", [])
        if e.get("item_kind") == "MODULE" and not e.get("deprecated", False)
    }
    mod_by_id: dict[int, dict[str, Any]] = {}
    starters: list[int] = []
    ratings_by_tier: dict[int, list[int]] = {1: [], 2: [], 3: []}
    for m in modules:
        mid = m["id"]
        mod_by_id[mid] = m
        tier, rarity, rating, ustage = m.get("tier"), m.get("rarity"), m.get("power_rating"), m.get("unlock_stage")
        lbl = f"modules.json:{mid}"
        if tier not in tier_to_rarity:
            fail(errors, f"{lbl}: tier 须为 1/2/3，实际={tier!r}")
            continue
        if rarity != tier_to_rarity[tier]:
            fail(errors, f"{lbl}: rarity({rarity!r}) 与 tier({tier}) 不匹配")
        if loadout_mod_rarity.get(mid) != rarity:
            fail(errors, f"{lbl}: rarity({rarity!r}) 与 loadout.json({loadout_mod_rarity.get(mid)!r}) 不一致")
        if not _is_int(rating) or not (1 <= rating <= 100):
            fail(errors, f"{lbl}: power_rating 须为 1..100 整数，实际={rating!r}")
        else:
            ratings_by_tier[tier].append(rating)
        if not _is_int(ustage) or not (0 <= ustage <= 10):
            fail(errors, f"{lbl}: unlock_stage 须为 0..10 整数，实际={ustage!r}")
        elif ustage == 0:
            starters.append(mid)
    if len(starters) != 6:
        fail(errors, f"modules.json 初始解锁 (unlock_stage==0) 武器须为 6 件，实际={len(starters)}")
    if all(ratings_by_tier[t] for t in (1, 2, 3)):
        if not (max(ratings_by_tier[1]) < min(ratings_by_tier[2]) and max(ratings_by_tier[2]) < min(ratings_by_tier[3])):
            fail(errors, f"modules.json power_rating 未严格满足 T1 < T2 < T3: {ratings_by_tier}")

    stages = stages_doc.get("stages")
    if not isinstance(stages, list) or len(stages) != 10:
        fail(errors, "stages.json 须严格包含 10 个战役关卡 (S01..S10)")
        return 0
    enemy_ids = {e["id"] for e in enemies}
    req_keys = {
        "stage_id", "code", "name", "english_tag", "subtitle", "pacing_beat", "bg_theme",
        "wave_count", "hp_mult_milli", "def_bonus", "speed_mult_milli", "unlock_module_id",
        "first_clear_essence", "recommended_module_id", "counter_hint", "enemy_preview",
        "boss_stage", "star_hp_threshold",
    }
    unlocked_by_stages: set[int] = set()
    prev_waves = 0
    for idx, st in enumerate(stages, start=1):
        slbl = f"stages.json:S{idx:02d}"
        missing = sorted(req_keys - set(st.keys()))
        if missing:
            fail(errors, f"{slbl}: 缺少必选字段 {missing}")
            continue
        if st["stage_id"] != idx or st["code"] != f"S{idx:02d}":
            fail(errors, f"{slbl}: stage_id/code 须为 {idx}/S{idx:02d}")
        if st["pacing_beat"] not in ("序", "破", "急", "转", "合"):
            fail(errors, f"{slbl}: pacing_beat 非法 ({st['pacing_beat']!r})")
        if st["bg_theme"] not in ("corridor", "furnace", "vault"):
            fail(errors, f"{slbl}: bg_theme 非法 ({st['bg_theme']!r})")
        wc = st["wave_count"]
        if not _is_int(wc) or not (1 <= wc <= 10) or wc < prev_waves:
            fail(errors, f"{slbl}: wave_count 非法或非单调不减 ({wc!r})")
        prev_waves = wc if _is_int(wc) else prev_waves
        for k in ("hp_mult_milli", "speed_mult_milli", "first_clear_essence"):
            if not _is_int(st[k]) or st[k] <= 0:
                fail(errors, f"{slbl}: {k} 须为正整数")
        if not _is_int(st["def_bonus"]) or st["def_bonus"] < 0:
            fail(errors, f"{slbl}: def_bonus 须为非负整数")
        if st["star_hp_threshold"] != 70 or not isinstance(st["boss_stage"], bool):
            fail(errors, f"{slbl}: star_hp_threshold 须为 70 且 boss_stage 为布尔值")
        ep = st["enemy_preview"]
        if not isinstance(ep, list) or not ep or any(eid not in enemy_ids for eid in ep):
            fail(errors, f"{slbl}: enemy_preview 引用不存在敌人 {ep!r}")
        umid = st["unlock_module_id"]
        if umid not in mod_by_id or mod_by_id[umid].get("unlock_stage") != idx or umid in unlocked_by_stages:
            fail(errors, f"{slbl}: unlock_module_id({umid}) 与 modules.json unlock_stage 不匹配或重复")
        else:
            unlocked_by_stages.add(umid)
        rmid = st["recommended_module_id"]
        if rmid not in mod_by_id or mod_by_id[rmid].get("unlock_stage", 99) >= idx:
            fail(errors, f"{slbl}: recommended_module_id({rmid}) 必须在进关前已解锁")
    all_active = {m["id"] for m in modules if not m.get("deprecated", False)}
    if set(starters) | unlocked_by_stages != all_active:
        fail(errors, f"stages.json 初始+通关解锁集合未完整覆盖 16 件武器: 差集={sorted(all_active ^ (set(starters) | unlocked_by_stages))}")
    endless = stages_doc.get("endless", {})
    if (endless.get("stage_id") != 99 or endless.get("code") != "ENDLESS_ABYSS"
            or endless.get("unlock_requires_all_weapons") is not True
            or endless.get("hp_mult_milli") != 1000 or endless.get("def_bonus") != 0
            or endless.get("speed_mult_milli") != 1000
            or endless.get("bg_theme") not in ("corridor", "furnace", "vault")
            or not endless.get("enemy_preview")
            or any(eid not in enemy_ids for eid in endless.get("enemy_preview", []))):
        fail(errors, "stages.json endless 配置非法")
    return len(stages)


def main() -> int:
    errors: list[str] = []
    seen_ids: dict[int, str] = {}

    required_data = [
        "rules.json",
        "currencies.json",
        "modules.json",
        "relics.json",
        "waves.json",
        "meta_upgrades.json",
        "cards.json",
        "loadout.json",
        "stages.json",
    ]
    loaded: dict[str, dict[str, Any]] = {}
    versions: set[str] = set()

    for fname in required_data:
        fpath = DATA_DIR / fname
        if not fpath.exists():
            fail(errors, f"缺少必需数据表: {fpath}")
            continue
        data = load_json(fpath, errors)
        loaded[fname] = data
        check_no_floats(data, fname, errors)
        if "data_version" in data:
            versions.add(str(data["data_version"]))
        else:
            fail(errors, f"{fname} 缺少 data_version")

    contracts: dict[str, dict[str, Any]] = {}
    for cf in ["commands.schema.json", "events.schema.json", "save_v1.schema.json"]:
        cpath = CONTRACTS_DIR / cf
        if not cpath.exists():
            fail(errors, f"缺少契约文件: {cpath}")
        else:
            cdoc = load_json(cpath, errors)
            check_no_floats(cdoc, cf, errors)
            contracts[cf] = cdoc

    if len(versions) > 1:
        fail(errors, f"data_version 不一致: {sorted(versions)}")

    if errors:
        return report(errors)

    validate_contracts(contracts, errors)

    rules = loaded["rules.json"]
    for name, contract in contracts.items():
        if contract.get("contract_version") != rules["data_version"]:
            fail(errors, f"{name} 与 data_version 不一致")
    example = contracts["save_v1.schema.json"].get("example", {})
    if example.get("save_version") != 3 or example.get("data_version") != rules["data_version"]:
        fail(errors, "存档样例版本漂移")
    currencies = loaded["currencies.json"]["currencies"]
    modules = loaded["modules.json"]["modules"]
    relics = loaded["relics.json"]["relics"]
    enemies = loaded["waves.json"]["enemies"]
    waves = loaded["waves.json"]["waves"]
    upgrades = loaded["meta_upgrades.json"]["upgrades"]

    register_id(seen_ids, rules["id"], "rule", "rules.json", errors)

    currency_ids: set[int] = set()
    for c in currencies:
        register_id(seen_ids, c["id"], "currency", "currencies.json", errors)
        currency_ids.add(c["id"])

    module_ids: set[int] = set()
    for m in modules:
        register_id(seen_ids, m["id"], "module", f"modules.json:{m.get('code')}", errors)
        module_ids.add(m["id"])
        if m["dag_tier"] not in (0, 1, 2):
            fail(errors, f"模块 {m['id']} dag_tier 非法: {m['dag_tier']}")
        if m["dag_tier"] == 2 and m["base_interval_ticks"] < rules["min_attack_interval_ticks"]:
            fail(errors, f"炮台 {m['id']} base_interval_ticks 小于全局下限")
        if m["role"] == "TIER_1_REFINER" and m["base_damage"] != 0:
            fail(errors, f"精炼模块 {m['id']} 必须为零战斗输出")
        if m.get("target_mode", "FRONT") not in ("FRONT", "HIGHEST_HP"):
            fail(errors, f"模块 {m['id']} target_mode 非法: {m.get('target_mode')}")
        if m.get("power_reach", 1) not in (1, 2):
            fail(errors, f"模块 {m['id']} power_reach 仅允许 1 或 2")

    relic_ids: set[int] = set()
    for r in relics:
        register_id(seen_ids, r["id"], "relic", f"relics.json:{r.get('code')}", errors)
        relic_ids.add(r["id"])
        if r["currency_id"] not in currency_ids:
            fail(errors, f"奇物 {r['id']} 引用不存在的 currency_id={r['currency_id']}")
        if r["max_refine_stacks"] < 1 or r["base_value"] <= 0:
            fail(errors, f"奇物 {r['id']} 精炼或估值参数非法")

    for rid in rules.get("endless_drop_relic_pool", []):
        if rid not in relic_ids:
            fail(errors, f"rules.endless_drop_relic_pool 引用不存在奇物 {rid}")

    enemy_ids: set[int] = set()
    for e in enemies:
        register_id(seen_ids, e["id"], "enemy_or_wave", f"waves.json:enemy:{e.get('code')}", errors)
        enemy_ids.add(e["id"])
        if e["max_hp"] <= 0 or e["defense"] < 0 or e["speed_milli_per_tick"] <= 0:
            fail(errors, f"敌人 {e['id']} 基础属性非法")

    for w in waves:
        register_id(seen_ids, w["id"], "enemy_or_wave", f"waves.json:wave:{w.get('wave_index')}", errors)
        if w["drop_relic_id"] not in relic_ids:
            fail(errors, f"波次 {w['id']} 引用不存在的 drop_relic_id={w['drop_relic_id']}")
        for rid in w.get("drop_relic_pool", []):
            if rid not in relic_ids:
                fail(errors, f"波次 {w['id']} drop_relic_pool 引用不存在奇物 {rid}")
        for sp in w["spawns"]:
            if sp["enemy_id"] not in enemy_ids:
                fail(errors, f"波次 {w['id']} 引用不存在的 enemy_id={sp['enemy_id']}")
            last_spawn = sp["start_tick"] + (sp["count"] - 1) * sp["interval_ticks"]
            if last_spawn >= rules["max_wave_ticks"]:
                fail(errors, f"波次 {w['id']} 刷怪时间 {last_spawn} 超出 max_wave_ticks")

    max_cells = rules["grid_cols"] * rules["grid_rows"]
    if max_cells != 48:
        fail(errors, f"底层棋盘必须为 8x6=48 格，当前={max_cells}")
    if rules["fixed_scale"] != 1000:
        fail(errors, "fixed_scale 必须为 1000")

    base_unlocked = set(rules.get("unlocked_cells", []))
    if len(base_unlocked) != len(rules.get("unlocked_cells", [])) or not base_unlocked:
        fail(errors, "rules.unlocked_cells 存在重复或为空")

    for u in upgrades:
        register_id(seen_ids, u["id"], "upgrade", f"meta_upgrades.json:{u.get('code')}", errors)
        if u["currency_id"] not in currency_ids:
            fail(errors, f"升级 {u['id']} 引用不存在的 currency_id={u['currency_id']}")
        levels = u["levels"]
        if len(levels) != u["max_level"]:
            fail(errors, f"升级 {u['id']} levels 数量与 max_level 不一致")
        prev_cost = 0
        prev_cells = set(base_unlocked)
        for idx, lv in enumerate(levels, start=1):
            if lv["level"] != idx:
                fail(errors, f"升级 {u['id']} 等级序号断裂: 期望 {idx} 实际 {lv['level']}")
            if lv["cost"] <= prev_cost:
                fail(errors, f"升级 {u['id']} Lv.{idx} 成本必须严格递增")
            prev_cost = lv["cost"]
            if "bonus_starter_module_id" in lv:
                bmod = lv["bonus_starter_module_id"]
                if bmod != 0 and bmod not in module_ids:
                    fail(errors, f"升级 {u['id']} Lv.{idx} 引用不存在的 bonus_starter_module_id={bmod}")
            if "unlocked_cells" in lv:
                cset = set(lv["unlocked_cells"])
                if len(cset) != len(lv["unlocked_cells"]):
                    fail(errors, f"升级 {u['id']} Lv.{idx} unlocked_cells 存在重复")
                if any(not (0 <= c < max_cells) for c in cset):
                    fail(errors, f"升级 {u['id']} Lv.{idx} unlocked_cells 越界")
                if not prev_cells.issubset(cset) or len(cset) <= len(prev_cells):
                    fail(errors, f"升级 {u['id']} Lv.{idx} unlocked_cells 必须严格超集于前一级")
                prev_cells = cset

    for mid in rules["starter_module_ids"]:
        if mid not in module_ids:
            fail(errors, f"starter_module_ids 引用不存在的 module_id={mid}")

    used_cells: set[int] = set()
    used_slots: set[int] = set()
    for entry in rules["starter_default_layout"]:
        si, cell = entry["slot_index"], entry["cell"]
        if not (0 <= si < len(rules["starter_module_ids"])) or si in used_slots:
            fail(errors, f"starter_default_layout slot_index 越界或重复: {si}")
        if cell not in base_unlocked or cell in used_cells:
            fail(errors, f"starter_default_layout cell 不在 base unlocked_cells 或重复: {cell}")
        used_slots.add(si)
        used_cells.add(cell)

    prd = rules["prd_crit_c_table_milli"]
    prev_nom = 0
    for row in prd:
        if not (prev_nom < row["nominal_milli"] <= 1000) or not (0 < row["c_milli"] <= 1000):
            fail(errors, f"PRD 表无序或越界: {row}")
        prev_nom = row["nominal_milli"]

    if len(waves) != rules["max_waves"]:
        fail(errors, f"waves 数量({len(waves)}) 与 rules.max_waves({rules['max_waves']}) 不一致")
    for w_idx in range(1, rules["max_waves"] + 1):
        if str(w_idx) not in rules["extract_multipliers_milli"]:
            fail(errors, f"缺少 Wave {w_idx} 的撤离倍率配置")

    validate_m5_rules(rules, errors)
    card_count = validate_m7_cards(loaded["cards.json"], modules, rules, seen_ids, errors)
    loadout_count = validate_m9_loadout(
        loaded["loadout.json"], modules, loaded["cards.json"], upgrades, currency_ids, seen_ids, errors
    )
    stage_count = validate_m15_stages(
        loaded["stages.json"], modules, loaded["loadout.json"], enemies, errors
    )
    validate_save_example_armory(contracts["save_v1.schema.json"], loaded["loadout.json"], errors)
    rates = [rules["extract_multipliers_milli"].get(str(i), 0) for i in range(1, len(waves) + 1)]
    if not rates or rates[0] != 1000 or rules.get("unescorted_multiplier_milli") != 1000 or not (
        all(a < b for a, b in zip(rates, rates[1:]))
        and rules["endless_mult_step_milli"] > 0 and rules["endless_mult_cap_milli"] >= rates[-1]
        and 0 < rules.get("failed_vault_multiplier_milli", 0) <= 600
    ):
        fail(errors, "护航倍率须从 1 倍递增，临装只取基础，保险最多六成")
    # Numeric references in the player-facing contract must follow the six tables.
    contract_path = CONTRACTS_DIR / "README.md"
    contract_text = contract_path.read_text(encoding="utf-8") if contract_path.is_file() else ""
    campaign = ", ".join(f"W{i}={rate}" for i, rate in enumerate(rates, 1))
    endless = f"mult(w) = {rates[-1]} + (w - {len(waves)}) * {rules['endless_mult_step_milli']}" if rates else ""
    cap = str(rules["endless_mult_cap_milli"])
    if campaign not in contract_text or endless not in contract_text or f"封顶 `{cap}`" not in contract_text:
        fail(errors, "contracts/README.md 战役或无尽撤离倍率与 rules.json 不一致")
    if sum(m["offer_weight"] > 0 for m in modules if not m["deprecated"]) < rules["reward_offer_count"]:
        fail(errors, "正权重模块不足以无放回抽取奖励")

    return report(errors, summary=(
        f"PASS: data_version={next(iter(versions))}, contract_version={contracts['commands.schema.json']['contract_version']}, "
        f"IDs={len(seen_ids)}, modules={len(modules)}, relics={len(relics)}, cards={card_count}, "
        f"loadout={loadout_count}, stages={stage_count}(+endless), enemies={len(enemies)}, waves={len(waves)}(+endless), upgrades={len(upgrades)}"
    ))


def report(errors: list[str], summary: str = "") -> int:
    if errors:
        print("DATA VALIDATION FAILED:", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    print(summary)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
