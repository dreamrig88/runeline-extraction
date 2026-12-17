<!-- state-meta: current_milestone=M1; last_updated=2026-12-17 -->

# 《灵纹产线：深渊撤离》跨会话实时进度账本（STATE.md）

> 新会话开工必读：本文件记录项目当前所处里程碑、最近落地的改动与下一站在哪，防止跨天/跨工具对话失忆。每次完成里程碑子项或切换里程碑时必须更新本文件。

## 1. 当前所处位置

- **当前里程碑**：**`M1` — 无头 UI 冒烟安全网与表现层大脚本分步瘦身**（详见 `docs/ROADMAP.md`）
- **当前游戏基线**：Phase 2A / `contract_version = 2.0.0` / `data_version = 2.0.0` / `save_version = 2` / Godot 4.7.2
- **当前阻塞项**：无（`None`）

## 2. 最近已完成事项

- **2026-12-17（M1 期间音频更新）**：雪原封面、主页、战斗各用独立循环 MP3，支持风雪切入、返回封面、战斗结算及静音恢复。19 条音效继续由 `tools/gen_audio.py` 维护，母带处理参数见 `docs/rules/03_art_and_audio_bible.md`。下一步仍为 `M1-2`。
- **2026-12-16（`M1-1` + 第一波 ComfyUI 质感与转场升级，分支 `feat/m1-1-comfy-transitions`）**：
  1. 落地无头 UI 冒烟安全网 `tools/smoke_ui.gd` 并接入 `tools/check_project.py` 第 9 道门禁（验证 `Main.tscn`、Title 节拍、4 层 2.5D 视差、主页弹窗、传送门预览、开局/战斗/奖励/结算全链路零报错）。
  2. 接入本地 ComfyUI 现行管线 `tools/gen_comfy_textures.py`（通过环境变量 `COMFY_URL` 调用 `NoobAI-XL + GameArtTile + FolioPlate/FolioImpose/FolioPrint #0E2EFF + BiRefNet`），生成 2 张 512×512 四方无缝风雪/网点消融贴图与 4 层 2.5D 主页透明视差层，全部登记至 `assets/ASSET_MANIFEST.json`（4 张锁定原画 SHA-256 零触碰）。
  3. 落地 `ui/HomeParallaxStage.gd`（浮点亚像素 4 层 2.5D 深度展开、空闲呼吸与鼠标微视差）并关闭 `2d/snap/snap_2d_transforms_to_pixel` 消除慢速缓出 1px 阶梯抖动；升级 `assets/shaders/snow_submersion.gdshader` 接入 ComfyUI 无缝风雪流场与 Risograph 网点暗亮对比边缘。
  4. 落地 `ui/TransitionDirector.gd`（`AnimationPlayer` 音画对齐时间轴 + `BackBufferCopy` 栈安全截取）+ `assets/shaders/ui_blur_backdrop.gdshader`（WebGL 2 轻量化 19-tap 三环高斯毛玻璃）+ `assets/shaders/portal_match_cut.gdshader`（二十面体多边形 Match-Cut 空间传送门与 0.36s 极速光晕失焦回主界面），并将 `HomePanel` 及奖励/结算/档案弹窗全部升级为 `0.22s` `TRANS_EXPO` 微转场。
- **2026-12-16（阶段 1.5 规范升级）**：补齐第 0 步“提示词优化 + 6 栏任务卡重构”闸门（`.agents/skills/prompt-intake/SKILL.md` + `docs/templates/TASK_CARD_TEMPLATE.md`）、建立 `docs/ROADMAP.md` 与 `docs/STATE.md` 里程碑记忆账本、固化 Git 分支/子会话隔离/双层 DoD 规则，并接入 `tools/check_project.py` 里程碑防漂移强检。
- **2026-12-15（阶段一规范底座 `e7affeb`）**：统一 `AGENTS.md`/`CLAUDE.md` 与 `docs/rules/01..04_*.md`，将 6 个历史淘汰美术脚本归档至 `tools/_legacy_archive/`，建立 `assets/ASSET_MANIFEST.json` 锁定 4 张精修原画 SHA-256，上线 `tools/check_project.py` 与本地 `.git/hooks/pre-commit`。

## 3. 下一步推荐开工入口（Next Up）

1. **优先子项 `M1-2`（第二波开工入口）**：`M1-1` 已完成并接入自动化门禁。严格按 `docs/ROADMAP.md` 与 `docs/rules/02_ui_and_architecture.md` 拆分地图先拆出风险最低的 `ui/TutorialController.gd`，并同步下调 `tools/check_project.py` 中 `scenes/Main.gd` 的行数水位线，随后依次推进 `M1-3`（`ui/BattleOverlays.gd`、`ui/BenchTrayPanel.gd`）、`M1-4`（`ui/HubCoordinator.gd` + 清理 `_hub_agent_tex`）、`M1-5`（`ui/CombatVfxSystem.gd`、`ui/CombatStageRenderer.gd`）。
2. **`M1` 拆完后进 `M2` 战斗打击感与操作手感升级**：与 Codex 协作扩展 `sim/` 只读语义事件字段，落地顿帧（Hitstop）、方向性微震屏、受击/炮台冲击波与网格拖放吸附微弹+供能波纹。

## 4. 长期有效关键决议

- **先测后拆**：没有无头 UI 冒烟脚本兜底前，不对 `Main.gd` 和 `CombatStage.gd` 做大块搬迁。
- **严守目录独占区**：`sim/`、`tests/`、`tools/balance/` 归 Codex；表现层/配表/资产/工具归 Antigravity；`contracts/` 双 AI 共审。
- **严禁混用旧美术**：所有视觉改动只准延续 `klein-editorial-snow-v3`，严禁触碰 `tools/_legacy_archive/` 内的淘汰脚本。
