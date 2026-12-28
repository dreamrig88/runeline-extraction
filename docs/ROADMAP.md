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

## M3: 战斗版画、构筑与双模式输入（已合流）

- **状态**　按制作人决议暂不上架，Windows 实机与单线程 Web H5 为本轮验收目标。
- **M3-A**　10 种敌人与棱镜炮、受击白闪与碎裂、分段 Boss 预警、差异弹道、动态供能导管，见 `905bc8f`。
- **M3-B**　四种流派、奖励与卡片的只读协同预测、撤离估值与保险风险、图鉴、三步教学，见 `63a786e`。保留配表、冻结契约和 SaveV2。
- **M3-C**　点选与拖放共用指针捕获，手指遮挡补偿、换位预览、横滑防误放、异形屏安全区。棋盘随解封从 3×3 至 8×6。
- **自动验收**　Python 单测、完整门禁与每种策略 3,000 局压测、1280×720 GPU 战斗与 Boss 帧、Pages 文件 SHA-256 核对。
- **实机终审**　检查首次引导和跳过、四流派接线、失守与撤离、异形屏拖放和横滑。Android 安装包与商店物料延后。

## M4: 护航经济、四色战场、教学与复盘（已合流）

- 工程验收通过，制作人实机终审待签收。参考 [压测记录](../tools/balance/m4_results.md)。

- M4-1 升级至 2.1.0 和 SaveV3，V2 局中回放兼容，逐件护航与失守保底，增加骗保与临阵装货策略。
- M4-2 至 M4-4 分离战斗四色，三选一去重，教学展示实测增益，撤离与失守按战局复盘。
- 自动验收含 Python 测试、九道门禁、五策略各 3,000 局与 Pages 产物哈希。实机核验首步连携、战斗威胁与状态、横竖屏预估及结算。暂不引入付费机制。

## M5: 过载阀与撤离窗口（已合流）

- M5-1 确定性支路过载、热量与熔断，偶数波信标、20 秒归航战，2.2.0 与 SaveV3 兼容。
- M5-2 桌面与手机双朝向点按、热量和次数、白金支路与归航倒计时、失守诊断。沿用 M4 经济和现有视听资产。
- M5-3 九道门禁、[五策略各 3,000 局](../tools/balance/m5_results.md)、RTX 5060 三张实机图及 Pages 文件摘要。制作人复核快速连按、末段过载与无炮归航。本批不做付费。

## M6: 铭印策令（卡牌 × 塔防融合）（已完成基线）

- **制作人拍板 `AAA`**：① `1A` 首局 W2 解锁策令栏（老档 `runs_started > 1` 自 W1 起开）；② `2A` Pure 8 张核心策令通过 `source_template_ids` 100% 覆盖全部 16/16 模块（Phase 1 不引入 `700301 护盏铁幕`）；③ `3A` 按住瞄准触发宿主 `0.15x` 限时子弹时间（上限 `3.0s`，不设 `0.0x` 暂停开关）。
- **M6-1 SSOT 与契约（v2.3.0 / SaveV3）**：新增 `data/cards.json`（`card_rules` `600002` + `700001..700302` Pure 8 卡池），冻结 `CMD_PLAY_CARD`、7 类卡牌事件、12 项拒发码与 `|M6:` 状态哈希尾段；`tools/validate_data.py` 增主键/外键/闭集枚举/零浮点/热费区间全量强检。
- **M6-2 确定性单池热循环引擎**：`sim/card_hand.gd`（独立 `card_rng`、散热喂抽牌、归航 `2×` 抽牌、`UNIFIED_2250` 共享爆发乘区、红区 `>=550` 强化、泄压不喂抽牌、卡牌永不熔断、`2.2.0` SaveV3 向后兼容）+ `tests/test_cards.gd`。
- **M6-3 编辑排印策令轨与双端适配**：`ui/DirectiveRail.gd`、克莱因蓝/红区「炽」印卡面、`OverloadRibbon` 幽灵热费轨与抽牌细条、`1px` 贝塞尔阵眼连线、`0.15x` 限时瞄准、PC `1280×720` 单行与竖屏 `540×1168` 双层零挤压布局，以及 `tools/smoke_ui.gd` `SMOKE_CARDS`。
- **出关 DoD**：Python 治守测 + `check_project.py` 九道门禁全绿（含 `test_cards.gd` 与 `SMOKE_CARDS`）+ 蒙特卡洛回归零异常 + RTX 5060 PC/竖屏实机逐帧视觉终审通过。

