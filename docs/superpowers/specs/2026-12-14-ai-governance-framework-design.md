# 《灵纹产线：深渊撤离》AI 编程规范框架设计书

- **日期**：2026-12-14
- **目标仓库**：`E:\Godot\runeline-extraction`（GitHub: `dreamrig88/runeline-extraction`）
- **当前基线版本**：Phase 2A / `contract_version = 2.0.0` / `data_version = 2.0.0` / `save_version = 2` / Godot 4.7.2
- **状态**：待制作人审阅批准（批准后进入实施计划）

---

## 1. 意图与背景（Why）

《灵纹产线：深渊撤离》已从早期原型进入长期在研阶段，采用 **“人类制作人终审与验收 + Antigravity（表现层/工具/统筹）+ Codex（仿真内核/单测/数值压测）”** 的双 AI 协同模式，同时接入了 Superpowers 工程工作流插件，且后续可能交叉使用 Claude Code 或其他 AI 编程工具。

本次对仓库现状的全面审计暴露出 4 个已经发生、且会随迭代迅速放大的长期维护风险：

1. **规范与代码已脱节、无法统一**：现有根目录 `AGENTS.md`（36 行）仍停留在 Phase 1，明文写着“仅允许 6 种模块、1 种奇物、3 波撤离、严禁蓝图”，与现行 `contracts/README.md` v2.0.0（16 模块、8 奇物、10 波 + 无尽、双升级线、3 槽蓝图）直接冲突；同时缺少 `CLAUDE.md` 入口，且验证命令硬编码了个人下载目录绝对路径 `E:\Edge下载\...`。
2. **核心表现脚本严重膨胀，缺少“防越改越崩”的护栏**：`scenes/Main.gd` 已达 **1,536 行**（混合仿真桥接/存档、5 步新手教学、主页工坊设置、战斗主界面、暂存标本卡、三大弹窗、全局输入共 7 块职责），`ui/CombatStage.gd` 已达 **1,125 行**（混合事件状态、粒子 VFX、5 层场景与炮台渲染、血条 HUD 共 4 块职责），而项目目前只有仿真核单测，没有 UI 冒烟测试与文件膨胀红线。
3. **三代美术脚本与残留资产混存，极易混用和误覆盖**：`tools/` 根目录混放着 3 个历史时期的生成脚本，其中 6 个脚本已过时（包括 `gen_art_klein_scenes.py`——其输出路径 `bg_corridor/bg_furnace/bg_vault.png` 已被提交 `140bfd6` 的精修 Risograph 原画取代）。一旦后续 AI 误跑旧脚本，就会直接覆盖现行精修画面或图标；`assets/art/` 下还残留未被引用的 `cover_workshop.png`、`cover_monolith.png` 以及仅在 `Main.gd:431` 被隐藏节点预加载的旧立绘 `agent_01_neutral.png`。
4. **规范靠“口头提醒”，缺少自动兜底**：仓库目前无本地 Git Hooks，也无统一的防漂移、`.uid` 成对、资产清单或代码红线校验命令。

制作人的核心诉求：**现在就让长期项目进入规范化运转，确保规范与代码长期统一、杜绝美术混用、防止核心大脚本继续膨胀导致“改一处崩三处”，同时不能因为建规范而把当前稳定的线上版本改坏。**

---

## 2. 目标、非目标与反目标

### 目标（阶段一：本次落地）
1. **单一权威总纲 + 跨工具统一入口**：重写 `AGENTS.md`（≤ 150 行，含机器可解析版本元信息），新增精简 `CLAUDE.md` 路由指向它，彻底消除多端/多会话规范分叉。
2. **按需加载的领域规则体系**：在 `docs/rules/` 拆出 4 份聚焦短文档（仿真与契约、表现层与防膨胀边界、美术与音频圣经、研发工作流与发布门禁），替代越堆越长的单文件说明。
3. **美术防混用物理隔离 + 原画防覆盖保护**：将 6 个淘汰美术脚本迁入 `tools/_legacy_archive/` 并加禁跑说明；建立机器可读资产台账 `assets/ASSET_MANIFEST.json`，用 SHA-256 锁定 4 张精修原画，明确 4 个现行唯一生成器与 3 张历史残留贴图状态。
4. **硬约束自动门禁 + 可选提交前拦截**：交付跨路径、零第三方依赖的 `tools/check_project.py`（支持秒级 `--quick` 静态守卫与完整 Godot 导入/单测/压测）与 `tools/install_hooks.py`（一键安装 Git `pre-commit`）。
5. **大文件“止血”与阶段二安全瘦身路线图**：为 `Main.gd`、`CombatStage.gd`、`sim_world.gd`、`RuneGridBoard.gd` 设立“只减不增水位线”，为所有新建与普通 `.gd` 设定 450 行硬上限，并把后续安全拆分拆解为可执行的阶段二路线图。

