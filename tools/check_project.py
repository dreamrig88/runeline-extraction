#!/usr/bin/env python3
"""
《灵纹产线：深渊撤离》一键验收与防漂移守卫工具（零第三方依赖）

用法：
  python tools/check_project.py --quick                 # 秒级静态与数据守卫（pre-commit 用）
  python tools/check_project.py                         # 完整守卫 + Godot 无头导入 + 全量单测
  python tools/check_project.py --runs 3000             # 额外执行 15,000 局蒙特卡洛压测
  python tools/check_project.py --godot /path/to/godot  # 显式指定 Godot 4.7.2 Console 路径
"""

from __future__ import annotations

import argparse
import fnmatch
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

DEFAULT_GD_MAX_LINES: int = 450
AGENTS_MAX_LINES: int = 150
CLAUDE_MAX_LINES: int = 25

EXEMPT_GD_LINE_LIMITS: dict[str, int] = {
    "scenes/Main.gd": 850,
    "ui/CombatStage.gd": 520,
    "sim/sim_world.gd": 950,
}

EXCLUDED_DIRS: frozenset[str] = frozenset({
    ".godot",
    ".git",
    "build",
    ".worktrees",
    ".superpowers",
    ".agents",
    "__pycache__",
})

REQUIRED_RULE_FILES: tuple[str, ...] = (
    "docs/rules/01_sim_and_contracts.md",
    "docs/rules/02_ui_and_architecture.md",
    "docs/rules/03_art_and_audio_bible.md",
    "docs/rules/04_workflow_and_release.md",
)

REQUIRED_WORKFLOW_DOCS: tuple[str, ...] = (
    "docs/ROADMAP.md",
    "docs/STATE.md",
    "docs/templates/TASK_CARD_TEMPLATE.md",
)

PROMPT_INTAKE_SKILL_REL: str = ".agents/skills/prompt-intake/SKILL.md"

REQUIRED_META_KEYS: tuple[str, ...] = (
    "project_phase",
    "active_milestone",
    "contract_version",
    "data_version",
    "save_version",
    "godot_version",
)

REQUIRED_STATE_META_KEYS: tuple[str, ...] = (
    "current_milestone",
    "last_updated",
)

_META_RE = re.compile(r"<!--\s*governance-meta:\s*(.*?)\s*-->", re.DOTALL)
_STATE_META_RE = re.compile(r"<!--\s*state-meta:\s*(.*?)\s*-->", re.DOTALL)
_ROADMAP_MILESTONE_RE = re.compile(r"^##\s+(M\d+)\b", re.MULTILINE)
_ASSET_REF_RE = re.compile(r'["\'](res://assets/[^"\']+)["\']')

_SIM_FORBIDDEN_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("extends Node/Control/CanvasItem", re.compile(r"\bextends\s+(?:Node|Node2D|Node3D|Control|CanvasItem|Window)\b")),
    ("scene-tree/UI class reference", re.compile(r"\b(?:Node2D|Node3D|Control|SceneTree)\b")),
    ("get_tree()", re.compile(r"\bget_tree\s*\(")),
    ("Engine.get_frames*", re.compile(r"\bEngine\.get_frames")),
    ("non-deterministic RNG", re.compile(r"\b(?:randf|randf_range|randi|randi_range|randomize)\s*\(")),
    ("wall-clock/OS query", re.compile(r"\b(?:Time|OS)\.get_")),
    ("float type annotation, cast, or literal", re.compile(r"(?::\s*float\b|->\s*float\b|\bas\s+float\b|\[\s*float\s*\]|\bfloat\s*\(|\b\d+\.\d+\b)")),
)

_SIM_BOUNDARY_ONLY_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("TYPE_FLOAT outside _normalize_json", re.compile(r"\bTYPE_FLOAT\b")),
    ("absf() outside _normalize_json", re.compile(r"\babsf\s*\(")),
)

_TOP_LEVEL_FUNC_RE = re.compile(r"^(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(")
_TOP_LEVEL_DECL_RE = re.compile(r"^(?:class|const|var|enum|signal|@)")


