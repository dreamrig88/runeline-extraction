# 领域规则 03：美术与音频圣经（防混用铁律）

> 适用目录：`assets/`、`tools/gen_*`、`tools/_legacy_archive/`（Antigravity 独占）。核心目标：锁死现行统一美学，彻底杜绝历史三代风格混用或脚本误覆盖精修原画。

## 1. 现行唯一视觉与音频基调（`klein-editorial-snow-v3`）

本项目历经 3 轮美术大改，**现行且唯一允许延续的美学标准**如下：

1. **三段式雪原开场**：纯雪白封面 + 金属寒霜英式 Copperplate 花斜体字（`title_runeline_italic.png`）+ 2.50 秒变速积雪消融着色器（`snow_submersion.gdshader`）自然过渡到开阔雪原主界面。
2. **主界面与战斗场景**：**克莱因蓝 × 档案纸白 × 版画网点（Risograph / Halftone）× 拉丝钛金属**（搭配 `film_grain_overlay.gdshader` 与 `metallic_plaque.gdshader`），以建筑几何巨构与档案杂志排版为核心，**严禁引入写实/二次元人物立绘**。
3. **图标与敌人矢量规范**：
   - 模块 / 奇物 / 保险锁图标：256×256 实体物理机械、科学仪器与古物图鉴版画手绘墨线 SVG（粗黑外轮廓 + 机械排线 + 纸白立体面 + 克莱因蓝/冷金/朱红点缀），**严禁紫金卡通厚涂风或泛光 AI 味**。
   - 敌人使用冷银、深墨与克莱因蓝网点分版的透明 PNG，向左侧城门推进。主炮朝右，旧 SVG 仅留作导入缺失时的备用。
4. **音频规范（3 首 BGM + 19 条 SFX）**
   - 制作人提供 Gemini Lyria 3.5 原曲。按下表裁取首尾有效段（10 ms 窗，约 −45 dBFS），重采样后将尾部以等功率正弦、余弦曲线叠入开头，移除重复段。在交叠区选择双声道低振幅点作为文件起点，保留战斗前奏。
   - 母带采用 44.1 kHz 立体声、128 kbps MP3。联动双声道限峰，编码后回读核对综合 RMS 约 −16 dBFS、峰值 ≤ −1.5 dBFS，确认引擎解码跨过接缝无静默。
   - `AudioManager` 流式播放，导入和运行时均启用循环。切换界面时进行 1.35 秒等功率交叉淡化，零权重即停播。风雪开始时切到主页，战斗从备战延续到结算。
   - 单线程 H5 的 `audio/driver/output_latency.web` 设为 340 ms，给低帧率下的音乐流留出缓冲。音乐切换和静音会有相应延迟。短音效沿用 WebAudio 样本播放，桌面端沿用默认缓冲。
   - `tools/gen_audio.py` 只生成 19 条 44.1 kHz 风雪与机械拟音（金属棘轮、齿轮卡扣、晶体共振、低频风压）。
   - **绝对红线：严禁使用廉价正弦波/方波电子哔哔声（electronic beeps）**。

| 场景 | 文件（`assets/audio/`） | 原曲保留段（秒） | 交叠（秒） | 播放增益 |
| :--- | :--- | ---: | ---: | ---: |
| 雪原封面 | `bgm_title_serene.mp3` | 0.97–165.12 | 3.50 | −10 dB |
| 主页及弹窗 | `bgm_home_scifi.mp3` | 0.12–201.42 | 3.45 | −9 dB |
| 深渊战斗 | `bgm_battle_epic.mp3` | 0.83–167.40 | 3.40 | −8 dB |

## 2. 资产分级与防混用边界（以 `assets/ASSET_MANIFEST.json` 为准）

### A. 受 SHA-256 锁定的 4 张精修原画（严禁任何脚本自动覆盖）
| 资产路径 | 来源提交 | 用途 |
| :--- | :---: | :--- |
| `assets/art/home_world.png` | `folio-a03` | 《众生行记 · Folio / A03_蓝窗标本》克莱因蓝展窗 × 渊海灵鲸主页精修原画 |
| `assets/art/bg_corridor.png` | `140bfd6` | W1–W3 战斗场景大师级 Risograph 精修原画 |
| `assets/art/bg_furnace.png` | `140bfd6` | W4–W7 战斗场景大师级 Risograph 精修原画 |
| `assets/art/bg_vault.png` | `140bfd6` | W8–W10+ 战斗场景大师级 Risograph 精修原画 |