---

## M7: 策令征调 × 三阶稀有度（已完成 ✅）

- **制作人核心拍板**：① 强化单目标/局部单体增幅爽感；② 彻底取消静默自动塞牌至底轨，改为**每波 2 次三选一征调（3 张/抽）**，选 1 张存入 **4 格跨波手牌轨** 并自主择机释放；③ 落地 **素印（`WHITE`）/ 紫曜（`PURPLE`）/ 曜金（`GOLD`）** 三阶稀有度与大胆爆发机制，配合 Blender 5.3 3D 金属晶石牌面与 AE 2024 三阶抽牌/释放特效。
- **M7-1 SSOT 与契约冻结（v2.4.0 / SaveV3）**：`data/cards.json` 升级至 15 张三阶策令（6 白 / 5 紫 / 4 金，`700001..700304`，15 枚唯一 3D `emblem` 徽章，100% 覆盖 16 模块）与波次三阶权重（W1–3 `620/300/80`、W4–6 `420/400/180`、W7+ `260/440/300`、归航 `220/460/320`）、二抽软升阶、散热共鸣升阶（`0..300`）与 3 抽曜金保底；冻结 `CMD_DRAFT_OPEN`/`PICK`/`SKIP`、6 项 `DRAFT_*` 拒发码、`EVT_DRAFT_*`/`EVT_CARD_SHATTER`/`EVT_CARD_KILL_PULSE`、`APEX_3200` 曜金乘区与 `|M7:` 哈希尾段；`tools/validate_data.py` 与 `tools/test_m7_cards.py` 全量强检。
- **M7-2 确定性征调与三阶机制内核**：`sim/` 升级征调状态机（征调期间确定性暂停 `DRAFT_ACTIVE`、跨波 4 格手牌持久化与满手替换）、实现 `ECHO_SPLIT`/`HEAT_CONVERT`/`KEEP_REDLINE_NEXT`/`PHANTOM_LINK`/`ON_KILL_PULSE`/`CRIT_RATE_ADD`/`REFINE_BOOST`/`APEX_D2_MULT`/`CRIT_ALL`/`ARMOR_IGNORE`/`FUNNEL_ALL`/`STASIS_RECORD`/`HEAT_LOCK`/`DOUBLE_NEXT_CARD` 及 `2.2.0`/`2.3.0` SaveV3 向后兼容，补全 `tests/test_cards.gd` 与蒙特卡洛回归。
- **M7-3 Blender 3D 牌面、AE 2024 三阶动效与征调 UI**：Blender 5.3 烘焙三阶金属/水晶牌框、牌背、3 枚稀有度徽印与 15 枚 3D 徽章；AE 2024 烘焙白/紫/金三阶征调揭牌、入轨与释放视觉序列；`ui/` 落地征调三选一弹窗、4 格跨波底轨、单体拖拽瞄准高亮、`ASTRAL_BUS` 全阵金线与 `STASIS_SHATTER` 时停碎裂表现。
- **出关 DoD**：Python 治守测全绿 + `check_project.py` 九道门禁全绿（含 M7 确定性单测与 `SMOKE_CARDS`）+ 蒙特卡洛回归零异常 + RTX 5060 PC/竖屏实机征调翻牌与三阶释放逐帧目检通过。

---

## M8: 战后武装征调 · Arsenal Requisition（已完成 ✅）

