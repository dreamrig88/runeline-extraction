# 领域规则 02：表现层职责边界与防膨胀规范

> 适用目录：`scenes/`、`ui/`、`platform/`（Antigravity 独占）。核心目标：杜绝“改一处崩三处”，在保证线上版本稳定的前提下止血并安全瘦身大文件。

## 1. 表现层架构边界（铁律）

1. **零玩法规则状态**：`scenes/` 与 `ui/` 只负责采集手势/键鼠输入、派发 `Command`、渲染 `Snapshot`、回放 `Event` 与播放音效/Shader，**严禁在 UI 脚本里自行计算伤害、暴击、精炼价值、掉率或改写游戏胜负逻辑**。
2. **1280×720 16:9 横屏布局骨架**：
   - `project.godot` 锁定 `1280×720`、`canvas_items` + `expand`、`snap_controls_to_pixels = true`。
   - 战斗界面维持已验收定调的“左侧战场主舞台 + 中部防御城门 + 右侧城后阵眼蓝图与底部暂存标本栏”结构，未经制作人明确要求禁止推翻横屏骨架。
3. **GL Compatibility / WebGL 2 与单线程 Web 约束**：
   - 渲染器锁定 `gl_compatibility`，编写 `.gdshader` 与视觉效果时严禁依赖仅 Forward+ 支持的特性或需要多线程 `SharedArrayBuffer` 的 Web API。
   - `platform/web_shell.html`、`platform/PlatformAdapter.gd`、`platform/AudioManager.gd` 改动必须保证单线程 Web 导出与桌面端双向可用。
4. **场景与 UID 完整性**：
   - `.tscn` 严格由 Antigravity 单写，严禁并发多代理修改同一场景文件。
   - 新增或重命名任何 `.gd` / `.gdshader` 时，必须运行 Godot `--import` 生成并成对提交同名 `.uid` 文件（由 `check_project.py --quick` 强拦截）。

## 2. 脚本行数硬红线（防膨胀止血）

所有 `.gd` 文件的行数由 `tools/check_project.py --quick` 自动强检（UTF-8 `splitlines()` 计数，LF/CRLF 一致）：

| 文件范围 | 硬上限（行） | 当前基线 | 管理策略 |
| :--- | :---: | :---: | :--- |
| **所有新建与普通 `.gd` 文件** | **450** | ≤ 395 | 严格封顶，超线即拆分 |
| `scenes/Main.gd`（M1 已瘦身） | **850** | 826 | **只减不增水位线**（原 1,541 行，已拆出 5 个子模块） |
| `ui/CombatStage.gd`（M1 已瘦身） | **520** | 510 | **只减不增水位线**（原 1,125 行，已拆出 2 个子模块） |
| `sim/sim_world.gd`（核心调度） | **950** | 870 | Codex 核心调度上限，超线须拆出子模块 |
| `ui/RuneGridBoard.gd`（历史豁免） | **550** | 549 | **只减不增水位线**，新增交互反馈已外置至 `ui/GridJuiceLayer.gd` |

**防继续塞代码铁律**：严禁向 `scenes/Main.gd` 或 `ui/CombatStage.gd` 新增任何独立功能模块、新弹窗、新新手步骤或新特效系统；新功能必须新建独立小脚本（≤ 450 行）并通过清晰信号/方法接入。

## 3. 大文件职责拆分落地台账（M1 已完成）

### `scenes/Main.gd`（1,541 行 → 826 行，水位线锁定 ≤ 850）
1. **仿真桥接、战斗主视图组装与持久化**（保留在 `Main.gd`）：`_load_ssot_data`、`_init_simulation`、`_dispatch_write`、`_dispatch_preview`、`_handle_events`、`_persist_save`、`_build_battle_view`
2. **5 步新手教学状态机**（已抽出 → `ui/TutorialController.gd`）
3. **奖励 / 结算 / 帮助三大弹窗**（已抽出 → `ui/BattleOverlays.gd`）
4. **暂存标本卡构建与拖拽**（已抽出 → `ui/BenchTrayPanel.gd`）
5. **主页 / 工坊 / 档案 / 设置与偏好绑定**（已抽出 → `ui/HubCoordinator.gd`，已清理死代码 `_hub_agent_tex` 与 3 张旧图）
6. **战斗顶部标题与遥测检查栏格式化**（已抽出 → `ui/BattleInspector.gd`）

### `ui/CombatStage.gd`（1,125 行 → 510 行，水位线锁定 ≤ 520）
1. **战斗事件消费、视觉顿帧与敌方状态同步**（保留在 `CombatStage.gd`）
2. **粒子消散、震屏弹簧、双环冲击波与防重叠弹字**（已抽出 → `ui/CombatVfxSystem.gd`）
3. **5 层背景、城门与科幻电磁激光炮台渲染**（已抽出 → `ui/CombatStageRenderer.gd`）

## 4. 瘦身验收准则（M1 已收官）

- 已上线 `tools/smoke_ui.gd` 并固化为 `tools/check_project.py` 第 9 道门禁；
- 所有拆出与新增表现层脚本均严格 ≤ 450 行并成对提交 `.uid`，水位线已在 `tools/check_project.py` 锁紧。
