<!-- state-meta: current_milestone=M13; last_updated=2026-12-30 -->

# 《灵纹产线：深渊撤离》跨会话实时进度账本（STATE.md）

> 新会话开工必读：本文件记录项目当前所处里程碑、最近落地的改动与下一站在哪，防止跨天/跨工具对话失忆。每次完成里程碑子项或切换里程碑时必须更新本文件。

### 2026-12-30 · 潮门开场独立试玩

- 制作人指定 Blender、AE 和 Godot Shader。当前分支 `feat/m19-tide` 从 M18 的 `3d30b7e` 创建，独立验证标题、转场与首页，未合入主线。玩法、存档协议及锁定原画保持原样。
- Windows 样片在 `E:/AntigravityDownloads/Runeline_M19_Tide/play`。保留同目录 override.cfg 即使用独立存档。图像源、剪辑与验证记录见同级上层目录 `制作说明.md`。以制作人实机反馈决定是否合并，不直接发布此分支。


## 1. 当前所处位置

- **当前里程碑**：**`M13` — 深海工业蓝图 UI 统一、布局修复与体验打磨（Wave 2）**（分支 `feat/m12-m15-overhaul @ b1b0661`，正推进 Wave 3/4 解耦与发版收口，详见 `docs/ROADMAP.md`）
- **当前游戏基线**：Phase 2A / `contract_version = 2.5.0` / `data_version = 2.5.0` / `save_version = 3` / Godot 4.7.2
- **当前待跟踪项**：`tools/test_m9_loadout.py:49` 断言仍对应旧版预算规则，待与 Wave 1 `data/loadout.json`（`Lv.3 = 6`）同步；M14 `Main.gd` 暂停与事件驱动音效接入进行中。

## 2. 最近已完成事项

- **2026-12-28（M13 Wave 2「深海工业蓝图 UI 统一、布局修复与体验打磨」· 分支 `feat/m12-m15-overhaul @ b1b0661`）**：3 名 Worker 并行交付 27 个 UI/冒烟文件（`+1650/-605`，零触及 `sim/` 与 `Main.gd`）：
  - **视觉 Token 与指令轨（`w2-ui-tokens`）**：`ThemeFactory`/`TechChrome` 收敛至深海工业蓝图色系并移除死 `PrintBox`；`BattleDock` 接入 `dock_tray_panel.png` 9-slice 与拉丝钛金底板；`BenchTrayPanel` 接入 `bench_slot_empty.png` 与奇物暖金/裂痕绯红纸底；`DirectiveCardStyle` 接管槽位绘制使 `DirectiveRail` 降至 `416L`；紧凑横屏 `844×390` 预览改为 `352×84` 水平条（占高 `21.5%`）。
  - **HUD 布局与网格性能（`w2-hud-layout`）**：`BattleInspector` 增加 `失守净损 -X` 与绯红警告，双主按钮收敛为 2 行不溢出；`ResponsiveLayout` 修复 `844×390` 溢出（`bp_row min=242px`、`act_row=276px`、暂存区释放 `532px`）；`RuneGridChrome` 缓存点阵底纹并统一 `short_name`；`RuneGridBoard` 门控空闲重绘；`GridJuiceLayer`（`448L`）完善 `reset()` 与 O(1) 连线查找。
  - **弹窗与交互修复（`w2-ux-modals`）**：`TutorialOverlay` 第 3 步改为非阻塞角落提示条与原子 `ui_prefs.json` 写入；`BattleOverlays` 修正 `炼金坩埚` 并新增策令/战备 2 页手册；`RunDiagnosis` 补齐 Top3 伤害/失守威胁/灵髓账目；`ArchivePanel` 隐藏开发字串、新增奇物图鉴与 `RLBP1` 蓝图导入导出；`HubCoordinator` 扩展三轨音量/帧率上限/字号/色盲/存档导出导入；`CardDraftOverlay`/`ArsenalRequisitionOverlay` 序列化翻牌与动态飞入终点；`LoadoutArmory` 对齐 `12%/70%/Lv.3=6`、`轻装潜入` 文案与紫/金二次确认变卖。

- **2026-12-28（M12 Wave 1「底座重构、音频母带、存档强化与 3D/VFX 资产补强」· 分支 `feat/m12-m15-overhaul @ caa3afa`）**：
  - BGM 三轨由 MP3 转码 OGG 缩减体积，补齐 8 条新音效并升级 `default_bus_layout.tres` / `AudioManager.gd`（三总线音量与 ducking）；新增 `sim/blueprint_codec.gd`（`RLBP1`）、`sim/boss_phases.gd` 与 `PlatformAdapter.gd` 原子存档/导出导入/校验状态；产出 `board_c` 新托盘/空槽与 `fortress_c` 新阴影/锚点 4 张 Blender 5.3 资产、优化 `ae_laser_impact_sheet.png` 与 `combat_flash`/`portal_match_cut` 着色器；升级 `data/loadout.json`（`12%/70%/Lv.3=6`）、`export_presets.cfg`、`platform/web_shell.html` 与 `icon.svg`。

