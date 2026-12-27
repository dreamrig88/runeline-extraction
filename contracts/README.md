# Contracts v2.5.0 — Phase 2A 冻结接口契约（深渊军械库局前战备 / 16模块 / 8奇物 / 15张3阶策令征调 / 10波+无尽 / 空间扩容 / 蓝图）

> M9 · 兼容 2.4.0 / 2.3.0 / 2.2.0 / 2.1.0 SaveV3、SaveV2 局内命令日志与 SaveV1 局外进度。
> 升级自 v2.4.0：完全保留定点数整数 `SCALE=1000`、`TICK_HZ=20`、Layered DAG 无环、SplitMix64 PRNG 隔离、严格 `seq>=1` 幂等与 ASCII FNV-1a64 哈希不变量；新增 M9「深渊军械库 · 局前战备配给」系统（`data/loadout.json`，`loadout_rules id=600003` + 31 项 `800101..800215` 战备目录、真撤离风险结算、阵眼解封联动的战备预算点、`3白/2紫/1金` 进度门控轮换货架、单件单局 20%/50% 战备保险、独立 `armory_rng`、`CMD_LOADOUT_*` 6 项命令、`EVT_LOADOUT_*` 7 项事件、10 项 `LOADOUT_*` 拒发码，以及仅限 `2.5.0` 生效的 `|M9:` 状态哈希尾段）。

## 1. v2.5.0 核心不变量与新增规则

