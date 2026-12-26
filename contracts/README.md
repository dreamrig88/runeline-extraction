# Contracts v2.3.0 — Phase 2A 冻结接口契约（16模块 / 8奇物 / 8铭印策令 / 10波+无尽 / 空间扩容 / 蓝图）

> M6 · 兼容 2.2.0 / 2.1.0 SaveV3、SaveV2 局内命令日志与 SaveV1 局外进度。
> 升级自 v2.2.0：完全保留定点数整数 `SCALE=1000`、`TICK_HZ=20`、Layered DAG 无环、SplitMix64 PRNG 隔离、严格 `seq>=1` 幂等与 ASCII FNV-1a64 哈希不变量；新增 M6「铭印策令」单池热循环卡牌系统（`data/cards.json`，Pure 8 卡全覆盖 16/16 模块，`CMD_PLAY_CARD`、7 类卡牌事件、12 项拒发码与 `|M6:` 状态哈希尾段）。

## 1. v2.3.0 核心不变量与新增规则

| 规则项 | v2.3.0 冻结规范 |
| :--- | :--- |
| **版本与存档** | `contract_version = "2.3.0"`、`data_version = "2.3.0"`、`save_version = 3`（兼容迁移 `save_version = 1` 老档自动补齐 `500002=0` 与空蓝图槽；兼容 `2.0.0`/`2.1.0`/`2.2.0` 局内回放） |
| **棋盘动态解锁** | 底层固定 48 格（8×6）。局外升级 `500002 阵眼解封`（Lv.0..3）决定开局 `unlocked_cells`：`Lv.0 = 3×3 (9格)`、`Lv.1 = 5×3 (15格)`、`Lv.2 = 7×4 (28格)`、`Lv.3 = 8×6 (48格)`；具体格号列表 SSOT 定义于 `data/meta_upgrades.json` |
| **DAG 拓扑扩展（仍 100% 天然无环）** | 严格 3 趟线性扫描：`Tier 0 (产源) -> Tier 1 (催化/精炼) -> Tier 2 (炮台) / Relic (奇物)`。`200002 星跃中继核` 支持 `power_reach = 2`（同时激活距离 1 与距离 2 的正交格，均需检查边界不跨行回绕且不越过棋盘边界）。所有催化光环对四邻炮台生效：`aura_dmg_bonus_milli`、`aura_haste_milli`、`aura_crit_rate_milli`、`aura_crit_dmg_milli`、`aura_armor_pen_milli`（封顶 `800` 即 80% 穿甲）、`aura_slow_milli`（取最大减速值不叠加超过 `600` 即 60%） |
| **开波副作用钩子（按格号升序执行）** | `CMD_START_WAVE` 进入 `COMBAT` 瞬间，按格号升序 `0..47` 结算：① 已激活 `200003 血祭魔炉` 扣减 `wall_hp = max(1, wall_hp - start_wave_wall_cost)`（不直接致死，保留至少 1 HP）；② 棋盘上 `300005 青铜镇魂印` 回复 `wall_hp = min(wall_max_hp, wall_hp + start_wave_wall_heal)`；③ 已激活 `200107 猩红熔炉` 叠加敌方移速加成 `enemy_speed_bonus_milli`（封顶 `600`）；④ 棋盘上 `300004 招灾铜铃` 叠加本波敌方血量加成 `enemy_hp_bonus_milli`（按刷怪时 `max_hp * (1000 + bonus) / 1000` 计算） |
| **奇物诅咒、碎裂、共鸣与禁止保险** | ① `300003 贪婪血玉`：对四邻炮台施加 `neighbor_turret_dmg_penalty_milli = -200`（乘入 `d2` 增伤乘区，增伤区下限钳位 `200` 即最低 20% 伤害）；② `300002 易碎琉璃盏`：每件奇物新增状态位 `cracked: bool`，本波内一旦触发任意 `EVT_WALL_DAMAGED`，棋盘上全部 `fragile == true` 奇物标记 `cracked = true`，结算估值折半（`* 500 / 1000`）；③ `300006 虚空星核`：`insurable == false`，对其发 `CMD_TOGGLE_INSURE` 返回 `EVT_COMMAND_REJECTED(code="RELIC_NOT_INSURABLE")`；④ `300007 双生灵璧`：撤离/保底结算时，若棋盘四邻存在至少 1 件任意其他奇物，估值额外乘 `(1000 + pair_bonus_milli) / 1000`（`+40%`） |
| **炮台新机制** | ① `target_mode`: `"FRONT"`（`lane_pos_milli` 降序、uid 升序）或 `"HIGHEST_HP"`（当前 `hp` 降序、`lane_pos_milli` 降序、uid 升序）；② `armor_pen_milli`（炮台自带 + 相邻破甲仪叠加，封顶 `800`）：`eff_def = (enemy_def * (1000 - armor_pen_milli)) / 1000` 后再走双曲线防御 `def_ratio = (1000 * K) / (eff_def + K)`；③ `slow_milli` 与 `slow_ticks`（取炮台自身与相邻霜纹仪较大减速）：命中目标更新 `slow_milli = max(old, new)` 与 `slow_ticks = max(old, new)`，每 tick 移动速度为 `max(1, speed * (1000 + wave_speed_bonus - slow_milli) / 1000)`，移动后 `slow_ticks = max(0, slow_ticks - 1)`（归零清 `slow_milli = 0`）；④ `kill_ramp_dmg_milli`（`200206 噬魂重炮`）：每次击杀敌人自身 `wave_kill_stacks = min(kill_ramp_max_stacks, wave_kill_stacks + 1)`，每波重置为 0，计入 `d2` 增伤区 |
| **10 波战役 + 无尽深渊（W11+）** | 第 1..10 波读 `data/waves.json` 静态波次；第 10 波通关后同样进入 `REWARD_PICK`（允许玩家领取第 10 波战利品 `龙渊金印` 与模块后，在 W11 `PREP` 决定以 **护航 20.0x、未护航 1.0x** 凯旋撤离，还是继续点击 `CMD_START_WAVE` 踏入无尽深渊 W11+！）。W11+ 刷怪复用第 10 波模板并按确定性整数公式递增血量/防御与撤离倍率（`mult(w) = 20000 + (w - 10) * 6500`，封顶 `100000`），波次掉落 1 件随机稀有奇物，直至玩家主动撤离或翻车 |
| **一键蓝图（3 槽位）** | `CMD_SAVE_BLUEPRINT(slot: 0..2)`：在 `PREP` 保存当前棋盘所有 `MODULE` 的 `{cell, template_id}` 列表到 `meta.blueprints[slot]`（纯布局记忆，不存奇物）；`CMD_APPLY_BLUEPRINT(slot: 0..2)`：在 `PREP` 将棋盘现有全部 `MODULE` 先安全移回 `bench`（**保留棋盘上所有奇物与保险锁不动！**），再按蓝图逐格匹配玩家当前 `bench` 中的对应 `template_id` 摆放到空且已解锁格（若该格被奇物占用或玩家缺少该模块则静默跳过，发 `EVT_BLUEPRINT_APPLIED` + `EVT_GRID_RECOMPUTED`） |
| **撤离倍率** | W1=1000, W2=1700, W3=3200, W4=4600, W5=6200, W6=8000, W7=10200, W8=12800, W9=15800, W10=20000。仅随阵获胜的奇物享受当期倍率。|
| **回放哈希** | V3 前缀依次为 v3、契约版、数据版、旧命令前缀长度，再按 V2 顺序编码。阵眼奇物追加 acquired_wave:escort_waves:peak_refine，暂存奇物追加 cracked:acquired_wave:escort_waves:peak_refine。|