- **2026-12-27（M9「深渊军械库 · 局前战备配给」全链路交付与终审通过 · 4 人 Swarm · 分支 `feat/m9-predive-loadout @ ccf17db`）**　按制作人拍板 `AAA` 方案（撤离带回/失守爆装、预算点数 `3→4→5`、进度门控 `3白/2紫/1金` 武装+策令混合货架、复用 M7/M8 全部 3D/AE/着色器零冗余资产）；**已推 `origin/feat/m9-predive-loadout` 并刷新 `origin/gh-pages @ 47407b7`（`index.pck?v=40173524`）**，`main`（`2336206`，M5/`v2.2.0` 含 `feat/m5-fortress-rig`）暂未合并：
  - **纯确定性军械库内核（`m9-sim`，零浮点）**：新增 `sim/loadout_armory.gd`（442/450）与 `tests/test_loadout.gd`（420/450，9 组单测），`sim_world.gd` 维持 `936/950`；落实 6 项 `HUB` 命令、7 类事件（含 `EVT_LOADOUT_SETTLED`）、10 项 `LOADOUT_*` 拒发码、正交 `loadout_uid`/`loadout_insured` 徽章（不侵占 2 格奇物保险槽）、携卡直开 W1、维修费 `15%` 封顶不倒贴、失守未保遗失 & 投保 `+20%` 赔 `50%`、`CONFIRM_SUMMARY` 落库与刷新货架、`SaveV3` `|M9:` 严格隔离并逐位兼容 `2.0.0–2.4.0`。
  - **鹰角重工局前军械库 UI（`m9-ui`，`.pck` 仅增 `83 KB`）**：新增 `ui/LoadoutArmoryOverlay.gd`（368）、`ui/LoadoutArmoryChrome.gd`（265）、`ui/LoadoutItemTile.gd`（385）与 `tools/smoke_loadout.gd`（258），整合主页 `军械库` 入口、开潜战备简报（含一键 `跑刀直下`）、AE 双开激光舱门、封签锁框、已售斜纹、仓存投保/出售/装备、`PREP` 与 `DirectiveRail` `战备`/`保` 徽章及 `RUN_SUMMARY` `战备结算` 明细条。
  - **终审与修复（0 阻断 0 遗留）**：修复首轮 QA 发现的 1 项阻断与 4 项细节（`BenchTrayPanel` 行内 `LoadoutBadge` 消除 5 字名遮挡、`ArrivalSeal` 显式拆分 `护航 − 维修` / `险赔` 账目、空仓暗色禁用按钮、窄卡 `…` 截断、`short_land` 预算点防撞）；通过 **27/27** Python 单测、**9/9** `check_project.py`（**114/114** Godot 单测 + `SMOKE_LOADOUT` 等全部 8 项冒烟零警告）、**1,500 局** `--runs 300` 对照压测（`anomaly_seeds=[]`、全部优势不变量 `3/3`）、4 张锁定原画 SHA-256 校验与 RTX 5060 `gl_compatibility` PC/竖屏/横屏实机复核，导出本地预览 `build/m9-preview/`（`40.17 MB` `.pck`）。

- **2026-12-27（M9-1「深渊军械库 · 局前战备配给」SSOT 配表、契约与治守底座冻结 · 分支 `feat/m9-predive-loadout`）**　按制作人拍板 `AAA` 方案（真撤离风险结算 + 阵眼联动 `3/4/5` 预算点 + 模块/策令进度门控 `3白/2紫/1金` 轮换货架），由 `m9-design` 完成 M9 契约冻结（零触及 `sim/`/`tests/`/`ui/`/`scenes/`/`assets/`）：
  - **战备配表（v2.5.0）**：新增 `data/loadout.json`（`loadout_rules id=600003` + 31 项 `800101..800215` 全覆盖 16 模块与 15 策令、稀有度与 M8 `WeaponOfferCard` / `cards.json` 严格对齐、零冗余属性、100% 整数定价：白模块 `80–140`/白卡 `70–110`、紫模块 `480–800`/紫卡 `380–600`、金模块 `2200–3800`/金卡 `1800–2400`，维护费 `15%`、投保费 `20%`、失守赔付 `50%`、回购 `50%`、`reroll=60`、`stash_max=16`）；其余 7 张数据表同步升至 `data_version = "2.5.0"`。
  - **冻结契约与强检**：升级 `contracts/commands.schema.json`（新增 6 项 `HUB` 级 `CMD_LOADOUT_*` 命令）、`contracts/events.schema.json`（新增 `EVT_LOADOUT_*` 7 事件、10 项 `LOADOUT_*` 拒发码、`snapshot.armory` 与 `EVT_RUN_ENDED.loadout_settlement`）、`contracts/save_v1.schema.json`（`save_version=3`，顶层可选 `armory` + 64-bit 十进制串 `armory_rng_state` + `active_run.initial_loadout`，`example.checksum=fnv1a64:1a56d42e83947bf2`，严格兼容 `2.0.0–2.4.0`）与 `contracts/README.md`（冻结 `|M9:` 哈希尾段与 W1 携卡解锁/战备保险正交不变量）；扩展 `tools/validate_data.py` 并新增 `tools/test_m9_loadout.py`，同步更新 `AGENTS.md`、`docs/ROADMAP.md` 与本账本。

- **2026-12-27（M8「战后武装征调 · Arsenal Requisition」3D 武装/奇物 + AE 开仓动效 + 军械征调 UI 集成与终审通过 · 5 人 Swarm · 分支 `feat/m8-arsenal-requisition`）**　纯表现层升级（零侵入 `sim/`、`data/`、`contracts/`、`SaveV3` 及 4 张锁定原画），未推 `gh-pages`、未合并 `main`：
  - **Blender 5.3.0 3D 资产（`m8-blender-mods` & `m8-blender-relics`）**：烘焙 `assets/modules/module_back.png` 与 16 枚 3D 武装模块 PNG（`mod_200001..200206.png`，1.40 MB）及 8 枚 3D 奇物 PNG（`assets/relics/relic_300001..300008.png`，351.2 KB），全部 `edge_a=0`。
  - **AE 2024 16bpc 开仓/奇物特效（`m8-ae-reward`，1.72 MB）**：烘焙 `assets/vfx/reward/ae_reward_armory_cutin`（18f 双开激光闸门）与 `ae_reward_loot_drop`（16f 香槟金奇物铃光爆发），全帧 `crackle=0`。
  - **武装标本卡与战后征调界面（`m8-ui`）**：新增 `ui/WeaponOfferCard.gd`、`ui/ArsenalRequisitionOverlay.gd`、`ui/ArsenalRequisitionChrome.gd`，复用 M7 三阶牌框/印章/`card_foil_rarity.gdshader`/翻牌与施放爆裂序列，重构 `ui/BattleOverlays.gd` 替换旧白底奖励弹窗，接入 `RewardDiagram` 深暗模式、顶部 3D 奇物轨与浮窗提示、可跳过开仓→发牌→3D 翻牌演出、2.5D 倾斜悬停、Cubic Bézier 飞入暂存栏与未选 Voronoi 碎裂消融、PC/竖屏二上一下/横屏全适配；登记全部 29 项新资产至 `assets/ASSET_MANIFEST.json` 并扩充 `tools/smoke_ui.gd` `SMOKE_REWARD`。
  - **独立验收（`m8-qa` 二审 PASS · 0 阻断 0 遗留）**：修复首轮检出的 3 项阻断与 3 项细节（`RewardDiagram` 严格居中入框、`估值` 零截断与 `540×1168` 顶栏均衡、`_vfx_front.z_index=10` 奇物浮窗与激光置顶、领取爆裂增强）；通过 **23/23** Python 单测、**9/9** `check_project.py`（**105/105** Godot 单测 + `SMOKE_REWARD` 等全部 7 项冒烟零警告）、RTX 5060 `gl_compatibility` 四视口 10 帧终审，并导出本地预览 `build/m8-preview/`（`40.1 MB` `.pck`）。

