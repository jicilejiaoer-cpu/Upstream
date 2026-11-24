# TaskLink · 代理工作规则

`task_link.gd` 是地图和任务现场之间唯一的通信面。两侧的人都按 `docs/task-link.md` 里写的接口开发，所以这里的改动会影响所有人。

- 只新增，不改名、不删除已有的方法、信号、`entry` 的键和事件字段。确实要破坏兼容时，先向用户说明影响范围。
- 每次改动都在同一个提交里更新 `docs/task-link.md`、`docs/task-link-usage.md`、`game/tasks/AGENTS.md` 和 `game/tests/task_link_test.gd`。
- 这里不写任何具体任务或具体地图的名字。任务的信息来自 `res://tasks/<id>/task.json`，由 `game/src/sim/task_registry.gd` 扫描。
- 存档和结算留在 `game/src/store/` 和 `game/src/sim/`，`TaskLink` 只做转发和一次进场的状态管理。
- 改完运行 `task_link_test.gd`、`chapter_map_test.gd`、`field_arrival_test.gd`、`old_qingshan_test.gd`、`village_hub_test.gd`。
