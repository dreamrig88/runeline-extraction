# Contracts v1.0.0 — 双 AI 冻结接口契约

> 状态：**v1.0.0（已吸收 Codex 全部 P0 联合审阅意见修订，供最终联合签字锁定）**
> 变更规则：任何字段增删或语义变动须 Antigravity 与 Codex 共同审阅，且生产方、消费方、JSON 样例同 PR 更新。

## 1. 基础不变量（Invariants）

| 约束项 | 冻结规范 |
| :--- | :--- |
| **契约版本** | `contract_version = "1.0.0"`、`save_version = 1`、`data_version = "1.0.0"` |
| **数值单位** | 一律使用 **64 位有符号整数** + **千分位定点数 `FIXED_SCALE = 1000`**（`1000 == 1.000`，`350 == +35%`）；严禁在 `sim/` 核心计算、命令、事件与存档中传浮点数 |
| **逻辑步长** | `TICK_HZ = 20`（`50 ms / tick`），波次上限 `max_wave_ticks = 900`（45 秒） |
| **棋盘坐标与解锁掩码** | 底层固定 `8 列 × 6 行 = 48 格`（`cell = y * 8 + x`，`0..47`），四邻固定顺序 **`[上(-8), 右(+1), 下(+8), 左(-1)]`**（边界越界忽略）。Phase 1 仅 `rules.unlocked_cells` 中的中央 **3×3 = 9 格** `[10,11,12, 18,19,20, 26,27,28]` 允许放置物品，其余格子返回 `CELL_LOCKED`，彻底消除“空闲白嫖精炼位”反例 |
| **物品实例 ID** | `instance_id` 单局内从 `1` 严格单调递增；模板 ID 遵守 6 位分段（`20xxxx` 模块、`30xxxx` 奇物） |
| **起手索引与升级继承** | `starter_default_layout[i].slot_index` 严格引用 `starter_module_ids` 原始下标，禁止动态缩表取索引。局外升级赠送模块采用**累计继承**（所有 `level <= current_meta_level` 且 `bonus_starter_module_id != 0` 的模块在 `CMD_START_RUN` 时一并加入 `bench`） |
| **双流确定性 PRNG** | 采用 **SplitMix64（64 位无符号语义，GDScript 用掩码/位运算严格等价实现）**；分流种子：`combat_seed = splitmix64(run_seed ^ 0x434F4D4241545F31)`、`loot_seed = splitmix64(run_seed ^ 0x4C4F4F545F323032)`。预览命令严禁触碰或推进任何 RNG |
| **PRD 暴击与伤害取整** | 每个棋盘炮台实例独立持有 `prd_miss_count`（每波开始重置为 `0`）；PRD 查表采用向下匹配最近 `nominal_milli`（低于最小档 50 时 `c = max(1, nominal_milli * 4 / 50)`，高于 1000 钳位 1000）。伤害按 6 步逐段整数截断（见第 4 节） |
| **保险箱语义** | `safe_vault_slots = 2`：仅允许对**已放置在已解锁棋盘格上的奇物**切换保险标记（最多 2 个）。奇物允许卸回 `bench`，保留 `refine_stacks` 且自动解除保险标记 |
| **回放哈希** | 唯一冻结为 **规范化 ASCII UTF-8 字符串 → FNV-1a 64-bit**（`offset = 0xcbf29ce484222325`，`prime = 0x100000001b3`，逐字节 `h = ((h ^ b) * prime) & 0xffffffffffffffff`，输出 `fnv1a64:<16位小写hex>`）。固定格式（布尔写 `1`/`0`，整数十进制无前导零；全部列表 `G`/`B`/`E`/`O`/`R` 项间统一用英文逗号 `,` 分隔，空列表在冒号后为空串如 `B:\|E:`；48 格中任意空单元格统一编码为 `0:EMPTY:0:0:0:0:0:0`）：`v1\|{contract_version}\|{data_version}\|{phase}\|{wave}\|{completed_waves}\|{wave_tick}\|{wall_hp}\|{currency}\|{meta_level}\|{last_seq}\|{next_instance_id}\|{combat_rng_state}\|{loot_rng_state}\|G:{48格按0..47逗号分隔每项 instance_id:kind:template_id:active:refine_stacks:insured:cooldown:prd_miss_count}\|B:{bench按instance_id升序逗号分隔每项 instance_id:kind:template_id:refine_stacks}\|E:{存活敌人按enemy_uid升序逗号分隔每项 uid:enemy_id:hp:lane_pos}\|O:{pending_offers逗号分隔}\|R:{pending_relic_templates逗号分隔}` |

