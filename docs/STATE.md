<!-- state-meta: current_milestone=M1; last_updated=2026-12-16 -->

# 《灵纹产线：深渊撤离》跨会话实时进度账本（STATE.md）

> 新会话开工必读：本文件记录项目当前所处里程碑、最近落地的改动与下一站在哪，防止跨天/跨工具对话失忆。每次完成里程碑子项或切换里程碑时必须更新本文件。

## 1. 当前所处位置

- **当前里程碑**：**`M1` — 无头 UI 冒烟安全网与表现层大脚本分步瘦身**（详见 `docs/ROADMAP.md`）
- **当前游戏基线**：Phase 2A / `contract_version = 2.0.0` / `data_version = 2.0.0` / `save_version = 2` / Godot 4.7.2
- **当前阻塞项**：无（`None`）

## 2. 最近已完成事项

- **2026-12-16（阶段 1.5 规范升级）**：补齐第 0 步“提示词优化 + 6 栏任务卡重构”闸门（`.agents/skills/prompt-intake/SKILL.md` + `docs/templates/TASK_CARD_TEMPLATE.md`）、建立 `docs/ROADMAP.md` 与 `docs/STATE.md` 里程碑记忆账本、固化 Git 分支/子会话隔离/双层 DoD 规则，并接入 `tools/check_project.py` 里程碑防漂移强检。
- **2026-12-15（阶段一规范底座 `e7affeb`）**：统一 `AGENTS.md`/`CLAUDE.md` 与 `docs/rules/01..04_*.md`，将 6 个历史淘汰美术脚本归档至 `tools/_legacy_archive/`，建立 `assets/ASSET_MANIFEST.json` 锁定 4 张精修原画 SHA-256，上线 `tools/check_project.py` 与本地 `.git/hooks/pre-commit`。

## 3. 下一步推荐开工入口（Next Up）

1. **优先子项 `M1-1`**：在独立分支编写最小无头 UI 冒烟检查脚本（放在 Antigravity 独占区 `tools/` 下，验证 `Main.tscn` 实例化与核心界面状态切换零报错），为后续拆分 `Main.gd`（1,536 行）与 `CombatStage.gd`（1,125 行）提供自动化回归保护网。
2. **`M1-1` 通过后再进 `M1-2`**：按 `docs/rules/02_ui_and_architecture.md` 拆分地图先拆出风险最低的 `ui/TutorialController.gd`，并同步下调 `tools/check_project.py` 中 `scenes/Main.gd` 的行数水位线。

## 4. 长期有效关键决议

- **先测后拆**：没有无头 UI 冒烟脚本兜底前，不对 `Main.gd` 和 `CombatStage.gd` 做大块搬迁。
- **严守目录独占区**：`sim/`、`tests/`、`tools/balance/` 归 Codex；表现层/配表/资产/工具归 Antigravity；`contracts/` 双 AI 共审。
- **严禁混用旧美术**：所有视觉改动只准延续 `klein-editorial-snow-v3`，严禁触碰 `tools/_legacy_archive/` 内的淘汰脚本。