### M6 铭印策令（卡牌 × 塔防融合 · AAA 定案）

- **解锁与纯 8 卡全覆盖**：`card_rules`（ID `600002`，见 `data/cards.json`）定义 `unlock_wave = 2`（首局 W1 专注布阵与过载阀，老档 `stats.runs_started > 1` 或已通过波次 `>= 1` 时 W1 即解锁）。Pure 8 核心策令（`700001..700302`，无 `700301`）通过 `source_template_ids` 精确覆盖全部 16/16 模块；开波按 `cell 0..47` 升序为已通电且未离线模块生成本波牌库（单卡上限 `max_copies_per_card = 2`），起手 `opening_hand = 3` 张 + `1` 张 Next 预览。
- **单池热循环与红区强化**：唯一资源为现有 `overload.heat`（`0..1000`）。每 tick 自然散热喂养抽牌 `cool_acc += min(heat, 2)`（冷态 `heat == 0` 兜底 `idle_cool_per_tick = 1`），常规波每满 `draw_cool_milli = 300` 抽 1 张，20 秒归航终局翻倍为 `draw_cool_milli_extraction = 150`。**泄压牌（`heat_delta_milli < 0`）需 `heat >= 150` 且倒掉的热量绝不计入 `cool_acc`**；升温牌在 `heat + delta >= 1000` 时拒发 `CARD_OVERHEAT`（卡牌永不触发熔断）。当 `heat >= 550`（`redline_heat_milli`）时触发红区「炽」强化效果。
- **统一爆发乘区与独立随机流**：卡牌增伤与过载共享加法爆发槽 `surge = clampi(1000 + (850 if overloaded else 0) + card_d2_bonus_milli, 200, 2250)`（`surge_cap_milli = 2250`，不出牌时与 M5 `1850` 逐位一致）。`CRIT_FORCE_NEXT` 仍消耗 1 次 `combat_rng.next_milli()` 且不改 `prd_miss_count`。`WALL_COST` 要求 `wall_hp - cost >= 1`（不足返 `CARD_WALL_TOO_LOW`），扣血不触发 `EVT_WALL_DAMAGED` 且不碎 `300002 易碎琉璃盏`。`card_rng` 为独立 SplitMix64 洗牌流，零污染 `combat_rng`/`loot_rng`。
- **操作、回炉与宿主子弹时间**：`CMD_PLAY_CARD` 仅限 `COMBAT`，带全局冷却 `card_gcd_ticks = 20`；`target_type = "RECYCLE"` 弃牌并立即补抽（`+150` 热 + `recycle_cooldown_ticks = 60`）；`target_type = "ENEMY"` 传整数 `target_enemy_uid` 与 `target_lane_milli`（目标阵亡按最近 `lane_pos_milli` 确定性回退）。宿主按住瞄准启用 `aim_time_scale_milli = 150`（`0.15x`）、单次上限 `aim_max_real_ms = 3000`（纯表现节流，零影响仿真步进）。
- **状态哈希与 SaveV3 向后兼容**：`2.3.0` 状态哈希在 `|M5:...` 尾部追加 `|M6:` 段（含 `card_rng`、`cool_acc`、`next_uid`、`next_fx`、`gcd`、`recycle_cd` 与 `H:/D:/X:/F:/W:` 状态，无 `I:` 免疫段）。`save_version` 维持 `3`；读取 `2.2.0` SaveV3 时按 M5 哈希隔离验证，`CMD_TRIGGER_OVERLOAD` 放行 `2.2.0/2.3.0`，`CMD_PLAY_CARD` 仅放行 `2.3.0`。

