#!/usr/bin/env python3
"""Unit tests for tools/check_project.py (governance, drift, asset & line-limit guard)."""

from __future__ import annotations

import contextlib
import hashlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import check_project  # noqa: E402


def _write(path: Path, content: str | bytes, newline: str | None = None) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(content, bytes):
        path.write_bytes(content)
    else:
        with path.open("w", encoding="utf-8", newline=newline) as fh:
            fh.write(content)
    return path


def make_valid_repo(tmp: Path) -> Path:
    """Create a minimal repository fixture that passes all 6 quick governance checks."""
    repo = tmp / "repo"
    repo.mkdir(parents=True, exist_ok=True)

    _write(
        repo / "AGENTS.md",
        "<!-- governance-meta: project_phase=Phase 2A; active_milestone=M1; contract_version=2.0.0; "
        "data_version=2.0.0; save_version=2; godot_version=4.7.2 -->\n\n"
        "# AGENTS\n",
    )
    _write(repo / "CLAUDE.md", "# CLAUDE\nSee AGENTS.md as the sole source of truth.\n")
    _write(
        repo / "docs" / "ROADMAP.md",
        "# ROADMAP\n\n## M0: Base\n\n## M1: UI Smoke & Refactor\n\n## M2: Polish\n",
    )
    _write(
        repo / "docs" / "STATE.md",
        "<!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->\n\n# STATE\n",
    )
    _write(
        repo / "docs" / "templates" / "TASK_CARD_TEMPLATE.md",
        "# TASK CARD TEMPLATE\n1. Goal\n2. Scope\n3. DoD\n4. Git\n5. Subagent\n6. Risk\n",
    )
    _write(
        repo / ".agents" / "skills" / "prompt-intake" / "SKILL.md",
        "---\n"
        "name: prompt-intake\n"
        "description: >-\n"
        "  Restructure prompts into a 6-section Task Card before coding.\n"
        "---\n\n# Prompt Intake\n",
    )

    for rule_name in (
        "01_sim_and_contracts.md",
        "02_ui_and_architecture.md",
        "03_art_and_audio_bible.md",
        "04_workflow_and_release.md",
    ):
        _write(repo / "docs" / "rules" / rule_name, f"# {rule_name}\n")

    _write(repo / "data" / "rules.json", json.dumps({"data_version": "2.0.0"}))
    _write(
        repo / "contracts" / "commands.schema.json",
        json.dumps({"contract_version": "2.0.0"}),
    )
    _write(
        repo / "contracts" / "save_v1.schema.json",
        json.dumps({"save_version": 2}),
    )

    _write(
        repo / "tools" / "validate_data.py",
        "import sys\nprint('PASS: stub validate_data')\nsys.exit(0)\n",
    )
    for gen in (
        "gen_title_calligraphy.py",
        "gen_icons_editorial.py",
        "gen_enemies_plp.py",
        "gen_audio.py",
    ):
        _write(repo / "tools" / gen, "# active generator\n")

    _write(repo / "tools" / "_legacy_archive" / "gen_icons_v2a.py", "# archived\n")

    home_bytes = b"BESPOKE_HOME_WORLD_PNG_BYTES"
    home_sha = hashlib.sha256(home_bytes).hexdigest()
    _write(repo / "assets" / "art" / "home_world.png", home_bytes)
    _write(repo / "assets" / "art" / "title_runeline_italic.png", b"TITLE_PNG")
    _write(repo / "assets" / "art" / "cover_workshop.png", b"LEGACY_COVER")
    _write(repo / "assets" / "art" / "agent_01_neutral.png", b"LEGACY_AGENT")
    _write(repo / "assets" / "enemies" / "enemy_400001.svg", "<svg/>")
    _write(repo / "assets" / "shaders" / "bar.gdshader", "shader_type canvas_item;\n")
    _write(repo / "assets" / "shaders" / "bar.gdshader.uid", "uid://shaderbar\n")

    manifest = {
        "manifest_version": "1.0.0",
        "style_era": "klein-editorial-snow-v3",
        "active_generators": {
            "tools/gen_title_calligraphy.py": {"outputs": ["assets/art/title_runeline_italic.png"]},
            "tools/gen_icons_editorial.py": {"outputs": ["assets/icons/*.svg"]},
            "tools/gen_enemies_plp.py": {"outputs": ["assets/enemies/enemy_*.svg"]},
            "tools/gen_audio.py": {"outputs": ["assets/audio/*.wav"]},
        },
        "archived_generators": [
            {
                "path": "tools/_legacy_archive/gen_icons_v2a.py",
                "original_name": "gen_icons_v2a.py",
                "era": "Era 1",
                "reason": "superseded",
            }
        ],
        "protected_bespoke_assets": [
            {
                "path": "assets/art/home_world.png",
                "sha256": home_sha,
                "provenance_commit": "dd63425",
                "description": "home world",
            }
        ],
        "active_assets": {
            "calligraphy": ["assets/art/title_runeline_italic.png"],
            "enemies": ["assets/enemies/enemy_*.svg"],
            "shaders": ["assets/shaders/bar.gdshader"],
        },
        "legacy_assets": [
            {
                "path": "assets/art/cover_workshop.png",
                "status": "legacy_unreferenced",
                "allowed_refs": [],
                "cleanup_stage": "later",
            },
            {
                "path": "assets/art/agent_01_neutral.png",
                "status": "legacy_hidden_ref",
                "allowed_refs": ["scenes/Main.gd"],
                "cleanup_stage": "stage2",
            },
        ],
    }
    _write(repo / "assets" / "ASSET_MANIFEST.json", json.dumps(manifest, indent=2))

    _write(
        repo / "sim" / "sim_world.gd",
        "class_name SimWorld\nextends RefCounted\n\n"
        "# Comments mentioning Node, SceneTree, float(1), randf() must be ignored.\n"
        "const TAG := \"get_tree float Node2D\"\n\n"
        "static func _normalize_json(value: Variant) -> Variant:\n"
        "\tmatch typeof(value):\n"
        "\t\tTYPE_FLOAT:\n"
        "\t\t\tif is_finite(value) and absf(value) <= 9007199254740991 and value == int(value):\n"
        "\t\t\t\treturn int(value)\n"
        "\treturn value\n",
    )
    _write(repo / "sim" / "sim_world.gd.uid", "uid://simworld\n")

    _write(
        repo / "scenes" / "Main.gd",
        "extends Control\n"
        "const WORLD := preload(\"res://assets/art/home_world.png\")\n"
        "const AGENT := preload(\"res://assets/art/agent_01_neutral.png\")\n",
    )
    _write(repo / "scenes" / "Main.gd.uid", "uid://main\n")

    _write(
        repo / "ui" / "Foo.gd",
        "extends Control\n"
        "func enemy_path(eid: int) -> String:\n"
        "\treturn \"res://assets/enemies/enemy_%d.svg\" % eid\n",
    )
    _write(repo / "ui" / "Foo.gd.uid", "uid://foo\n")
    return repo


