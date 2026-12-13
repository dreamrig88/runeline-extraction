# Contracts v1.0.0 — 双 AI 冻结接口契约

> 状态：**Phase 0 冻结草案（待 Codex 二审联合签字后锁定 v1.0.0）**
> 变更规则：任何字段增删或语义变动须 Antigravity 与 Codex 共同审阅，且生产方、消费方、JSON 样例同 PR 更新。

## 1. 基础不变量（Invariants）

| 约束项 | 冻结规范 |
| :--- | :--- |
| **契约版本** | `contract_version = "1.0.0"`、`save_version = 1`、`data_version = "1.0.0"` |
| **数值单位** | 一律使用 **64 位有符号整数** + **千分位定点数 `FIXED_SCALE = 1000`**（`1000 == 1.000`，`350 == +35%`）；严禁在 `sim/` 核心计算、命令、事件与存档中传浮点数 |
| **逻辑步长** | `TICK_HZ = 20`（`50 ms / tick`），波次上限 `900 ticks`（45 秒）；超出上限按城墙受损或剩余怪物结算 |
| **棋盘坐标** | `8 列 × 6 行 = 48 格`，一维索引 `cell = y * 8 + x`（`0 <= cell <= 47`），四邻顺序固定为 `[上, 右, 下, 左]` |
| **物品实例 ID** | `instance_id` 为单局内从 `1` 严格单调递增的正整数；模板 ID 遵守 6 位分段（`20xxxx` 模块、`30xxxx` 奇物） |
| **双流 PRNG** | `combat_rng`（暴击 PRD、伤害浮动）与 `loot_rng`（波次补给三选一、掉落）使用独立种子流与独立状态，禁止混用 |
| **保险箱语义** | `safe_vault_slots = 2`：仅允许对**已放置在 8×6 棋盘上的奇物**打“保险标记”（最多 2 个），确保奇物与火力严格争抢同一棋盘空间 |
| **回放哈希** | `state_hash` 对确定性规范化字段（seed、tick、phase、wall_hp、grid 48格、bench、vault_ids、meta_level、currency）计算 FNV-1a 64-bit / SHA-256 十六进制字符串，用于回归校验 |

## 2. 核心状态机（Phase 1）

```text
HUB
 └─ CMD_BUY_META_UPGRADE  -> HUB
 └─ CMD_START_RUN         -> PREP (wave = 1, 生成初始 6 模块到 bench 并预摆默认起手阵型)

PREP
 ├─ CMD_PLACE_ITEM        -> PREP (从 bench 放到空 cell，或与 cell 原物品交换)
 ├─ CMD_MOVE_ITEM         -> PREP (从 cell_a 移到 cell_b；若 cell_b 有物品则互换)
 ├─ CMD_REMOVE_ITEM       -> PREP (从 cell 收回 bench；若为已保险奇物则自动解除保险标记)
 ├─ CMD_TOGGLE_INSURE     -> PREP (切换棋盘上某奇物的保险标记，上限 2 个)
 ├─ CMD_PREVIEW_MOVE      -> PREP (纯只读查询：返回候选摆法的理论 DPS 与精炼价差，不改变正式状态)
 ├─ CMD_START_WAVE        -> COMBAT (要求棋盘至少有 1 个已激活炮台？不强制，允许 0 DPS 玩家自担风险，但 UI 强警示)
 └─ CMD_EXTRACT           -> RUN_SUMMARY (仅当 completed_waves >= 1 时允许主动撤离)

COMBAT
 └─ CMD_STEP_TICKS(n)     -> COMBAT | REWARD_PICK | RUN_SUMMARY
      - 城墙 HP <= 0 -> RUN_SUMMARY (outcome = "FAILED_VAULT_ONLY")
      - 清空本波怪物：先执行所有活跃炼金坩埚对四邻奇物 +1 精炼层数
        - 若 wave < 3 -> REWARD_PICK (生成本波奇物进 bench + 3 选 1 模块补给)
        - 若 wave == 3 -> RUN_SUMMARY (outcome = "EXTRACTED_FULL")

REWARD_PICK
 └─ CMD_PICK_REWARD       -> PREP (wave += 1，所选模块进 bench，本波掉落奇物进 bench)

RUN_SUMMARY
 └─ CMD_CONFIRM_SUMMARY   -> HUB (灵髓入账，更新统计，可持久化 SaveV1)
```

## 3. 异常边界约定（程序零歧义）

1. **非法阶段命令**：例如在 `COMBAT` 发送 `CMD_PLACE_ITEM`，内核必须**原样拒绝**并发出 `EVT_COMMAND_REJECTED(code="INVALID_PHASE")`，不得改变任何状态或消耗随机数。
2. **重复点击/并发幂等**：每条命令携带单调递增 `seq`（可选）及确定性校验；在 `PREP` 阶段对空 `cell` 执行 `CMD_REMOVE_ITEM` 返回 `EVT_COMMAND_REJECTED(code="CELL_EMPTY")`。
3. **撤离资格**：第 1 波尚未通关（`completed_waves == 0`）时禁止 `CMD_EXTRACT`（返回 `code="EXTRACT_NOT_AVAILABLE"`）。
4. **未上棋盘奇物**：留在 `bench` 的奇物不参与精炼、不可上保险，撤离或翻车均**不计入变现**（UI 在开波/撤离前显式提醒）。
5. **跨波次保底**：`CMD_START_WAVE` 消耗固定初始资源，不消耗任何体力；波次结束后城墙 HP 不自动回满（持续承压直至撤离或通关）。
