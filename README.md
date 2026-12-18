# 灵纹产线：深渊撤离
*RuneLine: Abyssal Extraction*

**[Play Online / 在线试玩 ↗](https://dreamrig88.github.io/runeline-extraction/)**

Godot 4.7.2 · WebGL 2 · 单线程 Web 版 / Single-threaded Web build

## 守住城门，带走奇物

城门背后，8×6 格阵眼同时为防线与精炼产线供能。用 16 种模块搭出单向无环网络（DAG），让产源经催化器驱动炮台，或分流至精炼器，为 8 种奇物增值。用 3 个蓝图槽保存布局。

阵眼奇物随阵获胜至少一波，即可按当前护航倍率带出。临时装入按基础估值，暂存不带出。城门失守只救上锁奇物，每件赔稳撤收益的六成，最高为基础估值。战役共 10 波，第 11 波起进入无尽模式。

| 操作 | 方法 |
| --- | --- |
| 进入终端 | 点击、轻触，或按空格 / Enter |
| 布阵 | 点选暂存卡再点阵眼，或直接拖入。悬停预览伤害与精炼收益，右键卸回 |
| 战斗 | 通电炮台自动开火，点击顶部倍速键调整速度 |
| 保险与撤离 | 选中棋盘上的奇物并点「上保险锁」。过关后决定是否撤离 |

雪白封面上的 Copperplate 花体字在 2.50 秒变速积雪着色器中逐渐隐没，过渡到以半调网点与拉丝钛金属为主的前卫主界面。物理建模的冬季风声与细腻的操作拟音贯穿其间。

## Hold the gate, extract the relics

Behind the gate, an 8×6 rune grid powers both your defenses and your refinery. Connect 16 module types in a directed acyclic graph (DAG). Route energy through catalysts to turrets, or divert it to refiners to raise the value of eight relic types. Save layouts in three blueprint slots.

Win at least one wave with a relic on the board to earn the current multiplier. Last-minute cargo pays its base value. Benched relics are lost. If the gate falls, each locked relic pays 60% of its extraction value, capped at its base value. The campaign lasts 10 waves. Endless mode begins at W11.

| Action | Controls |
| --- | --- |
| Enter | Click, tap, or press Space / Enter |
| Build | Select a reserve card and a cell, or drag it into place. Hover to preview damage and refinement gains. Right-click to return a piece |
| Fight | Powered turrets fire automatically. Use the speed control at the top |
| Insure and extract | Select a placed relic and lock it for insurance. Decide whether to extract after each wave |

A 2.50-second speed-ramp shader buries the snow-white cover’s Copperplate lettering under snow. The Home screen pairs avant-garde halftone prints with brushed titanium, backed by physically modeled winter wind and tactile Foley.

## 工程结构 / Architecture

| Path | 职责 / Responsibility |
| --- | --- |
| [sim/](sim/) | 纯确定性仿真内核，千分制定点数 / Pure deterministic simulation with integer fixed-point math at scale 1000 |
| [data/](data/) | 数值与规则的唯一数据源 / JSON source of truth for balance and rules |
| [contracts/](contracts/README.md) | v2.1.0 命令、事件与存档契约 / Command, event and save contracts |
| [ui/](ui/) | 棋盘、战斗与主界面表现层 / Grid, combat and Home presentation |

## 本地运行与验证 / Local development

在仓库根目录使用 PowerShell，准备 Python 3、Godot 4.7.2 与同版本导出模板。将 `$Godot` 改为本机控制台程序路径。可在编辑器打开 `project.godot`，按 F5 运行。

Run PowerShell from the repository root with Python 3, Godot 4.7.2 and matching export templates installed. Set `$Godot` to your console executable. Open `project.godot` in the editor and press F5 to play.

### 数据、单测与五策略压测 / Validation, tests and 15,000 simulations

```powershell
$Godot = "C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
python tools/validate_data.py
& $Godot --headless --path . --import
& $Godot --headless --path . -s res://tests/run.gd -- --runs=3000
```

### Web 导出与预览 / Web release and preview

```powershell
New-Item -ItemType Directory -Force build/web | Out-Null
& $Godot --headless --path . --export-release "Web" "build/web/index.html"
python tools/serve_web.py --open
```

通过 [本地 HTTP 服务](http://127.0.0.1:8766/) 载入 WebAssembly。按 Ctrl+C 停止服务。  
Use the [local HTTP server](http://127.0.0.1:8766/) to load WebAssembly. Press Ctrl+C to stop it.

### GitHub Pages

` .\tools\publish_gh_pages.ps1 -NoPush ` 在临时仓库中提交导出文件，随后清理。去掉 `-NoPush` 会推送到 `origin/gh-pages`。Pages 发布源选该分支根目录。

` .\tools\publish_gh_pages.ps1 -NoPush ` commits the export in a disposable repository and cleans it up. Omit `-NoPush` to push to `origin/gh-pages`. Set the Pages source to the root of that branch.
