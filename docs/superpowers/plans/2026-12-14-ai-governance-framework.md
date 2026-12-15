# AI Governance Framework (Stage 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and activate Stage 1 of the AI coding governance framework for `《灵纹产线：深渊撤离》` (`E:\Godot\runeline-extraction`): unified `AGENTS.md` + `CLAUDE.md`, four modular domain rule docs, physical isolation of six legacy art generators with a SHA-256 protected asset manifest, an automated zero-dependency drift/governance guard CLI (`tools/check_project.py`), and a local Git `pre-commit` hook installer.

**Architecture:** Treat `AGENTS.md` (with a machine-parseable metadata header) and `assets/ASSET_MANIFEST.json` as the single sources of truth for governance and visual assets. Split detailed domain guidance into four short files under `docs/rules/` loaded on demand, archive obsolete art generators under `tools/_legacy_archive/`, and enforce every invariant deterministically through `tools/check_project.py` (invoked in `--quick` mode by Git `pre-commit` and in full mode with auto-discovered Godot 4.7.2 headless import + `tests/run.gd`).

**Tech Stack:** Python 3.10+ standard library (`pathlib`, `json`, `hashlib`, `re`, `subprocess`, `argparse`, `fnmatch`, `shutil`, `unittest`), Godot 4.7.2 Console (`--headless`), Git / POSIX sh `pre-commit` hook, Markdown, JSON.

**Spec:** `docs/superpowers/specs/2026-12-14-ai-governance-framework-design.md`

## Global Constraints

- **Directory ownership isolation (strictly read-only in Stage 1):** NEVER modify files under `sim/`, `tests/`, `tools/balance/`, `contracts/`, `data/`, `scenes/`, `ui/`, or `platform/`.
- **Zero runtime gameplay/UI changes:** Stage 1 does NOT refactor `scenes/Main.gd`, `ui/CombatStage.gd`, or `ui/RuneGridBoard.gd`, does NOT delete `assets/art/agent_01_neutral.png`, `cover_workshop.png`, or `cover_monolith.png`, and does NOT rename `contracts/save_v1.schema.json`.
- **Zero third-party dependencies:** All new Python scripts (`tools/check_project.py`, `tools/install_hooks.py`, and their `unittest` suites) use Python 3 standard library only.
- **No hardcoded machine paths:** Never hardcode `E:\Edge下载\...` or any personal absolute path in `AGENTS.md`, `docs/rules/`, or new scripts.
- **Exact current baseline versions:** `project_phase = Phase 2A`, `contract_version = 2.0.0`, `data_version = 2.0.0`, `save_version = 2`, `godot_version = 4.7.2`.
- **Exact file line ceilings:** Standard/new `.gd` files ≤ `450` lines; legacy/core ratchets: `scenes/Main.gd` ≤ `1550`, `ui/CombatStage.gd` ≤ `1140`, `sim/sim_world.gd` ≤ `950`, `ui/RuneGridBoard.gd` ≤ `550`.
- **Exact protected bespoke art SHA-256 locks:**
  - `assets/art/home_world.png`: `8350c88b8693d71daf90cdf96487e90b0c09ee1d2d726c0db7b4c394b30cebc5`
  - `assets/art/bg_corridor.png`: `b8507401719bfb4e7f89944bf53f24e238e70bb1b87c874b2b14b7d8a8ae625d`
  - `assets/art/bg_furnace.png`: `970e0bcb502a8353f122203fbd77456f290ddd813b62d933f1d07813e3f46f21`
  - `assets/art/bg_vault.png`: `8a38bd82da5526bdd500cbb2064c8c3e68255338c38c56aca0d938802f367c78`
- **Windows compatibility:** All commands work on Windows PowerShell 5.1; Git hook `.git/hooks/pre-commit` MUST be written with LF (`\n`) line endings so Git for Windows `sh` executes it cleanly.

## Review Focus

