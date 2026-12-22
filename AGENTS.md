<!-- governance-meta: project_phase=Phase 2A; active_milestone=M5; contract_version=2.2.0; data_version=2.2.0; save_version=3; godot_version=4.7.2 -->

# 《灵纹产线：深渊撤离》AI 编程规范总纲（AGENTS.md）

本文件是本仓库唯一的顶层研发规范与路由总纲（`CLAUDE.md` 仅指向本文件，不重复维护）。任何 AI 编程代理进入本仓库后，**必须先读本文件与 `docs/STATE.md`**，再执行第 0 步提示词重构并按需加载 `docs/rules/` 细则。

## 1. 当前项目现实快照（v2.2.0 · 当前里程碑 M5）

- **定位**：Godot 4.7.2（`GL Compatibility` / WebGL 2）双端策略塔防 × 奇物占格精炼 × 撤离游戏（Windows PC + 单线程 Web H5，后续适配移动端/TapTap）。
- **现行版本**：**Phase 2A / v2.2.0**（已全面超越旧 Phase 1 最小闭环限制）：
  - 8×6 底层棋盘（通过局外升级 `500002` 从 3×3 → 5×3 → 7×4 → 8×6 逐步解封）；
  - 交战过载阀、偶数波撤离窗口与 20 秒归航战、16 种模块、8 种奇物、10 波战役 + W11+ 无尽模式、双永久升级线（`500001` 灵纹核心刻蚀 + `500002` 阵眼解封）、3 槽位一键蓝图、`SaveV3`（自动兼容迁移 V1 / V2）。
- **权威真相源**：进度与下一站以 `docs/STATE.md` 与 `docs/ROADMAP.md` 为准；接口以 `contracts/README.md` 与 `contracts/*.schema.json` 为准；数值以 `data/*.json` 为准；资产归属以 `assets/ASSET_MANIFEST.json` 为准。

## 2. 第 0 步：提示词重构与进度续接（开工前必做）

收到制作人提示词后，**严禁跳过前置重构直接写代码**：
1. 先读 `docs/STATE.md` 与 `docs/ROADMAP.md` 对齐当前里程碑（`active_milestone`）。
2. 启用工作区技能 `.agents/skills/prompt-intake/SKILL.md`（跨工具遵循 `docs/templates/TASK_CARD_TEMPLATE.md`）：
   - **微调快速通道**：仅限**单文件 ≤ 20 行**且不触及 `sim/`、`tests/`、`tools/balance/`、`contracts/` 或 4 张 SHA-256 锁定原画的纯微调，声明一行快速通道说明后直接修改并跑 `check_project.py` 验收。
   - **标准任务卡通道**：其余所有需求在写代码前必须先重构成 **6 栏任务卡**（重构目标与里程碑 / 范围与不做项 / 自动命令+实机试玩双层 DoD / Git 分支与原子提交 / 子会话隔离策略 / 独占边界风险）经制作人确认后再进入设计、计划与编码。

## 3. 协作角色与目录物理独占边界（铁律）

- **制作人（人类）**：立项方向、任务卡/方案拍板与版本实机终审验收。
- **Antigravity**：总控统筹、里程碑账本、全部 Godot 实时表现/集成代码（`ui/`/`scenes/`/Shader/加载器/联动/状态机）、全局资产台账 `assets/ASSET_MANIFEST.json`、导出发布与自动化验收。
- **Codex**：离线重美术资产生产（Blender 5.3 / AE 24.2.1 / ComfyUI / `psd-tools` / StudioKit 溯源）、单件 `visual_asset_v1` 契约 JSON，以及 `sim/`、`tests/`、`tools/balance/` 确定性内核维护。

