# 地图与任务 · 使用说明

写给要动手的人。按自己的角色读对应一节，照着做一遍就能跑通。接口字段和事件格式的完整表格在[通信开发手册](task-link.md)。

**一句话**：任务是 `game/tasks/<任务ID>/` 下的一个目录。现场场景用 `TaskLink` 读进场数值、提交结算、回地图。地图收到结算后逐条演出。两边不引用对方的文件。

## 准备

使用 Godot 4.7.2 标准版。下面的命令都从仓库根目录运行。拉取代码或新增文件后先导入一次。

```sh
godot --headless --path game --editor --import
```

## 我做任务

以新建一个「溪口取样」任务 `creek_survey` 为例。全程只在自己的目录里新建文件。

### 第 1 步　登记任务

新建 `game/tasks/creek_survey/task.json`。目录名和 `id` 必须相同。保存后任务就登记好了。

```json
{
  "id": "creek_survey",
  "scene": "creek_survey.tscn",
  "sites": ["lake"],
  "rules": "rules.gd"
}
```

`sites` 写这个任务属于村图的哪个地点，可选值是 `market`、`school`、`hall`、`library`、`visitor`、`nature`、`lake`。任务所在的地方不在其中时不写这一项。`scene` 和 `rules` 是相对本目录的路径。

### 第 2 步　写数值规则

新建 `game/tasks/creek_survey/rules.gd`。它决定有哪些动作、各自改什么数。

```gdscript
extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"sampled": false, "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["creek_survey"]
	if task["done"]:
		return []
	return ["file"] if task["sampled"] else ["sample"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "sample":
		tx.mark("sampled")
		return
	tx.mark("done")
	tx.add_progress("clarity", 5)
```

`INITIAL_RECORD` 是这个任务要存档的进度，必须有 `done`。`available` 返回现在能做的动作名，`apply` 写这个动作带来的变化。写的先后就是地图演出的先后。

### 第 3 步　做现场场景

在 Godot 里新建场景，根节点用 Node3D（做 2D 现场用 Control 也可以），保存为 `game/tasks/creek_survey/creek_survey.tscn`。加两个 Button，命名为 `Take` 和 `Back`，都勾选「作为场景唯一名称访问」。把下面的脚本挂到根节点。

```gdscript
extends Node3D

const TASK := "creek_survey"


func _ready() -> void:
	var entry: Dictionary = TaskLink.entry(TASK)
	%Take.text = "归档" if entry.record.sampled else "取样"
	%Take.disabled = entry.available.is_empty()
	%Take.pressed.connect(_act)
	%Back.text = "返回主地图" if entry.back.is_empty() else entry.back
	%Back.pressed.connect(TaskLink.leave)


func _act() -> void:
	var op: String = TaskLink.entry().available[0]
	if TaskLink.submit(op):
		%Take.text = "归档"
		%Take.disabled = TaskLink.entry().available.is_empty()
```

现场只做三件事：进场时按 `entry` 恢复画面，玩家做成一件事时 `submit`，离开时 `leave`。数值由规则算，存档由框架写。

### 第 4 步　试跑

```sh
godot --headless --path game --editor --import
godot --path game --script res://tests/task_preview.gd -- creek_survey
```

现场打开后点「取样」，再点「归档」，然后点返回。游戏回到村图，水质读数从 20 变到 25，库岸出现水纹标记。存档写在临时目录，不影响自己的游戏进度。

想从中间进度开始，就在 `task.json` 里加预设，然后把预设名写在命令后面。

```json
"fixtures": {
  "sampled": {"tasks": {"creek_survey": {"sampled": true}}}
}
```

```sh
godot --path game --script res://tests/task_preview.gd -- creek_survey sampled
```

### 第 5 步　合并前检查

```sh
godot --headless --path game --script res://tests/task_link_test.gd
```

看到 `PASS` 即可提交。报错时每一行都会写明是哪个任务、哪个文件、哪条规则。提交时带上 Godot 生成的 `.uid` 和 `.import` 文件。

### 常用做法

