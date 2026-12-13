# sim/ — Codex 独占纯逻辑仿真内核目录

此目录由 **Codex (`gpt-6.3-astra`)** 独占写入与维护。

## 强约束
- 仅使用纯 `RefCounted` GDScript，严禁继承 `Node` 或访问 `SceneTree` / `OS` / 渲染 API。
- 严格遵循 `contracts/` 中冻结的 Command / Event / SaveV1 契约与 `FIXED_SCALE = 1000` 定点数规则。
- Phase 1 计划实现模块：
  - `sim_rng.gd`（双流版本化确定性 PRNG）
  - `grid_dag.gd`（48 格 3 趟线性 Layered DAG 求值与 0 延迟悬停预览）
  - `sim_world.gd`（完整状态机、固定 20Hz 战斗/精炼/撤离/升级结算与回放哈希）