- **核心定位**：纯表现层升级（零侵入 `sim/`、`data/`、`contracts/`、`SaveV3`，保留 v2.4.0 冻结契约与确定性仿真），将战后三选一模块与奇物掉落界面重构为与 M7 策令征调美学一脉相承的 **鹰角重工黑曜石军械库武装征调（Arsenal Requisition）**。
- **M8-1 Blender 5.3 3D 武装与奇物图鉴资产**：烘焙 `assets/modules/module_back.png` 军械库封存甲板与全部 16 枚 3D 武装模块立体模型（`mod_200001..200206.png`），以及全部 8 枚 3D 奇物立体模型（`assets/relics/relic_300001..300008.png`），统一登记 `assets/ASSET_MANIFEST.json`。
- **M8-2 AE 2024 16bpc 开仓与奇物入库动效**：烘焙 `assets/vfx/reward/ae_reward_armory_cutin`（双开拉丝钢激光军械库闸门）与 `ae_reward_loot_drop`（香槟金八角奇物入库铃光爆发），复现 M7 紫/金翻牌与施放爆裂序列零重复烘焙。
- **M8-3 武装标本卡与战后军械征调 UI**：新增 `ui/WeaponOfferCard.gd`（复用 M7 牌框/印章/`card_foil_rarity.gdshader`、纯表现三阶素制/精工/重器分级、整数属性条、内嵌 `RewardDiagram` 与模拟 DPS/精炼增量徽章）与 `ui/ArsenalRequisitionOverlay.gd` + `ArsenalRequisitionChrome.gd`（顶部已获奇物 3D 掉落轨与浮窗提示、可跳过开仓→发牌→3D 翻牌演出、2.5D 倾斜悬停、Cubic Bézier 飞入暂存栏与未选 Voronoi 碎裂消融、PC/竖屏二上一下/横屏全适配），同步扩充 `tools/smoke_ui.gd` 的 `SMOKE_REWARD` 冒烟门禁。
- **出关 DoD**：Python 治守测全绿 + `check_project.py` 九道门禁全绿（含 `105/105` 单测与 `SMOKE_REWARD`）+ RTX 5060 PC/竖屏/横屏实机军械征调逐帧视觉验收通过。

---

## M9: 深渊军械库 · 局前战备配给（已完成 ✅）

- **制作人核心拍板（`AAA`）**：① **真撤离风险（A）**：撤离成功时携带模块完好归库（自本局奇物收益扣 15% 整数维护费，以收益封顶永不为负）、未消耗战备策令完好归库、已消耗策令永久消耗；失守时全部携带战备永久遗失，至多 1 件单局投保件（`+20%` 不可退保费）按原价 **50%** 赔付灵髓（严禁 100% 无损保装备）；9 件免费素印初始模块恒常免费反破产；② **战备预算点（A）**：白 `1` / 紫 `2` / 金 `3`，上限联动 `500002 阵眼解封`（Lv.0 `3` / Lv.1 `4` / Lv.2–3 `5`，杜绝全金碾压，并受 `4` 策令手牌上限约束）；③ **模块 + 策令进度门控轮换货架（A）**：每次 `CONFIRM_SUMMARY` 自动换新 `3白/2紫/1金`（支持 `60` 灵髓手刷，独立 `armory_rng`），按 `highest_wave_cleared` 门控（白 `>=0` / 紫 `>=2` / 金 `>=5`）。
- **M9-1 SSOT 配表、契约与治守底座（v2.5.0 / SaveV3）**：新增 `data/loadout.json`（`loadout_rules id=600003` + 31 项 `800101..800215` 全覆盖 16 模块与 15 策令、零冗余属性、全整数定价）；其余 7 表同步升至 `2.5.0`；冻结 `CMD_LOADOUT_BUY`/`REROLL`/`EQUIP`/`UNEQUIP`/`INSURE`/`SELL`、`EVT_LOADOUT_*` 7 事件、10 项 `LOADOUT_*` 拒发码、仅限 `2.5.0` 生效的 `|M9:` 哈希尾段与 `SaveV3` 顶层 `armory`（兼容 `2.0.0–2.4.0`）；扩展 `tools/validate_data.py` 与 `tools/test_m9_loadout.py`。
- **M9-2 确定性军械库内核与局内挂载/结算**：`sim/` 实现独立 `armory_rng`、6 项 `HUB` 命令、入局挂载（战备模块带 `loadout_uid`/`loadout_insured` 入暂存栏与奇物保险锁正交；战备策令直接入手牌轨并解锁 W1）、撤离/失守真风险结算与 `2.0.0–2.4.0` SaveV3 逐位兼容单测。
- **M9-3 鹰角重工军械库 UI 与战备徽章表现**：`ui/` 新增 `HUB` 深渊军械库整备界面（轮换货架封印箱/购买/刷新、仓库装备/预算槽/单件投保/变卖、战备开局确认）、局内暂存栏/棋盘/策令轨 `战备`/`已保` 徽章与结算战备明细，并扩充 `tools/smoke_ui.gd` 冒烟门禁。
- **出关 DoD**：Python 治守测全绿 + `check_project.py` 九道门禁全绿（含 M9 确定性单测、SaveV3 2.0–2.4 兼容回归与军械库 UI 冒烟）+ RTX 5060 PC/竖屏/横屏实机逐帧视觉验收通过。

