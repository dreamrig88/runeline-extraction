# Prompt Intake & Milestone Governance (Stage 1.5) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Upgrade the repository's AI governance framework with a Step 0 Prompt-Optimization & Task-Card gate, persistent project milestone/state ledgers (`docs/ROADMAP.md` & `docs/STATE.md`), explicit Git/subagent/DoD workflow rules, an Antigravity workspace skill (`.agents/skills/prompt-intake/SKILL.md`), and automated milestone-drift enforcement in `tools/check_project.py`.

**Architecture:** Extend `AGENTS.md` (`active_milestone=M1`) and add `docs/STATE.md` (`current_milestone=M1`) + `docs/ROADMAP.md` (`## M0`..`## M3`) so project progress survives across sessions without context rot. Add `.agents/skills/prompt-intake/SKILL.md` and `docs/templates/TASK_CARD_TEMPLATE.md` to restructure raw user prompts into a 6-part Task Card before implementation, codify the hard rules in `docs/rules/04_workflow_and_release.md`, and enforce cross-file milestone/skill integrity in `tools/check_project.py --quick`.

**Tech Stack:** Python 3.10+ standard library (`pathlib`, `re`, `unittest`), Godot 4.7.2 Console (`--headless` regression verification), Antigravity Workspace Skills (`.agents/skills/`), Markdown.

**Spec:** `docs/superpowers/specs/2026-12-16-prompt-intake-and-milestone-governance-design.md`

## Global Constraints

- **Strictly read-only runtime directories:** ZERO edits to `sim/`, `tests/`, `tools/balance/`, `contracts/`, `data/`, `scenes/`, `ui/`, `platform/`, or `assets/`.
- **Zero third-party dependencies:** `tools/check_project.py` and `tools/test_check_project.py` use Python 3 standard library only.
- **Line ceilings:** `AGENTS.md` ≤ `150` lines; `CLAUDE.md` ≤ `25` lines; `docs/rules/04_workflow_and_release.md` ≤ `120` lines.
- **Exact current milestone:** `active_milestone = M1` in `AGENTS.md`, `current_milestone = M1` in `docs/STATE.md`, matching `## M1` in `docs/ROADMAP.md`.
- **Fast-path exemption for trivial tweaks:** Single-file tweaks ≤ `20` changed lines that do not touch `sim/`, `contracts/`, or protected bespoke art may skip the full 6-section Task Card while still running `check_project.py` and `pre-commit`.

## Review Focus

1. **Milestone drift between `AGENTS.md` and `docs/STATE.md`:** If `AGENTS.md` declares `active_milestone=M1` while `docs/STATE.md` declares `current_milestone=M2`, `check_docs_and_versions` must fail naming both values. (Pinned in Task 3: `test_milestone_guard_catches_agents_vs_state_mismatch_and_unknown_roadmap_id`)
2. **Dangling milestone ID absent from `docs/ROADMAP.md`:** If both `AGENTS.md` and `docs/STATE.md` say `M9` when `docs/ROADMAP.md` only defines `M0`–`M3`, `check_docs_and_versions` must fail naming `M9` and `docs/ROADMAP.md`. (Pinned in Task 3: `test_milestone_guard_catches_agents_vs_state_mismatch_and_unknown_roadmap_id`)
3. **Missing or malformed `<!-- state-meta: ... -->` in `docs/STATE.md`:** Missing `STATE.md`, missing `state-meta` comment, or missing `current_milestone`/`last_updated` keys must return clean error strings without raising unhandled exceptions. (Pinned in Task 3: `test_state_and_skill_guard_catches_missing_meta_and_invalid_skill_frontmatter`)
4. **Missing or malformed `.agents/skills/prompt-intake/SKILL.md` frontmatter:** Missing skill file, missing `---` YAML frontmatter block, wrong `name:` (must be `prompt-intake`), or empty `description:` must fail naming `.agents/skills/prompt-intake/SKILL.md`. (Pinned in Task 3: `test_state_and_skill_guard_catches_missing_meta_and_invalid_skill_frontmatter`)
5. **No false positives from `.agents/` in UID, asset, or GDScript line checks:** Adding `.agents/skills/prompt-intake/SKILL.md` and `docs/templates/TASK_CARD_TEMPLATE.md` must not break `check_uid_pairs`, `check_assets_and_generators`, `check_gd_line_limits`, or Godot `--headless --import`. (Pinned in Task 3: `test_valid_fixture_passes_all_quick_checks` + Step 5 full Godot regression)

