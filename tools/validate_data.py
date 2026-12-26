#!/usr/bin/env python3
"""
SSOT 配置表与契约自动化检验脚本（v2.3.0 — Phase 2A 全量强检，含 M6 铭印策令）
检查项：
1. JSON 语法与 data_version / contract_version 一致性
2. 6 位分段 ID 合规与全局主键唯一（永不冲突，含 70xxxx 策令卡池与 600002 卡牌规则）
3. 严禁在仿真数值字段中出现浮点数（强制整数/千分位定点数）
4. 主外键存在性校验（模块/货币/奇物/奇物池/敌人/波次/双升级线/策令源模块 100% 覆盖）
5. 契约结构强约束校验（命令枚举与定义对齐、allOf 写命令 seq>=1、事件必选错误码、SaveV3 兼容 V1/V2/2.1/2.2）
6. 空间扩容严格超集单调性（3x3 ⊂ 5x3 ⊂ 7x4 ⊂ 8x6）与波次/无尽/M5/M6 规则不变量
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
}

CARD_CATEGORIES = frozenset({"HEAT_DAG", "TURRET", "FIELD", "RELIC_GAMBIT"})
CARD_TARGET_TYPES = frozenset({"SOURCE", "ENEMY"})
CARD_SCOPES = frozenset({"BRANCH", "ADJ", "LANE_WINDOW"})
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
})
CARD_GLYPHS = frozenset({"vent", "pulse", "overclock", "mark", "pierce", "refract", "cryo", "blood"})
CARD_DOMAINS = frozenset({"c", "cs", "s"})
CARD_REJECT_CODES = (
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
    "EVT_CARD_DECK_BUILT",
    "EVT_CARD_DRAWN",
    "EVT_CARD_PLAYED",
    "EVT_CARD_RECYCLED",
    "EVT_CARD_EFFECT_ENDED",
    "EVT_CARD_DECK_RESHUFFLED",
    "EVT_CARD_HAND_CLEARED",
)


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
    for code in ("DUPLICATE_SEQ", "CELL_LOCKED", "INVALID_PHASE", "VAULT_FULL", "RELIC_NOT_INSURABLE", "BLUEPRINT_EMPTY") + CARD_REJECT_CODES:
        if code not in rejected.get("codes", []):
            fail(errors, f"EVT_COMMAND_REJECTED 缺少必选错误码 {code}")
    for evt_name in CARD_EVENTS:
        if evt_name not in evt_doc.get("events", {}):
            fail(errors, f"events.schema.json 缺少 M6 必选事件 {evt_name}")
    if "CMD_PLAY_CARD" not in defined_cmds:
        fail(errors, "commands.schema.json 缺少 CMD_PLAY_CARD")

    if save_doc.get("save_version") != 3 or save_doc.get("properties", {}).get("save_version", {}).get("enum") != [1, 2, 3]:
        fail(errors, "save_v1.schema.json save_version 必须为 3，并支持 V1/V2 迁移")
    if not save_doc.get("validation_rules"):
        fail(errors, "save_v1.schema.json 缺少 validation_rules")
    save_ex = save_doc.get("example", {})
    for req_k in save_doc.get("required", []):
        if req_k not in save_ex:
            fail(errors, f"save example 缺少必选顶层字段 {req_k}")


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


def validate_m6_cards(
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
        "preview_slots",
        "opening_hand",
        "draw_cool_milli",
        "draw_cool_milli_extraction",
        "idle_cool_per_tick",
        "max_copies_per_card",
        "recycle_heat_milli",
        "recycle_cooldown_ticks",
        "card_gcd_ticks",
        "surge_cap_milli",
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
        if cr["opening_hand"] > cr["hand_max"]:
            fail(errors, "card_rules.opening_hand 不可大于 hand_max")
        if cr["draw_cool_milli_extraction"] > cr["draw_cool_milli"]:
            fail(errors, "card_rules.draw_cool_milli_extraction 不可大于 draw_cool_milli")
        if not (0 < cr["vent_min_heat_milli"] < cr["redline_heat_milli"] < 1000):
            fail(errors, "card_rules 须满足 0 < vent_min_heat_milli < redline_heat_milli < 1000")
        if cr["surge_cap_milli"] < rules["overload_dmg_mult_milli"]:
            fail(errors, "card_rules.surge_cap_milli 不可低于过载伤害倍率")
        if not (0 < cr["aim_time_scale_milli"] < 1000):
            fail(errors, "card_rules.aim_time_scale_milli 须位于 (0, 1000)")
        if cr["aim_max_real_ms"] > 5000:
            fail(errors, "card_rules.aim_max_real_ms 不可超过 5000ms")

    cards = cards_doc.get("cards")
    if not isinstance(cards, list) or not cards:
        fail(errors, "cards.json 缺少非空 cards 列表")
        return 0

    active_module_ids = {m["id"] for m in modules if not m.get("deprecated", False)}
    seen_codes: set[str] = set()
    covered_modules: dict[int, int] = {}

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

        for forbidden_key in ("delay_ticks", "redline_band_max_milli"):
            if forbidden_key in card:
                fail(errors, f"{label}: 禁止出现已废除字段 {forbidden_key}")

        if card.get("domain") not in CARD_DOMAINS:
            fail(errors, f"{label}: domain 非法 ({card.get('domain')!r})")
        if card.get("category") not in CARD_CATEGORIES:
            fail(errors, f"{label}: category 非法 ({card.get('category')!r})")
        if card.get("target_type") not in CARD_TARGET_TYPES:
            fail(errors, f"{label}: target_type 非法 ({card.get('target_type')!r})")
        if card.get("scope") not in CARD_SCOPES:
            fail(errors, f"{label}: scope 非法 ({card.get('scope')!r})")
        if card.get("glyph") not in CARD_GLYPHS:
            fail(errors, f"{label}: glyph 非法 ({card.get('glyph')!r})")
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

        for fx_field in ("effects", "redline_effects"):
            fx_list = card.get(fx_field)
            if not isinstance(fx_list, list) or not fx_list:
                fail(errors, f"{label}: {fx_field} 须为非空列表")
                continue
            for idx, fx in enumerate(fx_list):
                if not isinstance(fx, dict) or set(fx.keys()) != {"kind", "value_milli", "param"}:
                    fail(errors, f"{label}.{fx_field}[{idx}]: 必须严格包含 {{kind, value_milli, param}}")
                    continue
                if fx["kind"] not in CARD_EFFECT_KINDS:
                    fail(errors, f"{label}.{fx_field}[{idx}]: kind 非法 ({fx['kind']!r})")
                if not _is_int(fx["value_milli"]) or not _is_int(fx["param"]):
                    fail(errors, f"{label}.{fx_field}[{idx}]: value_milli 与 param 须为整数")
                    continue
                if fx["kind"] == "SLOW_ZONE" and not (0 < fx["value_milli"] <= rules["max_slow_milli"] and fx["param"] > 0):
                    fail(errors, f"{label}.{fx_field}[{idx}]: SLOW_ZONE 参数越界")
                if fx["kind"] == "ARMOR_PEN_ADD" and not (0 < fx["value_milli"] <= rules["max_armor_pen_milli"]):
                    fail(errors, f"{label}.{fx_field}[{idx}]: ARMOR_PEN_ADD 超出 max_armor_pen_milli")

    uncovered = sorted(active_module_ids - set(covered_modules.keys()))
    if uncovered:
        fail(errors, f"cards.json 未覆盖全部未弃用模块: 缺失 {uncovered}")
    return len(cards)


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
    card_count = validate_m6_cards(loaded["cards.json"], modules, rules, seen_ids, errors)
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
        f"enemies={len(enemies)}, waves={len(waves)}(+endless), upgrades={len(upgrades)}"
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