*`tools/check_project.py --quick` 每次都会校验这 4 张图的 SHA-256，任何意外覆盖会立刻报错拦停。*

### B. 现行唯一允许使用的 6 个生成器（位于 `tools/` 根目录）
| 生成器脚本 | 负责产出范围 |
| :--- | :--- |
| `tools/gen_title_calligraphy.py` | `assets/art/title_runeline_italic.png`、`assets/art/home_title_emblem.png` |
| `tools/gen_icons_editorial.py` | `assets/icons/mod_*.svg`、`relic_*.svg`、`vault_lock.svg`（25 枚） |
| `tools/gen_enemies_plp.py` | `assets/enemies/enemy_*.svg`（10 枚） |
| `tools/gen_audio.py` | `assets/audio/sfx_*.wav`（19 条） |
| `tools/gen_comfy_textures.py` | `assets/textures/snow_*.png`（2 张无缝贴图）与 `assets/art/home_layers/layer_0..3.png`（4 层 2.5D 主页透明层） |
| `tools/gen_comfy_combat_sprites.py` | `assets/art/combat/enemy_400001.png` 至 `enemy_400010.png`，以及 `prism_railgun.png` |

#### M3-A 战斗精灵复验

- 以 `data/waves.json` 的敌人 ID 为准。灰烬巡犬、青铜守俑、瘴雾潜影、鎏金刑官、黑曜重甲傀、深渊镇守者、赤影疾行鬼、蚀纹重骑为 256²，炼炉巨像与主炮为 384²，龙渊守库尊主为 512²。
- 生成器使用现行 `ComfyClient` 与 `COMFY_URL`，本地 NoobAI-XL 生成 896² 白底稿，BiRefNet 分离前景，去除纸白与镂空残留，FolioPlate 加网，银墨与 #0E2EFF 专色合成。按包围盒居中，长边留约 9% 单边空白。失败换种子，每次最多三张候选。
- 在有 Pillow 和 NumPy 的环境运行 `python tools/gen_comfy_combat_sprites.py --check` 离线验证 RGBA、尺寸、15%–72% 覆盖率、边距与白块。指定 `--only 400001` 可单独重做巡犬，主炮编号用 0。生成后检查剪影、朝向及炮口定位，关闭本次运行的服务。受击白闪用 `assets/shaders/combat_flash.gdshader`。

### C. 已物理隔离的 6 个淘汰脚本（严禁运行）
全部已移入 `tools/_legacy_archive/`：`comfy_art_pipeline.py`、`gen_art_2a_pack.py`、`gen_icons_v2a.py`、`gen_art_plp_scenes.py`、`gen_icons_plp.py`、`gen_art_klein_scenes.py`。
- **绝不允许**将它们移回 `tools/` 根目录、在 `tools/` 根目录新建未登记的 `gen_*.py`，或直接执行归档区脚本。

### D. 历史残留贴图（已清理）
- 原旧时代残留图 `agent_01_neutral.png`、`cover_monolith.png`、`cover_workshop.png` 及其死代码引用 `_hub_agent_tex` 已于 `M1-4` 经制作人确认全面清理出 `assets/art/`（现行 `legacy_assets` 为空）。

## 3. 新增或替换美术/音频资产的标准 4 步 SOP

1. **风格对齐**：确认新资产严格符合第 1 节现行美学基调（严禁混入 Era 1 暗黑鎏金人物或 Era 2 纯灰蓝图）。
2. **正确产出**：图标/敌人/标题/音效/ComfyUI 贴图仅修改并运行对应的 6 个现行生成器；精修原画须经制作人视觉确认后再落盘。
3. **同步登记台账**：在 `assets/ASSET_MANIFEST.json` 中登记新增文件或更新对应模式；若制作人明确批准替换 4 张精修原画之一，必须同步更新其 `sha256`、`provenance_commit` 并在 commit message 说明视觉变更理由。
4. **导入与门禁**：运行 `python tools/check_project.py`（含 Godot `--import` 生成 `.import` 缓存与清单全检），确认 0 未登记资产、0 悬空引用、0 哈希冲突后再提交。