### M5 交战操作与归航

- `CMD_TRIGGER_OVERLOAD` 仅在 COMBAT（含归航）可用。传入 `{"cell":11}` 或 `{"source_cell":11}` 二选一，日志统一记 cell。按格号升序遍历产源，只跟随实际通电的有向边。取能同时到达点选格和至少一门炮的第一个产源。共享炮台不反向导通相邻产源，整条支路的格号升序输出。
- 各场交战初始热量 0，共享 3 次。触发加 450，冷却从触发起算 80 tick。接下来 60 tick 支路炮台在杀敌成长后、暴击前将 d2 乘 1850 再整除 1000。每 tick 攻击后散热 2。触发、到期或提前离场分别派发 EVT_OVERLOAD_TRIGGERED、EVT_OVERLOAD_ENDED。基础 DPS 不计瞬时加成，炮击事件的 overloaded 标记本发状态。
- 碰到 1000 时封顶并消耗一次，触发 EVT_OVERLOAD_BURNOUT，取消这次增伤。仅将该支路最低阶、同阶最小格号的非产源模块临时从 DAG 求值中排除，不动实物和保险。离线精炼器本波不产出。波末结算精炼后、进入奖励或结算前恢复。例为第 0、80、160 tick 连按会熔断，第三次延至第 176 tick 则安全。无火力支路、冷却中、无剩余次数均拒绝且不改变状态。
- 战役在 W2、4、6、8、10 后、无尽每两波后，领奖进入 PREP 才有 extract_available。next_extract_wave 表示严格晚于当前已通过波数的下一窗口。未开启返回 EXTRACT_NOT_AVAILABLE。估值只反映当前或下一波阵型，无损情况下的参考值不代表信标已开启。
- `CMD_EXTRACT` 进入 COMBAT 子状态 extraction_active，wave 指向已完成波次。EVT_EXTRACTION_STARTED 给出时长与阵眼奇物数。快照 extraction_ticks_left 从 400 递减，20 Hz 单倍速。重置炮台与过载，不重复触发开波扣血或回血，保留场上移速与血量修正。
- 复用已完成波次的普通敌人池，无尽复用 W10 并叠加原无尽成长。每 100 tick 切换下一批，从每段首 tick 开始每隔 16、15、13、11 tick 出兵。沿用铜铃后再乘归航生命系数，W2 至 W10 依次为 500、750、1000、1250、1500 千分位。移速额外增加 250 千分位，每件阵眼奇物再加 35，负重加成封顶 210。
- 每 tick 先结算破门，再判断时间。城门失守按 FAILED_VAULT_ONLY 保底。守满 400 tick 清场，已过 W10 为 EXTRACTED_FULL，否则 EXTRACTED_EARLY。归航是带出条件，**不增加 completed_waves、escort_waves、精炼或奖励**。EVT_RUN_ENDED.combat.extraction 标识归航结算。全程沿用 M4 逐件计价。
- 2.2.0 状态哈希在原尾部追加 `|M5:`，依次用冒号串联旧瞬结标志、归航激活、负重件数、剩余归航 tick、热量、剩余次数、冷却、强化剩余 tick、源格、离线格、逗号分隔的支路格号。布尔值编码为 0 或 1，无目标格为 -1。派生的窗口、风险和时长由波数、热量和版本配表确定。
- SaveV3 继续复用命令日志。宿主交战期间不覆盖备战档。2.1.0 按原版哈希隔离验证。只有以 CMD_EXTRACT 结束的旧结算单沿用即时结算，重存附带 instant_receipt。普通旧局续玩时执行新窗口规则。V2 旧抽样前缀与此标志独立。