### 非目标（阶段一明确不做）
- **不修改任何运行时玩法/UI/仿真代码**（不动 `sim/`、`scenes/Main.gd`、`ui/`、`platform/`、`data/`、`contracts/` 逻辑代码），保证阶段一零玩法与画面回归风险。
- **不删除** `Main.gd:431` 隐藏引用的 `assets/art/agent_01_neutral.png`（标记为 `legacy_hidden_ref`，留待阶段二连同死代码一并清理）；也不物理删除 `cover_workshop.png` 和 `cover_monolith.png`（标记为 `legacy_unreferenced` 并通过守卫禁止新代码引用，保留历史备份）。
- **不重命名** `contracts/save_v1.schema.json`（保留原文件名以兼容现有 `tools/validate_data.py` 与外部依赖，在文档中写明其内容已是向后兼容 v1 的 SaveV2）。
- 不引入任何 Python 第三方包（新脚本仅用 Python 3 标准库）。

### 反目标（出现即视为设计失败）
- 产出一份动辄 500+ 行、充满废话或互相矛盾的巨型 `AGENTS.md`。
- 只有文字规范没有机器自动拦截（规范写完一周后再次过期漂移）。
- 归档脚本或引入校验后导致现有 `validate_data.py`、Godot 无头导入、单测或 Web/PC 导出失败。
- 在任何规范或脚本中硬编码个人电脑绝对路径。

---

## 3. 工程约束

1. **严格遵守目录物理独占边界**：
   - `sim/`、`tests/`、`tools/balance/` 为 **Codex 独占**（阶段一严格只读，绝不改动）。
   - `contracts/` 为 **双 AI 共审**（阶段一严格只读，绝不改动）。
   - 阶段一全部写入限定在根目录规范文件（`AGENTS.md`、`CLAUDE.md`）、`docs/`、`assets/ASSET_MANIFEST.json` 与 `tools/`（不含 `tools/balance/`）。
2. **运行环境**：Windows PowerShell 5.1 + Git for Windows + Python 3（本机 3.14.10，代码兼容 Python 3.10+）+ Godot 4.7.2 Console。
3. **Godot 资产完整性**：仓库所有 `.gd` / `.gdshader` 必须与 `.uid` 成对提交（当前 0 缺失），移动或新增脚本不得破坏 `.godot` 无头导入。

---

## 4. 方案对比与选型

在敲定设计前，我们对比了 3 条可行路线：

| 方案 | 做法 | 核心利弊 |
| :--- | :--- | :--- |
| **方案 A：仅建规范与门禁** | 搭建统一入口、模块化规则、隔离旧美术脚本、上线自动守卫，暂不动 `Main.gd` / `CombatStage.gd` | 零风险、上线快；但现有 2,600 行大脚本没有后续安全消债路线 |
| **方案 B：建规范 + 立即大拆大文件** | 建框架的同时立刻重构拆分 `Main.gd` 与 `CombatStage.gd` | 一次性结构清爽；但在无 UI 冒烟测试下猛动 2,600 行运行中的表现与教学代码，极易引入隐性界面/时序 Bug |
| **方案 C：两阶段稳妥推进（已选定）** | **阶段一**零风险落地完整规范框架 + 美术隔离 + 自动防漂移与防膨胀门禁；**阶段二**先补 UI 无头冒烟测试，再按“每次只拆一块、拆完即测”稳步瘦身大文件 | 兼顾“今天就止血统一”与“线上版本零回归”，最贴合制作人怕改崩的核心顾虑 |

