# 领域规则 04：提示词重构、Git/子会话纪律、验收标准与发布门禁

> 适用范围：全仓库所有日常需求入口、Antigravity 与 Codex 双 AI 协作、里程碑推进与三端发布。

## 1. 第 0 步：提示词优化与 6 栏任务卡重构（入口闸门）

1. **先续接记忆再思考**：每次新会话先读 `AGENTS.md` → `docs/STATE.md` → `docs/ROADMAP.md`，明确当前处于哪个里程碑及下一站目标。
2. **微调快速通道（唯一豁免条件）**：仅当改动同时满足 **单文件 ≤ 20 行 + 不触及 `sim/`/`tests/`/`tools/balance/`/`contracts/` + 不触及 4 张 SHA-256 锁定精修原画 + 无新文件或版本升级** 时，可声明一行 `[Fast-Path 微调]` 后直接实施并跑 `check_project.py` 验收。
3. **非微调强制重构任务卡**：按 `.agents/skills/prompt-intake/SKILL.md` 与 `docs/templates/TASK_CARD_TEMPLATE.md` 先将口语提示词优化重构成 **6 栏任务卡**（目标与里程碑 / 范围与不做项 / 双层 DoD / Git 策略 / 子会话策略 / 独占区风险）交制作人拍板：
   - 新功能 / 架构拆分：任务卡对齐后衔接 Superpowers `brainstorming` → 设计书（`docs/superpowers/specs/`）→ `writing-plans`（`docs/superpowers/plans/`）。
   - 缺陷 / 异常排错：任务卡对齐后衔接 `systematic-debugging`，先写复现失败用例再修，严禁盲猜打补丁。

## 2. Git 分支隔离与原子提交铁律

1. **非微调严禁直改 `main`**：凡进入标准任务卡通道的改动，必须先通过 `using-git-worktrees`（目录 `.worktrees/<topic>`）或独立分支（`feat/<topic>`、`fix/<topic>`、`refactor/<topic>`）隔离工作区，保护 `main` 随时可运行、可发版。
2. **原子提交可单点回滚**：计划拆出的每个独立子任务在测试通过后必须**立刻单独提交**（`feat(...)` / `fix(...)` / `refactor(...)` / `docs(...)` / `chore(...)`），严禁把多个无关模块攒成一个几千行的大提交。
3. **合并与收尾**：全部分支验证与独立复审通过后，走 `finishing-a-development-branch` 由制作人选择合并回 `main`、提 PR 或保留分支；合并后必须在 `main` 再跑一次完整回归确认绿灯。

## 3. 子会话（Subagent）上下文隔离路由矩阵

为防止长对话产生“上下文腐烂”与“自己审自己看不出盲区”，以下场景**必须开启全新干净子会话**：

| 场景 | 必须调度的子会话类型 | 目的 |
| :--- | :--- | :--- |
| 跨多目录广域读代码、查历史或外部文档调研 | 只读 `research` 子会话 | 避免大量原始文件探索塞爆主会话上下文 |
| 2 个以上互不共享文件、无先后依赖的独立子任务 | `dispatching-parallel-agents` 并行子会话 | 隔离各自修改边界、提升推进效率 |
| 多任务计划（≥ 2 个 Task）想要逐任务强门禁 | `subagent-driven-development` 实施+评审子会话 | 每个任务零历史包袱实施并独立过审 |
| 多步计划在主会话连续执行完毕后的收尾阶段 | **全新高阶模型 `research` 评审子会话** | 强制独立第二视角做全分支 diff 总审，严禁作者自审代替 |

## 4. 双层验收标准（DoD）与完成前验证

每个非微调任务在写第一行代码前必须锁死双层 DoD，并在收尾按 `verification-before-completion` 逐条核销：
1. **A 层（自动化可证伪命令）**：当前会话亲手运行并确认退出码为 `0`：
   - 文档/静态规则改动：`python tools/check_project.py --quick`
   - 代码/配表/场景改动：`python tools/check_project.py`（含 Godot 4.7.2 `--import` + 57 项单测 + 本次新增单测/冒烟）
   - 数值/波次/掉落/发版改动：`python tools/check_project.py --runs 3000`（五策略 15,000 局蒙特卡洛零异常）
2. **B 层（制作人实机试玩清单）**：向制作人提交具体可操作、可感知的 2–5 条试玩检查点（例如开场过渡、拖拽预览、弹窗阻断、音效反馈），不做笼统的“请测试一下”。

## 5. 里程碑账本与版本防漂移同步

1. **收尾必更 `docs/STATE.md`**：每次完成里程碑子项（如 `M1-1`）或阻塞状态变化，同分支必须更新 `docs/STATE.md` 的完成记录、下一步入口与顶部 `last_updated`。
2. **里程碑三方对齐**：切换当前里程碑时，必须同批次更新 `AGENTS.md`（`active_milestone`）、`docs/STATE.md`（`current_milestone`）与 `docs/ROADMAP.md` 状态标记，`check_project.py --quick` 会自动强检三方一致。
3. **版本号联动与本地钩子常开**：升级 `data_version`、`contract_version` 或 `save_version` 必须同步更新 `AGENTS.md` `governance-meta`；克隆仓库后运行 `python tools/install_hooks.py` 保持 `pre-commit` 常驻拦截。

## 6. 双 AI 交接与三端发布 SOP

1. **Antigravity ↔ Codex 4 要素交接**：跨代理交接或提请制作人验收时，固定汇报：① `git diff --stat` 文件清单；② 是否触及 `contracts/`、`data/` 或 `ASSET_MANIFEST.json`；③ 实跑验证命令与真实输出摘要；④ B 层制作人待试玩项。
2. **Web H5 导出与 GitHub Pages 发布**：
   - 先跑通 `python tools/check_project.py --runs 3000` 且确认 `git status` 干净；
   - 导出 `build/web/index.html` 并用 `python tools/serve_web.py --open` 本地 HTTP 实机核验（禁直接双击 `file://`）；
   - 先跑 `.\tools\publish_gh_pages.ps1 -NoPush` 演练无误，再正式执行 `.\tools\publish_gh_pages.ps1` 推送 `gh-pages`；所有构建产物与签名密钥严禁入库主干。
