# 《灵纹产线：深渊撤离》项目里程碑路线图（ROADMAP.md）

> 本文件锁定项目的阶段性里程碑与出关验收门槛（Exit DoD）。当前实时进度与跨会话恢复入口见 `docs/STATE.md`。

---

## M0: Phase 2A 核心闭环与阶段一 AI 规范底座（已完成 ✅）

- **状态**：已完成并合并主干（`e7affeb`）
- **核心交付物**：
  - Phase 2A / v2.0.0 玩法闭环：8×6 动态解封棋盘、16 种模块、8 种奇物、10 波战役 + W11+ 无尽深渊、双局外升级线（`500001` / `500002`）、3 槽位蓝图、`SaveV2` 兼容迁移。
  - 克莱因蓝 × 档案纸白 × 版画网点 × 极地风雪三段式视觉与 44.1kHz 物理建模拟音；Windows PC 与单线程 Web H5 双端可运行。
  - AI 编程规范框架底座（阶段一 & 1.5）：`AGENTS.md`/`CLAUDE.md`、`docs/rules/01..04_*.md`、6 个旧美术脚本物理隔离 + `assets/ASSET_MANIFEST.json` SHA-256 原画锁、`tools/check_project.py` 一键守卫与本地 `pre-commit` 钩子、第 0 步提示词重构闸门与里程碑账本。
- **出关 DoD**：`python tools/check_project.py` 全绿（6 项静态守卫 + Godot 4.7.2 无头导入 + 57 项单测）+ Python 守卫单测全绿。

---

## M1: 无头 UI 冒烟安全网与表现层大脚本分步瘦身（已完成 ✅）

- **状态**：已完成（`M1-1` 已并入 `main@19306b9`，`M1-2 ~ M1-5` 落地于 `feat/m1-decompose-m2-feel`）
- **核心成果**：
  1. **M1-1**：落地无头 UI 冒烟安全网 `tools/smoke_ui.gd` 并接入 `tools/check_project.py` 第 9 道门禁。
  2. **M1-2 ~ M1-4**：将 `scenes/Main.gd` 从 1,541 行瘦身至 **823 行**（水位线锁紧至 **850**），拆出 `ui/TutorialController.gd`、`ui/BattleOverlays.gd`、`ui/BenchTrayPanel.gd`、`ui/HubCoordinator.gd`、`ui/BattleInspector.gd`，彻底清除死代码 `_hub_agent_tex` 与 3 张历史遗留旧图。
  3. **M1-5**：将 `ui/CombatStage.gd` 从 1,125 行瘦身至 **506 行**（水位线锁紧至 **520**），拆出 `ui/CombatVfxSystem.gd` 与 `ui/CombatStageRenderer.gd`。

---

## M2: 战斗打击反馈与中后期长线体验精修（已合流）

- **状态**：合流于 `c76f6e5`，制作人长局体验待签收
- **核心交付物**：
  - **M2-1（已完成，同批落地于 `feat/m1-decompose-m2-feel`）**：炮台开火/暴击/击杀/Boss 击破/城门受击纯表现层分级顿帧（Visual Hitstop）、方向性阻尼微震屏、双环版画冲击波、受击击退与暴击印章弹字，以及 `ui/GridJuiceLayer.gd` 网格放置阻尼回弹、DAG 供能逐跳波纹与奇物精炼/碎裂反馈。
  - **M2-2（与 M3-B 联测）**：第 5–10 波与 W11+ 无尽模式的构筑多样性、奇物风险收益张力调优与 9,000 局蒙特卡洛（`--runs 3000`）压测验收（涉及 `sim/` 或 `contracts/` 时按双 AI 契约流程与 Codex 协同推进）。
- **出关 DoD**：`python tools/check_project.py --runs 3000`（9,000 局蒙特卡洛零异常种子、无退化刷分套路）+ 制作人实机 3 局完整战役体验签收。

---

## M3: 战斗版画、构筑与双模式输入（当前里程碑）

- **状态**　按制作人决议暂不上架，Windows 实机与单线程 Web H5 为本轮验收目标。
- **M3-A**　10 种敌人与棱镜炮、受击白闪与碎裂、分段 Boss 预警、差异弹道、动态供能导管，见 `905bc8f`。
- **M3-B**　四种流派、奖励与卡片的只读协同预测、撤离估值与保险风险、图鉴、三步教学，见 `63a786e`。保留配表、冻结契约和 SaveV2。
- **M3-C**　点选与拖放共用指针捕获，手指遮挡补偿、换位预览、横滑防误放、异形屏安全区。棋盘随解封从 3×3 至 8×6。
- **自动验收**　Python 单测、完整门禁与每种策略 3,000 局压测、1280×720 GPU 战斗与 Boss 帧、Pages 文件 SHA-256 核对。
- **实机终审**　检查首次引导和跳过、四流派接线、失守与撤离、异形屏拖放和横滑。Android 安装包与商店物料延后。