**最终选定：方案 C**（由制作人明确拍板）。本文档完整定义**阶段一的落地规格**，并锁定**阶段二的承接路线图**。

---

## 5. 阶段一详细设计

### 5.1 目标文件结构

```text
runeline-extraction/
├── AGENTS.md                                  # [重写] 唯一规范总纲（≤150行，含机器可解析版本元信息）
├── CLAUDE.md                                  # [新建] 跨工具薄入口（≤25行，指向 AGENTS.md，禁止重复写规则）
├── assets/
│   └── ASSET_MANIFEST.json                    # [新建] 现行资产、4张受保护精修原画(SHA-256)、4个现行生成器与残留图台账
├── docs/
│   ├── 01_design_coupling_and_numerical_spec.md  # [顶部加横幅] 注明为 Phase 1 历史基准，v2.0.0 权威见 contracts/README.md
│   ├── rules/
│   │   ├── 01_sim_and_contracts.md            # [新建] 仿真核与契约铁律（Codex 独占边界）
│   │   ├── 02_ui_and_architecture.md          # [新建] 表现层职责边界、单文件红线与 Main/CombatStage 拆分地图
│   │   ├── 03_art_and_audio_bible.md          # [新建] 现行克莱因蓝版画×极地风雪视觉/音频圣经与防混用流程
│   │   └── 04_workflow_and_release.md         # [新建] Superpowers + 双 AI 协作流程、防漂移同步与三端发布门禁
│   └── superpowers/specs/
│       └── 2026-12-14-ai-governance-framework-design.md  # 本设计书
└── tools/
    ├── check_project.py                       # [新建] 一键验收与防漂移守卫（--quick 静态守卫 / 全量含 Godot 回归）
    ├── install_hooks.py                       # [新建] 一键安装/卸载本地 Git pre-commit 钩子
    ├── validate_data.py                       # [保留] 现有配表与契约强检，由 check_project.py 自动调用
    ├── gen_title_calligraphy.py               # [保留·现行] 标题/徽标金属寒霜花体字生成器
    ├── gen_icons_editorial.py                 # [保留·现行] 25 枚实体物理版画图标生成器
    ├── gen_enemies_plp.py                     # [保留·现行] 10 种机械墨影敌人 SVG 生成器
    ├── gen_audio.py                           # [保留·现行] 44.1kHz 物理建模拟音与极地风雪声景生成器
    ├── serve_web.py / publish_gh_pages.ps1    # [保留·现行] Web H5 预览与发布工具
    ├── balance/                               # [保留·Codex独占] 蒙特卡洛与策略脚本
    └── _legacy_archive/                       # [新建] 历史淘汰美术脚本物理隔离区（严禁运行）
        ├── README.md                          # [新建] 醒目禁用警示与世代对应说明
        ├── comfy_art_pipeline.py              # [git mv] Era 1 暗黑厚涂 ComfyUI 管线
        ├── gen_art_2a_pack.py                 # [git mv] Era 1 暗黑鎏金场景与立绘裁切
        ├── gen_icons_v2a.py                   # [git mv] Era 1 暗黑鎏金新中式图标
        ├── gen_art_plp_scenes.py              # [git mv] Era 2 点·线·面黑白场景
        ├── gen_icons_plp.py                   # [git mv] Era 2 点·线·面工业蓝图图标
        └── gen_art_klein_scenes.py            # [git mv] Era 2.5 程序生成克莱因蓝场景（已被 140bfd6 精修原画取代）
```

### 5.2 顶层入口与版本防漂移（`AGENTS.md` + `CLAUDE.md`）

