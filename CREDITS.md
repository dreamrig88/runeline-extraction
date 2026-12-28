# 致谢与第三方许可说明（CREDITS）

《灵纹产线：深渊撤离》（RuneLine: Greedy Extraction）当前版本 `v2.5.0`。本文件列明项目构建所依赖的引擎、工具链、开源字体、CC0 材质及原创视听资产来源；完整资产登记与受保护原画校验见 `assets/ASSET_MANIFEST.json`。

## 1. 游戏引擎与开源软件

- **Godot Engine 4.7.2**（`GL Compatibility` / WebGL 2 渲染后端）— MIT License（https://godotengine.org/license/）
- **Python 3.11+** — 数据校验、工具脚本与 CI 守卫（PSF License）

## 2. 3D 渲染与动效制作工具

- **Blender 5.3.0**（Cycles OPTIX 正交烘焙）— 用于产出 `assets/art/board_c/`、`assets/art/fortress_c/`、`assets/cards/`、`assets/modules/` 与 `assets/relics/` 的 3D 工业部件、武装模块、奇物与卡框资产。
- **Adobe After Effects 2024**（16bpc 合成）— 用于制作 `assets/vfx/` 激光命中/UI 信标/策令翻牌/战后开仓序列帧以及 `assets/dive/intro_reveal.ogv` 封面入场转场。

## 3. 字体许可

- **DeskSansSC**（`assets/fonts/DeskSansSC.ttf`）— 基于 Adobe Source 字体家族（Copyright 2014–2021 Adobe, http://www.adobe.com/），遵循 **SIL Open Font License, Version 1.1**，完整许可文本见 `assets/fonts/OFL.txt`。

## 4. CC0 与材质参考来源

- **ambientCG（CC0 1.0 Public Domain）**：M7 军械库与卡面 PBR 衍生纹理参考自 `Metal059A`、`Metal048A`、`Metal009`、`Metal051A`、`Foil002`、`Ice003`。
- **StudioKit / Texturelabs 与 CC0 实拍素材**：`assets/textures/ui_titanium_grain.png` 与 `assets/textures/ui_editorial_fiber.png` 衍生自 `Texturelabs_Metal_247L` / `Texturelabs_Paper_235L`；入场转场叠加层使用了 `Texturelabs_InkPaint_152L` / `InkPaint_342L`、Mixkit 水墨素材、Pexels 散景/光柱及 CC0 霜晶纹理（离线合成后压制为 `.ogv`）。

## 5. 原创美术、音频与生成资产

- **受保护精修原画（SHA-256 锁定）**：`assets/art/home_world.png`、`assets/art/bg_corridor.png`、`assets/art/bg_furnace.png`、`assets/art/bg_vault.png`（项目定制版画原画）。
- **程序化与本地辅助管线资产**：`assets/art/combat/`（10 种敌人与棱镜主炮）及 `assets/art/home_layers/`（4 层视差层）经本地 ComfyUI（`NoobAI-XL` + `BiRefNet` + `FolioPlate`）管线产出；封面与主页标题字标由 `tools/gen_title_calligraphy.py` 生成；`assets/icons/vault_lock.svg` 由 `tools/gen_icons_editorial.py` 生成。
- **音频资产**：
  - 音效（`assets/audio/sfx_*.wav`）：由 `tools/gen_audio.py` 使用 44.1 kHz 物理声学建模合成。
  - 背景音乐（`assets/audio/bgm_title_serene.ogg`、`bgm_home_scifi.ogg`、`bgm_battle_epic.ogg`）：项目专用循环音轨（M12 已由 MP3 重编码为 OGG 缩减体积）。
  - 品牌图标（`icon.svg`）：《灵纹产线：深渊撤离》原创鲸骨罗盘标志。

## 6. 许可声明维护

若后续版本新增外部开源库、商用/CC 音画素材或字体，须在合入前同步更新本文件、`assets/ASSET_MANIFEST.json` 及对应许可证文本。
