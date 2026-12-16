---
name: prompt-intake
description: >-
  Use this workspace skill at the start of any feature, refactor, bugfix, UI/art
  update, balance tuning, or non-trivial prompt in the RuneLine Extraction
  repository to optimize and restructure raw user requests into a standardized
  6-section Task Card aligned with ROADMAP.md and STATE.md before planning or coding.
---

# Step 0: Prompt Optimization & Task Card Restructuring (`prompt-intake`)

When the producer gives a raw or conversational prompt in this repository, run this **Step 0 intake gate** before modifying files.

## Step 1: Load Project Context & Milestone Memory

Read these files first (do not guess project state from memory):
1. `AGENTS.md` — ownership boundaries, current v2.0.0 baseline, and `active_milestone`.
2. `docs/STATE.md` — `current_milestone`, recent completions, and next recommended entry point.
3. `docs/ROADMAP.md` — milestone scope and exit DoD.
4. Only the relevant domain rule(s) under `docs/rules/01..04_*.md` for the directories involved.

## Step 2: Check Fast-Path Exemption

A request qualifies for the **Trivial Tweak Fast-Path** ONLY if ALL of the following hold:
- Single file change of **≤ 20 lines**;
- Outside `sim/`, `tests/`, `tools/balance/`, `contracts/`, and the 4 SHA-256 protected bespoke art PNGs;
- No new files, no schema/version bumps, and no cross-module behavior change.

If exempt: state a one-line fast-path notice (`[Fast-Path 微调] 单文件 ≤20 行，不涉内核/契约/锁定原画，直接修改并跑 check_project.py 验收`), make the edit, and verify with `python tools/check_project.py`.

## Step 3: Optimize & Restructure into the 6-Section Task Card

For all non-trivial requests:
1. If a critical intent question is genuinely unresolved and would change what gets built, pair with `superpowers:brainstorming` to clarify first.
2. Restructure the raw prompt into a concrete **6-section Task Card** following `docs/templates/TASK_CARD_TEMPLATE.md`:
   - **1. 重构后目标与归属里程碑** (`M1`/`M2`/`M3`/hotfix)
   - **2. 改动范围与明确不做（Non-goals）**
   - **3. 双层验收标准（DoD）** (falsifiable automated commands + producer playtest checklist)
   - **4. Git 隔离与原子提交策略** (isolated branch/worktree; atomic rollback-safe commits; never commit multi-step work directly to `main`)
   - **5. 子会话（Subagent）隔离策略** (`research` subagent for broad recon, parallel/per-task subagents when independent, mandatory fresh reviewer subagent for multi-task branch review)
   - **6. 独占边界与锁定原画风险核对** (Codex ownership check, `ASSET_MANIFEST.json` SHA-256 check, `docs/STATE.md` closeout check)
3. Present the Task Card concisely for producer confirmation, then proceed into `superpowers:writing-plans` / `executing-plans` (or `subagent-driven-development`) with those 6 constraints locked.