1. **`AGENTS.md`（唯一权威总纲，硬限制 ≤ 150 行）**：
   - **机器可解析元数据块**（置顶，采用 HTML 注释或统一 `key: value` 表格行，供 `check_project.py` 解析校验）：
     - `project_phase`: `Phase 2A`
     - `contract_version`: `2.0.0`
     - `data_version`: `2.0.0`
     - `save_version`: `2`
     - `godot_version`: `4.7.2`
   - **角色与目录物理独占边界表**：明确制作人（终审验收）、Antigravity（`scenes/`、`ui/`、`assets/`、`data/`、`platform/`、`docs/`、非 `balance` 的 `tools/`、根目录入口文档）、Codex（`sim/`、`tests/`、`tools/balance/`）、双 AI 共审（`contracts/`）。
   - **按需阅读路由表**：明确“改任何文件前，必须只读与改动目录对应的 `docs/rules/01..04_*.md`”，禁止凭记忆发挥。
   - **现行项目现实快照**：一句话写清当前不是 Phase 1，而是 v2.0.0（16 模块、8 奇物、10 波战役 + W11+ 无尽、双升级线 `500001`/`500002`、3 槽蓝图、SaveV2）。
   - **强制验收门禁**：所有合并/提交前必须通过 `python tools/check_project.py --quick`，涉及代码或配表改动且本机有 Godot 时必须通过 `python tools/check_project.py`（发布前加 `--runs 3000`）。严禁写死任何绝对路径。
2. **`CLAUDE.md`（薄路由文件，≤ 25 行）**：
   - 仅声明：`AGENTS.md` 是本仓库唯一规范真相源；先读 `AGENTS.md`，再按任务范围读 `docs/rules/`；不要把项目规则重复抄写到 `CLAUDE.md`。
3. **历史设计书消歧**：
   - 在 `docs/01_design_coupling_and_numerical_spec.md` 顶部追加显式提示块：说明该文档为 Phase 1 数值与耦合原始设计基准，自 Phase 2A（v2.0.0）起的扩容规则以 `contracts/README.md` 与 `data/*.json` 为准。

### 5.3 四份领域规则模块（`docs/rules/`）

每份规则聚焦单一领域、控制在 60~120 行，只写“AI 靠读代码猜不出来、或容易踩坑的硬规矩”：

1. **`01_sim_and_contracts.md`（仿真核与契约铁律）**：
   - Codex 独占目录与纯 `RefCounted` 零 `Node`/零 `SceneTree`/零浮点规范（说明文件边界 `_normalize_json` 是唯一允许处理 `TYPE_FLOAT` 的入口）。
   - `FIXED_SCALE = 1000`、`TICK_HZ = 20`、3 趟 Layered DAG、SplitMix64 双流 PRNG、`seq >= 1` 幂等、SaveV2 兼容 v1 迁移与校验和规则。
   - 6 位 ID 分段永不复用；契约变更必须双 AI 共审且生产方/消费方/Schema/样例/单测同批次更新。
2. **`02_ui_and_architecture.md`（表现层边界与防膨胀规范）**：
   - 表现层严格无规则状态（只发 `Command`、渲染 `Snapshot` 与回放 `Event`）；1280×720 16:9 横屏主舞台布局；GL Compatibility / WebGL 2 与单线程 Web 导出兼容禁忌；`.tscn` 单写与 `.uid` 必须成对提交。
   - **文件行数硬红线**：普通及新建 `.gd` 上限 **450 行**；4 个历史/核心大文件设定**只减不增水位线**（`scenes/Main.gd` ≤ 1,550、`ui/CombatStage.gd` ≤ 1,140、`sim/sim_world.gd` ≤ 950、`ui/RuneGridBoard.gd` ≤ 550）。
   - **防继续塞屎铁律**：明文禁止向 `Main.gd` 和 `CombatStage.gd` 新增任何独立系统或新弹窗；附上两份大文件的**子模块职责拆分地图**（`Main.gd` 7 块、`CombatStage.gd` 4 块），规定以后一旦新增功能或大幅修改其中某一块，必须先将其抽出为独立脚本并同步下调水位线。
