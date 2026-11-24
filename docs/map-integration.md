# 第一章地图 · 任务接入

> **旧版，仅作参考。** 本页描述二维图集 `chapter_map` 用 `GameStore` 托管 Control 现场的做法（接口 v1）。新任务一律按[使用说明](task-link-usage.md)和[通信开发手册 v2](task-link.md)开发：文件放在 `game/tasks/<id>/`，现场只调用 `TaskLink`。两处说法不一致时以 v2 为准。

F5 在标题选「第一章任务地图」，或打开 `game/scenes/ui/chapter_map.tscn` 按 F6。原画上的三枚名签打开走访手记，手记按任务 ID 找现场场景。地图、养成栏、状态规则和存档已经可运行。任务作者负责本点的现场内容与回访，实施顺序和整章联调路线见开发手册。[第一章并行开发手册](map-development.md) · [地图分工](map-collaboration.md) · [素材放置位置](map-art-direction.md)

## 接入一个现场

1. 在 Godot 中用[公共任务壳](../game/scenes/map_tasks/task_shell.tscn)创建继承场景，根节点为 Control。把根节点的 `task_id` 设为自己的 ID，保存为 `res://scenes/map_tasks/<id>.tscn`。地图下次打开本点手记即显示「进入现场」。三个 ID 分别是 `chen_accounts`、`reservoir_sample`、`fund_charter`。
2. 把对白、物品名和按钮文字放进自己的 `res://tasks/<id>/task.json`。保留现有手记字段与 `track`，C 同时保留 `advice` 的前置提示。可以增加本点的 `lines` 等字段。脚本放 `res://src/map_tasks/<id>/`，新增素材放 `res://assets/map_tasks/<id>/`。公共地图及 GameStore 已登记三个 ID，每人只需要提交自己的文件。
3. 现场的交互脚本继承 `res://src/ui/map_task_shell.gd`。在 `_ready()` 里先 `super()`，然后按 `entry["record"]` 恢复已贴账页、瓶签或契面。从玩家动作调用 `submit(op)`，成功时可以播放本地递物、留档或签约动作。办完或中途离开都调用 `leave()`。
4. 地图宿主把中部区域交给现场，两端保留公共养成栏。任务在场时提交的数值已存档，公共栏在回到地图后随对应动画更新。现场填满父 Control 即可，1280 × 800 逻辑画布下可用区域为 1280 × 640。Esc 和底栏的「回到地图」均能离开。子场景若需要拦截 Esc 结束拖放，可先消费该次输入。

以下片段可挂到继承了公共任务壳的 A 场景。示例场景中放两个 Button，并将它们设为场景唯一节点 `Compensation`、`Back`，在根节点设置任务 ID，即可独立试一次贴账。

```gdscript
extends "res://src/ui/map_task_shell.gd"

func _ready() -> void:
    super()
    %Compensation.disabled = entry["record"]["compensation"]
    %Compensation.pressed.connect(_place_compensation)
    %Back.pressed.connect(leave)

func _place_compensation() -> void:
    if submit("compensation"):
        %Compensation.disabled = true
```

自行搭建的场景也可使用相同接口。根 Control 声明无参数信号 `return_requested`，返回时发出。地图负责挂载与释放，公共任务壳另外处理直接按 F6 运行时返回地图的情况。

## GameStore 与状态

字段、拒绝条件、回执顺序、地图原图版本与数值动画以[地图与任务接口 v1](map-task-api.md)为准。

| 接口 | 调用时机与结果 |
| --- | --- |
| `GameStore.begin_chapter_map()` | 地图进场自动读取本章专用检查点。任务壳在独立运行时初始化。 |
| `GameStore.read_map_task(id) -> Dictionary` | 任务进场读取 `state`、`record`、`available` 的副本，公共任务壳的 `entry` 保存本次初读。 |
| `GameStore.chapter_map_snapshot() -> Dictionary` | 读取已保存的整章状态。二维地图按事件播放进度读取 `map_display_snapshot()`。 |
| `GameStore.submit_map_task(id, op) -> bool` | 经 `SimStep.step` 路由到本点规则。动作有效且检查点写入成功才更新状态、发 `state_changed(sim)` 并返回 true。无效、重复或前置不足返回 false。 |
| `record()`、`submit(op)`、`leave()` | 公共任务壳按根节点的 `task_id` 读记录、提交操作、返回地图。 |
| `GameStore.content.map_tasks[id]` | 读取缓存的点位名签、说明和本点自定义文案。 |

本章保存到 `user://upstream_chapter_map.json`，每次接受动作后先写临时文件再替换。原四幕走访使用 `user://upstream_save.json`。专用状态保存在 `sim["chapterMap"]`，每个任务读取自己的 `tasks[id]`。已完成点仍可回访。

| 任务 | 合法操作 | 状态和结算 |
| --- | --- | --- |
| `chen_accounts` | `compensation`、`work_note`，任意顺序 | 先保存本张方案。两张都贴齐时烟火气记为 35，然后置 `done`。 |
| `reservoir_sample` | `sample` → `file_record` | 前者置 `sampled`，后者置 `done`。调查可在开春后补做。 |
| `fund_charter` | `pledge` → `seal` | 留意向置 `pledged`。有效落印还要 A 的 `done` 为真，依次记录本点 `done` → `tokens = 6` → `vetoes = 2` → `spring = true`，整笔存档。 |

三处都可从新局访问。开章 `clarity = 20`，`warmth = -1` 对应「待走访」，基金与否决次数尚为零。烟火首笔记录由老陈确认产生。水质和烟火的四阶下限是 0、31、61、86。春季初值 20／35／6／2，精确的澄澈度和烟火气可悬停或点按查看。真实春季可按各级门槛投资四个节点，预览春季可查配表。季末发放反哺留给季节结算模块。[第一幕与养成配表](upstream.md)

## 各自试跑

首次导入后从仓库根目录运行。演练场会新建临时检查点，使用相同的动作接口准备进度并打开本点手记。现场文件尚未提交时会显示接入状态。换成 `done` 可以直接检查本点回访。

```sh
godot --headless --path game --editor --import
godot --path game --script res://tests/map_task_preview.gd -- chen_accounts partial
godot --path game --script res://tests/map_task_preview.gd -- reservoir_sample fresh
godot --path game --script res://tests/map_task_preview.gd -- fund_charter ready
```

| 演练参数 | A | B | C |
| --- | --- | --- | --- |
| `fresh` | 空白账页 | 空瓶 | 首次入王家 |
| `partial` | 已贴补偿 | 已取样 | 已留意向，老陈尚未确认 |
| `ready` | 已贴补偿，可补务工帖 | 已取样，可归档 | 已留意向，老陈已确认，B 尚未取样 |
| `done` | 已确认账页 | 已归档 | 已盖章，余额 6，可回访 |

公共地图上的「预览春季」使用内存样本，返回时恢复本局。正式落印后切到真实春季。验证接入、当局存档、复访和四阶边界可运行下列测试。第二行需图形桌面，截图输出到 `game/screenshots/`。

```sh
godot --headless --path game --script res://tests/chapter_map_test.gd
godot --path game --script res://tests/chapter_map_test.gd -- --screenshots
```
