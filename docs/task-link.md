# 地图与任务现场 · 通信开发手册

**接口版本 v2，2026-11-28 更新。** 地图和任务现场只通过自动加载 `TaskLink` 说话。地图不写任何任务场景的路径，任务现场不加载地图脚本，也不直接读写存档。各人改各自的目录，合并时不碰同一个文件。照着做一遍的步骤见[使用说明](task-link-usage.md)，新任务开箱模板见[任务启动样板](task-starter-kit.md)，村图坐标与标准 `cue` 词表见[坐标与事件注册表](cue-and-map-registry.md)。[TaskLink 源码](../game/src/link/task_link.gd) · [契约测试](../game/tests/task_link_test.gd)

## 为什么这样分

地图由 0.5 人维护，任务由 2.5 人分头做。如果现场要加载地图脚本才能返回、地图要写死场景路径才能进入、加一个任务要改公共的注册表，那么每个人的分支都会碰到同一批文件，合并时互相冲突，一处改名会让别处失效。所以这里把往来压缩成一个很小的接口，两边都只认识它。

判断一个改动对不对，看三件事：做任务的人是否只动了自己的目录，做地图的人是否不需要知道任何任务的文件名和 ID，以及去掉一个新任务的目录后其余部分是否照常运行。

| 用语 | 含义 |
| --- | --- |
| 村图 | 全景走访图 `village_hub`，现行主地图，也是主场景。本手册说的「地图」都指它。 |
| 二维图集 | 旧的第一章任务地图 `chapter_map`，使用接口 v1，保留兼容，不再接新任务。 |
| 任务 | `game/tasks/<id>/` 下的一个目录，含清单 `task.json`，可选规则 `rules.gd`。 |
| 现场 | 清单 `scene` 指向的场景，玩家在里面完成任务。可以是 3D，也可以是 Control。 |
| 地点 | 村图上的七处地标，ID 为 `market`、`school`、`hall`、`library`、`visitor`、`nature`、`lake`。 |
| 动作 | 现场提交给规则的名字，如 `sample`。一个动作结算一次，整笔存档。 |
| 记录 | 一个任务自己存档的进度，即 `INITIAL_RECORD` 的各字段。 |
| 养成数值 | 全局的水质 `clarity`、烟火 `warmth`、筹码 `tokens`、否决次数 `vetoes` 等。 |
| 春季节点 | `bamboo`、`school`、`workshop`、`tea_house` 四处投资点。属于核心规则，不是任务包。 |
| 核心 | `TaskLink`、模拟规则 `game/src/sim/` 和存档 `game/src/store/`，由地图负责人维护。 |

## 一次往来

```mermaid
sequenceDiagram
    participant M as 地图（村图）
    participant L as TaskLink
    participant T as 任务现场（3D 场景）
    M->>L: tasks_at(site) / resources(task)
    M->>L: begin(task, {site, home})
    M-->>T: 切换场景
    T->>L: entry() 带入进场数值与本任务记录
    T->>L: submit(op, args) 结算并存档
    T->>L: remember(site, pose) 记落脚点
    T->>L: leave()
    L-->>M: 回到 home 场景
    M->>L: take_return()
    loop 逐条演出
        M->>L: next_feedback()
        M->>M: 更新读数、图标、动画
        M->>L: acknowledge(event)
    end
```

## 1. 谁改哪里

| 角色 | 独占的文件 | 可以依赖 |
| --- | --- | --- |
| 地图与核心（0.5 人） | `game/src/link/`、`game/src/sim/`、`game/src/store/`、`game/src/ui/village_hub.gd` 和 `field_*.gd`、`game/scenes/ui/`、`game/data/field_*.json`、本手册 | `TaskLink`、模拟规则 |
| 任务（2.5 人，按任务分人） | `game/tasks/<id>/` 整个目录，清单里 `scene` 指向的场景和它的脚本、素材，以及 `game/tests/<id>_test.gd`、`game/screenshots/<id>*.png` | `TaskLink`、`GameStore.content` 里的内容表、`EntryPreferences` |

这四条都由契约测试检查，越界时测试会指出文件名和改法。地图侧同样不能出现任何任务 ID，对所有任务一视同仁。