class CheckProjectTests(unittest.TestCase):
    def test_valid_fixture_passes_all_quick_checks(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            results = check_project.run_quick_checks(repo)
            self.assertEqual(len(results), 6)
            for name, errs in results:
                self.assertEqual(errs, [], f"{name} failed unexpectedly: {errs}")

    def test_docs_guard_catches_missing_meta_version_drift_and_line_bloat(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))

            # 1) Missing governance-meta block
            _write(repo / "AGENTS.md", "# AGENTS without meta\n")
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("governance-meta" in e for e in errs), errs)

            # 2) Version drift: data_version=1.0.0 vs data/rules.json 2.0.0
            _write(
                repo / "AGENTS.md",
                "<!-- governance-meta: project_phase=Phase 2A; contract_version=2.0.0; "
                "data_version=1.0.0; save_version=2; godot_version=4.7.2 -->\n",
            )
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("data_version" in e for e in errs), errs)

            # 3) Line bloat: 151 lines (> 150)
            _write(
                repo / "AGENTS.md",
                "<!-- governance-meta: project_phase=Phase 2A; contract_version=2.0.0; "
                "data_version=2.0.0; save_version=2; godot_version=4.7.2 -->\n"
                + ("line\n" * 150),
            )
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("150" in e for e in errs), errs)

            # 4) Missing CLAUDE.md and domain rule file
            (repo / "CLAUDE.md").unlink()
            (repo / "docs" / "rules" / "03_art_and_audio_bible.md").unlink()
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("CLAUDE.md" in e for e in errs), errs)
            self.assertTrue(any("03_art_and_audio_bible.md" in e for e in errs), errs)

    def test_uid_guard_catches_missing_uid_for_gd_and_gdshader(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            (repo / "ui" / "Foo.gd.uid").unlink()
            (repo / "assets" / "shaders" / "bar.gdshader.uid").unlink()
            errs = check_project.check_uid_pairs(repo)
            self.assertEqual(len(errs), 2, errs)
            self.assertTrue(any("ui/Foo.gd" in e for e in errs), errs)
            self.assertTrue(any("assets/shaders/bar.gdshader" in e for e in errs), errs)

    def test_sim_isolation_allows_comments_strings_and_normalize_json_but_blocks_real_violations(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            self.assertEqual(check_project.check_sim_isolation(repo), [])

            _write(
                repo / "sim" / "bad_sim.gd",
                "extends Node\n"
                "var x: float = 1\n"
                "func f(v: int) -> float:\n"
                "\tvar t = get_tree()\n"
                "\tvar r = randf()\n"
                "\treturn float(v)\n",
            )
            _write(repo / "sim" / "bad_sim.gd.uid", "uid://badsim\n")
            errs = check_project.check_sim_isolation(repo)
            joined = "\n".join(errs)
            for needle in ("extends Node", "float", "get_tree", "randf"):
                self.assertIn(needle, joined, f"Expected violation for {needle}, got:\n{joined}")
            self.assertGreaterEqual(len(errs), 6, errs)

    def test_assets_guard_catches_sha_tamper_unregistered_asset_and_rogue_generator(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            # 1) Mutate 1 byte of protected bespoke art
            _write(repo / "assets" / "art" / "home_world.png", b"BESPOKE_HOME_WORLD_PNG_BYTE!")
            # 2) Drop unregistered stray asset
            _write(repo / "assets" / "art" / "stray.png", b"STRAY")
            # 3) Drop unregistered generator in tools/
            _write(repo / "tools" / "gen_rogue.py", "# rogue\n")
            # 4) Copy archived generator back to tools/ root
            _write(repo / "tools" / "gen_icons_v2a.py", "# resurrected legacy\n")

            errs = check_project.check_assets_and_generators(repo)
            joined = "\n".join(errs)
            self.assertIn("home_world.png", joined)
            self.assertIn("sha256", joined.lower())
            self.assertIn("stray.png", joined)
            self.assertIn("gen_rogue.py", joined)
            self.assertIn("gen_icons_v2a.py", joined)

    def test_asset_refs_ignore_format_templates_but_block_missing_and_unauthorized_legacy(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            # Valid repo has format template in ui/Foo.gd and allowed legacy ref in scenes/Main.gd
            self.assertEqual(check_project.check_assets_and_generators(repo), [])

            # Add missing literal ref, legacy_unreferenced ref, and unauthorized legacy_hidden_ref in ui/Foo.gd
            _write(
                repo / "ui" / "Foo.gd",
                "extends Control\n"
                "const A := \"res://assets/enemies/enemy_%d.svg\"\n"
                "const B := preload(\"res://assets/art/does_not_exist.png\")\n"
                "const C := preload(\"res://assets/art/cover_workshop.png\")\n"
                "const D := preload(\"res://assets/art/agent_01_neutral.png\")\n",
            )
            errs = check_project.check_assets_and_generators(repo)
            joined = "\n".join(errs)
            self.assertNotIn("enemy_%d.svg", joined)
            self.assertIn("does_not_exist.png", joined)
            self.assertIn("cover_workshop.png", joined)
            self.assertIn("agent_01_neutral.png", joined)

    def test_line_limits_crlf_and_missing_godot_failure(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))

            # CRLF 450 lines passes; 451 lines fails
            _write(repo / "ui" / "Foo.gd", "pass\n" * 450, newline="\r\n")
            self.assertEqual(check_project.check_gd_line_limits(repo), [])
            _write(repo / "ui" / "Foo.gd", "pass\n" * 451, newline="\r\n")
            errs = check_project.check_gd_line_limits(repo)
            self.assertTrue(any("ui/Foo.gd" in e and "450" in e for e in errs), errs)

            # Restore Foo.gd; test exempt scenes/Main.gd waterline passes at cap, fails at cap + 1
            main_cap = check_project.EXEMPT_GD_LINE_LIMITS["scenes/Main.gd"]
            _write(repo / "ui" / "Foo.gd", "pass\n", newline="\n")
            _write(repo / "scenes" / "Main.gd", "pass\n" * main_cap, newline="\r\n")
            self.assertEqual(check_project.check_gd_line_limits(repo), [])
            _write(repo / "scenes" / "Main.gd", "pass\n" * (main_cap + 1), newline="\r\n")
            errs = check_project.check_gd_line_limits(repo)
            self.assertTrue(any("scenes/Main.gd" in e and str(main_cap) in e for e in errs), errs)

            # Restore Main.gd to valid fixture content; verify missing explicit --godot fails clearly
            _write(
                repo / "scenes" / "Main.gd",
                "extends Control\n"
                "const WORLD := preload(\"res://assets/art/home_world.png\")\n"
                "const AGENT := preload(\"res://assets/art/agent_01_neutral.png\")\n",
            )
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
                rc = check_project.main(
                    ["--root", str(repo), "--godot", str(repo / "nonexistent_godot.exe")]
                )
            self.assertNotEqual(rc, 0)
            self.assertIn("GODOT_BIN", buf.getvalue())

    def test_utf8_cli_and_subprocess_encoding_under_cp1252_locale(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            env = {**os.environ, "PYTHONUTF8": "0", "PYTHONIOENCODING": "cp1252"}
            script = str(TOOLS_DIR / "check_project.py")

            proc_ok = subprocess.run(
                [sys.executable, script, "--root", str(repo), "--quick"],
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            self.assertEqual(proc_ok.returncode, 0, proc_ok.stdout + proc_ok.stderr)
            self.assertNotIn("UnicodeEncodeError", proc_ok.stderr)

            # Force validate_data.py to emit a Chinese failure message; child must run in UTF-8 (no mojibake)
            _write(
                repo / "tools" / "validate_data.py",
                "import sys\nprint('禁止浮点数值：rules.json.x = 1.5')\nsys.exit(1)\n",
            )
            proc_fail = subprocess.run(
                [sys.executable, script, "--root", str(repo), "--quick"],
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            self.assertNotEqual(proc_fail.returncode, 0)
            self.assertIn("禁止浮点数值", proc_fail.stdout)
            self.assertNotIn("\ufffd", proc_fail.stdout)

    def test_sim_isolation_scopes_type_float_and_absf_to_normalize_json_and_blocks_float_literals(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            self.assertEqual(check_project.check_sim_isolation(repo), [])

            _write(
                repo / "sim" / "sneaky_float.gd",
                "extends RefCounted\n"
                "func compute_damage(v: Variant) -> int:\n"
                "\tvar a = absf(1.5)\n"
                "\tvar b = v as float\n"
                "\tvar c: Array[float] = []\n"
                "\tif typeof(v) == TYPE_FLOAT:\n"
                "\t\treturn 1\n"
                "\treturn int(a) + int(b) + c.size()\n",
            )
            _write(repo / "sim" / "sneaky_float.gd.uid", "uid://sneaky\n")
            errs = check_project.check_sim_isolation(repo)
            joined = "\n".join(errs)
            for needle in ("absf", "1.5", "as float", "Array[float]", "TYPE_FLOAT"):
                self.assertIn(needle, joined, f"Expected violation for {needle}, got:\n{joined}")

    def test_assets_guard_checks_active_generator_and_exact_asset_existence_without_duplicates(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))
            (repo / "tools" / "gen_audio.py").unlink()
            (repo / "assets" / "art" / "title_runeline_italic.png").unlink()
            _write(repo / "tools" / "gen_icons_v2a.py", "# resurrected\n")

            errs = check_project.check_assets_and_generators(repo)
            joined = "\n".join(errs)
            self.assertIn("tools/gen_audio.py", joined)
            self.assertIn("assets/art/title_runeline_italic.png", joined)
            gen_v2a_errs = [e for e in errs if "gen_icons_v2a.py" in e]
            self.assertEqual(len(gen_v2a_errs), 1, f"Expected single error for resurrected archive, got: {gen_v2a_errs}")

    def test_milestone_guard_catches_agents_vs_state_mismatch_and_unknown_roadmap_id(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))

            # 1) AGENTS.md active_milestone=M1 vs STATE.md current_milestone=M2
            _write(
                repo / "docs" / "STATE.md",
                "<!-- state-meta: current_milestone=M2; last_updated=2026-12-16 -->\n# STATE\n",
            )
            errs = check_project.check_docs_and_versions(repo)
            joined = "\n".join(errs)
            self.assertIn("M1", joined)
            self.assertIn("M2", joined)

            # 2) Both AGENTS.md and STATE.md set to M9, which does not exist in docs/ROADMAP.md
            _write(
                repo / "AGENTS.md",
                "<!-- governance-meta: project_phase=Phase 2A; active_milestone=M9; contract_version=2.0.0; "
                "data_version=2.0.0; save_version=2; godot_version=4.7.2 -->\n# AGENTS\n",
            )
            _write(
                repo / "docs" / "STATE.md",
                "<!-- state-meta: current_milestone=M9; last_updated=2026-12-16 -->\n# STATE\n",
            )
            errs = check_project.check_docs_and_versions(repo)
            joined = "\n".join(errs)
            self.assertIn("M9", joined)
            self.assertIn("docs/ROADMAP.md", joined)

    def test_state_and_skill_guard_catches_missing_meta_and_invalid_skill_frontmatter(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = make_valid_repo(Path(td))

            # 1) STATE.md missing <!-- state-meta: ... -->
            _write(repo / "docs" / "STATE.md", "# STATE without meta\n")
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("state-meta" in e for e in errs), errs)

            # Restore STATE.md; 2) Missing TASK_CARD_TEMPLATE.md
            _write(
                repo / "docs" / "STATE.md",
                "<!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->\n# STATE\n",
            )
            (repo / "docs" / "templates" / "TASK_CARD_TEMPLATE.md").unlink()
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("TASK_CARD_TEMPLATE.md" in e for e in errs), errs)

            # Restore template; 3) Invalid frontmatter cases in .agents/skills/prompt-intake/SKILL.md
            _write(repo / "docs" / "templates" / "TASK_CARD_TEMPLATE.md", "# TEMPLATE\n")
            skill_file = repo / ".agents" / "skills" / "prompt-intake" / "SKILL.md"

            # 3a) Wrong name
            _write(skill_file, "---\nname: wrong-skill-name\ndescription: ok\n---\n# Broken\n")
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("prompt-intake/SKILL.md" in e for e in errs), errs)

            # 3b) Empty / quoted-empty / whitespace-quoted description
            for bad_desc in ("", '""', "''", '"   "'):
                _write(skill_file, f"---\nname: prompt-intake\ndescription: {bad_desc}\n---\n# Empty desc\n")
                errs = check_project.check_docs_and_versions(repo)
                self.assertTrue(
                    any("description" in e and "prompt-intake/SKILL.md" in e for e in errs),
                    f"Expected empty description failure for {bad_desc!r}, got: {errs}",
                )

            # 3c) Missing opening/closing --- and missing SKILL.md
            _write(skill_file, "name: prompt-intake\ndescription: ok\n")
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("frontmatter" in e and "prompt-intake/SKILL.md" in e for e in errs), errs)

            _write(skill_file, "---\nname: prompt-intake\ndescription: ok\n")
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("frontmatter" in e and "prompt-intake/SKILL.md" in e for e in errs), errs)

            skill_file.unlink()
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("prompt-intake/SKILL.md" in e for e in errs), errs)

            # 4) Missing keys in state-meta and missing STATE.md
            _write(
                skill_file,
                "---\nname: prompt-intake\ndescription: valid description\n---\n# OK\n",
            )
            _write(repo / "docs" / "STATE.md", "<!-- state-meta: current_milestone=M1 -->\n")
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("last_updated" in e for e in errs), errs)

            (repo / "docs" / "STATE.md").unlink()
            errs = check_project.check_docs_and_versions(repo)
            self.assertTrue(any("docs/STATE.md" in e for e in errs), errs)


if __name__ == "__main__":
    unittest.main()
