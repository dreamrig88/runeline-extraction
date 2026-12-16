<!-- state-meta: current_milestone=M2; last_updated=2026-12-16 -->

# 《灵纹产线：深渊撤离》跨会话实时进度账本（STATE.md）

> 新会话开工必读：本文件记录项目当前所处里程碑、最近落地的改动与下一站在哪，防止跨天/跨工具对话失忆。每次完成里程碑子项或切换里程碑时必须更新本文件。

## 1. 当前所处位置

- **当前里程碑**：**`M2` — 战斗打击反馈与中后期长线体验精修**（`M1` 已收官，详见 `docs/ROADMAP.md`）
- **当前游戏基线**：Phase 2A / `contract_version = 2.0.0` / `data_version = 2.0.0` / `save_version = 2` / Godot 4.7.2
- **当前阻塞项**：无（`None`）

## 2. 最近已完成事项

- **2026-12-16（第二波：`M1-2 ~ M1-5` 收官 + `M2-1` 战斗打击感与网格操作手感，分支 `feat/m1-decompose-m2-feel`）**：
  1. **`M1-2 ~ M1-4`**：从 `scenes/Main.gd`（原 1,541 行）依次拆出 `ui/TutorialController.gd`（141 行）、`ui/BattleOverlays.gd`（223 行）、`ui/BenchTrayPanel.gd`（220 行）、`ui/HubCoordinator.gd`（169 行）、`ui/BattleInspector.gd`（145 行），将 `Main.gd` 压降至 **826 行**（水位线锁紧至 **850**），同步清理死代码 `_hub_agent_tex` 与 3 张旧时代历史遗留图（`agent_01_neutral.png` / `cover_monolith.png` / `cover_workshop.png`）。
  2. **`M1-5`**：从 `ui/CombatStage.gd`（原 1,125 行）拆出 `ui/CombatVfxSystem.gd`（≤ 400 行）与 `ui/CombatStageRenderer.gd`（298 行），将 `CombatStage.gd` 压降至 **510 行**（水位线锁紧至 **520**），正式收官 `M1`。
  3. **`M2-1`**：在纯表现层落地优先级分级顿帧（Visual Hitstop，零侵入 `sim/` 确定性步进）、子步长无条件稳定方向性阻尼微震屏、双环版画冲击波与刻度、受击击退回弹、防重叠阶梯弹字与暴击印章；新增 `ui/GridJuiceLayer.gd`（≤ 270 行）为阵眼网格提供放置/换位弹簧回弹、DAG 供能逐跳波纹传导、磁吸呼吸角标、非法格微震与奇物精炼/碎裂脉冲反馈。
- **2026-12-16（第一波：`M1-1` + ComfyUI 质感与转场升级，已并入 `main@19306b9` 并同步更新 GitHub Pages）**：落地 `tools/smoke_ui.gd` 第 9 道门禁、`tools/gen_comfy_textures.py` 本地 ComfyUI 无缝风雪与 4 层 2.5D 主页管线、`ui/HomeParallaxStage.gd`、`ui/TransitionDirector.gd`（`AnimationPlayer` + `BackBufferCopy` + 19-tap 三环毛玻璃 + 二十面体多边形 Match-Cut 传送门）。
- **2026-12-16（阶段 1.5 规范升级）**：补齐第 0 步提示词重构闸门、建立 `ROADMAP.md`/`STATE.md` 与里程碑防漂移强检。

## 3. 下一步推荐开工入口（Next Up）

1. **优先子项 `M2-2`**：跑通 9,000 局蒙特卡洛压测（`python tools/check_project.py --runs 3000`），与 Codex 协作审视 W5–W10 及 W11+ 无尽模式的构筑多样性与奇物风险收益曲线，完成 `M2` 验收。
2. **`M2` 收官后进 `M3`**：Windows / Web H5 / Android 三端发布包与 TapTap 测试上架物料准备。

## 4. 长期有效关键决议

- **先测后拆、水位线只减不增**：`Main.gd ≤ 850`、`CombatStage.gd ≤ 520`、`RuneGridBoard.gd ≤ 550`，所有新建 `.gd ≤ 450`。
- **严守目录独占区**：`sim/`、`tests/`、`tools/balance/` 归 Codex；表现层/配表/资产/工具归 Antigravity；`contracts/` 双 AI 共审。
- **严禁混用旧美术**：所有视觉改动只准延续 `klein-editorial-snow-v3`，严禁触碰 `tools/_legacy_archive/` 内的淘汰脚本。
