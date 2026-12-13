# tests/ — Codex 独占自动化单测与回归目录

Phase 1 入口约定：`res://tests/run.gd`

CI 运行命令：
```powershell
& "E:\Edge下载\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s res://tests/run.gd -- --runs=10000
```
失败必须以非零状态码退出。