3. **`03_art_and_audio_bible.md`（美术与音频圣经 · 防混用铁律）**：
   - **现行唯一美学基调**：
     - 开场封面：雪白底 + 金属寒霜 Copperplate 花斜体字 + 2.50 秒变速积雪消融 Shader。
     - 主界面与战斗：克莱因蓝 × 档案纸白 × 版画网点 × 拉丝钛金属（建筑几何结构，无写实人物立绘）。
     - 图标与敌人：实体物理机械/古物图鉴版画 SVG（`gen_icons_editorial.py`）+ 机械墨影高对比敌人 SVG（`gen_enemies_plp.py`）。
     - 音频：44.1kHz 物理建模拟音与极地风雪声景（`gen_audio.py`），**严禁合成廉价正弦/方波电子哔哔音**。
   - **资产分级与禁区**：明列 4 张受 SHA-256 保护的精修原画（`home_world.png`、`bg_corridor.png`、`bg_furnace.png`、`bg_vault.png`）、4 个现行唯一生成器、6 个已移入 `tools/_legacy_archive/` 的禁跑旧脚本、以及 3 张历史残留贴图的处理规则。
   - **新增/更新资产标准 4 步**：先确认符合现行美学 → 仅使用现行生成器或制作人确认的精修原画 → 更新 `assets/ASSET_MANIFEST.json`（更新精修原画必须同步刷新 SHA-256 并在提交说明中写明原因）→ 运行 `python tools/check_project.py --quick` 通过。
4. **`04_workflow_and_release.md`（协作流程、防漂移与发布门禁）**：
   - **Superpowers 衔接**：新功能/大改先走 `brainstorming` → `writing-plans`；修 Bug 走 `systematic-debugging`；任何“已完成/已修复”声明前必须走 `verification-before-completion` 实跑校验命令。
   - **双 AI 交接协议**：Antigravity 不跨线改 `sim/`/`tests/`/`tools/balance/`；Codex 不跨线改 `scenes/`/`ui/`/`assets/`；涉及 `contracts/` 或 `data/` 变更时输出明确变更摘要供制作人与另一方审阅。
   - **版本防漂移铁律**：升级 `data_version`、`contract_version`、`save_version` 或项目阶段时，必须同步更新 `AGENTS.md` 元数据块，否则门禁直接拦截。
   - **三端构建与发布 SOP**：Windows / Web H5 导出、本地 `serve_web.py` 预览、`publish_gh_pages.ps1`（先 `-NoPush` 演练再推送）的检查清单。

### 5.4 美术防混用台账（`assets/ASSET_MANIFEST.json`）

- 采用纯 JSON，结构包含：
  - `manifest_version`: `"1.0.0"`
  - `style_era`: `"klein-editorial-snow-v3"`
  - `active_generators`: 映射 4 个现行脚本到它们负责生成的目录/文件模式。
  - `archived_generators`: 记录已迁入 `tools/_legacy_archive/` 的 6 个脚本及淘汰原因（文档可追溯，且守卫脚本禁止它们再出现在 `tools/` 根目录）。
  - `protected_bespoke_assets`: 4 张精修原画的精确 `path`、`sha256`、`provenance_commit` 和 `description`：
    - `assets/art/home_world.png`（`8350c88b...`，`dd63425`）
    - `assets/art/bg_corridor.png`（`b8507401...`，`140bfd6`）
    - `assets/art/bg_furnace.png`（`970e0bcb...`，`140bfd6`）
    - `assets/art/bg_vault.png`（`8a38bd82...`，`140bfd6`）
  - `active_assets`: 按类别声明所有现行活跃资产（支持明确文件列表或 glob 匹配规则，如 `assets/icons/mod_*.svg`、`assets/icons/relic_*.svg`、`assets/icons/vault_lock.svg`、`assets/enemies/enemy_*.svg`、`assets/audio/*.wav`、`assets/shaders/*.gdshader`、`assets/fonts/*`、`assets/art/title_runeline_italic.png`、`assets/art/home_title_emblem.png`）。
  - `legacy_assets`: 明确列出 3 张历史残留贴图及其允许的引用边界：
    - `assets/art/cover_workshop.png`: `status = "legacy_unreferenced"`, `allowed_refs = []`
    - `assets/art/cover_monolith.png`: `status = "legacy_unreferenced"`, `allowed_refs = []`
    - `assets/art/agent_01_neutral.png`: `status = "legacy_hidden_ref"`, `allowed_refs = ["scenes/Main.gd"]`（计划阶段二移除）