| 规则项 | v2.5.0 冻结规范 |
| :--- | :--- |
| **版本与存档** | `contract_version = "2.5.0"`、`data_version = "2.5.0"`、`save_version = 3`（兼容迁移 `save_version = 1` 老档自动补齐 `500002=0`、空蓝图槽与默认 `armory`；兼容 `2.0.0`/`2.1.0`/`2.2.0`/`2.3.0`/`2.4.0` 局内回放与无缝升级，保留 `meta` 四键结构逐位一致） |
| **棋盘动态解锁** | 底层固定 48 格（8×6）。局外升级 `500002 阵眼解封`（Lv.0..3）决定开局 `unlocked_cells`：`Lv.0 = 3×3 (9格)`、`Lv.1 = 5×3 (15格)`、`Lv.2 = 7×4 (28格)`、`Lv.3 = 8×6 (48格)`；具体格号列表 SSOT 定义于 `data/meta_upgrades.json` |
| **DAG 拓扑扩展（仍 100% 天然无环）** | 严格 3 趟线性扫描：`Tier 0 (产源) -> Tier 1 (催化/精炼) -> Tier 2 (炮台) / Relic (奇物)`。`200002 星跃中继核` 支持 `power_reach = 2`（同时激活距离 1 与距离 2 的正交格，均需检查边界不跨行回绕且不越过棋盘边界）。M7 `PHANTOM_LINK`（`700203 幽影跨接`）以只读 `phantom_cells` 集合注入 Pass 1（激活范围内 Tier 1）与 Pass 3（直接点亮范围内 Tier 2 炮台），仍保持严格 3 趟无环。所有催化光环对四邻炮台生效：`aura_dmg_bonus_milli`、`aura_haste_milli`、`aura_crit_rate_milli`、`aura_crit_dmg_milli`、`aura_armor_pen_milli`（常规封顶 `800` 即 80% 穿甲）、`aura_slow_milli`（取最大减速值不叠加超过 `600` 即 60%） |
| **开波副作用钩子（按格号升序执行）** | `CMD_START_WAVE` 进入 `COMBAT` 瞬间，按格号升序 `0..47` 结算：① 已激活 `200003 血祭魔炉` 扣减 `wall_hp = max(1, wall_hp - start_wave_wall_cost)`（不直接致死，保留至少 1 HP）；② 棋盘上 `300005 青铜镇魂印` 回复 `wall_hp = min(wall_max_hp, wall_hp + start_wave_wall_heal)`；③ 已激活 `200107 猩红熔炉` 叠加敌方移速加成 `enemy_speed_bonus_milli`（封顶 `600`）；④ 棋盘上 `300004 招灾铜铃` 叠加本波敌方血量加成 `enemy_hp_bonus_milli`（按刷怪时 `max_hp * (1000 + bonus) / 1000` 计算） |
| **奇物诅咒、碎裂、共鸣与禁止保险** | ① `300003 贪婪血玉`：对四邻炮台施加 `neighbor_turret_dmg_penalty_milli = -200`（乘入 `d2` 增伤乘区，增伤区下限钳位 `200` 即最低 20% 伤害）；② `300002 易碎琉璃盏`：每件奇物新增状态位 `cracked: bool`，本波内一旦触发任意 `EVT_WALL_DAMAGED`，棋盘上全部 `fragile == true` 奇物标记 `cracked = true`，结算估值折半（`* 500 / 1000`）；③ `300006 虚空星核`：`insurable == false`，对其发 `CMD_TOGGLE_INSURE` 返回 `EVT_COMMAND_REJECTED(code="RELIC_NOT_INSURABLE")`；④ `300007 双生灵璧`：撤离/保底结算时，若棋盘四邻存在至少 1 件任意其他奇物，估值额外乘 `(1000 + pair_bonus_milli) / 1000`（`+40%`） |
| **炮台新机制** | ① `target_mode`: `"FRONT"`（`lane_pos_milli` 降序、uid 升序）或 `"HIGHEST_HP"`（当前 `hp` 降序、`lane_pos_milli` 降序、uid 升序）；② `armor_pen_milli`（炮台自带 + 相邻破甲仪叠加，常规封顶 `800`，仅 `ARMOR_IGNORE` 生效时取 `1000` 无视护甲）：`eff_def = (enemy_def * (1000 - armor_pen_milli)) / 1000` 后再走双曲线防御 `def_ratio = (1000 * K) / (eff_def + K)`；③ `slow_milli` 与 `slow_ticks`（取炮台自身与相邻霜纹仪较大减速）：命中目标更新 `slow_milli = max(old, new)` 与 `slow_ticks = max(old, new)`，非时停敌每 tick 移动速度为 `max(1, speed * (1000 + wave_speed_bonus - slow_milli) / 1000)`，移动后 `slow_ticks = max(0, slow_ticks - 1)`（归零清 `slow_milli = 0`）；④ `kill_ramp_dmg_milli`（`200206 噬魂重炮`）：每次击杀敌人自身 `wave_kill_stacks = min(kill_ramp_max_stacks, wave_kill_stacks + 1)`，每波重置为 0，计入 `d2` 增伤区 |
| **10 波战役 + 无尽深渊（W11+）** | 第 1..10 波读 `data/waves.json` 静态波次；第 10 波通关后同样进入 `REWARD_PICK`（允许玩家领取第 10 波战利品 `龙渊金印` 与模块后，在 W11 `PREP` 决定以 **护航 20.0x、未护航 1.0x** 凯旋撤离，还是继续点击 `CMD_START_WAVE` 踏入无尽深渊 W11+！）。W11+ 刷怪复用第 10 波模板并按确定性整数公式递增血量/防御与撤离倍率（`mult(w) = 20000 + (w - 10) * 6500`，封顶 `100000`），波次掉落 1 件随机稀有奇物，直至玩家主动撤离或翻车 |
| **一键蓝图（3 槽位）** | `CMD_SAVE_BLUEPRINT(slot: 0..2)`：在 `PREP` 保存当前棋盘所有 `MODULE` 的 `{cell, template_id}` 列表到 `meta.blueprints[slot]`（纯布局记忆，不存奇物）；`CMD_APPLY_BLUEPRINT(slot: 0..2)`：在 `PREP` 将棋盘现有全部 `MODULE` 先安全移回 `bench`（**保留棋盘上所有奇物与保险锁不动！**），再按蓝图逐格匹配玩家当前 `bench` 中的对应 `template_id` 摆放到空且已解锁格（若该格被奇物占用或玩家缺少该模块则静默跳过，发 `EVT_BLUEPRINT_APPLIED` + `EVT_GRID_RECOMPUTED`） |
| **撤离倍率** | W1=1000, W2=1700, W3=3200, W4=4600, W5=6200, W6=8000, W7=10200, W8=12800, W9=15800, W10=20000。仅随阵获胜的奇物享受当期倍率。|
| **回放哈希** | V3 前缀依次为 v3、契约版、数据版、旧命令前缀长度，再按 V2 顺序编码。阵眼奇物追加 acquired_wave:escort_waves:peak_refine，暂存奇物追加 cracked:acquired_wave:escort_waves:peak_refine。2.5.0 在 `|M7:...` 尾部追加隔离段 `|M9:...`。|