def _ensure_utf8_streams() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            try:
                stream.reconfigure(encoding="utf-8", errors="replace")
            except OSError:
                pass


def _iter_repo_files(root: Path, subdirs: tuple[str, ...] | None = None) -> list[Path]:
    bases = [root / s for s in subdirs] if subdirs is not None else [root]
    found: list[Path] = []
    for base in bases:
        if not base.exists():
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDED_DIRS)
            for fname in sorted(filenames):
                found.append(Path(dirpath) / fname)
    return found


def _rel_posix(path: Path, root: Path) -> str:
    return path.relative_to(root).as_posix()


def _parse_kv_comment(path: Path, pattern: re.Pattern[str]) -> dict[str, str]:
    if not path.is_file():
        return {}
    text = path.read_text(encoding="utf-8")
    match = pattern.search(text)
    if not match:
        return {}
    meta: dict[str, str] = {}
    for pair in match.group(1).split(";"):
        pair = pair.strip()
        if not pair or "=" not in pair:
            continue
        k, v = pair.split("=", 1)
        meta[k.strip()] = v.strip()
    return meta


def parse_agents_meta(agents_path: Path) -> dict[str, str]:
    """Parse `<!-- governance-meta: key=value; ... -->` from AGENTS.md."""
    return _parse_kv_comment(agents_path, _META_RE)


def parse_state_meta(state_path: Path) -> dict[str, str]:
    """Parse `<!-- state-meta: key=value; ... -->` from docs/STATE.md."""
    return _parse_kv_comment(state_path, _STATE_META_RE)


def parse_roadmap_milestones(roadmap_path: Path) -> set[str]:
    """Extract defined milestone IDs (e.g. {'M0', 'M1', ...}) from docs/ROADMAP.md headings."""
    if not roadmap_path.is_file():
        return set()
    return set(_ROADMAP_MILESTONE_RE.findall(roadmap_path.read_text(encoding="utf-8")))


def _check_skill_frontmatter(skill_path: Path, rel_label: str, expected_name: str) -> list[str]:
    if not skill_path.is_file():
        return [f"缺少工作区技能文件: {rel_label}"]
    lines = skill_path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0].strip() != "---":
        return [f"工作区技能缺少起始 YAML frontmatter ('---'): {rel_label}"]
    end_idx: int | None = None
    for idx in range(1, len(lines)):
        if lines[idx].strip() == "---":
            end_idx = idx
            break
    if end_idx is None:
        return [f"工作区技能 YAML frontmatter 未闭合 ('---'): {rel_label}"]

    fm_lines = lines[1:end_idx]
    name_val = ""
    desc_parts: list[str] = []
    in_desc_block = False
    for ln in fm_lines:
        if in_desc_block:
            if ln.startswith((" ", "\t")):
                stripped = ln.strip()
                if stripped:
                    desc_parts.append(stripped)
                continue
            in_desc_block = False

        if ln.startswith("name:"):
            name_val = ln.split(":", 1)[1].strip().strip("\"'")
        elif ln.startswith("description:"):
            raw_desc = ln.split(":", 1)[1].strip()
            if raw_desc in ("", ">", ">-", "|", "|-"):
                in_desc_block = True
            else:
                cleaned = raw_desc.strip("\"'").strip()
                if cleaned:
                    desc_parts.append(cleaned)

    errs: list[str] = []
    if name_val != expected_name:
        errs.append(f"工作区技能 name 字段不匹配 ({rel_label}): 实际={name_val!r}, 期望={expected_name!r}")
    if not desc_parts:
        errs.append(f"工作区技能缺少非空 description 字段: {rel_label}")
    return errs