*(设计决策标注：阶段一不硬删 `cover_workshop.png` 和 `cover_monolith.png`，以防你日后需要回看历史概念稿；改为在台账中标记为禁止任何代码引用，既零信息损失又彻底防混用。)*

### 5.5 一键验收与防漂移守卫（`tools/check_project.py` + `tools/install_hooks.py`）

#### `tools/check_project.py` 的职责与命令行接口
仅依赖 Python 3 标准库，支持：
- `python tools/check_project.py --quick`：执行全部 6 项静态与数据守卫（不启动 Godot，秒级完成，用于 `pre-commit` 与日常高频校验）。
- `python tools/check_project.py [--godot PATH] [--runs N]`：先跑完 `--quick` 全部 6 项，再自动查找 Godot 4.7.2 Console 可执行文件并依次执行：
  - 第 7 项：`Godot --headless --path . --import`
  - 第 8 项：`Godot --headless --path . -s res://tests/run.gd`（若指定 `--runs N` 且 `N > 0`，追加 `-- --runs=N`）

#### 6 项静态守卫检查的精确口径
1. **配表与契约强检**：直接调用现有 `tools/validate_data.py`（作为子进程运行，复用全部既有逻辑，不重复造轮子）。
2. **规范与版本防漂移**：
   - 验证 `AGENTS.md`（行数 ≤ 150）、`CLAUDE.md`（存在且提及 `AGENTS.md`）、`docs/rules/01_sim_and_contracts.md`、`02_ui_and_architecture.md`、`03_art_and_audio_bible.md`、`04_workflow_and_release.md` 全部存在。
   - 解析 `AGENTS.md` 顶部的版本元数据块，强制校验其 `data_version` 等于 `data/rules.json` 的 `data_version`，`contract_version` 等于 `contracts/commands.schema.json` 的 `contract_version`，`save_version` 等于 `contracts/save_v1.schema.json` 的 `save_version`。
3. **`.uid` 成对守卫**：遍历仓库所有 `.gd` 和 `.gdshader`（排除 `.godot/`、`.git/`、`build/`），检查同名 `.uid` 文件必须存在。
4. **`sim/` 确定性与物理隔离静态守卫**：
   - 扫描 `sim/*.gd`，先去除 `#` 注释和字符串字面量。
   - 严禁出现 `extends Node`、`Node2D`、`Control`、`SceneTree`、`get_tree`、`Engine.get_frames`、`randf`、`randi`、`randomize`、`Time.get_`、`OS.get_`。
   - 严禁出现浮点类型注解（`:\s*float\b`、`->\s*float\b`）与 `float(` 强制转换（允许 `_normalize_json` 文件边界函数中使用 `TYPE_FLOAT` 与 `absf`）。
5. **美术与资产防混用守卫**：
   - 读取 `assets/ASSET_MANIFEST.json`。
   - 校验 `protected_bespoke_assets` 中 4 张原画文件存在且实际 SHA-256 与清单完全一致（一旦被误跑脚本覆盖立即报红失败）。
   - 扫描 `assets/` 下全部实际资产文件（排除 `.import`、`.uid` 和 `ASSET_MANIFEST.json` 本身），任何一个文件必须命中 `protected_bespoke_assets`、`active_assets` 或 `legacy_assets` 之一，杜绝无人认领的杂图混入。
   - 扫描 `scenes/`、`ui/`、`platform/`、`sim/` 中的 `.gd` 与 `.tscn` 里的字面 `res://assets/...` 路径（不含含 `%` 的动态格式化模板），校验目标文件全部存在，且任何 `legacy_assets` 不得出现在 `allowed_refs` 之外的文件中。
   - 校验 `tools/` 根目录：所有 `gen_*.py` 或 `*art_pipeline*.py` 脚本必须登记在 `active_generators` 中，同时确认 `archived_generators` 均已不在 `tools/` 根目录而在 `tools/_legacy_archive/` 内。
