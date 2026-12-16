# 《灵纹产线：深渊撤离》阶段 1.5 规范升级设计书（提示词重构 + 里程碑 + Git/子会话/验收标准）

- **日期**：2026-12-16
- **目标仓库**：`E:\Godot\runeline-extraction`
- **前置基线**：阶段一规范底座已合并 `main`（`e7affeb`）
- **状态**：已由制作人审阅批准（2026-12-16）

## 1. 意图与背景
阶段一已完成底层工程防线（`AGENTS.md`/`CLAUDE.md`、4 份领域细则、旧美术脚本隔离与 SHA-256 原画锁、`check_project.py` 与本地 `pre-commit`），但在任务入口与跨会话长期记忆层仍存在 5 个缺口：缺少“口语提示词 → 结构化任务卡”的前置重构闸门、缺少项目级里程碑与跨会话进度账本、Git 分支与原子提交未写成硬规则、子会话隔离触发条件未固化、写代码前缺少业务与实机双层验收标准（DoD）。

## 2. 方案对比与选型
- **放弃方案**：引入外部重型任务管理 CLI/MCP（如需要额外 Node 环境或外部配置服务的套件），会增加环境脆弱性与工具绑定。
- **选定方案**：吸收 **GSD (`get-shit-done`) + GitHub Spec Kit** 核心机制，采用**仓库内建轻量里程碑账本（`ROADMAP.md` + `STATE.md`）+ 原生工作区技能（`.agents/skills/prompt-intake/SKILL.md`）+ 标准 6 栏任务卡模板 + `check_project.py` 里程碑防漂移强检**，保持零第三方依赖与跨工具通用。

## 3. 目标、非目标与反目标
- **目标**：
  1. 新建 `docs/ROADMAP.md`（定义 `M0`–`M3` 四大里程碑及交付门槛）与 `docs/STATE.md`（带 `state-meta` 元数据的跨会话进度账本）。
  2. 新建 `.agents/skills/prompt-intake/SKILL.md` 与 `docs/templates/TASK_CARD_TEMPLATE.md`，将非微调提示词强制重构为 **6 栏任务卡**（重构目标与里程碑 / 范围与不做项 / 自动命令+实机试玩双层 DoD / Git 分支与原子提交策略 / 子会话隔离策略 / 独占区与原画风险）。
  3. 更新 `AGENTS.md`（≤150 行，元数据新增 `active_milestone=M1`）与 `docs/rules/04_workflow_and_release.md`（≤120 行，写死第 0 步入口、Git 分支纪律、子会话触发矩阵、双层 DoD 与收尾更新 `STATE.md`）。
  4. 扩展 `tools/check_project.py` 与单元测试，强检新文档/技能完整性以及 `AGENTS.md` ↔ `STATE.md` ↔ `ROADMAP.md` 里程碑编号一致性。
- **非目标**：不触碰任何运行时游戏代码、配表、契约或美术资产（`sim/`、`tests/`、`tools/balance/`、`contracts/`、`data/`、`scenes/`、`ui/`、`platform/`、`assets/` 零改动）。
- **反目标**：严禁把流程搞成繁琐官僚长文（单点 ≤20 行纯微调保留快速通道；`AGENTS.md` ≤150 行，`04_workflow_and_release.md` ≤120 行）。