- **2026-12-26（M7「策令征调 × 三阶稀有度 × 鹰角重工卡面美术升级」全链路交付与独立验收 · 6 人 Swarm · 分支 `feat/m7-directive-draft`）**　按制作人拍板（每波 2 次 3 选 1 征调存入 4 格手牌轨、白/紫/金三阶稀有度与大胆新机制、Blender 5.3.0 + AE 2024 军火库 × 鹰角重工美学），由 `m7-art-scout` / `m7-design` / `m7-blender` / `m7-ae-vfx` / `m7-sim` / `m7-ui` / `m7-qa` 协同完成并导出本地预览包 `build/m7-preview/`（未推 `gh-pages`、未合并 `main`、4 张锁定原画 SHA-256 零触碰）：
  - **参考与 CC0 军火库（`m7-art-scout`）**：整理 `E:\AntigravityDownloads\runeline-m7-assets\art_direction.md` 与 6 套 ambientCG CC0 1K PBR（`Metal059A/048A/009/051A`、`Foil002`、`Ice003`）+ 512px 派生图/棱镜 LUT。
  - **Blender 5.3.0 3D 卡面（`m7-blender`，1.82 MB）**：烘焙 22 张透明 RGBA 3D 资产至 `assets/cards/`（3 张倒角金属/紫晶/曜金卡框、`card_back.png` 鲸骨罗盘卡背、3 枚浮雕稀有度印章与 15 枚专属 3D 机械徽章），全部经 `read_file` 逐张核验零裁切。
  - **AE 2024 16bpc 特效序列帧（`m7-ae-vfx`，6.24 MB）**：烘焙 5 套 RGBA Sprite Sheet + JSON 至 `assets/vfx/cards/`（`ae_draft_cutin_sheet`、`ae_card_flip_purple`、`ae_card_flip_gold` 融合 `pexels_6766164` 蓝金光柱、`ae_card_cast_burst`、`ae_card_buff_aura` 无缝循环 `wrap_ratio=0.969`），全 96 帧零黑点尖峰。
  - **纯确定性征调内核（`m7-sim`，零浮点）**：新增 `sim/card_draft.gd` (189)、`card_fx.gd` (362)、`card_combat.gd` (187)、`card_legacy_m6.gd` (445)，`sim_world.gd` 降至 `932/950`；落实取消静默自动塞牌、`hand_max=4`、2 抽/波、`DRAFT_ACTIVE` 锁步、`0..300` 热谐振、3 抽曜金保底、双乘区 `UNIFIED_2250`/`APEX_3200` 及 15 张卡全部新机制（含 `ECHO_SPLIT`、`HEAT_CONVERT`、`PHANTOM_LINK`、`ON_KILL_PULSE`、`REFINE_BOOST`、`APEX_ORBITAL`、`ASTRAL_BUS`、`STASIS_SHATTER`、`ASH_PROTOCOL`），严守 `2.0.0–2.3.0` SaveV3 逐位兼容。
  - **鹰角重工 UI 与着色器（`m7-ui`）**：新增 `assets/shaders/card_foil_rarity.gdshader`（WebGL 2 自包含 2.5D 镭射扫光 + Voronoi 消融）、`ui/DirectiveCardView.gd` / `DirectiveCardStyle.gd`、`ui/CardDraftOverlay.gd` / `CardDraftChrome.gd`、`ui/CardVfxLayer.gd`、`ui/DirectiveRailHelper.gd`；完整接入 AE 切入/翻牌/落阵/光环、`ASTRAL_BUS` 金色汇流导管、`PHANTOM_BRIDGE` 紫晶跨接、`STASIS_SHATTER` 冰带引爆、Cubic Bézier 飞入 4 格底栏与 `0.15x <= 3.0s` 子弹时间；登记全部 32 项新资产与着色器至 `assets/ASSET_MANIFEST.json`；同步修复 QA 首轮发现的 2 项阻断与 4 项细节打磨（`余%d` 避让、横屏 `振/保` 缩写、竖屏 `540px` 二上一下布局、悬停反光下文字保护、待换牌摆正、震屏矩阵恢复）。
  - **独立验收（`m7-qa` PASS · 0 阻断 0 遗留）**：`unittest discover` **23/23 OK**；`tools/check_project.py` **9/9 PASS**（**105/105** Godot 单测 + `SMOKE_TOUCH` / `SMOKE_BUILDS` / `SMOKE_M5` / `SMOKE_DRAFT` / `SMOKE_CARDS` / `SMOKE_UI` 零警告）；`--runs 300`（1,500 局对照压测）**PASS**、`anomaly_seeds=[]`、全部优势不变量 `3/3`；RTX 5060 `gl_compatibility` PC `1280×720` / 竖屏 `390×844` & `540×1168` / 横屏 `844×390` 全状态实机终审通过。

- **2026-12-26（M7-1「策令征调 × 三阶稀有度」SSOT 配表、契约与治守底座冻结 · 分支 `feat/m7-directive-draft`）**　按制作人拍板（取消静默塞牌改每波 2 次三选一征调入 4 格跨波手牌轨 + 素印/紫曜/曜金三阶稀有度 + 单目标增幅与大胆终结机制），由 `m7-design` 完成 M7 规范冻结：
  - **配表与三阶卡池（v2.4.0）**：重写 `data/cards.json`（`card_rules` `600002`：`hand_max=4`、`draft_offers_count=3`、`draft_charges_per_wave=2`、波次概率带 W1–3 `620/300/80` / W4–6 `420/400/180` / W7+ `260/440/300` / 归航 `220/460/320`、二抽升阶、散热共鸣 `0..300`、3 抽曜金保底、`UNIFIED_2250` + `APEX_3200` 双乘区、零浮点）与 15 张三阶策令（6 白 `700001..700103` / 5 紫 `700201..700205` / 4 金 `700301..700304`，15 枚唯一 3D `emblem` 徽章，100% 覆盖 16/16 模块）；其余 6 张数据表同步升至 `data_version = "2.4.0"`。
  - **冻结契约与强检**：升级 `contracts/commands.schema.json`（新增 `CMD_DRAFT_OPEN`/`PICK`/`SKIP` 及扩展 `CMD_PLAY_CARD`）、`contracts/events.schema.json`（新增 `EVT_DRAFT_*`/`EVT_CARD_SHATTER`/`EVT_CARD_KILL_PULSE` 与 6 项 `DRAFT_*` 拒发码）、`contracts/save_v1.schema.json`（`save_version=3`，`example.checksum=fnv1a64:e09ba1a279eaa1d3`，严守 `2.2.0`/`2.3.0` 兼容）与 `contracts/README.md`（冻结 `|M7:` 状态哈希尾段与全 22 种 `effect.kind` 定点语义）；升级 `tools/validate_data.py` 并新增 `tools/test_m7_cards.py` 回归测试，同步更新 `AGENTS.md`、`docs/ROADMAP.md` 与本账本。