1. **False positives vs. real violations in `sim/` static scanning:** Comments (`# Node`), string literals (`"float"`), and the file-boundary `_normalize_json` helper (`TYPE_FLOAT`, `absf`) in `sim/*.gd` must pass, while real `extends Node`, `get_tree()`, `randf()`, `: float`, `-> float`, or `float(x)` in code must fail. (Pinned in Task 3: `test_sim_isolation_allows_comments_strings_and_normalize_json_but_blocks_real_violations`)
2. **Dynamic format-string asset paths vs. broken/legacy literal asset refs:** Interpolated templates containing `%` (e.g. `"res://assets/enemies/enemy_%d.svg" % eid`) must not trigger false missing-file errors, while missing literal `res://assets/...` paths and unauthorized references to `legacy_assets` outside `allowed_refs` must fail. (Pinned in Task 3: `test_asset_refs_ignore_format_templates_but_block_missing_and_unauthorized_legacy`)
3. **Protected art tampering, stray assets, and rogue generators:** Modifying 1 byte of a protected bespoke PNG, dropping an unregistered file into `assets/`, or leaving a `gen_foo.py` / archived script in `tools/` root must all fail with actionable messages naming the offending path. (Pinned in Task 3: `test_assets_guard_catches_sha_tamper_unregistered_asset_and_rogue_generator`)
4. **Malformed/missing `AGENTS.md` metadata, version drift, or bloated `AGENTS.md`:** Missing metadata block, mismatched `data_version`/`contract_version`/`save_version`, or `AGENTS.md` > 150 lines must return structured error strings (never crash with an unhandled exception). (Pinned in Task 3: `test_docs_guard_catches_missing_meta_version_drift_and_line_bloat`)
5. **Windows CRLF handling, missing Godot executable, and foreign Git hooks:** Line counting must produce identical results on LF and CRLF files; full mode without an available Godot console must exit non-zero with a clear `GODOT_BIN` / `--godot` hint; `install_hooks.py` must write LF-only hook files and refuse to overwrite or uninstall a non-managed hook unless `--force` is given. (Pinned in Task 3: `test_line_limits_crlf_and_missing_godot_failure`; Task 4: `test_install_refuses_foreign_hook_and_writes_lf`)

---

## File Structure Map

| Action | Path | Responsibility |
| :--- | :--- | :--- |
| Move (`git mv`) | `tools/{comfy_art_pipeline,gen_art_2a_pack,gen_icons_v2a,gen_art_plp_scenes,gen_icons_plp,gen_art_klein_scenes}.py` → `tools/_legacy_archive/` | Physically isolate all 6 obsolete art scripts so no agent runs them by accident |
| Create | `tools/_legacy_archive/README.md` | Explicit do-not-run warning and historical art-era inventory |
| Create | `assets/ASSET_MANIFEST.json` | Machine-readable SSOT for 4 active generators, 6 archived generators, 4 SHA-256 locked bespoke art files, all active asset patterns (73 files total), and 3 legacy assets |
| Modify | `AGENTS.md` | Concise (≤150 lines) single governance charter with machine-parseable metadata header, ownership map, domain-rule routing table, and non-hardcoded verification commands |
| Create | `CLAUDE.md` | Thin (≤25 lines) cross-tool pointer directing Claude Code & compatible agents to `AGENTS.md` and `docs/rules/` |
| Modify | `docs/01_design_coupling_and_numerical_spec.md` | Prepend historical Phase 1 status banner pointing to `contracts/README.md` and `data/*.json` for v2.0.0 |
| Create | `docs/rules/01_sim_and_contracts.md` | Codex simulation kernel & contract invariants (60–120 lines) |
| Create | `docs/rules/02_ui_and_architecture.md` | Presentation boundaries, line ceilings, `Main.gd` (7 parts) & `CombatStage.gd` (4 parts) split map, Stage 2 roadmap (60–120 lines) |
| Create | `docs/rules/03_art_and_audio_bible.md` | Active Klein-Blue / editorial / snow-calligraphy / physical-foley aesthetic bible & 4-step asset update SOP (60–120 lines) |
| Create | `docs/rules/04_workflow_and_release.md` | Superpowers + dual-AI handoff, drift sync discipline, and PC/Web/GitHub Pages release SOP (60–120 lines) |
| Create | `tools/check_project.py` | Zero-dependency governance guard (`--quick` 6 static checks + full mode auto-discovering Godot 4.7.2 for `--import` and `tests/run.gd`) |
| Create | `tools/test_check_project.py` | Isolated `unittest` suite exercising pass/fail cases and all Review Focus edge cases for `check_project.py` |
| Create | `tools/install_hooks.py` | Cross-platform `.git/hooks/pre-commit` installer/uninstaller with managed marker and LF enforcement |
| Create | `tools/test_install_hooks.py` | Isolated `unittest` suite exercising install, idempotency, foreign-hook protection, `--force`, `--uninstall`, and LF check |

