# 第一章地图任务 · 并行开发手册

> **旧版，仅作参考。** 本页描述二维图集 `chapter_map` 用 `GameStore` 托管 Control 现场的做法（接口 v1）。新任务一律按[使用说明](task-link-usage.md)和[通信开发手册 v2](task-link.md)开发：文件放在 `game/tasks/<id>/`，现场只调用 `TaskLink`。两处说法不一致时以 v2 为准。

先读[地图与任务接口 v1](map-task-api.md)。主地图锁定为原版旅行图集，三个任务分别提交自己的动作，跨地点的数值和动画由公共框架处理。[原版主地图](https://zhaozhaoyue.top/qingshan/chatgpt/)

三人从同一份地图基座开工，各自交付一处能进入、操作、离开、续办和回访的现场。第一章验收走到樟树立契、筹码到账、春季四个节点可查看为止。场景与脚本沿用项目的 Godot 规格，老陈算账、树下立契和开春数值按第一幕原稿执行。[项目规格](spec.md) · [第一幕原稿](upstream.md) · [协作分工](map-collaboration.md)

| 认领人 | 任务 ID | 本人的交付 |
| --- | --- | --- |
| A · 烟火／公告栏 | `chen_accounts` | 在塔边市场把保底补偿、人工除草两张方案贴进老陈的账本。两张可交换次序，贴齐后递出缺口柴刀、点亮暖灯。回访能翻已确认的账页。[A 的清单](tasks/chen_accounts.md) |
| B · 水质／茶棚 | `reservoir_sample` | 在龙坞库口取样、标点位，去茶棚核对监测单并归档。回访能看到同一条记录，开春后仍可补做。[B 的清单](tasks/reservoir_sample.md) |
| C · 资金／王家 | `fund_charter` | 在王家记首户意向，再在同一任务内转到樟树下展契、长按落印。六枚筹码入槽，返回真实春季。回访可翻已盖章契书。[C 的清单](tasks/fund_charter.md) |

## 1. 从同一份基座启动

三人的任务分支从包含公共地图、任务壳和演练脚本的同一提交建立，各自在自己的工作副本开发。使用 Godot **4.7.2 标准版**打开 `game/project.godot`。以下命令从仓库根目录运行。

```sh
godot --version
godot --headless --path game --editor --import
```

按 **F5 → 第一章任务地图**。应能点开公告栏、茶棚、王家三张走访手记。尚未创建现场的点会显示「现场交互待接入」。按「预览春季」能看开春的养成栏与节点，回到「本章走访」可继续原进度。[公共地图场景](../game/scenes/ui/chapter_map.tscn)

## 2. 每人先做通一次进场和返回

把下表的 `<id>` 换成自己那一行的任务 ID。`res://` 对应仓库的 `game/` 目录。

| 用途 | 自己负责的路径 | 怎么用 |
| --- | --- | --- |
| 现场入口 | `game/scenes/map_tasks/<id>.tscn` | 从公共任务壳创建继承场景，根节点为 Control，检查器里的 `task_id` 填入不含扩展名的文件名。地图按路径自动发现。 |
| 现场脚本与文案 | `game/src/map_tasks/<id>/`、`game/tasks/<id>/task.json` | 新脚本继承 `map_task_shell.gd`。内容表已有入口字段，在同一份表里增加对白、纸条和按钮文案。 |
| 模拟规则 | `game/tasks/<id>/rules.gd` | 本章六个动作均已实现。现场通过任务壳提交动作，规则负责前置判断和数值结算。 |
| 专属图、验证与截图 | `game/assets/map_tasks/<id>/`、`game/tests/<id>_test.gd`、`game/screenshots/<id>.png` | 任务作者维护自己的道具、角色差分和现场用例。截图用任务 ID 命名，三人可同时提交。 |

先给自己的现场加一个 Button，设为场景唯一节点并命名为 `ReturnToMap`。把下面的脚本挂到根节点。用 F5 点击自己的名签，看到「进入现场」后进去，再按按钮回到地图。这个小闭环通了，就可以在本场景内继续做对白和操作。[公共任务壳](../game/scenes/map_tasks/task_shell.tscn) · [任务壳脚本](../game/src/ui/map_task_shell.gd)

```gdscript
extends "res://src/ui/map_task_shell.gd"

func _ready() -> void:
    super()
    %ReturnToMap.text = GameStore.content.chapter_map["copy"]["close"]
    %ReturnToMap.pressed.connect(leave)
```

## 3. 接上操作、存档和回访

在 `super()` 后读 `entry["state"]`、`entry["record"]`、`entry["available"]`，分别取得本局数值、本点进度、可操作项。若 `done` 为真，展示办妥后的账页、水样或契书。玩家完成有效操作后调用 `submit(op)`。成功后可播放现场动作并 `leave()`，主地图会从队首依次呈现已保存的数值变化。[读写与动画契约](map-task-api.md) · [场景接入示例](map-integration.md)

| 谁提交 | 何时提交 | 下次进入时读什么 | 地图上的结果 |
| --- | --- | --- | --- |
| A | 补偿方案贴进林地栏时 `submit("compensation")`，务工帖贴进用工栏时 `submit("work_note")` | `compensation`、`work_note` 分别恢复两张纸的位置 | 两张齐全才置 `done`，烟火气记为 35。 |
| B | 水样取好并记上点位时 `submit("sample")`，对照监测单归档时 `submit("file_record")` | `sampled` 恢复瓶签，`done` 恢复归档记录 | B 只记录调查。澄澈度保持本局读数。 |
| C | 王家同意试点时 `submit("pledge")`，在樟树下完成长按时 `submit("seal")` | `pledged` 恢复意向，`done` 展示盖章契书 | 有意向且 A 已办妥才接受落印。一次发 6 枚筹码、开放 2 次生态否决并开春。 |

玩家可先到王家留意向。C 用 `"seal" in GameStore.read_map_task(task_id)["available"]` 判断能否正式落印。这个条件由模拟层统一判定，C 可以独立开发。长按中途松手可重试，茶棚调查可以留到开春后补做。[本章状态与规则](../game/src/sim/chapter_map.gd)

## 4. 放入团队生成的美术

先从同一份风格参考取图。养成栏图标放 `game/assets/chapter_map/icons/`，场景底图放 `game/assets/chapter_map/scenes/`，仅供三人对照的参考图放 `docs/images/第一章风格基准/`。A、B、C 的入口手记分别读取 `market`、`reservoir`、`wang`，`camphor` 由 C 在树下换景时引用。公用运行时图片按文件名读取 PNG 或 WebP。图尚未放齐时，地图和养成栏可以用文字继续联调。[素材放置图](map-collaboration.md#公用素材放置图) · [全部约定文件名](map-art-direction.md) · [基准提示词](art-prompts.md)

## 5. 在自己的分支独立试跑

每人选自己的一条命令。演练脚本准备好临时存档，直接打开对应手记。**C 的 `ready` 已通过规则准备好「王家已留意向、老陈已确认、B 尚未调查」**，即使 A 和 B 的现场还在各自分支，也能验完落印。[演练脚本](../game/tests/map_task_preview.gd)

```sh
godot --path game --script res://tests/map_task_preview.gd -- chen_accounts partial
godot --path game --script res://tests/map_task_preview.gd -- reservoir_sample partial
godot --path game --script res://tests/map_task_preview.gd -- fund_charter ready
```

| 自测 | 怎么走 | 通过的表现 |
| --- | --- | --- |
| A | 用 `fresh` 分别试两种贴法，用 `partial` 从只有补偿方案的账页续办，再用 `done` 回访。 | 错栏可重放，退出后已贴方案仍在，办妥后的柴刀只交付一次。 |
| B | 用 `fresh` 尝试提前归档，用 `partial` 从已标点位的水样继续，再用 `done` 回访。 | 先取样才能归档。回访仍是同一条记录，水质与筹码保持原值。 |
| C | 用 `partial` 检查缺老陈确认的提示，用 `ready` 先提前松手再完成长按，再用 `done` 回访。 | 提前松手时筹码仍为零，正式落印只有一次结算，回访读取实际余额。 |

演练命令每次启动都会新建临时存档。要检查同一进度，留在同一轮演练里退出现场再进入。检查关闭游戏后的续办可使用 F5 的本章存档 `user://upstream_chapter_map.json`。

## 6. 合并与整章验收

每人提交本点的场景、脚本、内容和验证结果，随文件带上 Godot 生成的 `.uid` 与素材的 `.import`。主地图按任务文件名发现现场，三个分支可分别合入。涉及共享地图或 HUD 接口的改动单独说明，便于另外两人同步。[项目版本控制约定](../README.md)

三个现场合入后，在同一轮 `fund_charter fresh` 演练里走完下面五步。

1. **先去王家。** 留意向，尝试落印，看到去公告栏确认生计的提示。返回地图，筹码仍为 0。
2. **去公告栏。** 贴一张方案就离开，再回来补齐。老陈递刀后顶栏显示「暖灯」，点按读数为 35。
3. **先跳过茶棚，回王家立契。** 树下长按完成，回到真实春季。核对澄澈度 20、烟火气 35、筹码 6、否决印 2。竹林、小学和工坊达到首级条件，茶宿提示澄澈度达到 61 开放。
4. **从「本章走访」回村。** 重新看契书，余额仍为 6。去茶棚补做调查，再访读取已归档的水样。三处名签都带完成勾，手记显示「已办妥」。
5. **去春季竹林投资首级。** 手记里点「投入 2 枚」。地图应依次扣筹、显示竹林升级、让水质从 20 到 45、让烟火从 35 到 45。余额为 4，回访保留已购等级。

在仓库根目录运行公共地图回归测试，核对动作重试、读档、养成栏和跨点条件。各人清单里的拖放、取样、长按及回访画面由上述现场自测和实机截图验收。[公共地图测试](../game/tests/chapter_map_test.gd)

```sh
godot --headless --path game --script res://tests/chapter_map_test.gd
```