1. 任务侧脚本里不出现 `OldVisit`、`GameStore` 的地图存档接口、`village_hub`、`field_*`、`chapter_map` 界面。
2. 地图侧脚本里不出现任何清单登记的场景路径，也不出现 `res://tasks/`。
3. 任务之间互不读写记录，`rules.gd` 里不出现别的任务的 ID。需要先后次序时，在清单的 `requires` 里声明。现场只在向玩家说明「还差哪件事」时读 `entry.done`。
4. 一个任务一个现场场景。现场内部换景用显示和隐藏子节点，不切换场景。离开只用 `TaskLink.leave()`。

需要改 `TaskLink`、结算对象或事件格式时，由地图负责人提 PR，同一个 PR 更新本手册和契约测试。

## 2. 新建一个任务

在 `game/tasks/` 下建一个以任务 ID 命名的目录，放入 `task.json`。保存后任务即已登记，公共文件无需改动。导出包同样按目录扫描。

```text
game/tasks/creek_survey/
  task.json      清单，必需
  rules.gd       数值规则，有结算时必需
  …              本任务的场景、脚本、素材、测试，按自己的习惯组织
```

| 清单字段 | 必需 | 含义 |
| --- | --- | --- |
| `id` | 是 | 与目录同名。 |
| `scene` | 可进入时 | 现场场景路径。`res://` 开头，或相对本目录。多个任务可以指向同一个场景。 |
| `sites` | 否 | 这个任务属于村图的哪些地点，由任务自己声明。取值是 [村图地点表](../game/data/field_atlas.json) `sites` 的键。任务所在的地方不在其中时不写。 |
| `order` | 否 | 同一地点有多个任务时的先后，数值小的是点击地点的默认入口。缺省 100，走访为 0。村图目前只做了默认入口，其余任务的入口样式由地图负责人决定。 |
| `preload` | 否 | 场景运行时才按表加载的资源。地图在转场时一并预载。 |
| `rules` | 有结算时 | 规则脚本路径，通常是 `rules.gd`。 |
| `requires` | 否 | `{"动作": ["别的任务 ID"]}`。列出的任务都办妥后，这个动作才可提交。 |
| `map_pin` | 否 | 挂在村图上的任务发布头像标：`point`（村图地理坐标，须遵循[坐标注册表](cue-and-map-registry.md)避免碰撞）、`avatar`（相对本目录的 320×320 `.webp` 头像）、`reveal_after`（前置任务 ID 数组，全部 `done` 后图钉才显示）、`reveal_on_spring`（布尔，为真时仅开春后显示）、`title`、`subtitle`、`who`、`place`、`summary`、`objectives` 与进场按钮文案。村图按 `TaskLink.map_pins()` 通用绘制，不写死任何任务 ID。 |
| `restored_site` | 否 | 该任务办妥后，村图将此地点固定为改建后的图像与名称。填写村图中已注册的地点 ID。 |
| `keepsake` | 否 | 可选，声明任务完成后在手记留档的信物元数据（`id`/`title`/`subtitle`/`unlock_key`/`summary`），详见[注册表第四节](cue-and-map-registry.md)。 |
| `periods` | 否 | 可选，按阶段声明转场卷轴与现场同步的时间标签数组（每项 `{label, when?}`，缺省 `when` 为进场初始阶段，按当前任务记录取最后一条满足条件的 `label`），避免筹备期卡片误显竣工年份。 |
| `fixtures` | 否 | 演练用的存档片段，键是预设名，值是本章状态里要改写的部分。 |

挂在二维图集上的三个旧任务另有 `pin`、`place`、`name`、`brief`、`result`、`track`、`art`、`advice` 字段，供图集的走访手记显示。[带前置和预设的清单](../game/tasks/fund_charter/task.json) · [纯走访的清单](../game/tasks/old_walk/task.json)

### 现场场景怎么写

场景根节点类型不限。进场读一次 `entry`，玩家做成一件事提交一次，离开时调用 `leave()`。下面以一个假想的溪口取样任务 `creek_survey` 为例。