---

### Task 1: Archive Obsolete Art Generators & Create `assets/ASSET_MANIFEST.json`

**Files:**
- Move (`git mv`):
  - `tools/comfy_art_pipeline.py` → `tools/_legacy_archive/comfy_art_pipeline.py`
  - `tools/gen_art_2a_pack.py` → `tools/_legacy_archive/gen_art_2a_pack.py`
  - `tools/gen_icons_v2a.py` → `tools/_legacy_archive/gen_icons_v2a.py`
  - `tools/gen_art_plp_scenes.py` → `tools/_legacy_archive/gen_art_plp_scenes.py`
  - `tools/gen_icons_plp.py` → `tools/_legacy_archive/gen_icons_plp.py`
  - `tools/gen_art_klein_scenes.py` → `tools/_legacy_archive/gen_art_klein_scenes.py`
- Create: `tools/_legacy_archive/README.md`
- Create: `assets/ASSET_MANIFEST.json`

**Interfaces:**
- Consumes: Existing `assets/` directory (73 asset files) and `tools/validate_data.py`.
- Produces: `assets/ASSET_MANIFEST.json` with exact top-level schema:
  - `manifest_version`: `"1.0.0"`
  - `style_era`: `"klein-editorial-snow-v3"`
  - `active_generators`: `dict[str, dict]` keyed by POSIX path (`"tools/gen_title_calligraphy.py"`, `"tools/gen_icons_editorial.py"`, `"tools/gen_enemies_plp.py"`, `"tools/gen_audio.py"`), each containing `outputs: list[str]` (POSIX globs) and `description: str`.
  - `archived_generators`: `list[dict]` with `path: str` (`"tools/_legacy_archive/<name>.py"`), `original_name: str`, `era: str`, `reason: str`.
  - `protected_bespoke_assets`: `list[dict]` with `path: str`, `sha256: str`, `provenance_commit: str`, `description: str` for the 4 locked PNGs.
  - `active_assets`: `dict[str, list[str]]` mapping category (`calligraphy`, `icons`, `enemies`, `audio`, `shaders`, `fonts`) to POSIX file paths / glob patterns covering all 66 active non-bespoke assets (`2 + 25 + 10 + 21 + 6 + 2 = 66`; plus 4 protected + 3 legacy = 73 total).
  - `legacy_assets`: `list[dict]` with `path: str`, `status: str` (`"legacy_unreferenced"` | `"legacy_hidden_ref"`), `allowed_refs: list[str]`, `cleanup_stage: str` for `cover_workshop.png`, `cover_monolith.png`, and `agent_01_neutral.png` (`allowed_refs: ["scenes/Main.gd"]`).

- [ ] **Step 1: Archive the 6 obsolete art scripts via `git mv`**

Create `tools/_legacy_archive/` and move the 6 obsolete scripts listed above using `git -C E:\Godot\runeline-extraction mv`. Verify that only the 4 active generators (`gen_title_calligraphy.py`, `gen_icons_editorial.py`, `gen_enemies_plp.py`, `gen_audio.py`) plus utility scripts (`validate_data.py`, `serve_web.py`, `publish_gh_pages.ps1`) remain in `tools/` root.

- [ ] **Step 2: Write `tools/_legacy_archive/README.md`**

Document in concise Chinese: bold top warning prohibiting running any script in this folder (explaining it would overwrite `140bfd6` Risograph backgrounds or `9f9d788` editorial icons), a table listing all 6 archived scripts with their era (`Era 1` / `Era 2` / `Era 2.5`) and why each was superseded, and a pointer to the 4 active generators in `tools/` and `docs/rules/03_art_and_audio_bible.md`.

- [ ] **Step 3: Create `assets/ASSET_MANIFEST.json`**

Write `assets/ASSET_MANIFEST.json` conforming strictly to the `Produces` schema above, using the exact SHA-256 digests from Global Constraints for `home_world.png`, `bg_corridor.png`, `bg_furnace.png`, and `bg_vault.png`, exact globs/lists covering all 73 asset files, and exact `allowed_refs` for the 3 legacy assets.

- [ ] **Step 4: Verify archive integrity, manifest coverage, and `validate_data.py`**