---

## File Structure Map

| Action | Path | Responsibility |
| :--- | :--- | :--- |
| Create | `docs/ROADMAP.md` | Project-level milestone roadmap (`## M0`..`## M3`) with deliverables and milestone-level DoD gates |
| Create | `docs/STATE.md` | Cross-session progress memory (`<!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->`), completed work, next action, blockers, recent decisions |
| Create | `docs/templates/TASK_CARD_TEMPLATE.md` | Standardized 6-section Task Card template produced during Step 0 Prompt Optimization & Restructuring |
| Create | `.agents/skills/prompt-intake/SKILL.md` | Native Antigravity workspace skill teaching agents how to run Step 0 prompt optimization before coding |
| Modify | `AGENTS.md` | Add `active_milestone=M1` to `governance-meta`, add Step 0 intake & `ROADMAP.md`/`STATE.md` routing (≤ 150 lines) |
| Modify | `docs/rules/04_workflow_and_release.md` | Codify Step 0 intake + ≤20-line fast path, branch/atomic-commit Git rules, subagent trigger matrix, dual-layer DoD, and `STATE.md` update rule (≤ 120 lines) |
| Modify | `tools/check_project.py` | Add `parse_state_meta`, `parse_roadmap_milestones`, frontmatter check for `.agents/skills/prompt-intake/SKILL.md`, and `AGENTS.md` ↔ `STATE.md` ↔ `ROADMAP.md` sync checks |
| Modify | `tools/test_check_project.py` | Update `make_valid_repo` fixture and add unit tests covering all milestone, state, template, and workspace-skill failure modes |

---

### Task 1: Create Milestone Ledgers (`ROADMAP.md`, `STATE.md`), Task Card Template & `prompt-intake` Workspace Skill

**Files:**
- Create: `docs/ROADMAP.md`
- Create: `docs/STATE.md`
- Create: `docs/templates/TASK_CARD_TEMPLATE.md`
- Create: `.agents/skills/prompt-intake/SKILL.md`

**Interfaces:**
- Consumes: Existing `AGENTS.md`, `docs/rules/02_ui_and_architecture.md` (Stage 2 split map), `contracts/README.md` (v2.0.0 baseline).
- Produces:
  - `docs/ROADMAP.md` containing explicit level-2 headings `## M0`, `## M1`, `## M2`, `## M3` matched by `^##\s+(M\d+)\b`.
  - `docs/STATE.md` starting with exact machine-parseable comment:
    ```html
    <!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->
    ```
  - `docs/templates/TASK_CARD_TEMPLATE.md` with 6 numbered sections (`1. 重构后目标与归属里程碑`, `2. 改动范围与明确不做（Non-goals）`, `3. 双层验收标准（DoD）`, `4. Git 隔离与原子提交策略`, `5. 子会话（Subagent）隔离策略`, `6. 独占边界与锁定原画风险核对`).
  - `.agents/skills/prompt-intake/SKILL.md` starting with YAML frontmatter `name: prompt-intake` and `description: ...`.

- [ ] **Step 1: Create `docs/ROADMAP.md`**

Define four clear milestones for `《灵纹产线：深渊撤离》`, each with status, scope deliverables, and milestone exit DoD:
- `## M0: Phase 2A 核心闭环与阶段一 AI 规范底座（已完成）` — v2.0.0 16 modules / 8 relics / 10 waves + endless / 3 blueprints / SaveV2 + Stage 1 governance framework (`e7affeb`).
- `## M1: 无头 UI 冒烟测试与表现层大脚本安全瘦身（当前里程碑）` — add headless `Main.tscn` instantiation/UI flow smoke test first, then incrementally split `scenes/Main.gd` (1,536L) and `ui/CombatStage.gd` (1,125L) per `docs/rules/02_ui_and_architecture.md`, ratcheting line ceilings down after each verified cut and removing legacy `agent_01_neutral.png` hidden dead code.
- `## M2: 战斗打击反馈与中后期长线体验精修（待启动）` — combat game-feel/readability polish, mid-to-late wave pacing & build variety verification (`--runs 3000`), UX friction fixes from producer playtests.
- `## M3: 多端兼容加固与 TapTap 测试上架准备（待启动）` — Windows PC / Web H5 / Android touch & safe-area validation, store packaging, export regression gate, release checklist sign-off.