| 我想… | 做法 |
| --- | --- |
| 进场时恢复上次的画面 | 读 `entry.record`，里面是 `INITIAL_RECORD` 各字段的当前值。 |
| 显示当前水质、烟火、筹码 | 读 `entry.progress.clarity`、`warmth`、`tokens`。 |
| 让玩家的选择影响结果 | `TaskLink.submit("choose", {"option": "b"})`，规则里用 `tx.args.option` 读取。 |
| 存一个分数或一段文字 | 在 `INITIAL_RECORD` 里加整数或文本字段，规则里用 `tx.note("score", 7)` 写入。 |
| 等别的任务办完才能做某个动作 | 清单里加 `"requires": {"动作名": ["对方任务ID"]}`。现场用 `"动作名" in entry.available` 判断。 |
| 告诉玩家还差哪件事没办 | 读 `entry.done["对方任务ID"]` 来选提示语。能不能做某个动作仍然只看 `entry.available`。 |
| 让地图为我播一段专门的演出 | 规则里 `tx.cue("sample_filed")`，然后请地图负责人为这个名字配画面。 |
| 3D 现场里记住玩家走到哪 | `TaskLink.remember(地点ID, {"x": …, "z": …})`。下次不选地点进入时，`entry.resume` 会把它还回来。 |
| 直接按 F6 运行自己的场景 | 可以。`TaskLink.entry(TASK)` 里的 `TASK` 就是为这种情况准备的。 |

### 遇到问题

| 现象 | 原因 |
| --- | --- |
| `submit` 返回 false | 动作不在 `entry.available` 里，或已经做过，或规则里把数值改到了范围之外。数值不会变。 |
| `entry` 是空字典 | 任务 ID 没登记。检查目录名和清单里的 `id` 是否一致。 |
| 点村图上的地点进不了我的任务 | 清单里的 `sites` 只声明任务属于哪个地点。村图点击地点目前只进入该地点 `order` 最小的任务，也就是走访。其余任务的入口样式由地图负责人来做，这之前用演练命令开发。 |
| 契约测试报「reaches past TaskLink」 | 现场脚本里用了 `OldVisit`、`GameStore` 的地图存档接口或地图界面的文件。改用 `TaskLink`。 |
| 契约测试报「is not a saved field」 | 预设里写了 `INITIAL_RECORD` 没有的字段，或类型不对。 |

## 我管地图

地图不需要知道任何任务的文件名。村图已经接好了下面四件事，改动时保持这个次序。

1. **让地点可进入。** 用 `TaskLink.tasks_at(地点ID)` 问这里有哪些任务，用 `TaskLink.resources(任务ID)` 取要预载的资源。
2. **送玩家进现场。** 切换场景前调 `TaskLink.begin(任务ID, {"site": 地点ID, "home": 自己的场景路径})`。场景没切成功就调 `TaskLink.end()`。
3. **接玩家回来。** 地图场景加载时调 `TaskLink.take_return()`，非空说明是从任务回来的，直接显示地图。
4. **演出结算。** 循环取 `TaskLink.next_feedback()`，演完一条调一次 `TaskLink.acknowledge(event)`。读数始终用 `TaskLink.display_snapshot()` 画。

| 我想… | 做法 |
| --- | --- |
| 给某种变化加一段画面 | 在 `village_hub.gd` 的 `_react(event)` 里加一个分支，返回 true 表示有画面、需要停顿。 |
| 给某个任务的 `cue` 配演出 | 同上，匹配 `["cue", "名字"]`，`event.after` 里是任务附带的数据。 |
| 让图标随进度变化 | 从 `TaskLink.display_snapshot()` 推出来画，例如 `tasks[任务ID].done`。不要靠事件去改图标，否则重启后会丢。 |
| 同一地点放多个任务入口 | `tasks_at` 返回全部可进入的任务，第一项是默认入口。其余的入口长什么样由地图决定。 |
| 不开任何任务就看演出 | 村图按 F3 调三项数值看外观。要看逐条演出，在测试脚本里调 `TaskLink.begin` 和 `submit`。 |
| 改接口 | 改 `game/src/link/task_link.gd`，同一个 PR 里更新开发手册和 `task_link_test.gd`，并通知做任务的人。 |

改了村图或转场后，加跑这两项。

```sh
godot --headless --path game --script res://tests/field_arrival_test.gd
godot --headless --path game --script res://tests/village_hub_test.gd
```

## 怎样合并不冲突

- 一个任务一个分支，只提交自己 `game/tasks/<任务ID>/` 里的文件，以及 `game/tests/<任务ID>_test.gd` 和自己的截图。
- 不改 `game/src/link/`、`game/src/sim/`、`game/src/store/`、`game/project.godot` 和村图的脚本。需要改时找地图负责人。
- 不改别人的任务目录，规则里不写别的任务的 ID。
- 一个任务一个现场场景，内部换景不切换场景。
- 满足这三条的分支可以按任意顺序合并。

三维漫游使用清单的 `exploration_station` 登记驻点。地图先等待 `TaskLink.prepare_exploration_resources()`，再以 `task_at_station(驻点名)` 取唯一任务，进入现场前等待其资源包。选玩现场写 `"optional": true` 并沿用同一分册的登记与回访。[驻点与存档契约](task-link.md#三维漫游驻点与选玩任务)