Run a one-line verification command checking:
1. All 6 archived scripts exist in `tools/_legacy_archive/` and none exist in `tools/`.
2. `assets/ASSET_MANIFEST.json` parses cleanly, all 4 protected SHA-256 hashes match disk bytes, and all 73 non-`.import`/non-`.uid` files in `assets/` are classified with 0 uncovered files.
3. `python tools/validate_data.py` exits `0`.

Expected: PASS with 0 uncovered assets, 4/4 SHA-256 matched, `validate_data.py` exit code 0.

- [ ] **Step 5: Commit Task 1**

```powershell
git -C E:\Godot\runeline-extraction add tools/_legacy_archive tools assets/ASSET_MANIFEST.json
git -C E:\Godot\runeline-extraction commit -m "chore(governance): archive 6 legacy art scripts and add ASSET_MANIFEST.json"
```

---

### Task 2: Rewrite `AGENTS.md`, Add `CLAUDE.md`, Add 4 Modular Rules & Historical Doc Banner

**Files:**
- Modify: `AGENTS.md` (rewrite completely, ≤ 150 lines)
- Create: `CLAUDE.md` (≤ 25 lines)
- Modify: `docs/01_design_coupling_and_numerical_spec.md:1-5` (prepend Phase 1 historical notice)
- Create: `docs/rules/01_sim_and_contracts.md`
- Create: `docs/rules/02_ui_and_architecture.md`
- Create: `docs/rules/03_art_and_audio_bible.md`
- Create: `docs/rules/04_workflow_and_release.md`
- Track: `docs/superpowers/specs/2026-12-14-ai-governance-framework-design.md` and `docs/superpowers/plans/2026-12-14-ai-governance-framework.md`

**Interfaces:**
- Consumes: `assets/ASSET_MANIFEST.json` and `tools/_legacy_archive/` (Task 1), existing `contracts/README.md`, `data/rules.json`, `sim/README.md`, `tests/README.md`.
- Produces:
  - Machine-parseable metadata line at the top of `AGENTS.md`:
    ```html
    <!-- governance-meta: project_phase=Phase 2A; contract_version=2.0.0; data_version=2.0.0; save_version=2; godot_version=4.7.2 -->
    ```
  - Required governance document paths checked by Task 3: `AGENTS.md`, `CLAUDE.md`, `docs/rules/01_sim_and_contracts.md`, `docs/rules/02_ui_and_architecture.md`, `docs/rules/03_art_and_audio_bible.md`, `docs/rules/04_workflow_and_release.md`.

- [ ] **Step 1: Rewrite `AGENTS.md` (≤ 150 lines)**

Include at the top (line 1–3) the exact `<!-- governance-meta: project_phase=Phase 2A; contract_version=2.0.0; data_version=2.0.0; save_version=2; godot_version=4.7.2 -->` comment. Cover concisely:
1. Project identity & current v2.0.0 reality snapshot (16 modules, 8 relics, 10 waves + W11+ endless, `500001`/`500002` upgrades, 3 blueprint slots, SaveV2 — explicitly superseding old Phase 1 restrictions).
2. Role & physical directory ownership table (Producer / Antigravity / Codex / Shared `contracts/`).
3. On-demand domain rule routing table pointing to `docs/rules/01..04_*.md`.
4. Non-negotiable engineering red lines (determinism, zero hardcoded paths, `.uid` pairing, line ceilings, art manifest protection, doc-version sync).
5. Standard verification commands using `python tools/check_project.py --quick` and `python tools/check_project.py` (with `--runs 3000` for release).

- [ ] **Step 2: Create `CLAUDE.md` (≤ 25 lines)**

State clearly that `AGENTS.md` is the sole authoritative charter for this repository, instruct Claude Code / compatible agents to read `AGENTS.md` first and load only the matching `docs/rules/*.md` for the directories they touch, and forbid duplicating rules in `CLAUDE.md`.

- [ ] **Step 3: Prepend Phase 1 historical notice to `docs/01_design_coupling_and_numerical_spec.md`**

Insert a 4-line blockquote banner immediately under line 1 explaining that this document is the Phase 1 founding design baseline (`3×3` / `6 modules` / `3 waves`), and that all Phase 2A / v2.0.0 gameplay expansions and active schemas are governed by `contracts/README.md`, `data/*.json`, and `AGENTS.md`. Do not alter the rest of the historical spec.

- [ ] **Step 4: Create the four domain rule files in `docs/rules/` (each 60–120 lines)**

