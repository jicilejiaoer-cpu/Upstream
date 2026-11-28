# Upstream

玩法以 `docs/spec.md` 为准。用户已确认使用 Godot，引擎与目录以该文档开头的 Godot 修订说明和 `README.md` 为准。

- 项目入口为 `game/project.godot`，引擎版本记录在 `.godot-version`。使用标准版 Godot 与 GDScript。
- 模拟层 `game/src/sim/` 使用独立于场景树的 GDScript 逻辑。游戏规则和数值遵循规格。原四幕走访的界面通过 GameStore 接入，地图任务的现场通过 TaskLink 接入，见下节。
- 界面文案来自内容表或 ink。第三方库和素材来源记录在根目录 `CREDITS.md`。
- `docs/design-content.md` 是用户提供的 Gemini 内容润色稿，人物与信物文案已接入。数值与范围差异记录在 `docs/spec.md` 开头。
- 本次基座对应 T01，并提供八户人物内容预览。后续任务与三人协作建议见 `README.md`，规格缺项见 `TODO.md`。
- 按 README 运行 Godot 的无窗口导入和测试，有画面改动时将截图放在 `game/screenshots/`。
- `.tscn`、`.tres`、`.gd`、`.uid` 和素材的 `.import` 配置进入 Git，`.godot/` 缓存由本机重建。

## 开发前先发布并认领任务

所有开发者和编码代理开始功能、修复或其他开发改动前，必须先把工作发布到云端协作台的「任务大厅」，再用实际开发者的账号认领。已有对应任务时直接认领该任务，避免重复发布。同一项工作已由本人认领时，核对后继续。每项可独立并行的开发工作分别登记。

1. 使用桌面 App 或网页版登录，查看任务大厅。用 MCP 时先调用 `list_tasks` 核对当前成员和已有任务。
2. 没有对应任务时，点击「发布任务」，或通过 `save_task` 创建公开待认领任务。填写工作范围、验收条件和前置依赖，负责人留空。
3. 在大厅点击「认领」，或调用 `claim_task`。核对任务状态为「进行中」且负责人为本人后再动手。遇到前置未完成、他人已认领或版本冲突时，先核对最新任务状态。
4. 在同一任务更新进度，提交代码后记录 PR 地址和验证结果，由负责人调用 `set_task_status` 将 `stage` 设为 `done`，进度自动记为 100%。MCP 写操作使用最新 `revision` 和本次操作的 UUID，重试同一操作时沿用 UUID。

[云端协作台](https://zhaozhaoyue.top/qingshan/board/) · [桌面安装与 MCP 配置](tools/board/app/README.md)

## 地图与任务的隔离

地图和任务由不同的人并行开发。为了让各自的分支能按任意顺序合并，两边不引用对方的文件，只通过自动加载 `TaskLink` 往来。动手前先判断要改的文件属于哪一侧，只改那一侧。

| 侧 | 文件 | 只能依赖 |
| --- | --- | --- |
| 任务 | `game/tasks/<id>/` 整个目录、清单 `scene` 指向的场景及其脚本（现有的是 `game/src/world/old_qingshan.gd`）、`game/tests/<id>_test.gd` | `TaskLink` 的 `entry`、`submit`、`remember`、`leave`，以及 `GameStore.content`、`EntryPreferences` |
| 地图 | 村图 `game/src/ui/village_hub.gd`、`game/src/ui/field_*.gd`、`game/scenes/ui/village_hub.tscn` 和 `field_*.tscn`、`game/data/field_*.json` | `TaskLink` 的地图侧方法和信号，以及模拟规则 |
| 核心 | `game/src/link/`、`game/src/sim/`、`game/src/store/`、`game/project.godot` | 改动要同时更新 `docs/task-link.md` 和 `game/tests/task_link_test.gd` |

- 做任务：新建 `game/tasks/<id>/task.json` 即登记，不改任何公共文件。数值变化只写在本任务的 `rules.gd` 里。先读 `game/tasks/AGENTS.md`。
- 做地图：不写任何任务场景的路径、任务 ID 和 `res://tasks/`。用 `TaskLink.tasks_at(地点)` 查这里有什么任务。先读 `game/src/ui/AGENTS.md`。
- 任务之间互不读写记录。先后次序写进清单的 `requires`。
- 需求跨了两侧时分两步做，先在核心加接口并更新手册和契约测试，再让两侧各自使用。不要为了省事让一侧直接引用另一侧。
- 任何一侧改完都运行 `game/tests/task_link_test.gd`，它会指出越界的文件和改法。
- 「地图」指全景村图 `village_hub`，它是主场景。二维图集 `chapter_map` 是旧的任务地图，`docs/map-task-api.md`、`map-integration.md`、`map-development.md`、`map-collaboration.md` 描述的是它的旧接口 v1，新任务不要照着做。现行说明是 `docs/task-link-usage.md` 和 `docs/task-link.md`。
