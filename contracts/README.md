# Contracts v2.0.0 — Phase 2A 冻结接口契约（16模块 / 8奇物 / 10波+无尽 / 空间扩容 / 蓝图）

> 状态：**v2.0.0 冻结锁定（已通过 57 项数据驱动单测、9,000 局配对蒙特卡洛及双代理跨审）**
> 升级自 v1.0.0：完全保留定点数整数 `SCALE=1000`、`TICK_HZ=20`、Layered DAG 无环、SplitMix64 双流 PRNG、严格 `seq>=1` 幂等与 ASCII FNV-1a64 哈希不变量；新增棋盘扩容升级、16 模块机制词条、8 种差异化奇物词条、10 波战役 + 无尽深渊（W11+）以及 3 槽位蓝图存取命令。

## 1. v2.0.0 核心不变量与新增规则

| 规则项 | v2.0.0 冻结规范 |
| :--- | :--- |
| **版本与存档** | `contract_version = "2.0.0"`、`data_version = "2.0.0"`、`save_version = 2`（兼容迁移 `save_version = 1` 老档自动补齐 `500002=0` 与空蓝图槽） |
| **棋盘动态解锁** | 底层固定 48 格（8×6）。局外升级 `500002 阵眼解封`（Lv.0..3）决定开局 `unlocked_cells`：`Lv.0 = 3×3 (9格)`、`Lv.1 = 5×3 (15格)`、`Lv.2 = 7×4 (28格)`、`Lv.3 = 8×6 (48格)`；具体格号列表 SSOT 定义于 `data/meta_upgrades.json` |
| **DAG 拓扑扩展（仍 100% 天然无环）** | 严格 3 趟线性扫描：`Tier 0 (产源) -> Tier 1 (催化/精炼) -> Tier 2 (炮台) / Relic (奇物)`。`200002 星跃中继核` 支持 `power_reach = 2`（同时激活距离 1 与距离 2 的正交格，均需检查边界不跨行回绕且不越过棋盘边界）。所有催化光环对四邻炮台生效：`aura_dmg_bonus_milli`、`aura_haste_milli`、`aura_crit_rate_milli`、`aura_crit_dmg_milli`、`aura_armor_pen_milli`（封顶 `800` 即 80% 穿甲）、`aura_slow_milli`（取最大减速值不叠加超过 `600` 即 60%） |
| **开波副作用钩子（按格号升序执行）** | `CMD_START_WAVE` 进入 `COMBAT` 瞬间，按格号升序 `0..47` 结算：① 已激活 `200003 血祭魔炉` 扣减 `wall_hp = max(1, wall_hp - start_wave_wall_cost)`（不直接致死，保留至少 1 HP）；② 棋盘上 `300005 青铜镇魂印` 回复 `wall_hp = min(wall_max_hp, wall_hp + start_wave_wall_heal)`；③ 已激活 `200107 猩红熔炉` 叠加敌方移速加成 `enemy_speed_bonus_milli`（封顶 `600`）；④ 棋盘上 `300004 招灾铜铃` 叠加本波敌方血量加成 `enemy_hp_bonus_milli`（按刷怪时 `max_hp * (1000 + bonus) / 1000` 计算） |
| **奇物诅咒、碎裂、共鸣与禁止保险** | ① `300003 贪婪血玉`：对四邻炮台施加 `neighbor_turret_dmg_penalty_milli = -200`（乘入 `d2` 增伤乘区，增伤区下限钳位 `200` 即最低 20% 伤害）；② `300002 易碎琉璃盏`：每件奇物新增状态位 `cracked: bool`，本波内一旦触发任意 `EVT_WALL_DAMAGED`，棋盘上全部 `fragile == true` 奇物标记 `cracked = true`，结算估值折半（`* 500 / 1000`）；③ `300006 虚空星核`：`insurable == false`，对其发 `CMD_TOGGLE_INSURE` 返回 `EVT_COMMAND_REJECTED(code="RELIC_NOT_INSURABLE")`；④ `300007 双生灵璧`：撤离/保底结算时，若棋盘四邻存在至少 1 件任意其他奇物，估值额外乘 `(1000 + pair_bonus_milli) / 1000`（`+40%`） |
| **炮台新机制** | ① `target_mode`: `"FRONT"`（`lane_pos_milli` 降序、uid 升序）或 `"HIGHEST_HP"`（当前 `hp` 降序、`lane_pos_milli` 降序、uid 升序）；② `armor_pen_milli`（炮台自带 + 相邻破甲仪叠加，封顶 `800`）：`eff_def = (enemy_def * (1000 - armor_pen_milli)) / 1000` 后再走双曲线防御 `def_ratio = (1000 * K) / (eff_def + K)`；③ `slow_milli` 与 `slow_ticks`（取炮台自身与相邻霜纹仪较大减速）：命中目标更新 `slow_milli = max(old, new)` 与 `slow_ticks = max(old, new)`，每 tick 移动速度为 `max(1, speed * (1000 + wave_speed_bonus - slow_milli) / 1000)`，移动后 `slow_ticks = max(0, slow_ticks - 1)`（归零清 `slow_milli = 0`）；④ `kill_ramp_dmg_milli`（`200206 噬魂重炮`）：每次击杀敌人自身 `wave_kill_stacks = min(kill_ramp_max_stacks, wave_kill_stacks + 1)`，每波重置为 0，计入 `d2` 增伤区 |
| **10 波战役 + 无尽深渊（W11+）** | 第 1..10 波读 `data/waves.json` 静态波次；第 10 波通关后同样进入 `REWARD_PICK`（允许玩家领取第 10 波战利品 `龙渊金印` 与模块后，在 W11 `PREP` 决定以 **20.0x** 凯旋撤离，还是继续点击 `CMD_START_WAVE` 踏入无尽深渊 W11+！）。W11+ 刷怪复用第 10 波模板并按确定性整数公式递增血量/防御与撤离倍率（`mult(w) = 20000 + (w - 10) * 6500`，封顶 `85000`），波次掉落 1 件随机稀有奇物，直至玩家主动撤离或翻车 |
| **一键蓝图（3 槽位）** | `CMD_SAVE_BLUEPRINT(slot: 0..2)`：在 `PREP` 保存当前棋盘所有 `MODULE` 的 `{cell, template_id}` 列表到 `meta.blueprints[slot]`（纯布局记忆，不存奇物）；`CMD_APPLY_BLUEPRINT(slot: 0..2)`：在 `PREP` 将棋盘现有全部 `MODULE` 先安全移回 `bench`（**保留棋盘上所有奇物与保险锁不动！**），再按蓝图逐格匹配玩家当前 `bench` 中的对应 `template_id` 摆放到空且已解锁格（若该格被奇物占用或玩家缺少该模块则静默跳过，发 `EVT_BLUEPRINT_APPLIED` + `EVT_GRID_RECOMPUTED`） |
| **奖励掉落表与撤离倍率（防 W1 退化）** | `extract_multipliers_milli` 升级为 `W1=700, W2=1700, W3=3200, W4=4600, W5=6400, W6=8500, W7=11000, W8=13800, W9=16800, W10=20000`，彻底封杀“W1 零风险早撤退化策略”并平滑中后期成长节奏。奇物掉落支持每波配置权重池 `drop_relic_pool`，由 `loot_rng` 确定性抽取 |
| **回放哈希（v2 扩展）** | 延续唯一规范化 ASCII UTF-8 → FNV-1a 64-bit，前缀升为 `v2`，在每个棋盘格编码追加 `cracked:wave_kill_stacks`（空单元格为 `0:EMPTY:0:0:0:0:0:0:0:0`），在存活敌人编码追加 `slow_milli:slow_ticks`，在顶部字段追加 `meta_grid_level`（`500002` 等级） |

## 2. 新增命令与事件摘要

- 新增写命令（全部要求 `seq >= 1`）：
  - `CMD_SAVE_BLUEPRINT`: `allowed_phases = ["PREP"]`, payload `{ "slot": int(0..2) }`
  - `CMD_APPLY_BLUEPRINT`: `allowed_phases = ["PREP"]`, payload `{ "slot": int(0..2) }`
- 扩展已有命令：
  - `CMD_BUY_META_UPGRADE`: `upgrade_id` 支持 `500001`（灵纹核心刻蚀）与 `500002`（阵眼解封）
- 新增事件：
  - `EVT_BLUEPRINT_SAVED`: `{ "slot": int, "module_count": int }`
  - `EVT_BLUEPRINT_APPLIED`: `{ "slot": int, "placed_count": int, "skipped_count": int }`
  - `EVT_RELIC_CRACKED`: `{ "cell": int, "instance_id": int }`
  - `EVT_WALL_HEALED`: `{ "amount": int, "wall_hp": int, "wall_max_hp": int }`
- 新增错误码：
  - `RELIC_NOT_INSURABLE`、`INVALID_BLUEPRINT_SLOT`、`BLUEPRINT_EMPTY`、`UNKNOWN_UPGRADE_ID`