- `docs/rules/01_sim_and_contracts.md`: Codex ownership, pure `RefCounted` zero-`Node`/zero-`float` rules (noting `_normalize_json` as the sole file-boundary `TYPE_FLOAT` exception), `FIXED_SCALE=1000`, `20 Hz`, 3-pass Layered DAG, SplitMix64 dual-stream PRNG, `seq>=1` idempotency, SaveV2 compatibility (noting `contracts/save_v1.schema.json` filename is intentionally preserved), 6-digit non-reusable ID ranges, and co-review contract change SOP.
- `docs/rules/02_ui_and_architecture.md`: Presentation statelessness (Command/Snapshot/Event only), 1280×720 16:9 widescreen layout, GL Compatibility / WebGL 2 & single-threaded Web constraints, `.tscn` single-writer & `.uid` pairing, exact line ceilings (450 default; `Main.gd` 1550, `CombatStage.gd` 1140, `sim_world.gd` 950, `RuneGridBoard.gd` 550), explicit ban on adding new systems/modals to `Main.gd`/`CombatStage.gd`, concrete responsibility split maps (`Main.gd` 7 subsystems; `CombatStage.gd` 4 subsystems), and Stage 2 safe-refactor order (UI smoke test first, then incremental splits with ceiling ratchets).
- `docs/rules/03_art_and_audio_bible.md`: Active unified aesthetic (`klein-editorial-snow-v3`: snow-white Copperplate calligraphy intro, Klein-Blue × archival paper × halftone × brushed titanium Home/Battle with zero anime/realistic portraits, physical mechanical/antiquity editorial icons, high-contrast ink-mech enemies, 44.1kHz physical-modeling winter wind & tactile foley with zero electronic beeps), table of the 4 SHA-256 protected bespoke assets, 4 active generators, 6 archived forbidden generators, 3 legacy assets, and 4-step SOP for adding/updating assets.
- `docs/rules/04_workflow_and_release.md`: Superpowers integration (`brainstorming` → `writing-plans` for new features/refactors, `systematic-debugging` for bugs, `verification-before-completion` before any completion claim), Antigravity ↔ Codex handoff summary format, anti-drift version sync rule (updating `AGENTS.md` metadata whenever `data_version`/`contract_version`/`save_version` changes), and PC / Web H5 (`serve_web.py`) / GitHub Pages (`publish_gh_pages.ps1 -NoPush` dry run first) release checklist.

- [ ] **Step 5: Verify document constraints**

Run a check verifying:
- `AGENTS.md` ≤ 150 lines and contains the exact `governance-meta` comment.
- `CLAUDE.md` ≤ 25 lines and mentions `AGENTS.md`.
- All 4 `docs/rules/01..04_*.md` files exist and each is 60–120 lines.
- Zero occurrences of `E:\Edge下载` across `AGENTS.md`, `CLAUDE.md`, and `docs/rules/*.md`.

Expected: All assertions PASS.

- [ ] **Step 6: Commit Task 2**

```powershell
git -C E:\Godot\runeline-extraction add AGENTS.md CLAUDE.md docs/01_design_coupling_and_numerical_spec.md docs/rules docs/superpowers
git -C E:\Godot\runeline-extraction commit -m "docs(governance): unify AGENTS.md/CLAUDE.md and add modular domain rules"
```

---

### Task 3: Implement Automated Governance & Drift Guard (`tools/check_project.py`) via TDD

**Files:**
- Create: `tools/test_check_project.py`
- Create: `tools/check_project.py`

**Interfaces:**
- Consumes: `assets/ASSET_MANIFEST.json` (Task 1), `AGENTS.md` `<!-- governance-meta: ... -->` & `docs/rules/01..04_*.md` (Task 2), `tools/validate_data.py` (existing).
- Produces (exported from `tools/check_project.py`):
  - `DEFAULT_GD_MAX_LINES: int = 450`
  - `EXEMPT_GD_LINE_LIMITS: dict[str, int]` (`scenes/Main.gd: 1550`, `ui/CombatStage.gd: 1140`, `sim/sim_world.gd: 950`, `ui/RuneGridBoard.gd: 550`)
  - `parse_agents_meta(agents_path: Path) -> dict[str, str]`
  - `check_data_and_contracts(root: Path) -> list[str]`
  - `check_docs_and_versions(root: Path) -> list[str]`
  - `check_uid_pairs(root: Path) -> list[str]`
  - `check_sim_isolation(root: Path) -> list[str]`
  - `check_assets_and_generators(root: Path) -> list[str]`
  - `check_gd_line_limits(root: Path) -> list[str]`
  - `find_godot_console(explicit: str | None = None) -> Path | None`
  - `run_quick_checks(root: Path) -> list[tuple[str, list[str]]]`
  - `main(argv: list[str] | None = None) -> int`
  - CLI: `python tools/check_project.py [--root PATH] [--quick] [--godot PATH] [--runs N]`

