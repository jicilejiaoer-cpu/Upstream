# 任务包 · 代理工作规则

本目录的每个子目录是一个任务包。地图和任务由不同的人并行开发，为了让各自的分支能按任意顺序合并，两边不引用对方的文件，只通过自动加载 `TaskLink` 往来。判断自己的改动对不对：是否只动了自己的任务目录，以及自己的任务是否不依赖别的任务目录里的任何文件。字段和事件的完整定义见 `docs/task-link.md`，按步骤的示例见 `docs/task-link-usage.md`。动手前先读清单 `task.json` 和同目录的 `rules.gd`。`docs/map-task-api.md`、`map-integration.md`、`map-development.md` 是旧版接口，不要照着做，尤其不要在 `game/scenes/map_tasks/` 建场景或继承 `map_task_shell.gd`。

## 可以改和不可以改

- 可以改：自己任务的 `game/tasks/<id>/`，清单 `scene` 指向的场景及其脚本和素材，`game/tests/<id>_test.gd`，`game/screenshots/<id>*.png`。
- 不可以改：`game/src/link/`、`game/src/sim/`、`game/src/store/`、`game/src/ui/village_hub.gd`、`game/src/ui/field_*.gd`、`game/project.godot`、`game/export_presets.cfg`、别的任务目录。
- 完成任务必须改上面这些文件时，停下来向用户说明需要什么接口，不要自行修改。

## 硬性规则

1. 现场脚本与外界的往来只有 `TaskLink.entry()`、`TaskLink.submit()`、`TaskLink.remember()`、`TaskLink.leave()`。可以读 `GameStore.content` 的内容表和 `EntryPreferences`。
2. 现场脚本里不出现 `OldVisit`、`GameStore` 名字带 `map` 的方法、`village_hub`、`field_*`、`chapter_map` 界面的路径。
3. 一个任务一个现场场景。不调用 `change_scene_to_file`、`change_scene_to_packed`、`reload_current_scene`。现场内部换景用显示和隐藏子节点，离开只用 `TaskLink.leave()`。
4. 养成数值只在 `rules.gd` 的 `apply()` 里通过 `tx` 改。现场不计算也不保存数值。
5. `rules.gd` 不读写别的任务的记录，里面不出现别的任务的 ID。先后次序写进清单的 `requires`。现场判断某个动作能不能做，只看 `"动作名" in entry.available`。现场确实要向玩家说明「还差哪件事」时，可以读 `entry.done["对方任务ID"]`，这是现场脚本里唯一允许出现别的任务 ID 的地方。
6. 目录名等于清单的 `id`。`INITIAL_RECORD` 含 `done = false`，字段只用布尔、整数、文本。
7. 已发布的记录字段和动作名不改名、不删除，旧存档靠它们读回。新增字段给出初值即可。
8. 界面文案放在清单或自己的内容表里，由脚本读取。
9. GDScript 用制表符缩进。新文件带上 Godot 生成的 `.uid` 和 `.import`。

## 三维任务人物

需要可操控的驻村员时，实例化公共的 `res://characters/fieldworker/fieldworker.tscn`。该场景自带人物、脚底原点、碰撞和步态。任务可保留自己的镜头，也可以使用公共肩后镜头。地点条、交互点和操作提示见[走访组件](../../docs/field-interaction.md)，角色接口见[接入示例与坐标约定](../../docs/fieldworker.md)。

## 清单

```json
{
  "id": "creek_survey",
  "scene": "creek_survey.tscn",
  "sites": ["lake"],
  "rules": "rules.gd",
  "requires": {"file": ["chen_accounts"]},
  "fixtures": {
    "sampled": {"tasks": {"creek_survey": {"sampled": true}}}
  }
}
```

- `scene`、`rules`、`preload` 的路径以 `res://` 开头，或相对本目录。
- `sites` 取值：`market`、`school`、`hall`、`library`、`visitor`、`nature`、`lake`。
- `order` 缺省 100，数值小的是点击该地点的默认入口。走访任务 `old_walk` 为 0，不要抢它的位置。
- `preload` 列出场景运行时才按表加载的资源，需要同时有 `scene`。
- `requires` 的键是本任务的动作名，值是必须先办妥的任务 ID。
- `fixtures` 是本章状态的片段，键只能是已有的存档字段。预设名 `fresh` 保留给新开局。
- `sites` 由任务自己声明，表示它属于哪个地点。村图上点击地点目前只进入 `order` 最小的任务，同一地点其余任务的入口样式由地图负责人决定，这之前用演练命令进入。任务所在的地方不在七个地点里时不写 `sites`，不要借用别的地点。
- 三个旧任务的清单里还有 `pin`、`place`、`name`、`brief`、`result`、`track`、`art`、`advice`。它们只被二维图集的走访手记读取，保留原样即可。新任务不需要这些字段，前置条件也不要写进 `advice`。
- 本任务的图片、模型、声音放在自己的任务目录里。`game/assets/chapter_map/` 是二维图集的公用素材目录，任务清单文档里提到而仓库里还没有的图，做好后同样放进自己的任务目录。