### M9 深渊军械库 · 局前战备配给（v2.5.0 冻结规范 · `AAA`）

- **核心定位与反破产底线**：全部军械库整备命令（`CMD_LOADOUT_*`）仅在 `HUB` 阶段执行并直接写入局外持久态（不污染 `active_run.commands` 日志）。`rules.json` 的 9 件免费素印初始模块（`starter_module_ids`）在每一局 `CMD_START_RUN` 时恒常免费配发，即便玩家 `0` 灵髓且军械库空仓也可正常开局，永无死锁破产。
- **战备目录与数值零冗余（`data/loadout.json`）**：
  - `loadout_rules`（ID `600003`，`currency_id = 100001`）与 31 项战备目录（`800101..800116` 覆盖全部 16/16 模块、稀有度与 M8 `WeaponOfferCard` 严格一致；`800201..800215` 覆盖全部 15/15 策令、稀有度与 `data/cards.json` 严格一致）。条目仅声明 `{id, item_kind, template_id, rarity, budget_cost, price, unlock_best_wave, deprecated}`，**严禁复制属性/描述/效果**，全整数零浮点。
  - **定价锚定（100% 整数 灵髓）**：
    - `WHITE`（`budget_cost = 1`）：模块 `80–140`（`80–150` 档），策令 `70–110`；
    - `PURPLE`（`budget_cost = 2`）：模块 `480–800`（`450–820` 档），策令 `380–600`（`360–600` 档）；
    - `GOLD`（`budget_cost = 3`）：模块 `2200–3800`，策令 `1800–2400`（`1600–2400` 档）。
- **战备预算点与阵眼解封联动（防全金碾压）**：
  - `WHITE = 1 pt`、`PURPLE = 2 pts`、`GOLD = 3 pts`。
  - 预算上限随 `meta_upgrades.json` `500002`（`GRID_SEAL_UNBIND`）等级扩展：**Lv.0 (`3×3`) = `3 pts`**、**Lv.1 (`5×3`) = `4 pts`**、**Lv.2 (`7×4`) = `5 pts`**、**Lv.3 (`8×6`) = `5 pts`**（满级最多携带 1 金 + 1 紫，杜绝全金流碾压！）。
  - 同时受 `max_equipped_cards = 4`（与 `cards.json card_rules.hand_max` 锁定相等）约束，防止 5 预算格塞入 5 张白卡溢出 4 格手牌轨；超出预算或超 4 张策令时 `CMD_LOADOUT_EQUIP` 返回 `LOADOUT_BUDGET_EXCEEDED`。
- **进度门控与 `3白/2紫/1金` 轮换货架（独立 `armory_rng`）**：
  - 进度门控绑定 `meta.stats.highest_wave_cleared`：**`WHITE >= 0`**（常驻解锁）、**`PURPLE >= 2`**（通关第 2 波解封）、**`GOLD >= 5`**（击破 W5 炼炉巨像解封）。
  - 6 格货架配方由 `loadout_rules.shelf_slots` 驱动：`slot 0` 白模块、`slot 1` 白策令、`slot 2` 白混合、`slot 3` 紫模块、`slot 4` 紫策令、`slot 5` 金混合，保证每次刷新恒为 **`3 WHITE / 2 PURPLE / 1 GOLD`** 且必含模块与策令、同货架 6 格 `catalog_id` 严格去重。
  - 未解锁槽位仍按确定性顺序生成并标注 `locked = true`（UI 显示封印军械箱）；对其发 `CMD_LOADOUT_BUY` 拒发 `LOADOUT_TIER_LOCKED`。
  - **独立 PRNG 流**：`armory_rng` 在 `init_from_data` 初始化自 `SimRng.splitmix64(0x41524D4F52595F39)` 并立即生成首轮货架（`shelf_cycle = 1`）；仅在初始生成、`CMD_LOADOUT_REROLL`（消耗 `reroll_cost = 60` 灵髓，每轮上限 `max_rerolls_per_cycle = 5`，超限拒发 `LOADOUT_REROLL_UNAVAILABLE`）与 `CMD_CONFIRM_SUMMARY` 自动换新货架（`shelf_cycle += 1`、`rerolls_this_cycle = 0`）时推进，**零干扰 `combat_rng`/`loot_rng`/`card_rng`**。
