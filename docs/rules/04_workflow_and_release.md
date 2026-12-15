# 领域规则 04：协作工作流、防漂移与发布门禁

> 适用范围：全仓库日常研发、Antigravity 与 Codex 双 AI 交接、Superpowers 工程纪律及三端发布。

## 1. Superpowers 工作流与任务分级

根据改动规模选用对应工作流，避免拍脑袋直接写代码：

1. **新系统、跨模块改动、阶段二拆分重构**：
   - 先走 `brainstorming` 对齐目标与方案 → 输出并批准设计书（`docs/superpowers/specs/`）→ 走 `writing-plans` 拆解任务计划（`docs/superpowers/plans/`）→ 在独立分支/隔离工作区按计划落地与评审。
2. **线上 Bug、异常种子、画面/交互故障**：
   - 先走 `systematic-debugging` 查清根因，先写能复现问题的失败用例再修复，严禁盲猜打补丁。
3. **任何“已完成 / 已通过 / 已修复”声明前**：
   - 严格遵守 `verification-before-completion`：必须在当前会话亲手执行验证命令并读完真实退出码与完整输出，禁止凭“应该没问题”或旧日志做结论。

## 2. 制作人 + Antigravity + Codex 协作交接协议

1. **严格守住独占边界**：
   - Antigravity 仅改表现层/数据/文档/工具；若需新增仿真规则或命令字段，**严禁私改 `sim/`**，必须先提契约提案交制作人与 Codex 审阅。
   - Codex 仅改 `sim/`/`tests/`/`tools/balance/`；若单测或压测暴露配表数值问题，给出量化压测报告交制作人拍板后由 Antigravity 更新 `data/`。
2. **交接摘要 4 要素**：每次跨代理交接或提请制作人验收时，简明列出：
   - 改动了哪些文件（附 `git diff --stat`）；
   - 是否触及 `contracts/`、`data/` 或 `assets/ASSET_MANIFEST.json`；
   - 实际跑了哪些校验命令及其真实结果；
   - 仍需制作人实机试玩确认的体验点（如有）。

## 3. 版本防漂移铁律（永不脱节）

为彻底杜绝早期 `AGENTS.md` 停留在 Phase 1 而代码已到 v2.0.0 的历史问题，设立三条硬同步规则：

1. **版本号联动**：凡升级 `data/*.json` 的 `data_version`、`contracts/*.schema.json` 的 `contract_version` 或 `save_version`，**必须同批次更新 `AGENTS.md` 顶部的 `governance-meta` 注释**，否则 `check_project.py --quick` 直接拦截提交。
2. **历史文档打标**：当大版本演进使某份 `docs/` 旧设计书不再代表现行限制时，必须在旧文档顶部加历史基线横幅并指向现行权威文档，严禁静默留坑。
3. **本地 `pre-commit` 常开**：任何新克隆或新工作区应运行 `python tools/install_hooks.py` 启用本地提交前静态守卫（秒级运行 `check_project.py --quick`），只允许在极端应急情况下使用 `--no-verify` 且须在下一提交补齐修复。

## 4. 验收闸门与三端发布 SOP

### 每次代码/配表提交前的验证阶梯
- **轻量文档/静态改后**：`python tools/check_project.py --quick`
- **常规功能/脚本/配表改后**：`python tools/check_project.py`（自动探测 Godot 4.7.2；若未在 `PATH` 或常见路径，设置环境变量 `$env:GODOT_BIN = "<path>"` 或传 `--godot`）
- **大版本/数值调整/发版前**：`python tools/check_project.py --runs 3000`（9,000 局蒙特卡洛压测零异常）

### Web H5 导出与 GitHub Pages 发布清单
1. 确认全量验证（含 `--runs 3000`）全部绿灯、`git status` 干净。
2. 导出单线程 Web 版并本地实测（必须经 HTTP 服务预览，防止 `file://` CORS 报错）：
   ```powershell
   New-Item -ItemType Directory -Force build/web | Out-Null
   & $env:GODOT_BIN --headless --path . --export-release "Web" "build/web/index.html"
   python tools/serve_web.py --open
   ```
3. 制作人实机确认开场积雪过渡、主页、布阵、战斗、撤离与音频无异常。
4. 先无推送演练发布脚本，再正式推送 `gh-pages`：
   ```powershell
   .\tools\publish_gh_pages.ps1 -NoPush
   .\tools\publish_gh_pages.ps1
   ```
5. 桌面端 Windows 导出物与密钥文件一律输出至 `build/`（已 `.gitignore`），严禁将 `.pck`/`.wasm`/`.apk`/`.keystore` 提交进仓库主干。