---

## M12: 底座重构、音频母带与 3D/VFX 补强（已完成 ✅ · `caa3afa`）

- **状态**：已提交于分支 `feat/m12-m15-overhaul @ caa3afa`（Wave 1）。
- **核心交付**：BGM 三轨转码 OGG 与 8 条新音效 + 三总线/ducking `AudioManager`；`PlatformAdapter` 原子存档/导出导入/状态校验；新增 `sim/blueprint_codec.gd`（`RLBP1`）与 `sim/boss_phases.gd`；新增 `board_c`/`fortress_c` 4 张 Blender 5.3 PNG 与着色器/VFX 精简；调整军械库经济（`12%` 保费 / `70%` 退赔 / `Lv.3` 预算 `6`）；更新 `export_presets.cfg`、`platform/web_shell.html` 与 `icon.svg`。

## M13: 深海工业蓝图 UI 统一、布局修复与体验打磨（当前里程碑 · `b1b0661`）

- **状态**：已提交于分支 `feat/m12-m15-overhaul @ b1b0661`（Wave 2，待 Wave 3 `Main.gd` 联调收口）。
- **核心交付**：统一 `ThemeFactory`/`TechChrome` 深海工业蓝图色板并接入 3D `dock_tray_panel`/`bench_slot_empty`；修复 `844×390` 横屏溢出与双行 CTA 按钮溢出；`RuneGridChrome`/`GridJuiceLayer` 性能缓存与状态重置加固；修复非阻塞第 3 步教学、扩充手册/诊断/图鉴（含 `RLBP1` 分享码）/设置面板与军械库防误卖二次确认。

## M14: 暂停菜单、事件驱动音效与 Main.gd 解耦（进行中）

- **目标**：新增 `ui/BattlePauseModal.gd` 并托管全局快捷键与暂停流程；`scenes/Main.gd` 全面改为事件驱动音效、接入 `load_state_with_status()` 与无障碍/BGM ducking，并完成 Wave 2 全部信号接线；优化 `TitleIntroOverlay.gd`（严格保留原画与雪原转场审美）。

## M15: 资产压缩、CI/合规文档与发版验收（推进中）

- **目标**：启用 `project.godot` Mipmap 过滤/128ms Web 音频延迟/版本与启动鲸鱼徽标；批量优化 104 张 PNG `.import` 为跨平台 Lossy WebP + Mipmap 并清理 79 项冗余旧资产（保留 `vault_lock.svg` 与 4 张锁定原画）；补齐 `.github/workflows/ci.yml`、`CREDITS.md`、`PRIVACY.md`；同步过期测试并完成全 9 门禁、Web `.pck` 体积验证与双端发版终审。