```gdscript
extends Node3D

const TASK := "creek_survey"
var entry: Dictionary


func _ready() -> void:
	entry = TaskLink.entry(TASK)
	%Bottle.visible = entry.record.sampled
	%Take.disabled = "sample" not in entry.available
	%Take.pressed.connect(_take)
	%Back.pressed.connect(TaskLink.leave)


func _take() -> void:
	if TaskLink.submit("sample"):
		%Bottle.show()
		%Take.disabled = true
```

`entry(TASK)` 的参数只在直接按 F6 或从测试打开场景时生效，表示「没有地图送我进来时，按这个任务运行」。由地图进入时以地图的选择为准。[已接好的 3D 现场](../game/src/world/old_qingshan.gd)

### 规则怎么写

规则是独立于场景树的静态脚本。动作能否执行、改哪些数、各改多少都写在这里，现场只提交动作名。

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

`INITIAL_RECORD` 必须含 `done = false`。字段只能是布尔、整数或文本，类型由初值决定，读旧档时缺失或类型不符的字段回到初值。整笔结算要么全部存档，要么全部作废。

完成后的任务可以用清单的 `publishes_history` 声明供回忆录取用的结果。例如 `{"camp_resolution": "resolution"}` 将本任务记录中的处置方式公开为一个故事选项。读者清单用 `reads_history` 列出需要的公开名称，在 `TaskLink.entry().history` 读取字符串、整数或布尔值。尚未完成、未公开或旧存档缺失的选项会被省略，现场应为缺项保留通用文案。玩家的决定仍保存在原任务里。

## 3. 任务侧接口

| 调用 | 作用 |
| --- | --- |
| `TaskLink.entry(standalone_task := "") -> Dictionary` | 取进场数据。同一次进场内可重复调用，`progress`、`record`、`done`、`available` 返回最新值，`site`、`resume`、`back` 保持不变。想保留进场时的原值，把第一次的返回值存下来。 |
| `TaskLink.submit(op, args := {}) -> bool` | 按本任务规则结算一个动作。存档成功才返回 true。重复提交、条件不足、未知动作、写盘失败都返回 false，数值不变。 |
| `TaskLink.remember(site, pose := {})` | 记下玩家到过的地点和停留姿态。村图据此盖「已访」印，下次不选地点进入时从这里续走。 |
| `TaskLink.leave()` | 回到送我进来的地图。 |

| `entry` 的键 | 内容 |
| --- | --- |
| `task` | 本次进场的任务 ID。 |
| `site` | 地图上选中的地点。没选地点时是本任务上次停留的地点，都没有则为空，由场景用自己的默认机位。 |
| `resume` | 续走用的姿态，即上次传给 `remember` 的 `pose`。玩家明确选了地点时为空。 |
| `back` | 地图给返回按钮的文案。为空时用场景自己的文案。 |
| `progress` | 养成数值 `clarity`、`warmth`、`tokens`、`vetoes`、`nextRebate`、`spring`、`nodes`，以及存档版本 `revision`。 |
| `history` | 当前任务订阅的已公开故事选项，缺省为空字典。 |
| `record` | 本任务自己的记录，即 `INITIAL_RECORD` 的当前值。 |
| `done` | 所有任务的办妥状态，`{任务 ID: 布尔}`。未公开的任务记录只提供办妥状态。 |
| `available` | 现在可提交的动作名。 |

返回的字典都是副本，改它不会影响存档。

| 规则里的 `tx` | 作用 |
| --- | --- |
| `tx.args` | 现场随动作传来的参数，例如事件卡的选项、小游戏得分。 |
| `tx.mark(key)` | 把本任务记录里的布尔字段置为真。 |
| `tx.note(key, value)` | 写本任务记录里的整数或文本字段。类型不符则整笔作废。 |
| `tx.set_progress(key, value)`、`tx.add_progress(key, delta)` | 改养成数值。水质和烟火限定在 0–100，筹码不能为负，否决次数在 0–2。 |
| `tx.set_node_level(level)`、`tx.open_spring()` | 春季节点升级、开春。`spring` 只能用 `open_spring()` 打开，`set_progress("spring", …)` 会让整笔作废。 |
| `tx.cue(name, data := {})` | 报告一件只发生一次的事，不改任何存档数值。用过去式短语命名，如 `charter_sealed`。地图决定要不要为它配演出。 |
| `tx.state` | 结算中的本章状态，只用来读。直接写它会让整笔作废。 |