- [ ] **Step 2: Create `docs/STATE.md`**

Start line 1 with `<!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->`. Record concisely: current milestone (`M1`), what just shipped (`M0` v2.0.0 + Stage 1 & 1.5 governance), exact next recommended entry task (`M1-1`: build minimal headless UI smoke test before touching `Main.gd`), active blockers (`None`), and key standing decisions.

- [ ] **Step 3: Create `docs/templates/TASK_CARD_TEMPLATE.md`**

Write a concise, copy-ready Markdown template containing the 6 required sections (Goal & Milestone ID, In-Scope Files & Non-Goals, Dual-Layer DoD with `[ ]` automated commands + `[ ]` producer playtest items, Git branch/worktree & atomic commit plan, Subagent isolation plan, Ownership & SHA-256 protected art risk check) plus the `≤ 20` line trivial-tweak fast-path note.

- [ ] **Step 4: Create `.agents/skills/prompt-intake/SKILL.md`**

Write an Antigravity workspace skill with YAML frontmatter (`name: prompt-intake`, third-person `description` explaining to activate whenever receiving a feature, refactor, balance, UI/art, or non-trivial change request in this repository before planning or coding). Instruct the agent to:
1. Read `AGENTS.md`, `docs/STATE.md`, and `docs/ROADMAP.md`.
2. Check whether the request qualifies for the trivial fast-path (single file, ≤ 20 lines, outside `sim/`/`contracts/`/protected art); if so, state the 1-line fast-path notice and execute directly with `check_project.py` verification.
3. Otherwise, transform the raw prompt into a filled-out 6-section Task Card following `docs/templates/TASK_CARD_TEMPLATE.md` and get producer confirmation (or transition into `superpowers:brainstorming` / `superpowers:writing-plans` carrying those 6 locked sections).

- [ ] **Step 5: Verify Task 1 files**

Run a Python verification snippet confirming all 4 files exist, `STATE.md` contains `current_milestone=M1`, `ROADMAP.md` matches `M0..M3`, `TASK_CARD_TEMPLATE.md` contains all 6 headings, and `.agents/skills/prompt-intake/SKILL.md` has valid `name: prompt-intake` and `description` frontmatter.
Expected: `TASK1_VERIFY_PASS`.

- [ ] **Step 6: Commit Task 1**

```powershell
git add docs/ROADMAP.md docs/STATE.md docs/templates/TASK_CARD_TEMPLATE.md .agents/skills/prompt-intake/SKILL.md
git commit -m "docs(governance): add ROADMAP.md, STATE.md, task card template, and prompt-intake skill"
```

---

### Task 2: Update `AGENTS.md` & `docs/rules/04_workflow_and_release.md` with Step 0, Milestone, Git, Subagent & DoD Rules

**Files:**
- Modify: `AGENTS.md` (≤ 150 lines)
- Modify: `docs/rules/04_workflow_and_release.md` (≤ 120 lines)
- Track: `docs/superpowers/specs/2026-12-16-prompt-intake-and-milestone-governance-design.md` and `docs/superpowers/plans/2026-12-16-prompt-intake-and-milestone-governance.md`

**Interfaces:**
- Consumes: `docs/ROADMAP.md`, `docs/STATE.md`, `docs/templates/TASK_CARD_TEMPLATE.md`, `.agents/skills/prompt-intake/SKILL.md` (Task 1).
- Produces:
  - Updated `AGENTS.md` line 1:
    ```html
    <!-- governance-meta: project_phase=Phase 2A; active_milestone=M1; contract_version=2.0.0; data_version=2.0.0; save_version=2; godot_version=4.7.2 -->
    ```
  - Updated `docs/rules/04_workflow_and_release.md` (≤ 120 lines) covering Step 0, Git branch/atomic commits, subagent routing, dual-layer DoD, and `STATE.md` closeout sync.

- [ ] **Step 1: Update `AGENTS.md` (≤ 150 lines)**