- [ ] **Step 1: Write failing unit tests in `tools/test_check_project.py`**

Build a self-contained `unittest.TestCase` using `tempfile.TemporaryDirectory` with a helper `make_valid_repo(tmp: Path) -> Path` that seeds a minimal compliant repository (matching the exact real schema of `AGENTS.md`, `CLAUDE.md`, `docs/rules/01..04_*.md`, `data/rules.json`, `contracts/*.schema.json`, `tools/validate_data.py` stub, `assets/ASSET_MANIFEST.json`, `sim/sim_world.gd`, `scenes/Main.gd`, paired `.uid` files, and `tools/_legacy_archive/`). Write tests pinning every check and all 5 Review Focus items:

```python
class CheckProjectTests(unittest.TestCase):
    def test_valid_fixture_passes_all_quick_checks(self) -> None:
        # run_quick_checks(repo) -> all 6 groups return []

    def test_docs_guard_catches_missing_meta_version_drift_and_line_bloat(self) -> None:
        # 1) AGENTS.md missing <!-- governance-meta: ... --> -> error mentioning governance-meta
        # 2) AGENTS.md data_version=1.0.0 vs data/rules.json 2.0.0 -> error mentioning data_version
        # 3) AGENTS.md 151 lines -> error mentioning 150
        # 4) Missing CLAUDE.md or docs/rules/03_art_and_audio_bible.md -> error naming missing file

    def test_uid_guard_catches_missing_uid_for_gd_and_gdshader(self) -> None:
        # Remove ui/Foo.gd.uid and assets/shaders/bar.gdshader.uid -> 2 errors naming both paths

    def test_sim_isolation_allows_comments_strings_and_normalize_json_but_blocks_real_violations(self) -> None:
        # 1) Comments "# extends Node float(1)" + string '"get_tree"' + _normalize_json TYPE_FLOAT/absf -> []
        # 2) Real "extends Node", "get_tree()", "randf()", "var x: float = 1", "func f() -> float:", "float(v)" -> errors for each

    def test_assets_guard_catches_sha_tamper_unregistered_asset_and_rogue_generator(self) -> None:
        # 1) Mutate 1 byte of protected assets/art/home_world.png -> error mentioning home_world.png and sha256
        # 2) Drop assets/art/stray.png -> error mentioning stray.png
        # 3) Drop tools/gen_rogue.py -> error mentioning gen_rogue.py
        # 4) Put archived gen_icons_v2a.py back into tools/ root -> error mentioning gen_icons_v2a.py

    def test_asset_refs_ignore_format_templates_but_block_missing_and_unauthorized_legacy(self) -> None:
        # 1) '"res://assets/enemies/enemy_%d.svg" % eid' -> []
        # 2) Literal '"res://assets/art/does_not_exist.png"' in ui/Foo.gd -> error mentioning does_not_exist.png
        # 3) Literal '"res://assets/art/cover_workshop.png"' in ui/Foo.gd -> error mentioning legacy asset
        # 4) Literal '"res://assets/art/agent_01_neutral.png"' in scenes/Main.gd (allowed_refs) -> []
        # 5) Literal '"res://assets/art/agent_01_neutral.png"' in ui/Foo.gd (not in allowed_refs) -> error

    def test_line_limits_crlf_and_missing_godot_failure(self) -> None:
        # 1) CRLF file with 450 lines passes; 451 lines fails with limit 450
        # 2) Exempt scenes/Main.gd with 1550 lines passes; 1551 lines fails with limit 1550
        # 3) main(["--root", str(repo), "--godot", str(repo / "nonexistent_godot.exe")]) returns non-zero and prints GODOT_BIN guidance
```

- [ ] **Step 2: Run unit tests to verify they fail**

Run: `python -m unittest tools/test_check_project.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'check_project'` (or import error).

