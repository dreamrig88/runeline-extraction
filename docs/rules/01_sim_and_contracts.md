# 领域规则 01：仿真内核、配表与契约铁律

> 适用目录：`sim/`、`tests/`、`tools/balance/`（Codex 独占）；`contracts/`（双 AI 共审）；`data/`（Antigravity 维护，修改须通知 Codex 联合校验）。

## 1. 仿真内核物理隔离（`sim/`）

1. **纯 `RefCounted` 零场景依赖**：`sim/` 下所有脚本（`sim_rng.gd`、`grid_dag.gd`、`sim_world.gd` 及后续拆分子类）必须继承 `RefCounted`，严禁出现 `extends Node`、`Node2D`、`Control`、`SceneTree`、`get_tree()`、`Engine.get_frames_per_second()`。
2. **跨端位级确定性**：
   - 固定仿真步长 `TICK_HZ = 20`（每 tick 50 ms），核心时钟由宿主推进，内核不读取 `Time.get_*` 或 `OS.get_*`。
   - 所有战斗伤害、攻速急速、暴击、防御减免、经济估值、撤离倍率与无尽成长一律使用**千分位定点数整数（`FIXED_SCALE = 1000`）**，乘法后立即整除 `1000`。
   - 严禁在 `sim/*.gd` 中声明浮点类型注解（`: float`、`-> float`）或使用 `float(...)` 强转；**唯一允许的边界例外**是 `sim_world.gd` 中文件入口反序列化函数 `_normalize_json` 使用 `TYPE_FLOAT` / `absf` 将 Godot JSON 解析出的整型数值还原为 `int`。
3. **双流确定性 PRNG**：所有随机判定必须通过 `sim_rng.gd` 的 SplitMix64 双独立流（战斗流与战利品流）完成，严禁调用引擎全局 `randf()`、`randi()`、`randomize()`。
4. **预览只读不污染状态**：悬停预览（`CMD_PREVIEW_PLACEMENT`）复用 `grid_dag.gd` 同一套三趟求值逻辑，但严禁消费 PRNG、严禁修改棋盘状态，且满盘 48 格 P99 耗时须低于 1 ms。

## 2. 拓扑、命令与存档契约（`contracts/`）

1. **Layered DAG 三趟无环**：底层固定 8×6（48 格，索引 `0..47`），严格按 `Tier 0 (产源) -> Tier 1 (催化/精炼) -> Tier 2 (炮台) / Relic (奇物)` 单向三趟线性扫描；`power_reach = 2`（如星跃中继核）必须做边界防跨行回绕检测。
2. **写命令严格幂等**：除 `CMD_PREVIEW_PLACEMENT` 外的全部写命令必须携带单调递增的 `seq >= 1`，重复 `seq` 返回 `EVT_COMMAND_REJECTED(code="DUPLICATE_SEQ")`，绝不重复改状态。
3. **SaveV3 兼容与文件名约定**：
   - `contracts/save_v1.schema.json` **刻意保留原文件名**以兼容现有校验脚本与外部工具，其内部已升级为 `save_version = 3`（V2 保留并验证旧日志再续局，自动迁移 `save_version = 1` 老档：补齐 `500002=0` 与空蓝图槽，丢弃不兼容旧局内进度）。
   - 读档必须先校验去除 `checksum` 后的规范化 JSON 的 FNV-1a 64-bit 摘要，再在隔离世界回放核对命令数、回放哈希与蓝图后才恢复主世界；失败返回 `SAVE_CORRUPTED` 且绝不污染内存。
4. **契约变更同批次同步铁律**：
   - 任何修改 `contracts/commands.schema.json`、`events.schema.json`、`save_v1.schema.json` 或 `contracts/README.md` 的变更，必须经双 AI 审阅并由制作人确认。
   - 同一批次必须同时更新：① Schema 与 `example`；② `sim/` 生产与消费逻辑；③ `scenes/`/`ui/` 调用方；④ `tests/` 覆盖单测；⑤ 若涉及版本号变动，同步更新 `AGENTS.md` 顶部 `governance-meta`。

## 3. SSOT 配表规范（`data/`）

1. **严禁出现浮点数**：`data/*.json` 与 `contracts/*.schema.json` 全表所有数值字段必须为整数（千分位定点数），由 `tools/validate_data.py` 强制拦截。
2. **6 位主键 ID 永不复用**：新增条目只递增分配新 ID，严禁复用已废弃 ID：
   - `100001–109999`：`data/currencies.json`（货币）
   - `200001–209999`：`data/modules.json`（`2000xx` Tier0、`2001xx` Tier1、`2002xx` Tier2）
   - `300001–309999`：`data/relics.json`（奇物与精炼曲线）
   - `400001–409999`：`data/waves.json`（敌人原表与波次刷怪脚本，主外键分离）
   - `500001–509999`：`data/meta_upgrades.json`（局外永久升级，扩容格集合必须严格超集递增）
   - `600001–609999`：`data/rules.json`（全局常数、初始解锁掩码、保险箱、PRD 表、撤离倍率）
3. **版本对齐**：6 张数据表的 `data_version` 必须完全一致，并与 `contracts/*.schema.json` 的 `contract_version` 及 `AGENTS.md` 顶部 `governance-meta` 保持一致。

## 4. 校验门槛

改动 `sim/`、`data/`、`contracts/`、`tests/` 后，必须跑通：
- 静态与配表强检：`python tools/check_project.py --quick`
- 引擎无头导入与全量单测：`python tools/check_project.py`
- 涉及数值或波次/掉落表调整时，必须额外跑通五策略 15,000 局蒙特卡洛压测：`python tools/check_project.py --runs 3000`（无异常种子、无策略退化漏洞方可合并）。
