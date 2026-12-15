<!-- governance-meta: project_phase=Phase 2A; contract_version=2.0.0; data_version=2.0.0; save_version=2; godot_version=4.7.2 -->

# 《灵纹产线：深渊撤离》AI 编程规范总纲（AGENTS.md）

本文件是本仓库唯一的顶层研发规范与路由总纲（`CLAUDE.md` 仅指向本文件，不重复维护）。任何 AI 编程代理进入本仓库后，**必须先读本文件**，再按本次改动范围按需阅读对应 `docs/rules/` 细则。

## 1. 当前项目现实快照（v2.0.0）

- **定位**：Godot 4.7.2（`GL Compatibility` / WebGL 2）双端策略塔防 × 奇物占格精炼 × 撤离游戏（Windows PC + 单线程 Web H5，后续适配移动端/TapTap）。
- **现行版本**：**Phase 2A / v2.0.0**（已全面超越旧 Phase 1 最小闭环限制）：
  - 8×6 底层棋盘（通过局外升级 `500002` 从 3×3 → 5×3 → 7×4 → 8×6 逐步解封）；
  - 16 种模块、8 种奇物、10 波战役 + W11+ 无尽模式、双永久升级线（`500001` 灵纹核心刻蚀 + `500002` 阵眼解封）、3 槽位一键蓝图、`SaveV2`（自动兼容迁移 `SaveV1`）。
- **权威真相源**：接口与规则以 `contracts/README.md` 与 `contracts/*.schema.json` 为准，数值以 `data/*.json` 为准，资产归属以 `assets/ASSET_MANIFEST.json` 为准。

## 2. 协作角色与目录物理独占边界（铁律）

- **制作人（人类）**：立项方向、玩法/美术/体验拍板与版本终审验收。
- **Antigravity**：总控架构、策划文档、表现层 UI/视觉/音频、资产台账、工具链与发布。
- **Codex**：纯确定性仿真内核、单测、回放校验与蒙特卡洛数值压测。

| 目录 / 文件 | 独占写入方 | 硬约束摘要 |
| :--- | :--- | :--- |
| `sim/` | **Codex 独占** | 纯 `RefCounted` 确定性内核，严禁 `Node`/`SceneTree`/浮点业务计算 |
| `tests/`、`tools/balance/` | **Codex 独占** | 确定性单测、回放哈希与蒙特卡洛数值压测 |
| `scenes/`、`ui/` | **Antigravity 独占** | 表现层无玩法规则状态；`.tscn` 单写；`.uid` 成对提交 |
| `assets/`、`data/`、`platform/`、`docs/` | **Antigravity 独占** | 美术/音频须登记 `assets/ASSET_MANIFEST.json`；配表严禁浮点 |
| `tools/`（不含 `tools/balance/`） | **Antigravity 独占** | 现行仅允许 4 个生成器与校验/发布工具；`_legacy_archive/` 严禁运行 |
| `AGENTS.md`、`CLAUDE.md` | **Antigravity 维护** | 变更版本或边界时同步更新，受 `check_project.py` 防漂移强检 |
| `contracts/` | **双 AI 共同审阅** | 冻结 Command/Event/Save 契约；变更须生产方、消费方、样例、单测同步 |

## 3. 按需加载的领域规则路由（改前必读）

不要把所有规则塞进对话上下文，**只读与你本次改动相关的细则**：

| 改动涉及范围 | 必读细则文件 | 核心关注点 |
| :--- | :--- | :--- |
| `sim/`、`contracts/`、`data/`、`tests/` | `docs/rules/01_sim_and_contracts.md` | 定点数、DAG 无环、PRNG、SaveV2、6 位 ID、契约同步 |
| `scenes/`、`ui/`、`platform/` | `docs/rules/02_ui_and_architecture.md` | 1280×720 布局、单文件行数红线、大文件拆分地图 |
| `assets/`、`tools/gen_*` | `docs/rules/03_art_and_audio_bible.md` | 现行视觉/音频圣经、4 张原画 SHA-256 锁、严禁混用旧风格 |
| 流程协作、版本升级、导出发布 | `docs/rules/04_workflow_and_release.md` | Superpowers 工作流、双 AI 交接、防漂移同步、双端发布 |

## 4. 不可妥协的工程红线

1. **禁止跨独占区写入**：Antigravity 绝不私改 `sim/`/`tests/`/`tools/balance/`；Codex 绝不私改 `scenes/`/`ui/`/`assets/`。
2. **禁止规范与版本漂移**：凡修改 `data_version`、`contract_version`、`save_version` 或项目阶段，必须同批次更新本文件顶部 `governance-meta` 注释。
3. **禁止大文件继续膨胀**：新建及普通 `.gd` 上限 **450 行**；现存 4 个大文件采用“只减不增水位线”（`scenes/Main.gd` ≤ 1550、`ui/CombatStage.gd` ≤ 1140、`sim/sim_world.gd` ≤ 950、`ui/RuneGridBoard.gd` ≤ 550），严禁再往 `Main.gd` / `CombatStage.gd` 塞新系统或新弹窗。
4. **禁止美术混用与覆盖原画**：严禁运行 `tools/_legacy_archive/` 下任何脚本；4 张受保护精修原画受 SHA-256 校验保护，新增或更换资产必须同步更新 `assets/ASSET_MANIFEST.json`。
5. **禁止写死本机绝对路径与遗漏 `.uid`**：所有脚本必须支持环境变量 `GODOT_BIN` 或自动探测；每个 `.gd` / `.gdshader` 必须成对提交同名 `.uid`。

## 5. 标准验证与提交前门禁

所有改动在声明“完成”前，**必须实跑并亲眼确认以下命令通过**（禁止跳过）：

```powershell
# 1. 秒级静态与防漂移守卫（日常改完立刻跑；已由 pre-commit 钩子自动拦截）
python tools/check_project.py --quick

# 2. 完整回归（自动探测 Godot 4.7.2，含配表/守卫 + 无头导入 + 全量单测）
python tools/check_project.py

# 3. 发版前数值压测（9,000 局蒙特卡洛；可通过 GODOT_BIN 或 --godot 指定引擎路径）
python tools/check_project.py --runs 3000

# 4. 首次克隆本仓库后安装本地 pre-commit 钩子
python tools/install_hooks.py
```