- **2026-12-26（M6「铭印策令 Rune Directives」全链路落地与独立验收 · 4 人 Swarm 交付 · 分支 `feat/m6-rune-directives`）**　按制作人拍板 `AAA` 方案（`1A` W2 首局解锁/老档 W1 解锁、`2A` Pure 8 卡 100% 覆盖 16/16 模块、`3A` `0.15x` 限时 `<=3.0s` 子弹时间），由 `data-contracts` / `sim-core` / `ui-directives` / `qa-verifier` 协同完成并导出本地试玩包（未推 `gh-pages`、未合并 `main`、未动 4 张锁定原画与 `assets/dive/*`/`audio/*`/`project.godot`）：
  - **配表、契约与校验底座（v2.3.0）**：新增 `data/cards.json`（`card_rules` `600002` 与 `700001..700302` 8 张核心策令，全整数千分位零浮点）；同步升级 6 张数据表与 `contracts/*.schema.json`、`contracts/README.md` 至 `2.3.0`（`save_version=3`，`example.checksum=fnv1a64:f3aace6be9c609fe`）；扩展 `tools/validate_data.py`、`AGENTS.md`（73/150）、`docs/ROADMAP.md` 与本账本。
  - **纯确定性单池热循环内核（`sim/` · `tests/`）**：新增 `sim/card_hand.gd`（432/450），实现 Option A+ 单池热循环（`cool_acc += min(heat, 2)` / 空转 `+1`，泄压不充能、卡牌永不熔断、`heat >= 550` 红区 `炽` 强化、`recycle_heat=150`、`recycle_cd=60t`、`gcd=20t`、`UNIFIED_2250` 封顶、独立 `card_rng`、`CRIT_FORCE_NEXT` 隔离 `prd_miss_count`、`2.2.0/2.1.0/2.0.0` 回放哈希隔离）；`sim/sim_world.gd` 维持 937/950 零膨胀；`sim/save_validation.gd`（98/450）修复 `2.2.0` SaveV3 `OVERLOAD` 向后兼容；新增 `tests/test_cards.gd`（438/450，8 组测试）。
  - **档案卡片轨与战术交互 UI（`ui/` · `scenes/`）**：新增 `ui/DirectiveRail.gd`（444/450），采用 `#F4F1EA` 档案纸卡 + `#0E2EFF`/`#2A7FA8` 热量印章 + 朱红 `炽` 红区印 + 断电斜纹回炉 + `NEXT` 预告 + 快捷键 `1/2/3/R/Esc` + `0.15x <= 3.0s` 子弹时间 + 三次贝塞尔源格导引线 + 浮窗提示 + 拒发 Toast；`ui/OverloadRibbon.gd`（307/450）保持 W1 原样并在 W2+ 提供 PC `74px` / 竖屏 `20px` 合并热轨与幽灵热预览、抽牌细槽（归航金条 `2×`）及 `VALVE` 回炉拖放区；`ui/BattleDock.gd`（134/450）、`ui/ResponsiveLayout.gd`（223/450，竖屏战斗 `speed_btn` 移入 `hud_row2` 零压缩）、`ui/CombatStage.gd`（511/520，`pick_enemy_at`、缓速冰带、`焦`/`锁` 准星与释放 VFX，并下移 `锁`/`焦` 印章至 `box.end.y + 3` 避开敌方血条）、`ui/RuneGridBoard.gd`（447/450）、`scenes/Main.gd`（841/850）与 `tools/smoke_ui.gd`（366/450，`SMOKE_CARDS`）。
  - **验证与本地交付**：`unittest discover` **20/20 OK**；`tools/check_project.py` **9/9 PASS**（**97/97** Godot 单测 + `SMOKE_TOUCH` / `SMOKE_BUILDS` / `SMOKE_M5` / `SMOKE_CARDS` / `SMOKE_UI`）；`--runs 300`（1,500 局对照压测）**PASS all**、`anomaly_seeds=[]`、全部优势不变量 `3/3`；RTX 5060 `gl_compatibility` 11 张实机帧目检通过；已导出本地预览包 `build/m6-preview/win/Runeline.exe` 与 `build/m6-preview/web/index.html`（`30.4 MB` `.pck`）。

- **2026-12-25（M5 修复非 16:9 视口与交接期「封面→主页」割裂错位 · 分支 `feat/m5-tech-ui-vfx`）**　针对制作人在线试玩反馈「切换最后一帧与首页图没接上」，实测定位两项根因并修复：① `ui/IntroFilm.gd` 原用 `PRESET_FULL_RECT` + `expand=true` 将 `1280×720` 视频在非 16:9 浏览器视口强行拉伸（`16:10` 错开 `48px`、`4:3` 错开 `103px`），改为像素级对齐 `HomeParallaxStage._cover_metrics()`（含 `paper_center_y`）并在 `TitleIntroOverlay.gd` 开启 `clip_contents=true` 随窗口 resize 重算；② `HomeScreen.gd` / `HomeParallaxStage.gd` / `scenes/Main.gd` 新增播片叠化期视差冻结（`stage_frozen` + `lock_rest()` 归零旧鼠标偏移与呼吸），待 `IntroFilm` 完全退场后再平滑解锁。经 RTX 5060 `gl_compatibility` 四比例（`1280×720`、`1024×768`、`1440×900`、`1920×820`）验证 `delta=0.00`、`pointer=(0,0)`、`9/9` 门禁全绿，已同步刷新 `origin/feat/m5-tech-ui-vfx` 与 `origin/gh-pages`。