## 2. 核心状态机（Phase 1）

```text
HUB
 ├─ CMD_BUY_META_UPGRADE  -> HUB (校验货币与上限；货币上限 clamp 至 currencies.max_cap)
 └─ CMD_START_RUN         -> PREP (wave = 1, 发放 starter_module_ids + 累计继承的升级模块，按 starter_default_layout 预摆 8 格，其余进 bench)

PREP
 ├─ CMD_PLACE_ITEM        -> PREP (从 bench 放到已解锁 cell；若 cell 已有物品则原子互换回 bench，换回若为已保险奇物自动取消保险)
 ├─ CMD_MOVE_ITEM         -> PREP (在两个已解锁 cell 间移动或原子交换)
 ├─ CMD_REMOVE_ITEM       -> PREP (从 cell 收回 bench；奇物保留 refine_stacks 并自动取消保险)
 ├─ CMD_TOGGLE_INSURE     -> PREP (切换棋盘上奇物的保险标记，上限 2)
 ├─ CMD_PREVIEW_PLACEMENT -> PREP (纯只读查询：绝不修改状态或消耗 RNG，返回当前/预览 DPS 与精炼价差)
 ├─ CMD_START_WAVE        -> COMBAT (重置各炮台 cooldown=0、prd_miss_count=0，wave_tick=0)
 └─ CMD_EXTRACT           -> RUN_SUMMARY (仅当 completed_waves >= 1 时允许主动撤离)

COMBAT
 └─ CMD_STEP_TICKS(n)     -> COMBAT | REWARD_PICK | RUN_SUMMARY
      每个 tick 严格按固定顺序执行（wave_tick 从 0 起步，本 tick 先递增）：
      0) 时钟推进：wave_tick += 1（有效范围 1..900）
      1) 刷怪：触发所有满足 wave_tick >= start_tick 且 (wave_tick - start_tick) % interval_ticks == 0 且已刷数 < count 的生成项，按 spawns 数组顺序分配递增 enemy_uid
      2) 炮台冷却与开火：按格号升序 (0..47) 遍历已激活炮台：
         - 先递减冷却：若 cooldown > 0 则 cooldown -= 1
         - 仅当 cooldown == 0 且场上存活敌人数量 > 0 时开火（无目标时保持 cooldown == 0 待命，绝不空射、不消耗 combat_rng、不推进 prd_miss_count、不发 EVT_TURRET_FIRED）
         - 开火目标按 lane_pos_milli 降序、平手按 enemy_uid 升序选取前 splash_targets 个；单次开火共享一次 PRD 暴击判定与一次 combat_rng 浮动采样，各目标独立走防御双曲线结算；开火后置 cooldown = actual_interval_ticks
      3) 敌人移动：全部存活敌人 lane_pos_milli += speed_milli_per_tick
      4) 漏怪结算：按 enemy_uid 升序检查 lane_pos_milli >= 10000 的敌人，移除并扣减 wall_hp -= wall_damage
      5) 胜负与超时判定：
         a. 死亡优先：若 wall_hp <= 0 -> 立刻进入 RUN_SUMMARY(FAILED_VAULT_ONLY)，丢弃剩余 ticks
         b. 超时判定：若 wave_tick >= 900 且仍有未刷出或存活敌人 -> 将全部残余敌人（先场上存活按 enemy_uid 升序，再未刷出按 spawns 数组顺序）全部视作漏怪扣减 wall_hp；若 wall_hp <= 0 -> 死亡优先进入 RUN_SUMMARY(FAILED_VAULT_ONLY)，丢弃剩余 ticks；否则进入 c
         c. 胜利条件：全部 spawns 已刷完且存活敌人 == 0 且 wall_hp > 0（或超时后仍存活）->
            立刻执行 completed_waves += 1，并按格号升序结算全部已激活炼金坩埚对其四邻奇物逐个 +refine_stacks_per_wave（单奇物封顶 max_refine_stacks=3）；
            若 wave < 3 -> 进入 REWARD_PICK（由 loot_rng 抽出 3 个模块选项并记录 pending_relic_templates，暂不入仓），丢弃剩余 ticks；
            若 wave == 3 -> 立刻进入 RUN_SUMMARY(EXTRACTED_FULL)，丢弃剩余 ticks

REWARD_PICK
 └─ CMD_PICK_REWARD       -> PREP (所选 1 个模块 + pending_relic_templates 对应奇物实例一次性入 bench，清空 pending 状态，wave += 1；不再重复增加 completed_waves)

RUN_SUMMARY
 └─ CMD_CONFIRM_SUMMARY   -> HUB (灵髓入账并封顶 max_cap，更新统计，落盘 SaveV1)
```

