# 界面目录 · 代理工作规则

这个目录里有三类文件，改之前先分清。

- **村图（地图侧）**：`village_hub.gd` 和全部 `field_*.gd`。这是现行主地图。
- **二维图集（旧版）**：`chapter_map*.gd`、`growth_hud.gd`、`map_task_shell.gd`。接口 v1，只做维护，新功能不加在这里。
- **原四幕走访的界面**：其余文件。通过 `GameStore` 接入，与地图任务无关。

## 改村图时

村图与任务现场只通过自动加载 `TaskLink` 往来。完整接口见 `docs/task-link.md` 第 4 节。

1. 不写任何任务场景的路径和任务 ID，不出现 `res://tasks/`，不预载任务的脚本。要进入某个地点时用 `TaskLink.tasks_at(地点ID)` 查任务，用 `TaskLink.resources(任务ID)` 取要加载的资源。
2. 不直接调用 `GameStore` 名字带 `map` 的方法。读数用 `TaskLink.snapshot()` 和 `TaskLink.display_snapshot()`。
3. 送玩家进现场前调 `TaskLink.begin(任务ID, {"site": 地点ID, "home": 自己的场景路径})`，场景没切成功就调 `TaskLink.end()`。村图加载时调一次 `TaskLink.take_return()`。
4. 任务结算的演出只走事件队列：取 `TaskLink.next_feedback()`，演完调 `TaskLink.acknowledge(event)`。变化到画面的对应关系只写在 `village_hub.gd` 的 `_react(event)` 里。
5. 图标、读数、房屋样式这类持久外观从 `TaskLink.display_snapshot()` 推出，不靠事件去改，否则重启后会丢。某个任务是否办妥读 `display_snapshot().tasks[任务ID].done`，任务 ID 来自 `TaskLink.tasks_at(地点ID)`。没有规则的任务不在 `tasks` 里。
6. 不为某个任务写特例。任务需要专门的演出时，让它在规则里发 `tx.cue("名字")`，在 `_react` 里按名字加一个分支。
7. 村图需要任务侧提供新信息时，先在 `game/src/link/task_link.gd` 加接口，不要去读任务的文件。

改完运行：

```sh
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/field_arrival_test.gd
godot --headless --path game --script res://tests/village_hub_test.gd
```