- [ ] **Step 3: Implement `tools/check_project.py`**

Implement all exported functions in `tools/check_project.py` using Python 3 standard library only:
- `parse_agents_meta(agents_path: Path) -> dict[str, str]`: regex-match `<!--\s*governance-meta:\s*(.*?)\s*-->` and parse `;`-delimited `key=value` pairs.
- `check_data_and_contracts(root: Path) -> list[str]`: run `[sys.executable, str(root / "tools" / "validate_data.py")]` with `cwd=root`, returning stdout/stderr lines on non-zero exit.
- `check_docs_and_versions(root: Path) -> list[str]`: verify `AGENTS.md` (≤ 150 lines), `CLAUDE.md` (exists and mentions `AGENTS.md`), all 4 `docs/rules/01..04_*.md` files, and cross-check `AGENTS.md` metadata against `data/rules.json`, `contracts/commands.schema.json`, and `contracts/save_v1.schema.json`.
- `check_uid_pairs(root: Path) -> list[str]`: walk `*.gd` and `*.gdshader` excluding `.godot`, `.git`, `build`, requiring `<file>.uid`.
- `check_sim_isolation(root: Path) -> list[str]`: strip GDScript string literals (`"""..."""`, `"..."`, `'...'`) and `#...` comments line-by-line while tracking whether currently inside `func _normalize_json`, then match forbidden Node/SceneTree/RNG/Time/OS tokens and `: float` / `-> float` / `float(` patterns.
- `check_assets_and_generators(root: Path) -> list[str]`: load `assets/ASSET_MANIFEST.json`, verify all 4 protected SHA-256 digests, verify every non-`.import`/non-`.uid`/non-manifest file under `assets/` matches protected/active/legacy entries (using `fnmatch.fnmatch` on POSIX relative paths), scan `.gd`/`.tscn` under `scenes/`, `ui/`, `platform/`, `sim/` for literal `res://assets/...` paths (skipping matches containing `%`), fail on missing files or `legacy_assets` referenced outside `allowed_refs`, and verify `tools/` root has no unregistered `gen_*.py` / `*art_pipeline*.py` and all `archived_generators` reside under `tools/_legacy_archive/`.
- `check_gd_line_limits(root: Path) -> list[str]`: count lines with `read_text(encoding="utf-8").splitlines()` for every `.gd` (excluding `.godot`, `.git`, `build`), comparing against `EXEMPT_GD_LINE_LIMITS` or `DEFAULT_GD_MAX_LINES = 450`.
- `find_godot_console(explicit: str | None = None) -> Path | None`: check explicit path (return `None` immediately if explicit is given and does not exist — do NOT fall back silently!), then `os.environ.get("GODOT_BIN")`, then `shutil.which` for `Godot_v4.7.2-stable_win64_console.exe` / `godot4` / `godot`, then safe probe of user Desktop and sibling/common Windows tool folders for `*Godot*4.7*console*.exe`.
- `main(argv: list[str] | None = None) -> int`: parse `--root`, `--quick`, `--godot`, `--runs`; run `run_quick_checks(root)` and print clear `[PASS]/[FAIL]` summary; if any quick check fails return `1`; if `--quick` return `0`; otherwise locate Godot via `find_godot_console` (if missing print actionable `GODOT_BIN` / `--godot` message and return `1`), run `--headless --path . --import` and `--headless --path . -s res://tests/run.gd` (with `-- --runs=N` when `--runs > 0`).

- [ ] **Step 4: Run `tools/test_check_project.py` to verify all unit tests pass**

Run: `python -m unittest tools/test_check_project.py -v`
Expected: All 7 tests PASS (0 failures, 0 errors).

- [ ] **Step 5: Run `tools/check_project.py` against the real repository (`--quick` and full mode)**

Run:
1. `python tools/check_project.py --quick`
2. `python tools/check_project.py`

Expected: Both exit `0`; quick mode passes all 6 static/data checks; full mode auto-detects Godot 4.7.2 console, passes `--import`, and passes all 57+ `tests/run.gd` unit tests.

- [ ] **Step 6: Commit Task 3**

```powershell
git -C E:\Godot\runeline-extraction add tools/check_project.py tools/test_check_project.py
git -C E:\Godot\runeline-extraction commit -m "feat(governance): add check_project.py drift/asset/line-limit guard and unit tests"
```

---

