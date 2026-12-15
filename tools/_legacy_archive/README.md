# 历史美术脚本归档区（严禁直接运行）

> **严重警告：严禁任何 AI 代理或开发者直接运行本目录下的任何脚本！**
> 直接执行这些脚本会覆盖现行精修原画（`140bfd6` Risograph 战斗背景、`dd63425` 雪原主界面）或 `9f9d788` 实体物理版画图标，导致严重的美术风格混用与画面回退。

本目录仅作为历史方案与视觉演进参考留档。现行美术与音频规范见 `docs/rules/03_art_and_audio_bible.md`，资产台账见 `assets/ASSET_MANIFEST.json`。

## 已归档淘汰脚本清单

| 脚本文件名 | 历史世代 | 淘汰原因 |
| :--- | :--- | :--- |
| `comfy_art_pipeline.py` | Era 1（暗黑厚涂 ComfyUI） | 早期暗黑厚涂与人物立绘管线，已全面替换为极地风雪 × 克莱因蓝版画体系 |
| `gen_art_2a_pack.py` | Era 1（暗黑鎏金新中式） | 早期暗黑鎏金背景与 `agent_01_neutral.png` 立绘裁切脚本，现行主页已去人物化 |
| `gen_icons_v2a.py` | Era 1（暗黑鎏金新中式） | 旧版暗黑鎏金图标生成器，已被 `tools/gen_icons_editorial.py` 取代 |
| `gen_art_plp_scenes.py` | Era 2（点·线·面黑白银灰） | 过渡期黑白银灰场景与 `cover_monolith.png` 生成器，已被精修 Risograph 原画取代 |
| `gen_icons_plp.py` | Era 2（点·线·面工业蓝图） | 过渡期工业蓝图图标生成器，已被 `tools/gen_icons_editorial.py` 取代 |
| `gen_art_klein_scenes.py` | Era 2.5（程序生成克莱因蓝场景） | 其输出的 `bg_corridor/bg_furnace/bg_vault.png` 已被 `140bfd6` 精修 Risograph 原画取代 |

## 现行唯一允许使用的 4 个生成器（位于 `tools/` 根目录）

1. `tools/gen_title_calligraphy.py` — 标题与主页徽标花体字
2. `tools/gen_icons_editorial.py` — 25 枚实体物理版画 SVG 图标
3. `tools/gen_enemies_plp.py` — 10 种机械墨影敌人 SVG 模型
4. `tools/gen_audio.py` — 44.1kHz 物理建模极地风雪与机械拟音