### M4 逐件计价与迁移

- 奇物领取时 acquired_wave 为已通过的波数，escort_waves、peak_refine 初值为 0。胜利只给阵眼奇物加一次护航，精炼后更新峰值。卸回只清保险，暂存期间不累计护航，结算时不带出。
- B 为含精炼、碎裂与相邻共鸣的单件基础估值。护航为零取 unescorted_multiplier_milli = 1000，否则取已通过波次的当前倍率 R。主动收益 A = floor(B × R / 1000)，逐件向下取整再求和。无损过关预测在当前阵型上逐件加护航与封顶精炼，不含新掉落。
- 失守先处理碎裂，未锁赔 0。锁定件赔 min(B, floor(A × failed_vault_multiplier_milli / 1000))，系数 600。对任意正 A，floor(0.6 × A) < A。W2 起 R ≥ 1700，现有奇物最低 B ≥ 90，同估值护航严格胜过临装。W1 刚掉落尚无护航机会，两者都按原值。空仓收益均为 0。
- EVT_RUN_ENDED 的 multiplier_milli 表示当期护航倍率或保底系数。payouts 按阵眼升序给出带出件的 instance_id、template_id、base、escort_waves、amount。例为护航一波的古玉在 W2 精炼至一层，B=160，A=272，保底 160。
- EVT_RUN_ENDED.combat 的 damage_by_module 按模块 ID 累加全局实际扣血，排除溢出伤害。breach_defense、breach_max_hp 分别统计最后一波突破防线的敌人的最高防御与最高生命，无漏怪为 0。复盘读取这份回放可重建的摘要。
- V2 先验原校验和，按原抽样、原 v2 哈希和蓝图隔离回放。老奇物从命令恢复战历，已出具的旧结算单标记 legacy_receipt 并保留原金额。V3 写回 active_run.legacy_commands 记录旧日志长度，只对旧命令应用兼容规则。存档路径与旧导入导出入口保留。