| 目录 / 文件 | 独占写入方 | 硬约束摘要 |
| :--- | :--- | :--- |
| `sim/` | **Codex 独占** | 纯 `RefCounted` 确定性内核，严禁 `Node`/`SceneTree`/浮点业务计算 |
| `tests/`、`tools/balance/` | **Codex 独占** | 确定性单测、回放哈希与蒙特卡洛数值压测 |
| `assets/fortress/`、`assets/modules/`、`tools/art_bake/` | **Codex 独占** | 离线 3D/AE 烘焙成品、贴图、图集、单件 `visual_asset_v1` JSON 与溯源清单 |
| `scenes/`、`ui/` | **Antigravity 独占** | 表现层无玩法规则状态；实时 Shader/加载器/联动/状态机；`.tscn` 单写；`.uid` 成对提交 |
| `assets/`（除 `fortress/`、`modules/`）、`data/`、`platform/`、`docs/`、`.agents/` | **Antigravity 独占** | 统一维护 `assets/ASSET_MANIFEST.json` 与 `.import`；里程碑维护于 `ROADMAP.md`/`STATE.md` |
| `tools/`（不含 `tools/balance/`、`tools/art_bake/`） | **Antigravity 独占** | 现行仅允许已登记生成器与校验/发布工具；`_legacy_archive/` 严禁运行 |
| `AGENTS.md`、`CLAUDE.md` | **Antigravity 维护** | 变更版本或里程碑时同步更新，受 `check_project.py` 防漂移强检 |
| `contracts/` | **双 AI 共同审阅** | 冻结 Command/Event/Save 契约；变更须生产方、消费方、样例、单测同步 |

## 4. 按需加载的领域规则路由（改前必读）

| 改动涉及范围 | 必读细则文件 | 核心关注点 |
| :--- | :--- | :--- |
| 跨会话续接、里程碑定位 | `docs/STATE.md`、`docs/ROADMAP.md` | 当前里程碑、下一步入口、里程碑出关 DoD |
| `sim/`、`contracts/`、`data/`、`tests/` | `docs/rules/01_sim_and_contracts.md` | 定点数、DAG 无环、PRNG、SaveV3、6 位 ID、契约同步 |
| `scenes/`、`ui/`、`platform/` | `docs/rules/02_ui_and_architecture.md` | 1280×720 布局、单文件行数红线、大文件拆分地图 |
| `assets/`、`tools/gen_*` | `docs/rules/03_art_and_audio_bible.md` | 现行视觉/音频圣经、4 张原画 SHA-256 锁、严禁混用旧风格 |
| 任务卡、Git、子会话、DoD、发版 | `docs/rules/04_workflow_and_release.md` | 第 0 步重构、分支与原子提交、子会话路由、双层 DoD、发版 |

## 5. 不可妥协的工程红线

1. **禁止跨独占区写入**：Antigravity 绝不私改 `sim/`/`tests/`/`tools/balance/`；Codex 绝不私改 `scenes/`/`ui/`/`assets/`。
2. **禁止版本或里程碑漂移**：修改 `data_version`、`contract_version`、`save_version` 或切换当前里程碑时，必须同批次同步本文件顶部 `governance-meta` 与 `docs/STATE.md` 的 `state-meta`（且里程碑编号须在 `docs/ROADMAP.md` 中存在）。
3. **禁止大文件继续膨胀**：普通及新建 `.gd` 上限 **450 行**；现存 3 个大文件采用“只减不增水位线”（`scenes/Main.gd` ≤ 850、`ui/CombatStage.gd` ≤ 520、`sim/sim_world.gd` ≤ 950），严禁再往 `Main.gd` / `CombatStage.gd` 塞新系统或新弹窗。
4. **禁止美术混用与覆盖原画**：严禁运行 `tools/_legacy_archive/` 下任何脚本；4 张受保护精修原画受 SHA-256 校验保护，新增或更换资产必须同步更新 `assets/ASSET_MANIFEST.json`。
5. **禁止写死本机绝对路径、遗漏 `.uid` 或中大型改动直推 `main`**：所有脚本支持 `GODOT_BIN` 或自动探测；`.gd`/`.gdshader` 必配 `.uid`；非微调改动一律走独立分支/worktree 与原子提交。

## 6. 标准验证与提交前门禁

所有改动在声明“完成”前，**必须实跑并亲眼确认以下命令通过**（禁止跳过）：

```powershell
# 1. 秒级静态与防漂移守卫（日常改完立刻跑；已由 pre-commit 钩子自动拦截）
python tools/check_project.py --quick

# 2. 完整回归（自动探测 Godot 4.7.2，含配表/守卫 + 无头导入 + 全量单测）
python tools/check_project.py

# 3. 发版前数值压测（15,000 局蒙特卡洛；可通过 GODOT_BIN 或 --godot 指定引擎路径）
python tools/check_project.py --runs 3000

# 4. 首次克隆本仓库后安装本地 pre-commit 钩子
python tools/install_hooks.py
```
