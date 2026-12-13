# 双 AI 协同开发宪章 — 《灵纹产线：深渊撤离》

本项目由 **制作人（用户，负责终审与验收）**、**Antigravity（Gemini 4 Neon，总控架构师/策划/表现层/集成/验收）** 与 **Codex（GPT-6.3-Astra，首席仿真内核工程师/数值压测/代码审计）** 联合研发。

## 1. 目录物理独占边界（铁律）

| 目录 | 独占写入方 | 约束说明 |
| :--- | :--- | :--- |
| `sim/` | **Codex 独占** | 纯 `RefCounted` 确定性逻辑核，严禁引用 `Node` / `SceneTree` / `Engine.get_frames_per_second()` 或浮点不确定性 |
| `tests/` & `tools/balance/` | **Codex 独占** | 确定性单测、回放哈希校验、万局 Headless 蒙特卡洛数值压测脚本 |
| `scenes/` & `ui/` | **Antigravity 独占** | 全部 `.tscn`、交互与 `.gdshader`；`.tscn` 严格单写，`.uid` 必须与源文件成对提交 |
| `assets/` & `data/` & `platform/` & `docs/` | **Antigravity 独占** | 美术/音频资产、SSOT JSON 配表、平台适配层、策划文档与导出配置 |
| `contracts/` | **双 AI 共同审阅** | 冻结 Command / Event / Save Schema 与定点数规范；变更须双方审阅且生产方、消费方、样例同 PR 更新 |

## 2. 工程与设计底线

1. **所有数值遵循定点数整数（`FIXED_SCALE = 1000`）**：严禁在 `sim/` 核心伤害、急速冷却、概率判定、经济结算中使用 `float`。
2. **DAG 分层无环原则**：48 格棋盘仅允许能量边从 `TIER_0_SOURCE` -> `TIER_1_CATALYST` -> `TIER_2_TURRET`（或 `TIER_1_REFINER` -> `RELIC`）单向传导，天然无环。
3. **配表 6 位 ID 永不复用**：`10xxxx` 货币、`20xxxx` 模块、`30xxxx` 奇物、`40xxxx` 敌人/波次、`50xxxx` 局外升级、`60xxxx` 全局规则。
4. **MVP 防范围蔓延铁律（Phase 1）**：仅实现 1x1 单格摆放、6 种模块、1 种奇物、1 种精炼、2 格保险箱、3 波撤离、1 条局外永久升级线；严禁提前加入旋转、多格形状、框选蓝图、自动挂机、刷店套利、多代行者规则。

## 3. 每次合并主干前的 CI 四连闸门

```powershell
# 1. 配表主键/外键/ID分段/边界自动校验
python tools/validate_data.py

# 2. Godot 4.7.2 无头导入检查
& "E:\Edge下载\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import

# 3. 内核单测与万局蒙特卡洛压测（Phase 1 起启用）
& "E:\Edge下载\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://tests/run.gd -- --runs=10000

# 4. 三端导出回归（导出模板就绪后全量启用）
# --export-release "Windows Desktop" / "Web" / "Android"
```