1. Add `active_milestone=M1` to `governance-meta` on line 1.
2. Add a concise **“第 0 步：提示词重构与进度续接（开工前必做）”** section right after Section 1: read `docs/STATE.md` & `docs/ROADMAP.md`, activate `.agents/skills/prompt-intake/SKILL.md` (or follow `docs/templates/TASK_CARD_TEMPLATE.md`), and output the 6-section Task Card before coding any non-trivial request (noting the ≤20-line single-file fast-path).
3. Add `docs/ROADMAP.md` & `docs/STATE.md` to Antigravity ownership and the routing table, and add milestone sync (`AGENTS.md` `active_milestone` == `docs/STATE.md` `current_milestone`) to the red lines.

- [ ] **Step 2: Rewrite `docs/rules/04_workflow_and_release.md` (≤ 120 lines)**

Structure cleanly into 6 concise sections:
1. **第 0 步：提示词优化与 6 栏任务卡重构**（引用 `.agents/skills/prompt-intake/SKILL.md` 与 `docs/templates/TASK_CARD_TEMPLATE.md`，写清 ≤20 行单文件纯微调豁免条件，以及如何衔接 Superpowers `brainstorming` → `writing-plans` / `systematic-debugging`）。
2. **Git 分支隔离与原子提交铁律**（非微调任务严禁直改 `main`，必须通过 `using-git-worktrees` 或 `feat/<topic>`、`fix/<topic>`、`refactor/<topic>` 分支隔离；每完成一个独立可测子任务立即原子提交，保证随时可单点回滚；合并回 `main` 须经完整回归与制作人确认）。
3. **子会话（Subagent）上下文隔离路由矩阵**（明确 3 类必开干净子会话场景：① 广域读代码/查资料派只读 `research` 子会话；② 2+ 无共享文件的独立子任务可并行派子会话；③ 多步计划收尾必须派全新上下文评审子会话做全分支总审，严禁作者自审代替独立总审）。
4. **双层验收标准（DoD）与完成前验证**（写码前在任务卡锁定 A. 可证伪自动化命令 + B. 制作人实机试玩勾选条；收尾严格执行 `verification-before-completion` 实跑 `check_project.py`）。
5. **里程碑账本与防漂移同步**（完成里程碑子项或切换里程碑时必须更新 `docs/STATE.md`，切换里程碑同步更新 `AGENTS.md` `active_milestone` 与 `docs/ROADMAP.md` 状态）。
6. **双 AI 交接与三端发布 SOP**（保留原有 Antigravity ↔ Codex 4 要素交接与 Web H5 / `publish_gh_pages.ps1` 发布清单）。

- [ ] **Step 3: Verify line limits and existing quick guard**

Confirm `AGENTS.md` ≤ 150 lines, `docs/rules/04_workflow_and_release.md` ≤ 120 lines, `active_milestone=M1` present in `AGENTS.md`, and `python tools/check_project.py --quick` exits `0`.

- [ ] **Step 4: Commit Task 2**

```powershell
git add AGENTS.md docs/rules/04_workflow_and_release.md docs/superpowers/specs/2026-12-16-prompt-intake-and-milestone-governance-design.md docs/superpowers/plans/2026-12-16-prompt-intake-and-milestone-governance.md
git commit -m "docs(governance): add Step 0 prompt intake, milestone sync, Git, subagent, and DoD rules"
```

---

### Task 3: Enforce Milestone, State & Workspace-Skill Guards in `tools/check_project.py` (TDD)

**Files:**
- Modify: `tools/test_check_project.py`
- Modify: `tools/check_project.py`

**Interfaces:**
- Consumes: `AGENTS.md` `active_milestone`, `docs/STATE.md` `state-meta`, `docs/ROADMAP.md` `## M<N>` headings, `docs/templates/TASK_CARD_TEMPLATE.md`, `.agents/skills/prompt-intake/SKILL.md` (Tasks 1–2).
- Produces (added/updated in `tools/check_project.py`):
  - `REQUIRED_META_KEYS` updated to include `"active_milestone"`.
  - `parse_state_meta(state_path: Path) -> dict[str, str]` (parses `<!--\s*state-meta:\s*(.*?)\s*-->`).
  - `parse_roadmap_milestones(roadmap_path: Path) -> set[str]` (extracts milestone IDs matching `^##\s+(M\d+)\b` line-by-line).
  - `check_docs_and_versions(root: Path) -> list[str]` extended to validate `docs/ROADMAP.md`, `docs/STATE.md`, `docs/templates/TASK_CARD_TEMPLATE.md`, `.agents/skills/prompt-intake/SKILL.md` frontmatter (`name: prompt-intake` & non-empty `description`), and `active_milestone == current_milestone in roadmap_milestones`.
  - `EXCLUDED_DIRS` includes `".agents"` so `.agents/` is never mis-scanned as game code/assets while still explicitly checked in `check_docs_and_versions`.