### Task 4: Implement Local Git Hook Installer (`tools/install_hooks.py`) & Run Full Final Verification

**Files:**
- Create: `tools/test_install_hooks.py`
- Create: `tools/install_hooks.py`
- Activate (untracked local Git hook): `.git/hooks/pre-commit`

**Interfaces:**
- Consumes: `tools/check_project.py --quick` (Task 3).
- Produces (exported from `tools/install_hooks.py`):
  - `HOOK_MARKER: str = "# managed-by: runeline-install-hooks"`
  - `install_pre_commit(repo_root: Path, force: bool = False) -> tuple[bool, str]`
  - `uninstall_pre_commit(repo_root: Path) -> tuple[bool, str]`
  - `main(argv: list[str] | None = None) -> int`
  - CLI: `python tools/install_hooks.py [--repo PATH] [--force] [--uninstall]`

- [ ] **Step 1: Write failing unit tests in `tools/test_install_hooks.py`**

```python
class InstallHooksTests(unittest.TestCase):
    def test_install_creates_managed_lf_pre_commit_and_is_idempotent(self) -> None:
        # Install into tmp repo with .git/hooks/ -> returns (True, ...)
        # Hook contains HOOK_MARKER and "python tools/check_project.py --quick"
        # Raw bytes contain b"\n" and NOT b"\r\n"
        # Re-installing without --force succeeds idempotently (True, ...)

    def test_install_refuses_foreign_hook_and_writes_lf(self) -> None:
        # Pre-seed .git/hooks/pre-commit with "#!/bin/sh\necho custom\n"
        # install_pre_commit(repo, force=False) -> (False, msg mentioning --force)
        # Foreign content remains untouched
        # install_pre_commit(repo, force=True) -> (True, ...), overwrites with LF-only managed hook

    def test_uninstall_removes_managed_hook_but_refuses_foreign_hook(self) -> None:
        # Managed hook -> uninstall returns (True, ...) and file deleted
        # Foreign hook -> uninstall returns (False, ...) and file preserved
        # Missing hook -> uninstall returns (True, ...) cleanly
```

- [ ] **Step 2: Run unit tests to verify they fail**

Run: `python -m unittest tools/test_install_hooks.py -v`
Expected: FAIL with `ModuleNotFoundError: No module named 'install_hooks'`.

- [ ] **Step 3: Implement `tools/install_hooks.py`**

Implement `install_pre_commit`, `uninstall_pre_commit`, and `main`:
- Verify `(repo_root / ".git").exists()`; locate hooks dir (`repo_root / ".git" / "hooks"`).
- Write `.git/hooks/pre-commit` with `newline="\n"` (strict LF) containing `#!/bin/sh`, `HOOK_MARKER`, and running `python tools/check_project.py --quick` (falling back to `python3` if `python` is unavailable on POSIX) and exiting with its status code; `chmod 0o755` where supported.
- Never overwrite or remove a pre-existing hook lacking `HOOK_MARKER` unless `force=True` on install.

- [ ] **Step 4: Run all Python unit tests**

Run: `python -m unittest discover -s E:\Godot\runeline-extraction\tools -p "test_*.py" -v`
Expected: All tests in `test_check_project.py` and `test_install_hooks.py` PASS.

- [ ] **Step 5: Install local `pre-commit` hook and run complete repository verification**

Run in `E:\Godot\runeline-extraction`:
1. `python tools/install_hooks.py`
2. `python tools/check_project.py --quick`
3. `python tools/check_project.py`
4. `git status` and verify `.git/hooks/pre-commit` executes cleanly when committing Task 4!

Expected: Hook installed, `--quick` passes all 6 checks, full mode passes Godot `--import` + `tests/run.gd`, and `git commit` triggers the live `pre-commit` hook cleanly!

- [ ] **Step 6: Commit Task 4 (live-testing the new `pre-commit` hook)**

```powershell
git -C E:\Godot\runeline-extraction add tools/install_hooks.py tools/test_install_hooks.py
git -C E:\Godot\runeline-extraction commit -m "feat(governance): add local Git pre-commit hook installer and tests"
```

Verify that the live `pre-commit` hook runs automatically during `git commit` and exits `0`, and confirm `git status` is completely clean and `git diff --name-only HEAD~4..HEAD` shows zero edits inside `sim/`, `tests/`, `tools/balance/`, `contracts/`, `data/`, `scenes/`, `ui/`, or `platform/`.