规则里的调用次序就是地图上的播放次序。

## 4. 地图侧接口

| 调用 | 作用 |
| --- | --- |
| `TaskLink.volumes() -> Array[Dictionary]` | 按册号返回 `{id: int, active: bool}`。首册为 1，当前册的 `active` 为真。无法读取分册索引时返回空列表。 |
| `TaskLink.new_volume() -> bool` | 保留已有各册，另建一册，从主线初始读数与村图首页开始。 |
| `TaskLink.switch_volume(id: int) -> bool` | 续读指定册的主线、地点印记和上次停留位置。重选当前册成功且不会重放地图反馈。 |
| `TaskLink.tasks() -> Dictionary` | 全部清单，键为任务 ID。 |
| `TaskLink.tasks_at(site) -> Array[String]` | 挂在该地点且有场景的任务，默认入口排第一。同一地点出现多个任务时，由地图决定各自的入口。 |
| `TaskLink.map_pins(state := {}) -> Array[Dictionary]` | 全部在清单里声明了 `map_pin` 的任务标，含已解析的头像路径、当前状态（`new`/`active`/`waiting`/`refused`/`done`）、角标与目标清单。只读快照，不触发写盘。 |
| `TaskLink.task_meta(task, state := {}) -> Dictionary` | 根据清单 `order`、`map_pin`、`periods`（按当前任务阶段记录解析）与 `keepsake` 派生结构化的卷轴转场元数据（幕次名、年份季节、标题、地点、组合眉签 `eyebrow`）。 |
| `TaskLink.act_guide(state := {}) -> Dictionary` | 统计当前幕次进度（`act_name`/`year`/`headline`/`done_in_act`/`total_in_act`/`label`）与待办可见图钉列表 `pending_pins`，供村图幕次引导条平滑摇镜定位。 |
| `TaskLink.primary_entry(state := {}) -> Dictionary` | 解析村图底部主入口目标（`mode`/`task_id`/`site`/`title`/`label`/`compact_label`/`tooltip`/`last_task_completed`）：未办完的当前现场续走显示「继续·地点名」；有主线进度且存在待办红标时与 `act_guide().next_pin_id` 一致并显示「前往下一章·任务名」或「前往·任务名」；全章办妥后标为「回访·任务名」。 |
| `TaskLink.keepsake_gallery(state := {}) -> Dictionary` | 整理全部 13 件走访信物的手账图鉴状态（解锁与否、年份、玩家关键抉择摘要）及终局档案 `ending`，供村志信物墙展示而不触碰任务 ID。 |
| `TaskLink.resources(task) -> PackedStringArray` | 转场前要加载的资源，第一项是现场场景。 |
| `await TaskLink.prepare_field_resources(task, progress := Callable()) -> bool` | 加载现场前调用。可传入接收一个 `float` 的回调来显示 0 至 1 的进度。成功后使用 `resources(task)`，失败时留在原场景，可再次调用重试。 |
| `await TaskLink.prepare_village_resources(progress := Callable()) -> bool` | 准备旧村展馆、剧场和旧村演示共用的资源。 |
| `TaskLink.begin(task, {site, home, back}) -> bool` | 切换场景前调用。`home` 是任务结束后要回到的场景，缺省为项目主场景。把现场挂在自己内部的地图传 `home = ""`，并监听 `left(task)` 信号来收起现场。 |
| `TaskLink.end()` | 场景没切成功时撤销 `begin`，或收起内嵌的现场。 |
| `TaskLink.take_return() -> Dictionary` | 地图场景加载后调用。从任务回来时得到 `{task, site}`，全新启动时为空。读一次即清空。 |
| `TaskLink.snapshot()`、`TaskLink.display_snapshot()` | 前者是已存档的数值，后者是地图已经演到的数值。画读数用后者。 |
| `TaskLink.next_feedback()`、`TaskLink.acknowledge(event)` | 取队首的一条变化，演完后确认。确认会让 `display_snapshot()` 前进一步。 |
| 信号 `settled`、`checkpoint_loaded` | 有新的结算入队，或换了存档槽。 |