def check_data_and_contracts(root: Path) -> list[str]:
    """Run tools/validate_data.py and return any error lines."""
    validator = root / "tools" / "validate_data.py"
    if not validator.is_file():
        return ["缺少校验脚本: tools/validate_data.py"]
    child_env = {**os.environ, "PYTHONUTF8": "1", "PYTHONIOENCODING": "utf-8"}
    proc = subprocess.run(
        [sys.executable, str(validator)],
        cwd=str(root),
        env=child_env,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if proc.returncode == 0:
        return []
    combined = (proc.stdout + "\n" + proc.stderr).strip()
    lines = [ln.strip() for ln in combined.splitlines() if ln.strip()]
    return lines or [f"validate_data.py 退出码 {proc.returncode}"]


def _read_json(path: Path, errors: list[str]) -> dict[str, Any]:
    if not path.is_file():
        errors.append(f"缺少文件: {path.as_posix()}")
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            errors.append(f"JSON 根节点必须是对象: {path.as_posix()}")
            return {}
        return data
    except Exception as exc:
        errors.append(f"解析 JSON 失败 {path.as_posix()}: {exc}")
        return {}


def check_docs_and_versions(root: Path) -> list[str]:
    """Verify AGENTS.md, CLAUDE.md, docs/rules/ and version synchronization."""
    errors: list[str] = []

    agents_path = root / "AGENTS.md"
    if not agents_path.is_file():
        errors.append("缺少根目录规范总纲: AGENTS.md")
    else:
        agents_lines = agents_path.read_text(encoding="utf-8").splitlines()
        if len(agents_lines) > AGENTS_MAX_LINES:
            errors.append(
                f"AGENTS.md 行数超限: {len(agents_lines)} > {AGENTS_MAX_LINES} 行（请将细则下沉至 docs/rules/）"
            )
        meta = parse_agents_meta(agents_path)
        if not meta:
            errors.append("AGENTS.md 缺少可解析的 <!-- governance-meta: ... --> 元数据块")
        else:
            for key in REQUIRED_META_KEYS:
                if not meta.get(key):
                    errors.append(f"AGENTS.md governance-meta 缺少字段: {key}")

            rules_doc = _read_json(root / "data" / "rules.json", errors)
            cmd_doc = _read_json(root / "contracts" / "commands.schema.json", errors)
            save_doc = _read_json(root / "contracts" / "save_v1.schema.json", errors)

            if rules_doc and str(rules_doc.get("data_version")) != meta.get("data_version"):
                errors.append(
                    f"data_version 漂移: AGENTS.md={meta.get('data_version')!r} "
                    f"vs data/rules.json={rules_doc.get('data_version')!r}"
                )
            if cmd_doc and str(cmd_doc.get("contract_version")) != meta.get("contract_version"):
                errors.append(
                    f"contract_version 漂移: AGENTS.md={meta.get('contract_version')!r} "
                    f"vs contracts/commands.schema.json={cmd_doc.get('contract_version')!r}"
                )
            if save_doc and str(save_doc.get("save_version")) != meta.get("save_version"):
                errors.append(
                    f"save_version 漂移: AGENTS.md={meta.get('save_version')!r} "
                    f"vs contracts/save_v1.schema.json={save_doc.get('save_version')!r}"
                )

    claude_path = root / "CLAUDE.md"
    if not claude_path.is_file():
        errors.append("缺少跨工具入口文件: CLAUDE.md")
    else:
        claude_text = claude_path.read_text(encoding="utf-8")
        claude_lines = claude_text.splitlines()
        if len(claude_lines) > CLAUDE_MAX_LINES:
            errors.append(f"CLAUDE.md 行数超限: {len(claude_lines)} > {CLAUDE_MAX_LINES} 行（应保持为薄路由）")
        if "AGENTS.md" not in claude_text:
            errors.append("CLAUDE.md 必须明确指向 AGENTS.md")

    for rel in REQUIRED_RULE_FILES:
        if not (root / rel).is_file():
            errors.append(f"缺少领域规则文档: {rel}")

    for rel in REQUIRED_WORKFLOW_DOCS:
        if not (root / rel).is_file():
            errors.append(f"缺少里程碑/任务卡规范文档: {rel}")

    roadmap_path = root / "docs" / "ROADMAP.md"
    state_path = root / "docs" / "STATE.md"
    roadmap_ids = parse_roadmap_milestones(roadmap_path)
    if roadmap_path.is_file() and not roadmap_ids:
        errors.append("docs/ROADMAP.md 未定义任何 '## M<N>' 里程碑章节")

    state_meta: dict[str, str] = {}
    if state_path.is_file():
        state_meta = parse_state_meta(state_path)
        if not state_meta:
            errors.append("docs/STATE.md 缺少可解析的 <!-- state-meta: ... --> 元数据块")
        else:
            for key in REQUIRED_STATE_META_KEYS:
                if not state_meta.get(key):
                    errors.append(f"docs/STATE.md state-meta 缺少字段: {key}")

    agents_meta = parse_agents_meta(agents_path) if agents_path.is_file() else {}
    active_ms = agents_meta.get("active_milestone", "")
    state_ms = state_meta.get("current_milestone", "")
    if active_ms and state_ms and active_ms != state_ms:
        errors.append(
            f"当前里程碑漂移: AGENTS.md active_milestone={active_ms!r} "
            f"vs docs/STATE.md current_milestone={state_ms!r}"
        )
    milestone_to_check = active_ms or state_ms
    if milestone_to_check and roadmap_ids and milestone_to_check not in roadmap_ids:
        errors.append(
            f"未知里程碑编号 {milestone_to_check!r}: 未在 docs/ROADMAP.md 中定义 (已定义={sorted(roadmap_ids)})"
        )

    errors.extend(
        _check_skill_frontmatter(root / PROMPT_INTAKE_SKILL_REL, PROMPT_INTAKE_SKILL_REL, "prompt-intake")
    )

    return errors


def check_uid_pairs(root: Path) -> list[str]:
    """Ensure every .gd and .gdshader file has a paired .uid sibling."""
    errors: list[str] = []
    for path in _iter_repo_files(root):
        if path.suffix in (".gd", ".gdshader"):
            uid_path = path.with_name(path.name + ".uid")
            if not uid_path.is_file():
                errors.append(f"缺少成对 .uid 文件: {_rel_posix(path, root)} -> 期望 {uid_path.name}")
    return errors


def _strip_gd_strings_and_comments(text: str) -> list[str]:
    """Strip GDScript string literals and `#` comments while preserving 1-based line alignment."""
    result: list[str] = []
    in_triple: str | None = None

    for raw_line in text.splitlines():
        out: list[str] = []
        i = 0
        n = len(raw_line)
        in_quote: str | None = None

        while i < n:
            if in_triple is not None:
                if raw_line.startswith(in_triple, i):
                    in_triple = None
                    i += 3
                else:
                    i += 1
                continue

            ch = raw_line[i]
            if in_quote is not None:
                if ch == "\\" and i + 1 < n:
                    i += 2
                elif ch == in_quote:
                    in_quote = None
                    i += 1
                else:
                    i += 1
                continue

            if ch == "#":
                break
            if raw_line.startswith('"""', i):
                in_triple = '"""'
                i += 3
                continue
            if raw_line.startswith("'''", i):
                in_triple = "'''"
                i += 3
                continue
            if ch in ('"', "'"):
                in_quote = ch
                out.append(" ")
                i += 1
                continue

            out.append(ch)
            i += 1

        result.append("".join(out))
    return result


def check_sim_isolation(root: Path) -> list[str]:
    """Ensure sim/*.gd stays pure RefCounted, deterministic, and free of Node/float logic."""
    errors: list[str] = []
    sim_dir = root / "sim"
    if not sim_dir.is_dir():
        return errors

    for gd_path in sorted(sim_dir.rglob("*.gd")):
        rel = _rel_posix(gd_path, root)
        stripped_lines = _strip_gd_strings_and_comments(gd_path.read_text(encoding="utf-8"))
        in_normalize_json = False
        for lineno, line in enumerate(stripped_lines, start=1):
            func_match = _TOP_LEVEL_FUNC_RE.match(line)
            if func_match:
                in_normalize_json = func_match.group(1) == "_normalize_json"
            elif _TOP_LEVEL_DECL_RE.match(line):
                in_normalize_json = False

            for label, pattern in _SIM_FORBIDDEN_PATTERNS:
                if pattern.search(line):
                    errors.append(
                        f"sim 物理隔离违规 ({label}): {rel}:{lineno} -> {line.strip()}"
                    )
            if not in_normalize_json:
                for label, pattern in _SIM_BOUNDARY_ONLY_PATTERNS:
                    if pattern.search(line):
                        errors.append(
                            f"sim 物理隔离违规 ({label}): {rel}:{lineno} -> {line.strip()}"
                        )
    return errors


def _strip_gd_line_comment(line: str) -> str:
    """Remove trailing `#` comment outside quotes on a single GDScript line."""
    in_quote: str | None = None
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if in_quote is not None:
            if ch == "\\" and i + 1 < n:
                i += 2
                continue
            if ch == in_quote:
                in_quote = None
        else:
            if ch == "#":
                return line[:i]
            if ch in ('"', "'"):
                in_quote = ch
        i += 1
    return line


def check_assets_and_generators(root: Path) -> list[str]:
    """Guard protected bespoke art SHA-256, asset registration, references, and active generators."""
    errors: list[str] = []
    manifest_path = root / "assets" / "ASSET_MANIFEST.json"
    manifest = _read_json(manifest_path, errors)
    if not manifest:
        return errors

    # 1. Protected bespoke art SHA-256 verification
    protected_paths: set[str] = set()
    for entry in manifest.get("protected_bespoke_assets", []):
        rel = entry.get("path", "")
        expected_sha = entry.get("sha256", "")
        protected_paths.add(rel)
        asset_path = root / rel
        if not asset_path.is_file():
            errors.append(f"受保护精修原画缺失: {rel}")
            continue
        actual_sha = hashlib.sha256(asset_path.read_bytes()).hexdigest()
        if actual_sha != expected_sha:
            errors.append(
                f"受保护精修原画 SHA256 不匹配（疑被脚本意外覆盖）: {rel} "
                f"(actual={actual_sha[:12]}..., expected={expected_sha[:12]}...)"
            )

    # 2. Legacy assets map
    legacy_map: dict[str, set[str]] = {}
    for entry in manifest.get("legacy_assets", []):
        rel = entry.get("path", "")
        legacy_map[rel] = set(entry.get("allowed_refs", []))

    # 3. Active asset patterns (and disk existence for exact non-glob entries)
    active_patterns: list[str] = []
    active_assets_obj = manifest.get("active_assets", {})
    if isinstance(active_assets_obj, dict):
        for pats in active_assets_obj.values():
            if isinstance(pats, list):
                for pat in pats:
                    active_patterns.append(pat)
                    if not any(ch in pat for ch in "*?[") and not (root / pat).is_file():
                        errors.append(f"ASSET_MANIFEST.json 登记的现行资产缺失: {pat}")

    # 4. Scan assets/ for unregistered stray files
    assets_dir = root / "assets"
    if assets_dir.is_dir():
        for path in _iter_repo_files(root, subdirs=("assets",)):
            if path.name.endswith((".import", ".uid")) or path.name == "ASSET_MANIFEST.json":
                continue
            rel = _rel_posix(path, root)
            is_known = (
                rel in protected_paths
                or rel in legacy_map
                or any(fnmatch.fnmatch(rel, pat) for pat in active_patterns)
            )
            if not is_known:
                errors.append(f"assets/ 下存在未在 ASSET_MANIFEST.json 登记的资产: {rel}")

    # 5. Scan code & scenes for literal res://assets/... references
    for path in _iter_repo_files(root, subdirs=("scenes", "ui", "platform", "sim")):
        if path.suffix not in (".gd", ".tscn"):
            continue
        src_rel = _rel_posix(path, root)
        for lineno, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            scan_line = _strip_gd_line_comment(raw_line) if path.suffix == ".gd" else raw_line
            for match in _ASSET_REF_RE.finditer(scan_line):
                res_uri = match.group(1)
                if "%" in res_uri:
                    continue
                asset_rel = res_uri.removeprefix("res://")
                if not (root / asset_rel).is_file():
                    errors.append(f"悬空资产引用（文件不存在）: {src_rel}:{lineno} -> {res_uri}")
                elif asset_rel in legacy_map and src_rel not in legacy_map[asset_rel]:
                    errors.append(
                        f"禁止引用历史残留资产 (legacy asset): {src_rel}:{lineno} -> {asset_rel}"
                    )

    # 6. Guard tools/ root generators and archive isolation
    active_gens = set(manifest.get("active_generators", {}).keys())
    for gen_rel in sorted(active_gens):
        if not (root / gen_rel).is_file():
            errors.append(f"ASSET_MANIFEST.json 登记的现行生成器缺失: {gen_rel}")

    archived_entries = manifest.get("archived_generators", [])
    archived_orig_names = {
        a.get("original_name", "") for a in archived_entries if isinstance(a, dict) and a.get("original_name")
    }

    tools_dir = root / "tools"
    if tools_dir.is_dir():
        for py_file in sorted(tools_dir.glob("*.py")):
            name = py_file.name
            rel = f"tools/{name}"
            if name in archived_orig_names:
                continue
            if name.startswith("gen_") or "art_pipeline" in name:
                if rel not in active_gens:
                    errors.append(
                        f"tools/ 根目录存在未登记的生成脚本: {rel}（须移入 tools/_legacy_archive/ 或登记至 active_generators）"
                    )

    for archived in archived_entries:
        arch_path = archived.get("path", "")
        orig_name = archived.get("original_name", "")
        if orig_name and (root / "tools" / orig_name).exists():
            errors.append(f"已归档淘汰脚本不得出现在 tools/ 根目录: tools/{orig_name}")
        if arch_path and not (root / arch_path).is_file():
            errors.append(f"归档目录缺少登记脚本: {arch_path}")

    return errors


def check_gd_line_limits(root: Path) -> list[str]:
    """Enforce default 450-line cap and legacy ratchet high-water marks on all .gd files."""
    errors: list[str] = []
    for path in _iter_repo_files(root):
        if path.suffix != ".gd":
            continue
        rel = _rel_posix(path, root)
        line_count = len(path.read_text(encoding="utf-8").splitlines())
        limit = EXEMPT_GD_LINE_LIMITS.get(rel, DEFAULT_GD_MAX_LINES)
        if line_count > limit:
            errors.append(
                f"GDScript 行数超过红线: {rel} ({line_count} > {limit} 行；请按 docs/rules/02_ui_and_architecture.md 拆分)"
            )
    return errors


def find_godot_console(explicit: str | None = None) -> Path | None:
    """Locate Godot 4.7.x console executable without hardcoded machine-specific paths."""
    if explicit is not None:
        candidate = Path(explicit)
        return candidate if candidate.is_file() else None

    env_bin = os.environ.get("GODOT_BIN")
    if env_bin:
        candidate = Path(env_bin)
        if candidate.is_file():
            return candidate

    for name in (
        "Godot_v4.7.2-stable_win64_console.exe",
        "godot4_console",
        "godot4",
        "godot",
    ):
        found = shutil.which(name)
        if found:
            return Path(found)

    if os.name == "nt":
        probe_roots: list[Path] = [Path.home() / "Desktop", Path.home() / "Downloads"]
        for drive in ("C", "D", "E", "F"):
            droot = Path(f"{drive}:\\")
            if not droot.is_dir():
                continue
            try:
                for child in droot.iterdir():
                    if not child.is_dir():
                        continue
                    low = child.name.lower()
                    if any(tok in low for tok in ("godot", "download", "下载", "tool", "program")):
                        probe_roots.append(child)
            except OSError:
                continue

        seen: set[Path] = set()
        for base in probe_roots:
            if not base.is_dir() or base in seen:
                continue
            seen.add(base)
            for pattern in ("*Godot*4.7*console*.exe", "*/*Godot*4.7*console*.exe"):
                try:
                    for match in sorted(base.glob(pattern)):
                        if match.is_file():
                            return match
                except OSError:
                    continue

    return None


def run_quick_checks(root: Path) -> list[tuple[str, list[str]]]:
    """Execute all 6 fast static & data governance guards."""
    return [
        ("1. 配表与契约强检 (validate_data.py)", check_data_and_contracts(root)),
        ("2. 规范入口与版本防漂移", check_docs_and_versions(root)),
        ("3. .uid 成对提交守卫", check_uid_pairs(root)),
        ("4. sim/ 确定性与物理隔离", check_sim_isolation(root)),
        ("5. 美术资产与生成器防混用", check_assets_and_generators(root)),
        ("6. GDScript 文件膨胀红线", check_gd_line_limits(root)),
    ]


def _run_godot_step(label: str, cmd: list[str], cwd: Path, *, env=None) -> bool:
    print(f"[RUN ] {label}", flush=True)
    proc = subprocess.run(cmd, cwd=str(cwd), env=env)
    if proc.returncode != 0:
        print(f"[FAIL] {label} (exit={proc.returncode})", flush=True)
        return False
    print(f"[PASS] {label}", flush=True)
    return True


def main(argv: list[str] | None = None) -> int:
    _ensure_utf8_streams()
    parser = argparse.ArgumentParser(description="《灵纹产线：深渊撤离》一键验收与防漂移守卫")
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="项目根目录（默认自动定位仓库根）",
    )
    parser.add_argument("--quick", action="store_true", help="仅运行 6 项秒级静态与数据守卫（不启动 Godot）")
    parser.add_argument("--godot", type=str, default=None, help="显式指定 Godot 4.7.2 Console 可执行文件路径")
    parser.add_argument("--runs", type=int, default=0, help="蒙特卡洛每策略压测局数（0 表示仅跑单测，发版建议 3000）")
    args = parser.parse_args(argv)

    root = args.root.resolve()
    results = run_quick_checks(root)
    failed = False
    for label, errs in results:
        if errs:
            failed = True
            print(f"[FAIL] {label} ({len(errs)} 项问题)")
            for err in errs:
                print(f"       - {err}")
        else:
            print(f"[PASS] {label}")

    if failed:
        print("RESULT: FAIL (静态守卫未通过，请先修复上述问题)")
        return 1

    if args.quick:
        print("RESULT: PASS (--quick 全部 6 项守卫通过)")
        return 0

    godot_bin = find_godot_console(args.godot)
    if godot_bin is None:
        print(
            "[FAIL] 未找到 Godot 4.7.2 Console 可执行文件。\n"
            "       请设置环境变量 GODOT_BIN=<path> 或传入 --godot <path> 后重试。"
        )
        return 1

    print(f"[INFO] 使用 Godot: {godot_bin}", flush=True)
    if not _run_godot_step(
        "7. Godot 无头资产导入 (--import)",
        [str(godot_bin), "--headless", "--path", ".", "--import"],
        root,
    ):
        return 1

    test_cmd = [str(godot_bin), "--headless", "--path", ".", "-s", "res://tests/run.gd"]
    if args.runs > 0:
        test_cmd.extend(["--", f"--runs={args.runs}"])
    if not _run_godot_step(
        f"8. Godot 确定性单测{'与蒙特卡洛压测' if args.runs > 0 else ''}",
        test_cmd,
        root,
    ):
        return 1

    smoke_ui = root / "tools" / "smoke_ui.gd"
    if smoke_ui.is_file():
        # A killed smoke test must never leave the player's save or preferences unlinked.
        with tempfile.TemporaryDirectory(prefix="runeline-smoke-") as profile:
            env = dict(os.environ, APPDATA=profile, LOCALAPPDATA=profile, XDG_DATA_HOME=profile)
            if not _run_godot_step(
                "9. Godot 无头 UI 冒烟 (tools/smoke_ui.gd)",
                [str(godot_bin), "--headless", "--path", ".", "-s", "res://tools/smoke_ui.gd"],
                root,
                env=env,
            ):
                return 1

    print("RESULT: PASS (全部静态守卫 + Godot 无头回归通过)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