- **2026-12-25（M5 修复「封面→主页」转场 F54 单帧黑裂纹闪烁 · 分支 `feat/m5-tech-ui-vfx`）**　针对制作人反馈「中间有黑色线闪一下」进行 90 帧逐帧扫描与 AE 子合成二分隔离：确认非设计特色，系 `RL_World_Composite` 的 `Fluid Lens Refraction`（`ADBE Displacement Map`，`Wrap Pixels Around=ON`）叠加 `RL_InkBloom_EdgeBand`/`RL_SumiTear_EdgeBand` 中 `ADBE Easy Levels2`（`Input Black > 0` 且未开启 `Clip to Output`）在 AE 2024 `16bpc` 第 `54` 帧（`1.80s`）引发的单帧下溢/NaN（`35,222` 个轮廓像素瞬间变成近纯黑）。已在 `E:\AntigravityDownloads\runeline-ae-intro-v3\build_intro_v3_ae.py` 归零 `Input Black`、开启 `Clip to Output`、关闭 `Wrap Pixels Around` 并将折射层与驱动图平滑收束于 `F52`；重渲染 `assets/dive/intro_reveal.ogv`（`2.95 MB`）与 `intro_v3_review.mp4` 后，对全部 `MOV`（90 帧）与 `OGV`（83 解码帧 / `3.00s`）复跑突变扫描确认 **零黑点尖峰**（`F54` `blk<5%` 从 `4.74%` 降至 `0.181%`，前后单调平滑），`check_project.py` 全绿并已刷新 PC/Web 预览包。

- **2026-12-25（M5「封面→主页」有机流体转场 v3 × 鹰角式编辑排印主页 UI · 5 人 Swarm 交付 · 分支 `feat/m5-tech-ui-vfx`）**　针对制作人反馈「特效线条僵硬/代码感重」「主页 UI 排版像贴纸未融入背景」，由 Swarm（`art-scout` / `ui-designer` / `ae-director` / `shader-artisan` / `verifier`）参考 `BV1pKbP6dEdj` 与 CC0 霜晶/StudioKit 实拍素材联合完成：
  - **AE 2024 有机流体转场 v3（`E:\AntigravityDownloads\runeline-ae-intro-v3\build_intro_v3_ae.py` → `assets/dive/intro_reveal.ogv` 3.10 MB / 3.00s / 90f）**：① 修复第 0 帧缩放跳变（`66.4% → 83.0%` 对齐 `TitleIntroOverlay`），以寒窗哈气羽化剥离替代生硬十字横线；② 用 `Mixkit_Ink_487` + `Turbulent Displace` + `Roughen Edges` + `cc0_frost_fern_1920x1080_luma.png` + `Texturelabs_InkPaint_152L.png` 水墨撕裂与 `104.5%→100%` / `-0.58°→0°` 电影镜头缓推替代僵硬直线斜切条；③ 于 `1.11s` 音轨子低音与冰晶泛音处用 `Mixkit_Ink_470` + `InkPaint_342L` + `pexels_6895129` + `cc0_frost_dendrite` 流体折射实现克莱因蓝湿墨晕染（彻底移除裸霓虹圆环）；④ 移除空心蓝线框闪烁，仅以 `28%` 透明度的极细石板灰登记刻度对齐新版活体 UI，并升级 `ui/IntroReveal.gdshader`（`2.48s–2.92s` 雪纹墨迹羽化交接）。保留刚重母带的 `assets/dive/intro_reveal.wav` 未动。
  - **鹰角式无框编辑排印主页 UI（`ui/HomeScreen.gd`、`ui/HomeLandmark.gd`、`ui/HomeKineticGuide.gd`、`assets/shaders/home_ink_reveal.gdshader`、`assets/shaders/metallic_plaque.gdshader`）**：彻底移除斜切厚白贴纸框、偏移线框、旋转 `AeBeaconOverlay` 与顶部深海军蓝重金属块；右侧 `02/03/04` 移至 `x=[1068,1248], y=[272,512]`（避开鲸尾尖端 `34px H / 36px V`、克莱因板 `57px`），改为无边框 `1px` 细线排印+羽化白雾护字+悬停克莱因蓝竖条与净空浮注；顶栏改轻透墨字导轨，`TERMINAL` 落入 `y=154` 净白区；底排 `接入深渊` 对齐黑条基线 `x=602, y=690` 作为唯一 `#0E2EFF` 哑光纸纤维色块锚点；`HomeKineticGuide` 改为顺应星轨弧度的三次贝塞尔细线；`home_ink_reveal.gdshader` 升级为孔版微点与双八度域扭曲墨洗。
  - **实时封面与回退着色器升级（`ui/TitleIntroOverlay.gd` 433 行、`assets/shaders/snow_submersion.gdshader`、`assets/shaders/film_grain_overlay.gdshader`）**：以 15 顶点锥形曲线丝带风流与柔散霜晶折射替代直风针与菱形闪烁；双八度卷曲域扭曲三层雪雾取代生硬斜切；亮度加权纤维纸纹与银盐颗粒消除电子噪点。
  - **独立验收与交付**：`verifier` 独立核验 R1–R8 全部 `8/8 PASS`（含 `390×844` 与 `844×390` 手机零回归及 `intro_v3_review.mp4` 音画复核），通过 `20/20` Python 单测与 `9/9` `check_project.py`（`89/89` Godot 单测 + `SMOKE_UI` 等）；已刷新本地 PC/Web 预览包 `build/m5-tech-preview/`（未推 `gh-pages`、未合并 `main`）。

- **2026-12-25（M5「封面→主页」转场音轨重母带与 BGM 交接对齐 · 分支 `feat/m5-tech-ui-vfx`）**　针对制作人反馈「音效有问题」排查并修复 `assets/dive/intro_reveal.wav` 及转场 BGM 交接：
  - **根因定位**：旧版 `build_intro_v2_audio.py` 混入尖锐金属铁砧 (`METLImpt_Anvil 1` 高通 2kHz 产生刺耳叮响)、电磁门锁蜂鸣 (`DOORHdwr_Electric strike 1`) 与 4 次突兀开关咔哒声，且缺乏风雪环境铺底（`-23.4 dBFS RMS`，较核准 `sfx_snow_transition.wav` `-16.4` 与 `dive.wav` `-16.8` 低 ~7 dB，存在多段 `-38 dB` 断层）；同时 `IntroFilm.gd` 以 `-3.0 dB` 播放且在 `t=0.0s` 即刻切入 `bgm_home_scifi.mp3`。
  - **修复落地**：重写 `E:\AntigravityDownloads\runeline-ae-intro-v2\build_intro_v2_audio.py`，复用 `tools/gen_audio.py` 物理声学原语构建连续立体声极地风雪底噪 + 温暖滤波 `SWSH_Whoosh` 斜切快门风声 + 低通阻尼胸腔子低音 + 调谐于 `bgm_title_serene` (G 大调) 与 `bgm_home_scifi` (C 小调) 共享五度桥的柔毛毡/冰晶和声 (`G4–D5–G5`、`C5`)，响度对齐至 `-16.8 dBFS RMS`（峰值 `0.772` 零削波）；`ui/IntroFilm.gd` 下调至 `-5.0 dB` 并将 `AudioManager.set_bgm("home")` 延后至 `1.02s` 冲击波时刻，经 1.35s 余弦交叉淡入于 `2.37s` 无缝接轨 `REVEAL_HOME_AT (2.38s)` 活体主页；`ui/TitleIntroOverlay.gd` 仅在回退流程立即切 BGM。
  - **验证与交付**：直听复核 `assets/dive/intro_reveal.wav` 与重混 `intro_v2_review.mp4`；Godot 重导入、`20/20` Python 单测、`9/9` `check_project.py`（`89/89` 单测 + `SMOKE_UI` 等）全绿；已刷新本地 PC 预览包 `build/m5-tech-preview/win/Runeline.exe` 与 `web/index.html`（未推 `gh-pages`、未合并 `main`、未动手机端）。

