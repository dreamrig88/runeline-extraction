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
| **所有新建与普通 `.gd` 文件** | **450** | ≤ 377 | 严格封顶，超线即拆分 |
| `scenes/Main.gd`（M1 已瘦身） | **850** | 823 | **只减不增水位线**（原 1,541 行，已拆出 5 个子模块） |
| `ui/CombatStage.gd`（M1 已瘦身） | **520** | 506 | **只减不增水位线**（原 1,125 行，已拆出 2 个子模块） |
| `sim/sim_world.gd`（核心调度） | **950** | 870 | Codex 核心调度上限，超线须拆出子模块 |
| `ui/RuneGridBoard.gd`（历史豁免） | **550** | 547 | **只减不增水位线**，新增交互反馈已外置至 `ui/GridJuiceLayer.gd` |

**防继续塞代码铁律**：严禁向 `scenes/Main.gd` 或 `ui/CombatStage.gd` 新增任何独立功能模块、新弹窗、新新手步骤或新特效系统；新功能必须新建独立小脚本（≤ 450 行）并通过清晰信号/方法接入。

## 3. 现存大文件职责拆分地图

### `scenes/Main.gd`（当前 1,536 行，混杂 7 块职责）
1. **仿真桥接与持久化**（核心保留）：`_load_ssot_data`、`_init_simulation`、`_dispatch_write`、`_dispatch_preview`、`_handle_events`、`_persist_save`
2. **5 步新手教学状态机**（优先抽出 → `ui/TutorialController.gd`）：`_tutorial_*`、`_check_tutorial`、`_show_tutorial`、`_advance_tutorial`、`_finish_tutorial`
3. **奖励 / 结算 / 帮助三大弹窗**（抽出 → `ui/BattleOverlays.gd`）：`_build_*_overlay`、`_refresh_*_overlay`
4. **暂存标本卡构建与拖拽**（抽出 → `ui/BenchTrayPanel.gd`）：`_drag_bench_card`、`_specimen_stat`、`_specimen_card`、`_refresh_bench_tray`
5. **主页 / 工坊 / 设置与偏好绑定**（抽出 → `ui/HubCoordinator.gd`）：`_build_hub_view`、`_build_workshop`、`_build_settings`、`_load_preferences`、`_refresh_hub_view`
6. **战斗主视图布局与遥测检查栏**：`_build_battle_view`、`_refresh_battle_view`、`_render_*_telemetry`、`_refresh_inspector_bar`
7. **全局输入与 Toast 通知**：`_unhandled_input`、`_on_android_back`、`_show_toast`

### `ui/CombatStage.gd`（当前 1,125 行，混杂 4 块职责）
1. **战斗事件消费与敌方状态同步**（核心保留）：`apply_events`、`sync_enemies_from_snapshot`、`_track_enemy`
2. **粒子消散与闪光 VFX 系统**（优先抽出 → `ui/CombatVfxSystem.gd`）：`_push_particle`、`_spawn_*_dissipation`、`_spawn_flare`、`_draw_fx_layers`、`_draw_cross_flare`
3. **5 层背景、城门与激光炮台渲染**（抽出 → `ui/CombatStageRenderer.gd`）：`_draw_sky`、`_draw_engraving`、`_draw_causeway`、`_draw_fortress_gate`、`_draw_scifi_laser_turret`
4. **敌方模型与血条 / Boss 横幅 HUD**：`_draw_enemies`、`_draw_enemy_meter`、`_draw_boss_banner`、`_draw_overlay_hud`

## 4. 阶段二安全瘦身执行顺序（先测后拆）

1. **前置安全网**：先新增最小无头 UI 冒烟测试（验证 `Main.tscn` 实例化、切主页/弹窗/开局/战斗零报错），没有冒烟测试保护前不重构大文件。
2. **小步拆分**：按上述地图每次仅拆 1 个独立子模块；拆分 `HubCoordinator` 时顺带清理 `Main.gd:430-433` 死代码 `_hub_agent_tex` 及旧立绘 `assets/art/agent_01_neutral.png`。
3. **拆完即锁**：每拆出 1 块后，跑通全量验证、让制作人实机确认无回归，并立刻下调 `tools/check_project.py` 中对应文件的水位线。