- [ ] **Step 1: Update fixture and write failing unit tests in `tools/test_check_project.py` (TDD RED)**

1. Update `make_valid_repo(tmp)` in `tools/test_check_project.py` to include `active_milestone=M1` in `AGENTS.md`, `docs/ROADMAP.md` (`## M0`, `## M1`), `docs/STATE.md` (`<!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->`), `docs/templates/TASK_CARD_TEMPLATE.md`, and `.agents/skills/prompt-intake/SKILL.md` (valid frontmatter).
2. Add two new test methods covering Review Focus #1–#5:

```python
    def test_milestone_guard_catches_agents_vs_state_mismatch_and_unknown_roadmap_id(self) -> None:
        # 1) AGENTS.md active_milestone=M1 vs STATE.md current_milestone=M2 -> error naming M1 and M2
        # 2) Both set to M9 while ROADMAP.md only has M0, M1 -> error naming M9 and docs/ROADMAP.md

    def test_state_and_skill_guard_catches_missing_meta_and_invalid_skill_frontmatter(self) -> None:
        # 1) docs/STATE.md without <!-- state-meta: ... --> -> error mentioning state-meta
        # 2) Missing docs/templates/TASK_CARD_TEMPLATE.md -> error naming TASK_CARD_TEMPLATE.md
        # 3) .agents/skills/prompt-intake/SKILL.md missing frontmatter or wrong name -> error naming SKILL.md
```

- [ ] **Step 2: Run unit tests to verify the new tests fail (RED)**

Run: `python -m unittest discover -s tools -p "test_*.py" -v`
Expected: FAIL on the 2 new tests because `check_project.py` does not yet validate `active_milestone`, `STATE.md`, `ROADMAP.md`, `TASK_CARD_TEMPLATE.md`, or `.agents/skills/prompt-intake/SKILL.md`.

- [ ] **Step 3: Implement the new guards in `tools/check_project.py` (GREEN)**

- Add `".agents"` to `EXCLUDED_DIRS`.
- Add `"active_milestone"` to `REQUIRED_META_KEYS`.
- Implement `parse_state_meta(state_path: Path) -> dict[str, str]` and `parse_roadmap_milestones(roadmap_path: Path) -> set[str]`.
- Implement `_check_skill_frontmatter(skill_path: Path, expected_name: str) -> list[str]` parsing leading `---\n...\n---` block for `name:` and non-empty `description:`.
- Extend `check_docs_and_versions(root)` to verify `docs/ROADMAP.md`, `docs/STATE.md` (`current_milestone`, `last_updated`), `docs/templates/TASK_CARD_TEMPLATE.md`, `.agents/skills/prompt-intake/SKILL.md`, `AGENTS.md` `active_milestone == STATE.md current_milestone`, and membership in `parse_roadmap_milestones(root / "docs" / "ROADMAP.md")`.

- [ ] **Step 4: Run all Python unit tests to verify GREEN**

Run: `python -m unittest discover -s tools -p "test_*.py" -v`
Expected: All 17 unit tests PASS (0 failures, 0 errors).

- [ ] **Step 5: Run full repository verification (`--quick` and full Godot 4.7.2 mode)**

Run:
1. `python tools/check_project.py --quick`
2. `python tools/check_project.py`

Expected: Both exit `0`; all 6 governance guards pass (including the new milestone/state/skill checks) and all 57 Godot headless unit tests pass.

- [ ] **Step 6: Commit Task 3 (live-verifying `pre-commit`)**

```powershell
git add tools/check_project.py tools/test_check_project.py
git commit -m "feat(governance): enforce milestone, state ledger, and prompt-intake skill guards"
```

Confirm `pre-commit` executes automatically and passes, `git status` is clean, and zero runtime directories (`sim/`, `tests/`, `tools/balance/`, `contracts/`, `data/`, `scenes/`, `ui/`, `platform/`, `assets/`) were touched.