- **2026-12-24（M5 AE 2024 鹰角式硬边快门 × 像素级活体衔接「封面→主页」转场 v2 · 分支 `feat/m5-tech-ui-vfx`）**　基于浏览器实看 `BV1pKbP6dEdj`（《决战鹰角美术之巅》，29s）提取三类转场语言重做 v2：
  - **根因修复**：旧版锁静态 `home_world.png` 与 `HomeParallaxStage`（`1.016×` 缩放+位移）错位重影；v2 改从 Godot 实机截取 1:1 底图 `home_stage_exact.png` 与 7 个活体按钮精确像素坐标作为 AE 母版底锚，交接期零偏移零重影。
  - **AE 2024 母版（`E:\AntigravityDownloads\runeline-ae-intro-v2\build_intro_v2_ae.py` + `build_intro_v2_audio.py`）**：`RL_IntroArknights`（`1280×720 / 30fps / 90f / 3.00s / 16bpc`）融合 P3R 式 **26° 黑曜石×克莱因蓝 `Deep Glow` 斜向快门刀光 + 巨幅底纹字**、众生行记式 **黑白雕版草图与精确 `o—o` UI 槽位斜切发光线框**（`shWire` 原点归零 `[0,0]` 精确命中 7 个活体按钮）、雪山降临 1101 式 **水平坐标锚线 + 冰霜扩散冲击波 + 水平光学狭缝 + `QCA3` 微色散**，并叠加 `Mixkit_Ink_487/470` 实拍水墨、`pexels_10296170` 散景粒子、`Texturelabs_Paper_235L` 纸肌；音轨 `assets/dive/intro_reveal.wav` 由 BigSoundBank 实录拟音按快门/冲击/7槽位锁扣精确卡点混音。
  - **编码与实机验证**：Trapcode `ffmpeg` 压制为 `assets/dive/intro_reveal.ogv`（**3.14 MB**，较 v1 缩小 33%），`ui/IntroFilm.gd` 于 `2.38s` 唤醒底图并于 `2.62s–2.92s` 柔滑叠化入活体 UI；RTX 5060 `gl_compatibility` 实机 `v2_04_handoff_blend` 与 `v2_05_live_home` 逐像素核验零重影零位移。审片 MP4：`E:\AntigravityDownloads\runeline-ae-intro-v2\job-20261224-235817\intro_v2_review.mp4`。

- **2026-12-24（M5 PC 端科技插图风 UI × 军火库 AE 2024 动效 × 零颗粒激光与战后逸散粒子独立打磨 · 分支 `feat/m5-tech-ui-vfx`）**　Codex 额度耗尽期间，由 Antigravity 基于 `73ad361` 独立完成本轮 PC 视觉与战斗表现升级（未触及 `sim/`、`contracts/`、`data/`、`tests/` 及 4 张锁定精修原画）：
  - **军火库资产落地（`tools/gen_tech_vfx.py`）**：① 调用 Adobe After Effects 2024 (`16bpc` 原生矢量修剪路径与光学散射序列，经 `ffmpeg` unpremultiply 打包) 产出 `assets/vfx/ae_laser_impact_sheet.png` (20 帧激光命中与末段消散光环) 与 `assets/vfx/ae_ui_beacon_sheet.png` (24 帧界面光学锚点信标)；② 基于 StudioKit `Texturelabs_Metal_247L` / `Texturelabs_Paper_235L` 烘焙无缝低噪微纹理 `assets/textures/ui_titanium_grain.png`、`assets/textures/ui_editorial_fiber.png`，替换原 `metallic_plaque.gdshader` 粗糙噪点；③ 烘焙 64-bit 解析高斯准直激光剖面 `assets/vfx/tech_beam_core.png` 消除锯齿颗粒感；④ 全部新增纹理、着色器与生成器均已完整登记 `assets/ASSET_MANIFEST.json`。
  - **科技插图风全界面统一样式（`ui/TechChrome.gd`、`assets/shaders/tech_ui_panel.gdshader`、`ui/ThemeFactory.gd`、`ui/HomeLandmark.gd`、`ui/HomeScreen.gd`、`ui/BattleDock.gd`、`ui/BenchTrayPanel.gd`、`ui/OverloadRibbon.gd`、`ui/CombatPlates.gd`、`scenes/Main.gd`）**：统一升级为斜切 45° 工业制图倒角面板（克莱因信号脊线 + 角落校准刻度 + 线框投影 + AE 动态光学锁标），修复 `OverloadRibbon` 左侧标签裁剪问题（改为 `VALVE // 过载阀` 双行清晰排布），并将左侧 `PREP // 整备中`、顶栏 `STAGE`/`城门`、蓝图页签、暂存卡组与底部热控阀整合为统一鹰角式冷峻工业科技 UI。
  - **备战比例与战斗清晰度（`ui/ResponsiveLayout.gd`、`ui/CombatStage.gd`、`ui/CombatVfxSystem.gd`、`ui/CombatTechVfx.gd`）**：PC 备战阶段左侧战场宽度比由 `0.90` 提升至 `1.35`（战斗阶段 `1.52`）突出左侧战场主体；移除敌人受击浮动伤害数字减少杂乱；重做平滑高斯光学激光+前端光学波包+准直导轨，并在激光结束后于通道残影发射上浮菱形电离粒子、热雾微尘与 AE 消散脉冲。
  - **验证与本地交付**：通过 20 项 Python 治守测、9/9 `check_project.py`（89 项 Godot 单测 + `SMOKE_UI` / `SMOKE_TOUCH` / `SMOKE_BUILDS` / `SMOKE_M5`）与 RTX 5060 OpenGL Compatibility (`gl_compatibility`) 主页/备战/激光命中/战后逸散实机逐帧核验，并导出 PC 本地试玩包（`build/m5-tech-preview/`，暂未同步手机端适配亦未推线上 `gh-pages`）。

