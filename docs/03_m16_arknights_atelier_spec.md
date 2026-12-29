# M16 · 众生行记 × 鹰角艺术指导级重塑规范（Arknights Editorial-Industrial Atelier）

- **分支**：`feat/m16-arknights-atelier`（基于 `feat/m15-campaign-stages @ 8f6059f`）
- **锚点来源**：
  - `E:\codex\2026-12-20\new-chat\outputs\平面设计审美笔记.md` §01（`把细节集中在视线会经过的地方`、`控制颜色出现的面积`）、§02（`同构图的三种读法：实色横带 / 暗底亮边 / 浅底细线`）、§03（`让笔触有起点和去向`、`把强调色从面缩到线、再缩到点`）
  - `E:\codex\2026-12-20\new-chat\outputs\众生行记-PV制作笔记.md` §四（`给叠化留出真实运动`、`换景时保留相似亮区或一道延续的线`）
  - 《明日方舟》/《明日方舟：终末地》平面构成与 PRTS 战术终端动效语法（无人物纯图形与建筑构成）。

## 一、统一极性色板与材质契约（彻底告别霓虹青框“暗盒风”）

| 语义 Token | 色值 | 用途 | 禁区 |
|---|---|---|---|
| `PAPER_SNOW` | `#f5f5f2` | 首页留白、浅版文档、顶栏轻雾底 | 不得大面积叠高饱和蓝雾 |
| `PAPER_STONE` | `#e7e6e0` | 战斗壳体灰纸、次级底板、分隔面 | 不得用圆角阴影卡片 |
| `INK_CARBON` | `#121722` | 浅底主文字、1px 结构线、校准十字 | — |
| `OBSIDIAN` | `#0b0f17` | 战术暗版印样主底（航图/图鉴/军械库/暂停/通关） | **严禁使用 `#38b6ff` 霓虹青发光边框** |
| `OBSIDIAN_CARD` | `#121826` | 暗版内嵌标本板（配 `1px` `rgba(243,241,235,0.14)` 细线） | 避免 2px 以上粗亮框 |
| `BONE_WHITE` | `#f3f1eb` | 暗版主文字与高光细线 | — |
| `SLATE_META` | `#8691a4` | 坐标、编号、等宽遥测副文 | — |
| `KLEIN` | `#0e2eff` | **唯一主视觉强调色**：主行动按钮、激活下划线、供能脊线 | 每屏实色面积受控，其余退化为线/点 |
| `BRASS_GOLD` | `#cfa354` / `#f0d394` | 奇物、T3 曜金、∞ 深渊无尽、首通奖励 | 不用高饱和荧光黄 |
| `VERMILION` | `#cf2e3b` / `#eb6370` | BOSS、危险预警、失守净损、精英角标 | 不用于普通边框 |

## 二、几何、字体与构图红线

1. **硬切与细线**：45° 单向/对向微切角（`6–8px`），`1px` 建筑制图细线，角落微型 `+` 校准十字与 3 刻度标尺。
2. **疏密与水印**：战术暗版顶角/标题区使用低透明（`0.05–0.09`）巨幅编号水印（`05` / `16` / `ARMORY` / `CLEAR` / `PAUSE`），形成瑞士海报级层级。
3. **资产复用红线**：严格保留并增强全部 **Blender 3D** 资产（`bathymetry.png`、`waypoints.png`、`mod_*.png`、`enemy_*.png`、`frame_*.png`、`seal_*.png`、`emblem_*.png`）、`card_foil_rarity.gdshader`、`ae_ui_beacon_sheet.png` 及 4 张锁定原画（`home_world.png`、`bg_corridor.png`、`bg_furnace.png`、`bg_vault.png`）；`TitleIntroOverlay.gd` 与 `intro_reveal.ogv` 保持原版雪原花体与水墨转场。

## 三、AE 2024（16bpc）全链路无人物转场与 StudioKit 拟音

1. **`assets/vfx/transitions/ae_editorial_shutter.png`**（`4×4` = 16f, `1920×1080`）：基于 StudioKit `Mixkit_Ink_487_1080.mp4` + `Texturelabs_Paper_235L.jpg` + `Texturelabs_InkPaint_152L.png` 在 AE 2024 `16bpc` 渲染斜切黑曜石/骨白快门刀光 + 1px 校准线 + 克莱因锋刃，用于 `首页 ↔ 战役航图/武器图鉴`、`首页 ↔ 军械库` 与关键界面切换。
2. **`assets/vfx/transitions/ae_operation_stamp.png`**（`6×3` = 18f, `1536×768`）：AE 2024 `16bpc` 渲染战术准星锁定与水墨微环扩散，用于出击 `OPERATION // Sxx` 非阻塞开战条幅、波次/BOSS 印章与首通解锁仪式。
3. **真实实录拟音**：从 StudioKit BigSoundBank (`SWSH_Whoosh 4/7` + `MECHClik_Switch 5 / Old switch`) 母带合成 `sfx_shutter_transit.wav` 与 `sfx_op_stamp.wav`（对齐 `-16.5 dBFS RMS`，零削波、零刺耳铁砧）。
4. **无障碍降级**：所有新增转场与入场条幅严格遵守 `reduced_motion`，降级为 `<=0.12s` 轻柔淡入淡出。

## 四、各界面核心升级要点

- **首页 (`HomeScreen` / `StageHubWidget` / `HomeLandmark`)**：顶栏进度条去粗蓝框，融入轻雾骨白 `1px` 细线导轨与分段 `10` 格刻度；右列 `02/03/04` 强化 ink-splatter 护字雾度；左下/中下/右下以基准线与细十字串联。
- **战役航图 (`StageSelectOverlay` / `CampaignChart` / `CampaignDossier`)**：顶栏无框 `01 / 02` 切换配 `2px` 激活底线；海图补边缘坐标刻度（`A–F` / `01–06`）、`DEPTH` 水印并彻底拉开 `S05`、`S10`、`∞ 无尽` 间距零重叠；情报卷宗改斜切单色地形头图 + 巨幅水印关号 + 四栏等宽遥测 + `◇` 三星目标 + 博物馆标本级解锁卡。
- **武器图鉴 (`WeaponCatalogue`)**：三列极细顶线与巨幅 `06 / 06 / 04` 水印编号，暗版无框感标本行 + 斜纹锁定态 + 右下角准星展台。
- **首通仪式 / 暂停 / 军械库 / 战斗顶栏**：统一收敛至黑曜石印样体系，清除青色霓虹框；保留 `基础 + 护航 + 首通 = 实得` 明细核算；新增 `OperationEntryCard` 出击非阻塞印章条幅。