## 2. 新增命令与事件摘要

- EVT_REWARD_OFFERED 对未弃用的正权重模块按表序无放回抽取，抽中即将该候选权重置零，下波重置。奇物池独立沿用原规则。V2 已展示的旧选项按原序保留。

- 新增写命令（全部要求 `seq >= 1`）：
  - `CMD_SAVE_BLUEPRINT`: `allowed_phases = ["PREP"]`, payload `{ "slot": int(0..2) }`
  - `CMD_APPLY_BLUEPRINT`: `allowed_phases = ["PREP"]`, payload `{ "slot": int(0..2) }`
  - `CMD_PLAY_CARD`: `allowed_phases = ["COMBAT"]`, payload `{ "card_uid": int(>=1), "target_type": "SOURCE"|"ENEMY"|"RECYCLE", "target_cell"?: int(-1..47), "target_enemy_uid"?: int(>=0), "target_lane_milli"?: int(0..10000) }`
- 扩展已有命令：
  - `CMD_BUY_META_UPGRADE`: `upgrade_id` 支持 `500001`（灵纹核心刻蚀）与 `500002`（阵眼解封）
- 新增事件：
  - `EVT_BLUEPRINT_SAVED`: `{ "slot": int, "module_count": int }`
  - `EVT_BLUEPRINT_APPLIED`: `{ "slot": int, "placed_count": int, "skipped_count": int }`
  - `EVT_RELIC_CRACKED`: `{ "cell": int, "instance_id": int }`
  - `EVT_WALL_HEALED`: `{ "amount": int, "wall_hp": int, "wall_max_hp": int }`
  - `EVT_CARD_DECK_BUILT` / `EVT_CARD_DRAWN` / `EVT_CARD_PLAYED` / `EVT_CARD_RECYCLED` / `EVT_CARD_EFFECT_ENDED` / `EVT_CARD_DECK_RESHUFFLED` / `EVT_CARD_HAND_CLEARED`
- 新增错误码：
  - `RELIC_NOT_INSURABLE`、`INVALID_BLUEPRINT_SLOT`、`BLUEPRINT_EMPTY`、`UNKNOWN_UPGRADE_ID`
  - `CARD_LOCKED`、`CARD_NOT_IN_HAND`、`CARD_TARGET_MISMATCH`、`CARD_BAD_TARGET`、`CARD_NO_TARGET`、`CARD_SOURCE_OFFLINE`、`CARD_OVERHEAT`、`CARD_NOTHING_TO_VENT`、`CARD_WALL_TOO_LOW`、`CARD_WAVE_LIMIT`、`CARD_RECYCLE_COOLDOWN`、`CARD_GCD`