## 规则

```gdscript
extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"sampled": false, "spot": "", "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["creek_survey"]
	if task["done"]:
		return []
	return ["file"] if task["sampled"] else ["sample"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "sample":
		tx.mark("sampled")
		tx.note("spot", String(tx.args.get("spot", "")))
		return
	tx.mark("done")
	tx.add_progress("clarity", 5)
	tx.cue("sample_filed")
```

| `tx` | 用途 |
| --- | --- |
| `tx.args` | `submit` 传来的参数字典。 |
| `tx.mark(key)` | 本任务的布尔字段置真。 |
| `tx.note(key, value)` | 写本任务的整数或文本字段，类型须与初值一致。 |
| `tx.add_progress(key, delta)`、`tx.set_progress(key, value)` | `clarity`、`warmth` 限 0–100，`tokens`、`nextRebate` 不为负，`vetoes` 限 0–2。越界则整笔作废。 |
| `tx.open_spring()`、`tx.set_node_level(level)` | 开春、春季节点升级。`spring` 只能用 `open_spring()` 打开，写 `set_progress("spring", …)` 会让整笔作废。 |
| `tx.cue(name, data := {})` | 报告一次性事件，不改存档。名字用过去式短语。 |
| `tx.state` | 结算中的状态，只用来读。直接写它会让整笔作废。 |

`apply()` 里调用的先后就是地图演出的先后。一个动作的全部变化要么一起存档，要么都不生效。

## 现场

```gdscript
extends Node3D

const TASK := "creek_survey"
var entry: Dictionary


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	%Take.disabled = "sample" not in entry.available
	%Take.pressed.connect(_take)
	%Back.pressed.connect(TaskLink.leave)


func _take() -> void:
	if TaskLink.submit("sample", {"spot": "east_steps"}):
		%Take.disabled = true
```

| `entry` 的键 | 内容 |
| --- | --- |
| `task`、`site` | 任务 ID；地图选中的地点，可能为空。 |
| `resume` | 上次传给 `remember` 的姿态。玩家明确选了地点时为空。 |
| `back` | 地图给返回按钮的文案，可能为空。 |
| `progress` | `clarity`、`warmth`（−1 表示尚未记录）、`tokens`、`vetoes`、`nextRebate`、`spring`、`nodes`、`revision`。 |
| `record` | 本任务记录的当前值。 |
| `done` | `{任务 ID: 是否办妥}`。 |
| `available` | 现在可提交的动作名。 |

- `submit()` 存档成功才返回 true。返回 false 时不要播放成功演出。
- 中途离开和办妥离开都调 `TaskLink.leave()`。
- 再次进场必须能按 `entry.record` 恢复画面，包括已办妥的回访。
- 根节点类型不限。场景要能直接 F6 运行，所以始终给 `entry()` 传自己的任务 ID。

## 验证

本机没有 `godot` 命令时，使用 `$HOME/Library/Caches/Upstream/godot-4.7.2/Godot.app/Contents/MacOS/Godot` 或 `/Applications/Godot.app/Contents/MacOS/Godot`。从仓库根目录运行。

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/task_link_test.gd
godot --path game --script res://tests/task_preview.gd -- <id> [预设名] [地点]
```

- 新增或改名文件后先执行导入，再跑测试。
- `task_link_test.gd` 必须输出 `PASS`。它检查清单、规则、预设和越界引用，报错行会写明文件和原因。
- 演练命令会打开窗口。需要无窗口验证时，为任务写 `game/tests/<id>_test.gd`：继承 `SceneTree`，把 `GameStore.map_save_path`、`GameStore.save_path`、`GameStore.meta_path` 和 `OldVisit.save_path` 指到 `DirAccess.create_temp()` 的目录，然后调 `TaskLink.begin()`、切到现场场景、触发操作并断言 `TaskLink.snapshot()`。写法参照 `game/tests/task_link_test.gd`。
- 有画面改动时，把截图放到 `game/screenshots/`。

## 改地图一侧时

村图脚本是 `game/src/ui/village_hub.gd` 和 `field_*.gd`。它们只通过 `TaskLink` 的 `tasks_at`、`resources`、`begin`、`end`、`take_return`、`snapshot`、`display_snapshot`、`next_feedback`、`acknowledge` 和两个信号与任务往来，不写任何任务场景的路径和任务 ID，也不出现 `res://tasks/`。变化到画面的对应关系只写在 `village_hub.gd` 的 `_react(event)` 里。持久外观从 `display_snapshot()` 推出，一次性演出才消费事件队列。改动后加跑 `field_arrival_test.gd` 和 `village_hub_test.gd`。