书封在没有任务进行时调用分册接口。开新册或换册成功后，`checkpoint_loaded` 通知地图重读读数、任务标记与信物。写盘失败时保留当前册的数值和书签；现场有活动任务时，两种请求均返回 `false`。音量、字幕、减少动态、六季经营存档和序章标记沿用原设置。

已有主线地图与走访书签始终是第一册，分别使用 `user://upstream_chapter_map.json` 和 `user://old_qingshan_visits.json`。新册按号各存一对文件。索引记录上次选择，下一次启动会恢复该册。索引不存在且已有分册目录、或索引内容损坏时，保留现有文件并停止主线与书签写入。临时测试可用 `TaskLink.configure_volume_storage(旧主线文件路径, 旧书签文件路径)` 将整组分册绑定到隔离目录，返回值表示选中册是否可读。

一条变化的格式如下。同一次 `submit` 产生的各条共用 `revision`，`index` 从 0 起，最后一条 `last` 为真。

```json
{"id": "bamboo", "op": "level_1", "revision": 7, "index": 2, "last": false,
 "group": "progress", "key": "clarity", "before": 20, "after": 45}
```

| `group` | `key` | `before`、`after` |
| --- | --- | --- |
| `progress` | `clarity`、`warmth`、`tokens`、`vetoes`、`nextRebate`、`spring` | 变化前后的数值。 |
| `task` | 该任务记录里的字段名 | 字段的前后值。 |
| `node` | `level` | 节点 `id` 的前后等级。 |
| `cue` | 任务起的名字 | `before` 为空，`after` 是任务附带的数据。 |

**图标与外观按状态画，动画按变化播。** 已访印、读数、房屋样式这类持久外观从 `display_snapshot()` 和走访存根推出，冷启动时直接正确。水纹、亮灯、筹码入槽这类一次性演出才对应队列里的变化，可以跳过。玩家选了「减少镜头运动」时，村图一次确认全部变化，只更新读数。

变化到画面的对应关系集中在村图的 `_react(event)` 里。现在有水质、烟火、筹码和竹林四种画面，其余变化只更新读数。任务需要新的演出时，在规则里发一个 `cue`，请地图负责人在 `_react` 里加一个分支。[村图的播放与反应](../game/src/ui/village_hub.gd) · [转场与预载](../game/src/ui/field_arrival.gd)

### 三维漫游驻点与选玩任务

`exploration_station` 是清单对三维驻点的唯一登记名。同一地标可以有多项主线任务。漫游地图调用 `TaskLink.task_at_station(驻点名)` 找到登记的任务，不依赖图钉顺序或当前章节。未登记和重复登记都返回空字符串。进入漫游前应等待 `prepare_exploration_resources()`，从驻点进入现场仍须等待 `prepare_field_resources(任务)`。现场通过原有的 `begin`、`entry` 和 `leave` 契约共享当前分册的进度。

漫游用 `remember_map_view(场景, 位置和镜头)` 保存本次会话的视角，返回用 `map_view(场景)` 取回。切换分册时清空，玩家已有的落盘书签沿用原格式。

选玩任务在清单标记 `"optional": true`，可以使用地图图钉、操作前置、存档与回访。十三关的引导推荐、完成计数和信物墙继续只统计主线清单。善水公账统一支付 33 枚启动筹码，选玩沙盘的预算与推演结果存在自己的任务记录中。

### 首次走访引导

村图从 `TaskLink.act_guide()` 取当前幕次和推荐图钉的 `next_pin_id`、`next_pin_title`。判断是否已有主线行动时读取 `TaskLink.snapshot()`。第一项委托只办了一步时，章节完成数仍可能为零。已访地点和停留位置可从走访手记读取。

`EntryPreferences.first_visit_guide_dismissed` 是这台设备上的偏好，保存在 `user://entry_preferences.json`。新设备和缺少此字段的旧设置均默认为 `false`。玩家收起引导后调用 `set_first_visit_guide_dismissed(true)`，以后启动及另开主线都能记住选择。调用同一方法并传入 `false` 可以恢复自动提示。两种设置都保留原有音量、字幕与减少动态偏好。