- **军械库操作、单件单局战备保险与回购**：
  - `stash_max = 16`；`CMD_LOADOUT_BUY {slot_index, auto_equip?: true}` 扣款并铸造 `stash_uid`（从 `1` 单调递增），默认 `auto_equip = true` 若预算与策令槽允许则自动装配。
  - `CMD_LOADOUT_INSURE {stash_uid, insured}`：单局至多投保 **`max_insured = 1`** 件**已装配**战备（未装配拒发 `LOADOUT_NOT_EQUIPPED`；已有投保件拒发 `LOADOUT_INSURE_LIMIT`）。开启投保即刻预扣 `price * 200 / 1000`（`20%` 不可退还保费）；取消投保或 `CMD_LOADOUT_UNEQUIP` 清除 `insured = false` 且不退保费。保单为**单局有效（Single-Dive Policy）**，每次撤离或失守结算后自动失效，下局如需投保须重新投保。
  - `CMD_LOADOUT_SELL {stash_uid}`：在 `HUB` 以 `price * 500 / 1000`（`50%`）折价变卖任意仓库战备（若已装配同步释放预算与保单槽，不退保费）。
- **入局挂载不变量（`CMD_START_RUN`）**：
  - 所有 `equipped == true` 的战备按 `stash_uid` 升序快照至 `carried`：
    - `MODULE` 类战备紧随免费初始模块与核心升级赠品之后直接进入 `PREP` 暂存栏 `bench`，携带独立字段 `loadout_uid = stash_uid` 与 `loadout_insured = item.insured`（与奇物保险锁字段 `insured` 物理正交！在 `PREP` 中自由落格、移位、卸回暂存栏或应用蓝图均保留 `loadout_uid`/`loadout_insured` 不变，绝不占用 2 个奇物安全箱槽位！）。
    - `CARD` 类战备在 `CMD_START_RUN` 瞬间直接注入 4 格策令手牌轨 `cards.hand`（同样携带 `loadout_uid = stash_uid` 与 `loadout_insured = item.insured`），且**只要本局携带至少 1 张战备策令，策令系统自 W1 起即刻解锁**（扩展 `cards.is_unlocked`: `wave >= unlock_wave or completed_waves >= 1 or stats.runs_started > 1 or has_carried_cards`），确保玩家在 `PREP` 与 W1 首波即可见、可用所购战备策令！
  - 局中追踪：携带的战备策令在释放（`CMD_PLAY_CARD`）或满手征调替换（`CMD_DRAFT_PICK(replace_hand_slot)`）时标记 `carried[i].consumed = true`。
- **真撤离风险结算（`_finish` 预览与 `CMD_CONFIRM_SUMMARY` 落盘）**：
  - 在 `_finish(outcome)` 计算 `loadout_settlement`（并派发 `EVT_LOADOUT_SETTLED` 及写入 `summary.loadout_settlement`），但不提前篡改 `HUB` 仓库，确保 `RUN_SUMMARY` 存档回放 100% 幂等：
    - **撤离成功（`EXTRACTED_EARLY` / `EXTRACTED_FULL`）**：
      - 携带的 `MODULE` 全部完好归库，计算整备维护费 `raw_maintenance_fee = sum(item.price * 150 / 1000)`，实际扣除 `maintenance_fee = mini(relic_payout, raw_maintenance_fee)`（以本局奇物收益封顶，确保单局净收益永不为负！）；
      - 携带的 `CARD` 若未消耗（`consumed == false`，即既未施放亦未被征调替换）则完好归库且维护费为 `0`；若已消耗（`consumed == true`）则计入 `consumed` 并永久消耗；
      - `insured_refund_total = 0`、`net_essence_delta = -maintenance_fee`、`summary.earned_currency = relic_payout - maintenance_fee`。
    - **防线失守（`FAILED_VAULT_ONLY`）**：
      - **全部携带战备（无论模块或已用/未用策令，亦无论是否投保）均永久遗失**（绝无 100% 无损保装备！）；
      - 至多 1 件投保战备（`insured == true`）赔付 `refund = item.price * 500 / 1000`（`50%` 原价灵髓）并记入 `insured_refunds`；
      - `maintenance_fee = 0`、`net_essence_delta = insured_refund_total`、`summary.earned_currency = relic_payout + insured_refund_total`。
  - 在 `CMD_CONFIRM_SUMMARY` 落盘：`currency_essence = mini(max_cap, currency_essence + summary.earned_currency)`；将 `consumed` 与 `lost` 从 `armory.stash` 永久移除，将 `returned` 留存在 `armory.stash` 并清除单局保单 `insured = false`（保持 `equipped = true` 便于连战整备）；更新 `stats`（含 `highest_wave_cleared`）；随后用 `armory_rng` 自动换新下一轮 `HUB` 货架（`shelf_cycle += 1`、`rerolls_this_cycle = 0`）。