- **2026-12-21（M5 进入深渊演出 · 本地待制作人终验）**　AI Studio #2 由 Antigravity 交付构图、金砂和交接意见，Codex 完成 Windows 16∶9 新开局的版画鲸近景、金砂开阵与实机接入。2.8 秒声画，约第 43 帧进入准备，第 75 帧前撤去遮罩并交还操作。支持跳过，继续存档、减弱动效、资源缺失及其他平台保留旧入口。四幅锁定图、玩法、数值、契约和存档版本未改。通过 20 项 Python 测试、89 项 Godot 单测及 9 道门禁。独立分支 `feat/m5-deep-dive-shot`，交付目录 `Runeline_DeepDive`。下一步由制作人用 `Windows/Play_Fresh.cmd` 检查转场时长、金砂份量及首次布阵导向，尚未合并或发布。

- **2026-12-20（M5 体验打磨 · 本地分支）**　制作人授权 Codex 本轮负责表现层。落格前可见火力与带出代价，备战可撤销最近一步。深潜写清账面估值和下个信标。战时帮助暂停，过载可按住预览、滑开取消。首局、奖励、扩阵、战斗布局及归航与失守复盘已联调。新增减弱震动与闪光选项。未更改数值表、契约、存档版本或锁定原画。
- **验证**　20 项 Python 测试、Godot 4.7.2 九道检查通过，含 89 项单测。使用隔离存档在 1280×720、390×844、844×390 桌面窗口检查界面。固定 W2 三倍速样本中消散粒子峰值 380 → 137，末帧城门均为 76。尚未做手机真机或 WebGL 2 复测。未推送或发布。

- **2026-12-18（M5-3）**　20 项 Python、87 项 Godot、九道门禁及[五策略 15,000 局](../tools/balance/m5_results.md)通过。W2 双货 3,000 局均归航，拆光炮台 3,000 局全部失守。两种深潜的半小时毛净收益在 30 档均高于两种对抗策略。
- **2026-12-18（M5-2）**　桌面鼠标、手机单指共用通电格触发，新增热量与熔断预警、上浮倒计时和归航复盘。普通波保留倍速，归航固定单倍速。RTX 5060 Laptop 窗口 1280×720、390×844、844×390 核验过载和归航，冒烟覆盖冷却结束前误触与 400 tick 结算。
- **2026-12-18（M5-1）**　2.2.0 引入供能支路过载、偶数波信标和 400 tick 归航。沿用 SaveV3，兼容 2.1.0 局中回放与旧撤离凭据。

- **2026-12-18（M4 验收）**　17 项 Python、75 项 Godot 单测与三组冒烟通过，五策略各 3,000 局均无异常。结果见 [M4 对抗压测](../tools/balance/m4_results.md)。在 RTX 5060 Laptop 的 1280×720、390×844 和 844×390 窗口实测。全新档案经两个独立进程验证，教学首步重启后的回放摘要一致，跳过恢复 291.0 DPS。H5 主页 BUILD 标签从 SimWorld.VERSION 读取，由界面冒烟与快照核对。W10 实机核对首领警示与密集血条。
- **2026-12-18（M4 复审）**　旧版空仓结算保留原倍率，首步教学重启后用状态摘要识别自动换位，跳过时还原。竖屏血条触顶向下避让，结算突出灵髓总额。
- **2026-12-18（M4-4）**　按全局有效伤害、末波漏怪与实际带出明细复盘，覆盖断电、重甲、失去未保奇物和空仓撤离。
- **2026-12-18（M4-3）**　模块奖励加权无放回，512 颗种子双跑。首局教学仅在标准开局预置断链，D2 蚀炎阵塔与 C2 棱镜换位接通双路，显示全阵实测 DPS 与增幅。
- **2026-12-18（M4-2）**　四色战斗、纸雾与血条避让。复用 11 张透明版画与已有白闪着色器。已在 RTX 5060 桌面和竖屏窗口检查第三波交火。
- **2026-12-18（M4-1）**　逐件护航结算与保底、三向预估、V2 命令日志迁移和两种对抗策略。移动基线为 0c3be36。

- **2026-12-17（M3）**　`c76f6e5` 合流 Wave 2 并保留 A03 与三轨音乐。`905bc8f` 登记 11 张本机 ComfyUI 战斗精灵、白闪 Shader、连携导管与 Boss 演出。`63a786e` 接入只读构筑预览、风险对比、本机图鉴和三步可跳教学。M3-C 接入点选、拖放、推荐格、横滑与安全区。静态棋盘尺寸仍为 8×6，保留解封档位。
- **验证入口**　`tools/smoke_ui.gd` 联跑 `smoke_touch.gd` 和 `smoke_builds.gd`。收藏与流派记录从 M3 起写入本机界面偏好，重置档案会同步清空。回放及 SaveV2 格式未变。
- **M3 回归**　`f684df5` 完成双模式输入。三种策略各跑 3,000 局，异常种子为零，首波早撤、精炼深潜、火力优先失守率依次为 0%、40.00%、10.33%。两种深潜策略在 30 组档案中的半小时净收益都超过早撤。Windows 实机使用独立满解封档案与种子 `2026121302`，在 1280×720 下核对第 8 波交火和第 10 波 Boss。密集命中按目标区分普攻与暴击合计，跳字按实际字宽避让。