## 3. 伤害计算与预览口径（零浮点逐段取整）

1. **战斗实际单目标伤害（整数截断）**：
   - `d1 = (base_damage * (1000 + meta_dmg_bonus_milli)) / 1000`
   - `d2 = (d1 * (1000 + aura_dmg_bonus_milli)) / 1000`
   - `d3 = (d2 * (1000 + (crit_dmg_bonus_milli if is_crit else 0))) / 1000`
   - `d4 = (d3 * jitter_milli) / 1000`
   - `def_ratio = (1000 * defense_k) / (enemy_def + defense_k)`
   - `final_dmg = max(1, (d4 * def_ratio) / 1000)`
2. **炮台急速冷却**：
   - `actual_interval_ticks = max(min_attack_interval_ticks, (base_interval_ticks * 1000) / (1000 + aura_haste_milli))`
3. **预览 DPS 统一口径（对 0 防御靶标、名义暴击期望、整数千分位）**：
   - 单炮台期望单发伤害 `exp_hit_milli = (d2 * (1000 + (eff_crit_milli * crit_dmg_bonus_milli) / 1000))`
   - 单炮台单目标 DPS `single_dps_milli = (exp_hit_milli * tick_hz) / actual_interval_ticks`
   - 满溅射参考 DPS `splash_dps_milli = single_dps_milli * splash_targets`
   - `EVT_GRID_RECOMPUTED` 与 `EVT_PREVIEW_RESULT` 同时上报 `total_dps_milli`（单目标口径为主）与 `total_splash_dps_milli`（满溅射参考口径）。

## 4. 异常边界与 `seq` 幂等约定

1. **严格 `seq` 幂等**：每个 `SimWorld` 实例记录 `last_seq`（初始 0）。**所有写命令（`mutates_state == true`）强制要求 `seq >= 1`**：若 `seq <= 0` 返回 `EVT_COMMAND_REJECTED(code="INVALID_PAYLOAD")`；若 `seq <= last_seq` 返回 `EVT_COMMAND_REJECTED(code="DUPLICATE_SEQ")`；仅在写命令执行成功后更新 `last_seq = seq`。只读命令 `CMD_PREVIEW_PLACEMENT`（`mutates_state == false`）允许 `seq == 0` 且绝不更新 `last_seq`。
2. **非法格号或未解锁格**：`cell < 0 or cell >= 48` 返回 `INVALID_CELL`；不在 `unlocked_cells` 内返回 `CELL_LOCKED`。
3. **非法阶段/前置条件**：任何不满足 `allowed_phases` 或 `precondition` 的命令原样拒绝，不污染状态与 RNG。
4. **SaveV1 校验**：读取存档时强制检验 `save_version == 1`、必需字段类型与 `checksum`（FNV-1a 64-bit）；若校验失败则拒绝污染内存并返回 `SAVE_CORRUPTED`，由上层回退默认新档并保留损坏备份。