- **`|M9:` 状态哈希尾段与 SaveV3 严格兼容**：
  - 仅在 `data_version == "2.5.0"` 时，于 `|M7:...` 尾部追加：
    `|M9:<armory_rng_state>:<next_stash_uid>:<shelf_cycle>:<rerolls_this_cycle>:S:<slot.catalog_id.sold,...>:T:<stash_uid.catalog_id.equipped.insured,...>:C:<stash_uid.catalog_id.insured.consumed,...>`
    （其中 `S` 按 `slot_index` 升序，`T` 与 `C` 按 `stash_uid` 升序，布尔编码 `0`/`1`）。
  - `2.4.0` SaveV3 校验严格省略 `|M9:`（与 `2.3.0`/`2.2.0`/`2.1.0`/`2.0.0` 同级隔离）；`save.armory` 置于顶层与 `meta` 同级，`armory_rng_state` 强制以 64-bit 有符号十进制字符串序列化，局中携带非空战备时额外记录 `active_run.initial_loadout` 以支持精准重放。

### M7 策令征调 × 三阶稀有度（v2.4.0 冻结规范）

- **征调循环与零静默塞牌**：全面废除 M6 散热自动塞牌，**全部局内新增手牌唯一来源为玩家主动征调**（M9 局前携带的战备策令在 `CMD_START_RUN` 预置入手牌轨）。`card_rules`（ID `600002`，见 `data/cards.json`）冻结：`unlock_wave = 2`（首局 W1 无战备策令时专注布阵与过载阀，老档 `runs_started > 1` 或 `completed_waves >= 1` 或携带 M9 战备策令时自 W1 起开）、`hand_max = 4`（跨波持久化至本局结束，允许囤积曜金终结技应对 Boss！仅在 `RUN_END` 清空手牌，波末仅清 `active_fx`/`draft_offer`/`gcd`/`wave_plays`）、`draft_offers_count = 3`、`draft_charges_per_wave = 2`（每波开战与归航终局重置为 `2`）。
- **显式征调命令与确定性暂停**：
  - `CMD_DRAFT_OPEN`（`COMBAT`）：宿主 `Main.gd` 在进入已解锁波次或归航战斗时自动派发第 1 次征调，第 2 次由玩家按 `D` 或点击「征调」随时触发（不自动在 `CMD_START_WAVE` 内消耗 RNG，保障旧无头压测与回放 100% 确定性）。当 `draft_offer` 非空时，`CMD_STEP_TICKS`/`CMD_PLAY_CARD`/`CMD_TRIGGER_OVERLOAD`/`CMD_DRAFT_OPEN` 一律返回 `DRAFT_ACTIVE`，实现纯确定性征调暂停。
  - `CMD_DRAFT_PICK(slot: 0..2, replace_hand_slot?: -1..3)`：将所选候选铸造为 `{card_uid, card_id, loadout_uid: 0, loadout_insured: false}` 存入底部 4 格手牌轨并清空 `draft_offer`；手牌已满 `4/4` 时必须显式传入 `replace_hand_slot`（`0..3`，未传返 `DRAFT_HAND_FULL`）以替换指定槽位（若被替换槽位为 M9 战备策令，标记其为已消耗）。
  - `CMD_DRAFT_SKIP`：清空 `draft_offer`，若未锁热则立即泄压至多 `skip_vent_milli = 150` 热量，并注入 `skip_resonance_milli = 100` 共鸣充能（封顶 `300`）。