- **2026-12-17（手机端全场景响应式适配）**：升级 `PlatformAdapter.safe_layout()` 支持双朝向虚拟分辨率（横屏 `1280×720` / 竖屏 `540×960`）与 Web CSS `env(safe-area-inset-*)` 零畸变安全区映射；新增 `ui/ResponsiveLayout.gd` 实现竖屏「顶部三行精简 HUD → 上区等比横向战场 → 中区铺宽大格阵眼 → 下区拇指暂存与主按钮」原生上下分栏；适配 `TitleIntroOverlay`、`HomeScreen` + `HomeParallaxStage`（A03 蓝窗灵鲸完整全幅居中展示 + 2×2 卡片矩阵）、`CombatStage`/`CombatStageRenderer`/`CombatPlates` 比例自适应以及全部弹窗（奖励/结算/手册/改装/档案/教学）窄屏滚动与重排；桌面 `1280×720` 零回退。
- **2026-12-17（M1 期间音频更新）**：雪原封面、主页、战斗各用独立循环 MP3，支持风雪切入、返回封面、战斗结算及静音恢复。19 条音效继续由 `tools/gen_audio.py` 维护，母带处理参数见 `docs/rules/03_art_and_audio_bible.md`。
- **2026-12-16（第二波：`M1-2 ~ M1-5` 收官 + `M2-1` 战斗打击感与网格操作手感，分支 `feat/m1-decompose-m2-feel`）**：
  1. **`M1-2 ~ M1-4`**：从 `scenes/Main.gd`（原 1,541 行）依次拆出 `ui/TutorialController.gd`（141 行）、`ui/BattleOverlays.gd`（223 行）、`ui/BenchTrayPanel.gd`（220 行）、`ui/HubCoordinator.gd`（169 行）、`ui/BattleInspector.gd`（145 行），将 `Main.gd` 压降至 **826 行**（水位线锁紧至 **850**），同步清理死代码 `_hub_agent_tex` 与 3 张旧时代历史遗留图（`agent_01_neutral.png` / `cover_monolith.png` / `cover_workshop.png`）。
  2. **`M1-5`**：从 `ui/CombatStage.gd`（原 1,125 行）拆出 `ui/CombatVfxSystem.gd`（≤ 400 行）与 `ui/CombatStageRenderer.gd`（298 行），将 `CombatStage.gd` 压降至 **510 行**（水位线锁紧至 **520**），正式收官 `M1`。
  3. **`M2-1`**：在纯表现层落地优先级分级顿帧（Visual Hitstop，零侵入 `sim/` 确定性步进）、子步长无条件稳定方向性阻尼微震屏、双环版画冲击波与刻度、受击击退回弹、防重叠阶梯弹字与暴击印章；新增 `ui/GridJuiceLayer.gd`（≤ 270 行）为阵眼网格提供放置/换位弹簧回弹、DAG 供能逐跳波纹传导、磁吸呼吸角标、非法格微震与奇物精炼/碎裂脉冲反馈。
- **2026-12-16（`M1-1` + 第一波 ComfyUI 质感与转场升级，分支 `feat/m1-1-comfy-transitions`）**：
  1. 落地无头 UI 冒烟安全网 `tools/smoke_ui.gd` 并接入 `tools/check_project.py` 第 9 道门禁（验证 `Main.tscn`、Title 节拍、4 层 2.5D 视差、主页弹窗、传送门预览、开局/战斗/奖励/结算全链路零报错）。
  2. 接入本地 ComfyUI 现行管线 `tools/gen_comfy_textures.py`（通过环境变量 `COMFY_URL` 调用 `NoobAI-XL + GameArtTile + FolioPlate/FolioImpose/FolioPrint #0E2EFF + BiRefNet`），生成 2 张 512×512 四方无缝风雪/网点消融贴图与 4 层 2.5D 主页透明视差层，全部登记至 `assets/ASSET_MANIFEST.json`（4 张锁定原画 SHA-256 零触碰）。
  3. 落地 `ui/HomeParallaxStage.gd`（浮点亚像素 4 层 2.5D 深度展开、空闲呼吸与鼠标微视差）并关闭 `2d/snap/snap_2d_transforms_to_pixel` 消除慢速缓出 1px 阶梯抖动；升级 `assets/shaders/snow_submersion.gdshader` 接入 ComfyUI 无缝风雪流场与 Risograph 网点暗亮对比边缘。
  4. 落地 `ui/TransitionDirector.gd`（`AnimationPlayer` 音画对齐时间轴 + `BackBufferCopy` 栈安全截取）+ `assets/shaders/ui_blur_backdrop.gdshader`（WebGL 2 轻量化 19-tap 三环高斯毛玻璃）+ `assets/shaders/portal_match_cut.gdshader`（二十面体多边形 Match-Cut 空间传送门与 0.36s 极速光晕失焦回主界面），并将 `HomePanel` 及奖励/结算/档案弹窗全部升级为 `0.22s` `TRANS_EXPO` 微转场。
- **2026-12-16（阶段 1.5 规范升级）**：补齐第 0 步“提示词优化 + 6 栏任务卡重构”闸门（`.agents/skills/prompt-intake/SKILL.md` + `docs/templates/TASK_CARD_TEMPLATE.md`）、建立 `docs/ROADMAP.md` 与 `docs/STATE.md` 里程碑记忆账本、固化 Git 分支/子会话隔离/双层 DoD 规则，并接入 `tools/check_project.py` 里程碑防漂移强检。
- **2026-12-15（阶段一规范底座 `e7affeb`）**：统一 `AGENTS.md`/`CLAUDE.md` 与 `docs/rules/01..04_*.md`，将 6 个历史淘汰美术脚本归档至 `tools/_legacy_archive/`，建立 `assets/ASSET_MANIFEST.json` 锁定 4 张精修原画 SHA-256，上线 `tools/check_project.py` 与本地 `.git/hooks/pre-commit`。

## 3. 下一步推荐开工入口（Next Up）

1. 完成 Wave 3 `scenes/Main.gd` 单写集成（`BattlePauseModal.gd`、事件驱动音效、`PlatformAdapter.load_state_with_status()`、无障碍设置、BGM ducking、Wave 2 弹窗信号接线）并跑通 `python tools/check_project.py` 全 9 门禁。
2. 完成 M15 发版验收：同步 `tools/test_m9_loadout.py:49` 对齐 `Lv.3` 预算 `6`、实测导出 Web/Windows `.pck` 与帧率/移动端安全区，拍板是否合并 `feat/m12-m15-overhaul` 至 `main` 并清理历史 `build/` 预览目录。

## 4. 长期有效关键决议

- **先测后拆、水位线只减不增**：`Main.gd ≤ 850`、`CombatStage.gd ≤ 520`、`RuneGridBoard.gd ≤ 450`，所有新建 `.gd ≤ 450`。
- **严守目录独占区**：`sim/`、`tests/`、`tools/balance/` 归 Codex；表现层/配表/资产/工具归 Antigravity；`contracts/` 双 AI 共审。
- **严禁混用旧美术**：所有视觉改动只准延续 `klein-editorial-snow-v3`，严禁触碰 `tools/_legacy_archive/` 内的淘汰脚本。