## 5. 各自试跑

任务开发者用演练脚本打开自己的现场。存档写在临时目录，不影响本机进度。离开现场后会进入村图，可以直接看到这次结算的演出。不带参数运行会列出可演练的任务和预设。

```sh
godot --path game --script res://tests/task_preview.gd -- <任务ID> [预设名] [地点]
godot --path game --script res://tests/task_preview.gd -- old_walk fresh lake
```

预设写在自己的 `task.json` 里，是本章状态的一个片段，没写到的字段取初值。需要别的任务已办妥时，直接把对方的 `done` 写成真。预设名 `fresh` 表示新开局，不需要声明。

```json
"fixtures": {
  "ready": {
    "warmth": 35,
    "tasks": {
      "fund_charter": {"pledged": true},
      "chen_accounts": {"compensation": true, "work_note": true, "done": true}
    }
  }
}
```

地图开发者在村图按 **F3** 打开开发者模式调三项数值看外观。要看演出时，在任意测试脚本里对 `TaskLink` 调 `begin` 和 `submit` 即可，不需要任何任务现场存在。[契约测试里的写法](../game/tests/task_link_test.gd)

### Web 分包

Web 首包内的 `res://web_field_packs.json` 列出每个资源包的 `file`、`size` 和小写 `sha256`。封面调用 `prepare_field_resources("village_map")` 展开村图。玩家转动手记实物或前往某个地标时，宿主再分别准备 `record_objects` 或 `arrival_photo_<地点>`。进入现场或展馆时，加载器按版本 1 清单可选的 `dependencies` 列表，先挂载共用资源，再挂载目的地资源。总进度按各包字节数计算。

`village_map`、`field_core`、`field_shared`、`village_exhibits`、`record_objects`、`desktop_book` 和前缀 `arrival_photo_` 保留给导出器。首关仅挂载最小公共资源包 `field_core`，其余现场再按需挂载 `field_shared`。`desktop_book` 保存原三维书桌，Web 正式封面使用同一书桌的渲染图。未声明分包的桌面版本直接就绪。

文件位于导出页面同源的 `packs/` 目录。加载器检查实际字节数和 SHA-256，挂载成功后才报告完成。相同内容的并发访问共用一次请求。后续启动会校验并复用 `user://field-packs/` 内的对应文件。

## 6. 合并前

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/chapter_map_test.gd
```

契约测试检查每份清单的场景、预载、地点、前置和预设是否有效，规则的记录字段是否合规，两侧脚本有没有越界，以及进场、结算、续走、回图演出的整条链路。改了村图或转场时加跑 `field_arrival_test.gd` 和 `village_hub_test.gd`，改了旧村 3D 现场时加跑 `old_qingshan_test.gd`。

提交时带上 Godot 生成的 `.uid` 和素材的 `.import`。一个任务一个分支，只含自己 `game/tasks/<id>/` 和自己场景的改动时，任意顺序合并都不会冲突。

## 7. 尚未迁到这套接口的部分

- 二维图集 `chapter_map.gd` 仍直接读写 `GameStore`，并按 `scenes/map_tasks/<id>.tscn` 的旧约定把 Control 现场挂在自己内部。公共任务壳 `map_task_shell.gd` 已改走 `TaskLink`，旧写法的现场照常工作。[图集接口 v1](map-task-api.md)
- 村志里的「地标今昔」和「故事回看」仍通过 `field_menu.gd` 的静态方法回到村图。
- 地点 ID 是地图和现场共用的词汇，村图地点表和旧村测绘表各存一份，由契约测试核对清单里的地点。
- 春季节点投资属于核心规则，暂时只能在二维图集里操作。
- `chen_accounts`、`reservoir_sample`、`fund_charter` 三个旧任务被二维图集的点位表 `game/data/chapter_map.json` 按 ID 引用。删除或改名这三个目录要同时改点位表。新任务没有这层牵连。

村志「春季账例」以六枚教学筹码演示一笔两枚的支出，直接构造展示数值。账例中没有实际走访记录，打开它不会推进驻点或改变本册书签。