- **三阶稀有度权重、二抽升阶、散热共鸣与曜金保底**：
  - 基础波次千分位权重（总和恒为 `1000`）：W1–3 `620/300/80`、W4–6 `420/400/180`、W7+ `260/440/300`、归航终局 `220/460/320`。
  - **二抽软升阶**：同波第 2 次征调（`draft_pulls_this_wave >= 1`）先从 `WHITE` 扣 `min(w, 40)` 给 `GOLD`，再从 `WHITE` 扣 `min(w, 80)` 给 `PURPLE`。
  - **散热共鸣（`draft_resonance_milli` `0..300`）**：自然散热时每 tick 若 `heat_before > 0`（含锁热辐射）累加 `min(heat_before, overload_heat_decay_milli)`（上限 `300`，跨波保留，主动泄压牌不充能！）。打开征调时按整百步消耗 `steps = resonance / 100`（`0..3`），每步从 `WHITE` 转 `+30 GOLD` 与 `+40 PURPLE`（保总和恒为 `1000`）。
  - **曜金保底（`gold_pity_threshold = 3`）**：连续 3 次征调未出现 `GOLD` 时，下一次征调槽位 `2` 若前两槽无金则强制产出 `GOLD`；一旦任意槽位出现 `GOLD`，`gold_pity_counter` 归零，否则 `+1`。单次征调的 3 张候选严格去重，由独立 `card_rng` 按 `id` 升序池等权抽取，零污染 `combat_rng`/`loot_rng`/`armory_rng`。
- **15 张三阶策令与核心数值不变量**：
  - **6 张素印（`WHITE` · `700001..700103`）**：`VENT_PURGE`、`RELAY_PULSE`、`OVERCLOCK_BURST`、`FOCUS_MARK`、`PRISM_REFRACT`、`ARMOR_BREACH`。
  - **5 张紫曜（`PURPLE` · `700201..700205`）**：
    - `ECHO_VOLLEY`（`ECHO_SPLIT`）：单炮瞬装 + 每次齐射追加 1 次 `60%`（红区 `85%`）确定性幻影追击（不二次掷暴击，溢出自动转火下一存活敌，派发带 `echo: true` 的 `EVT_TURRET_FIRED`）。
    - `THERMAL_CONDUIT`（`HEAT_CONVERT` + `KEEP_REDLINE_NEXT`）：按泄压前 `heat_before` 计算 `min(param, heat_before * value_milli / 1000)` 支路增伤并安全泄 `180` 热（需 `heat >= 150`）；红区额外赋予下一张策令强制红区「炽」加成（`keep_redline_charges += 1`）。
    - `PHANTOM_BRIDGE`（`PHANTOM_LINK`）：在任选已解封格（`GRID_ANY`）投射 `3×3` 幽影供能桥，通过只读 `phantom_cells` 在 DAG Pass 1/3 点亮全部孤立模块并派发 `EVT_GRID_RECOMPUTED`。
    - `RESONANCE_SIGIL`（`ON_KILL_PULSE`）：单炮 `+25%`（红区 `+35%`）增伤，击杀时削减 `50%`（红区 `70%`）剩余装填冷却并向周边 `1500`（红区 `2000`）廊道内至多 3 敌释放 `d2 * value_milli / 1000` 电弧溅射（发 `EVT_CARD_KILL_PULSE`，不递归触发连环脉爆）。
    - `FORGE_AMPLIFY`（`CRIT_RATE_ADD` + `REFINE_BOOST`，每波限 1 次）：目标格（任意通电模块或奇物）及四邻炮台 `+30%` 伤与 `+30%` 暴击率（红区 `+45%/+40%`），常规波内立即令范围内首件未满阶奇物精炼 `+1` 层（发 `EVT_RELIC_REFINED`；归航终局严格跳过精炼以守 M5 归航不精炼铁律）。
  - **4 张曜金（`GOLD` · `700301..700304`）**：
    - `APEX_ORBITAL`（`APEX_D2_MULT` + `CRIT_ALL` + `ARMOR_IGNORE` + `SPLASH_ADD`）：单炮 5.0 秒（红区 6.0 秒）升格，解锁 **`APEX_3200`（`apex_surge_cap_milli = 3200`）** 乘区、`+120%`（红区 `+150%`）伤、全程必暴（仍消耗 `combat_rng.next_milli()` 且不改 `prd_miss_count`）、`100%` 无视护甲、目标 `+2`（红区 `+3`，`max_splash_bonus = 3`）且瞬装。
    - `ASTRAL_BUS`（`FUNNEL_ALL`）：汇流全场至多 `8`（红区 `10`）个其他通电模块至 1 座主炮，每格 `+18%`（红区 `+22%`）`APEX_D2_MULT`（解锁 `APEX_3200`）、瞬装与 `+45%`（红区 `+60%`）急速，并在 `EVT_CARD_PLAYED.linked_cells` 输出全部汇流格号。
    - `STASIS_SHATTER`（`STASIS_RECORD`）：令目标周边 `5500`（红区 `6500`）廊道内敌军完全时停（移动步长 strictly `0`）`2.5` 秒（红区 `3.0` 秒），累计期间真实扣血并在到期时按 `140%`（红区 `170%`）引爆真实伤害，发 `EVT_CARD_SHATTER`（碎裂伤害不写入 `damage_by_module` 以免污染模块诊断表）。
    - `ASH_PROTOCOL`（`HEAT_LOCK` + `DOUBLE_NEXT_CARD`，每波限 1 次）：任意热量可释放，锁热 `950` 巅峰红区 `4.0` 秒（红区 `5.0` 秒）且免疫熔断与过热、`0 GCD`、全阵 `+50%`（红区 `+65%`）急速、下张非涅槃策令零耗双重触发（`REFINE_BOOST` 仍限 1 次），到期自动泄压至 `250`（红区 `200`）。
  - **常规与终焉双乘区铁律**：未激活曜金增伤的炮台严格沿用 `UNIFIED_2250`（`clampi(1000 + surge, 200, 2250)`），与 M5/M6 基线完全一致；仅激活 `APEX_D2_MULT` 或 `FUNNEL_ALL` 的主炮解锁 `APEX_3200`（上限 `3200`）。`card_gcd_ticks = 16`（锁热期为 `0`）；宿主瞄准子弹时间维持 `aim_time_scale_milli = 150` / `aim_max_real_ms = 3000`。
