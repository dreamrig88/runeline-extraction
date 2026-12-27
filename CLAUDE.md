# CLAUDE.md — 项目规范入口

本仓库唯一的顶层规范真相源是根目录的 **`AGENTS.md`**。

- 开始任何任务前，请先完整阅读 **`AGENTS.md`** 与 **`docs/STATE.md`**，了解当前版本与里程碑现状、目录物理独占边界与工程红线。
- 接着按本次涉及的目录，只按需阅读 **`docs/rules/`** 下对应的领域规则文件（`01_sim_and_contracts.md`、`02_ui_and_architecture.md`、`03_art_and_audio_bible.md`、`04_workflow_and_release.md`）。
- 任何提交或验收前，必须执行 `python tools/check_project.py --quick`（涉及代码/配表改动时执行 `python tools/check_project.py`）并确认通过。
- **严禁在本文件重复抄写具体规则**：所有规则更新一律只维护在 `AGENTS.md` 与 `docs/rules/`，防止跨工具规范分裂。
