# Phase 2A 回归测试

在项目根目录运行。首次执行前先做无头导入，以注册全局 GDScript 类。

```powershell
python tools/validate_data.py
$godot = "E:\Edge下载\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . --import
& $godot --headless --path . -s res://tests/run.gd -- --runs=3000
```

省略 `--runs` 只运行单测。参数表示每种策略的局数，设为 3000 时共运行 15000 局。测试失败、策略命令异常或出现异常种子都会返回非零退出码。

- `test_grid.gd` 检查三趟供电、跨格边界、光环与预览。分别测量开局和满盘各 500 次，输出 P50、P99 和最大耗时，以 P99 低于 1 毫秒作为性能门槛。
- `test_combat.gd` 检查攻击、目标排序、逐帧状态、漏怪和超时。
- `test_economy.gd` 检查成长、掉落、蓝图、奇物、保险、战役与无尽结算。
- `test_replay.gd` 检查 RNG 向量、规范化哈希、事件、命令幂等性、迁移与回放。

- `test_overload.gd` 检查支路归属、伤害、熔断与回放。
- `test_extraction_finale.gd` 检查窗口、负重、计时、无炮破门和最后一 tick 裁定。
- `test_escort.gd` 和 `test_adversarial.gd` 检查历史存档、逐件估值和对抗策略。

每个用例独立复制配表。部分用例调整刷怪时间、敌人属性或初始布局来隔离机制。蒙特卡洛压测直接使用原始配表，方法见 `tools/balance/README.md`。
