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

## M1: 无头 UI 冒烟安全网与表现层大脚本分步瘦身（当前里程碑 🎯）

- **状态**：当前推进中（对应 `AGENTS.md` `active_milestone=M1`）
- **核心目标**：在**零玩法/零视觉回归**的前提下，消除 `scenes/Main.gd`（1,536 行）与 `ui/CombatStage.gd`（1,125 行）的单文件膨胀风险，杜绝后期“改一处崩三处”。
- **分步交付物**（严格遵循“先测后拆、每次仅拆 1 块、拆完立刻下调水位线”）：
  1. **M1-1 无头 UI 冒烟安全网**：在 Antigravity 独占区 `tools/` 新增无头场景/UI 冒烟脚本（加载 `Main.tscn`，验证标题过渡、主页/工坊/档案/设置切换、开局布阵、进入战斗、弹窗开关全程零引擎报错与零空引用），接入 `check_project.py` 可选/完整回归。
  2. **M1-2 拆分 `Main.gd` 新手教学控制器**：抽出 `ui/TutorialController.gd`（≤ 450 行），下调 `Main.gd` 水位线。
  3. **M1-3 拆分 `Main.gd` 战斗三大弹窗与暂存标本栏**：依次抽出 `ui/BattleOverlays.gd` 与 `ui/BenchTrayPanel.gd`（各 ≤ 450 行），每次拆分独立提交并下调水位线。
  4. **M1-4 拆分 `Main.gd` 主页协调器并清理历史残留**：抽出 `ui/HubCoordinator.gd`，同步移除 `Main.gd:430-433` 隐藏死代码 `_hub_agent_tex`，经制作人确认后清理或归档 `agent_01_neutral.png` 并同步更新 `assets/ASSET_MANIFEST.json`。
  5. **M1-5 拆分 `CombatStage.gd` 粒子特效与场景渲染**：依次抽出 `ui/CombatVfxSystem.gd` 与 `ui/CombatStageRenderer.gd`，将 `Main.gd` 与 `CombatStage.gd` 均压回安全可维护体量。
- **出关 DoD**：
  - 自动验收：`python tools/check_project.py` + 无头 UI 冒烟全绿；所有新拆出 `.gd` ≤ 450 行且成对提交 `.uid`；`Main.gd` 与 `CombatStage.gd` 水位线大幅下调锁定。
  - 制作人实机验收：Windows / Web H5 双端实机走完“开场雪淹 → 首次 5 步教学 → 工坊升级 → 蓝图存取 → 战斗撤离/翻车结算”，手感与视觉零退化。

---

## M2: 战斗打击反馈与中后期长线体验精修（待启动 ⏳）

- **状态**：待 `M1` 收官后启动
- **核心交付物**：
  - 炮台开火、暴击、破甲、奇物精炼与城门受击的视听打击反馈与信息可读性打磨（严守 `klein-editorial-snow-v3` 美学与物理拟音红线）。
  - 第 5–10 波与 W11+ 无尽模式的构筑多样性、奇物风险收益张力调优（涉及 `sim/` 或 `contracts/` 时按双 AI 契约流程推进）。
- **出关 DoD**：`python tools/check_project.py --runs 3000`（9,000 局蒙特卡洛零异常种子、无退化刷分套路）+ 制作人实机 3 局完整战役体验签收。

---

## M3: 多端兼容加固与 TapTap 测试上架准备（待启动 ⏳）

- **状态**：待 `M2` 收官后启动
- **核心交付物**：
  - Windows 桌面包、单线程 Web H5（GitHub Pages）与 Android 触控/安全区/分辨率适配全量回归。
  - 商店物料、版本号封板、存档向后兼容回归与发版检查清单逐项核销。
- **出关 DoD**：三端导出包实机零崩溃、存档升级不丢档、制作人终审签发上架版本。