6. **脚本膨胀水位线守卫**：
   - 扫描仓库全部 `.gd`（排除 `.godot/`、`.git/`、`build/`），按 UTF-8 `splitlines()` 统计行数。
   - 豁免水位线表（写入 `check_project.py` 顶部显式常量，阶段二每拆完一块必须同步下调）：
     - `scenes/Main.gd`: `1550`（当前 1,536）
     - `ui/CombatStage.gd`: `1140`（当前 1,125）
     - `sim/sim_world.gd`: `950`（当前 870）
     - `ui/RuneGridBoard.gd`: `550`（当前 535）
   - 其余所有 `.gd` 文件硬上限：**450 行**。任何文件超线即报错，提示按 `docs/rules/02_ui_and_architecture.md` 拆分。

#### Godot 路径自动探测策略（彻底告别硬编码）
按以下顺序查找 Godot 4.7.2 控制台可执行文件：
1. CLI 参数 `--godot <path>`
2. 环境变量 `GODOT_BIN`
3. 系统 `PATH` 中的 `Godot_v4.7.2-stable_win64_console.exe` / `godot4` / `godot`
4. 本地常见候选目录自动扫描（含桌面与常见工具盘目录下匹配 `*Godot*4.7*console*.exe`，不含硬编码唯一死路径）
5. 若均未找到：报错并给出明确设置 `GODOT_BIN` 或传入 `--godot` 的说明，不静默跳过测试。

#### 本地 Git Hook 安装脚本（`tools/install_hooks.py`）
- 生成 `.git/hooks/pre-commit`（POSIX sh 脚本，兼容 Git for Windows）：提交前自动运行 `python tools/check_project.py --quick`，失败则阻止提交并输出清晰错误项（保留 `git commit --no-verify` 作为极端应急逃生口）。
- 若 `.git/hooks/pre-commit` 已存在且非本脚本生成，不直接覆写，提示加 `--force` 才替换；支持 `--uninstall` 安全卸载。

---

## 6. 阶段二承接路线图（后续独立迭代，本次不实施）

阶段一框架落地并稳定后，下一步专门开启独立迭代安全瘦身两个大脚本：

1. **前置安全网（先测后拆）**：在 `tests/` 或 `tools/` 新增最小无头 UI 冒烟测试（验证 `Main.tscn` 实例化、进入主页/工坊/档案/设置/开局/切战斗/开弹窗全程零报错、无空节点引用）。
2. **分步拆分 `scenes/Main.gd`（每次仅拆 1 块，拆完必跑全量验收 + 试玩）**：
   - 第 1 刀：抽出 5 步新手教学控制器（约 120 行）→ 下调 `Main.gd` 水位线。
   - 第 2 刀：抽出奖励/结算/帮助三大弹窗控制器（约 250 行）→ 下调水位线。
   - 第 3 刀：抽出暂存区标本卡构建与拖拽面板（约 220 行）→ 下调水位线。
   - 第 4 刀：抽出大厅工坊/设置绑定并清理死代码 `_hub_agent_tex` 与旧图 `agent_01_neutral.png` → 下调水位线。
3. **分步拆分 `ui/CombatStage.gd`**：
   - 第 1 刀：抽出粒子消散与闪光 VFX 管理器（约 250 行）→ 下调水位线。
   - 第 2 刀：抽出场景背景/城门/激光炮台绘制器（约 350 行）→ 下调水位线。

---

## 7. 留给实现者决定的事项

以下实现细节不在设计层锁死，由实施计划与编码阶段按工程最佳实践自行决定：
- `tools/check_project.py` 的终端输出格式（如分组汇总、颜色开关、退出码细节）与内部函数组织方式。
- `tools/check_project.py` 自身的自测用例结构（可用 `unittest` + `tempfile` 构造隔离夹具，验证每一项守卫在“合规通过”和“违规拦截”两种路径下都能准确工作，且不污染 `tests/` 这一 Codex 独占目录，例如放在 `tools/test_check_project.py`）。
- `docs/rules/01..04_*.md` 的具体行文措辞与示例排版（只要覆盖本设计定义的全部条款且保持精炼易读）。
- `AGENTS.md` 顶部元数据块的具体语法形态（只要 `check_project.py` 与 `AGENTS.md` 精确一致且对人眼友好）。