- **`|M7:` 状态哈希与 SaveV3 向后兼容**：
  - `2.4.0`/`2.5.0` 在 `|M5:...` 尾部追加 `|M7:<card_rng>:<next_uid>:<next_fx>:<gcd>:<charges>:<pulls>:<pity>:<resonance>:<double_cast>:<keep_redline>:H:<hand>:O:<offer>:F:<fx>:W:<wave_plays>`。
  - `save_version` 维持 `3`；`2.2.0` 按 M5 哈希校验，`2.3.0` 按 M6 哈希（`|M6:`）隔离校验并支持 HUB/PREP/W1 无缝升级，`2.4.0` 按 M7 哈希（无 `|M9:`）隔离校验并无缝升至 `2.5.0`，`CMD_DRAFT_*` 放行 `2.4.0`/`2.5.0`。

### M5 交战操作与归航

- `CMD_TRIGGER_OVERLOAD` 仅在 COMBAT（含归航）可用。传入 `{"cell":11}` 或 `{"source_cell":11}` 二选一，日志统一记 cell。按格号升序遍历产源，只跟随实际通电的有向边。取能同时到达点选格和至少一门炮的第一个产源。共享炮台不反向导通相邻产源，整条支路的格号升序输出。
- 各场交战初始热量 0，共享 3 次。触发加 450，冷却从触发起算 80 tick。接下来 60 tick 支路炮台在杀敌成长后、暴击前将 d2 乘 1850 再整除 1000。每 tick 攻击后散热 2。触发、到期或提前离场分别派发 EVT_OVERLOAD_TRIGGERED、EVT_OVERLOAD_ENDED。基础 DPS 不计瞬时加成，炮击事件的 overloaded 标记本发状态。
- 碰到 1000 时封顶并消耗一次，触发 EVT_OVERLOAD_BURNOUT，取消这次增伤（M7 `HEAT_LOCK` 期间免疫熔断并锁热 950）。仅将该支路最低阶、同阶最小格号的非产源模块临时从 DAG 求值中排除，不动实物和保险。离线精炼器本波不产出。波末结算精炼后、进入奖励或结算前恢复。例为第 0、80、160 tick 连按会熔断，第三次延至第 176 tick 则安全。无火力支路、冷却中、无剩余次数均拒绝且不改变状态。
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

- 写命令（全部要求 `seq >= 1`）：
  - `CMD_LOADOUT_BUY`: `allowed_phases = ["HUB"]`, payload `{ "slot_index": int(0..5), "auto_equip"?: bool }`
  - `CMD_LOADOUT_REROLL`: `allowed_phases = ["HUB"]`, payload `{}`
  - `CMD_LOADOUT_EQUIP`: `allowed_phases = ["HUB"]`, payload `{ "stash_uid": int(>=1) }`
  - `CMD_LOADOUT_UNEQUIP`: `allowed_phases = ["HUB"]`, payload `{ "stash_uid": int(>=1) }`
  - `CMD_LOADOUT_INSURE`: `allowed_phases = ["HUB"]`, payload `{ "stash_uid": int(>=1), "insured": bool }`
  - `CMD_LOADOUT_SELL`: `allowed_phases = ["HUB"]`, payload `{ "stash_uid": int(>=1) }`
  - `CMD_SAVE_BLUEPRINT`: `allowed_phases = ["PREP"]`, payload `{ "slot": int(0..2) }`
  - `CMD_APPLY_BLUEPRINT`: `allowed_phases = ["PREP"]`, payload `{ "slot": int(0..2) }`
  - `CMD_DRAFT_OPEN`: `allowed_phases = ["COMBAT"]`, payload `{}`
  - `CMD_DRAFT_PICK`: `allowed_phases = ["COMBAT"]`, payload `{ "slot": int(0..2), "replace_hand_slot"?: int(-1..3) }`
  - `CMD_DRAFT_SKIP`: `allowed_phases = ["COMBAT"]`, payload `{}`
  - `CMD_PLAY_CARD`: `allowed_phases = ["COMBAT"]`, payload `{ "card_uid": int(>=1), "target_type": "TURRET"|"CELL"|"GRID_ANY"|"ENEMY"|"GLOBAL"|"SOURCE"|"RECYCLE", "target_cell"?: int(-1..47), "target_enemy_uid"?: int(>=0), "target_lane_milli"?: int(0..10000) }`
- 扩展已有命令：
  - `CMD_BUY_META_UPGRADE`: `upgrade_id` 支持 `500001`（灵纹核心刻蚀）与 `500002`（阵眼解封）
- 事件摘要：
  - `EVT_LOADOUT_BOUGHT` / `EVT_LOADOUT_REROLLED` / `EVT_LOADOUT_EQUIPPED` / `EVT_LOADOUT_UNEQUIPPED` / `EVT_LOADOUT_INSURED` / `EVT_LOADOUT_SOLD` / `EVT_LOADOUT_SETTLED`
  - `EVT_BLUEPRINT_SAVED` / `EVT_BLUEPRINT_APPLIED` / `EVT_RELIC_CRACKED` / `EVT_WALL_HEALED`
  - `EVT_DRAFT_OFFERED` / `EVT_DRAFT_PICKED` / `EVT_DRAFT_SKIPPED`
  - `EVT_CARD_PLAYED` / `EVT_CARD_EFFECT_ENDED` / `EVT_CARD_SHATTER` / `EVT_CARD_KILL_PULSE` / `EVT_CARD_HAND_CLEARED`
- 错误码摘要：
  - `LOADOUT_TIER_LOCKED`、`LOADOUT_SOLD_OUT`、`LOADOUT_NO_FUNDS`、`LOADOUT_STASH_FULL`、`LOADOUT_BUDGET_EXCEEDED`、`LOADOUT_BAD_ITEM`、`LOADOUT_ALREADY_EQUIPPED`、`LOADOUT_INSURE_LIMIT`、`LOADOUT_NOT_EQUIPPED`、`LOADOUT_REROLL_UNAVAILABLE`
  - `RELIC_NOT_INSURABLE`、`INVALID_BLUEPRINT_SLOT`、`BLUEPRINT_EMPTY`、`UNKNOWN_UPGRADE_ID`
  - `DRAFT_ACTIVE`、`DRAFT_NOT_OPEN`、`DRAFT_NO_CHARGES`、`DRAFT_BAD_SLOT`、`DRAFT_HAND_FULL`、`DRAFT_BAD_REPLACE_SLOT`
  - `CARD_LOCKED`、`CARD_NOT_IN_HAND`、`CARD_TARGET_MISMATCH`、`CARD_BAD_TARGET`、`CARD_NO_TARGET`、`CARD_SOURCE_OFFLINE`、`CARD_OVERHEAT`、`CARD_NOTHING_TO_VENT`、`CARD_WALL_TOO_LOW`、`CARD_WAVE_LIMIT`、`CARD_RECYCLE_COOLDOWN`、`CARD_GCD`
