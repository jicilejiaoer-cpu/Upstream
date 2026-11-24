# 第一章主地图与任务接口 v1

> **旧版，仅作参考。** 本页描述二维图集 `chapter_map` 用 `GameStore` 托管 Control 现场的做法（接口 v1）。新任务一律按[使用说明](task-link-usage.md)和[通信开发手册 v2](task-link.md)开发：文件放在 `game/tasks/<id>/`，现场只调用 `TaskLink`。两处说法不一致时以 v2 为准。

**任务进场读一次，办成一件事提交一次，返回后由地图播放。** 三人共用 GameStore 中的本局数据。任务负责贴账页、取水样、按印等现场操作，模拟规则决定数值，二维地图负责水纹、灯火、筹码和节点动画。[开发手册](map-development.md) · [第一幕与养成数值](upstream.md)

## 固定的二维主地图

F5 从标题选「第一章任务地图」。主场景为 `res://scenes/ui/chapter_map.tscn`。底图锁定为《青山村 · 旅行图集》于 2026-11-23 核对的原图。默认水墨、全图 100%，可切换彩铅手绘、青绿山水，在 75%–500% 之间缩放和平移。原图的笔触、位置、路网、比例尺、指北针、地标索引和署名随图保留。运行时读取仓库内的 PNG。[原版旅行图集](https://zhaozhaoyue.top/qingshan/chatgpt/) · [原图文件](../game/assets/chapter_map/atlas/) · [版本清单与 SHA-256](../game/data/chapter_atlas.json)

三版均为 4224 × 2140。原站地标热区按 2112 × 1070 的版面换算。原图上的五处已定位地标和右栏六张地标卡可点开，田间小微湿地沿用右栏位置。任务名签、成长节点和动态效果叠在原图上。公告栏、茶棚、自然学校分别锚定原图的塔边市场、龙坞水库和旧校舍，王家等剧情位置单独登记。覆盖层坐标以整张图的左上角为原点，按 0–1 比例保存。缩放、拖动与换画风时，名签跟着原图移动。[原站热区](https://zhaozhaoyue.top/qingshan/chatgpt/map-points.js?v=compact-cards) · [游戏点位表](../game/data/chapter_map.json)

## 任务作者调用的三个接口

| 时机 | 任务壳内 | 直接使用 GameStore 时 |
| --- | --- | --- |
| 进入现场 | 在自己的 `_ready()` 先调用 `super()`，读取 `entry`。后续用 `record()` 取最新的本点记录。 | `GameStore.read_map_task(id) -> Dictionary`，读取最新快照或自动载入本章存档。未知 ID 返回空字典。 |
| 有效操作或任务结算 | `submit(op) -> bool` | `GameStore.submit_map_task(id, op) -> bool`。前置条件按提交瞬间的状态检查。整笔数值与完成标记保存成功后才返回 true。 |
| 离开或办妥 | `leave()`，由宿主收起现场并显示原地图。 | 自建 Control 场景发无参数的 `return_requested` 信号。地图收到后自行播放待处理的反馈。 |

`read_map_task` 返回三项。修改返回值只会修改这份副本。需要刷新操作按钮时可重新读取，`entry` 保留首次进场时所见的值。

| 返回键 | 内容 |
| --- | --- |
| `state` | 本局 `revision`、`clarity`、`warmth`、`tokens`、`vetoes`、`nextRebate`、`spring`，以及 `tasks` 和 `nodes`。 |
| `record` | 自己任务的布尔进度，例如 C 的 `pledged`、`done`。成长节点的等级取 `state["nodes"][id]`。 |
| `available` | 现在可提交的动作 ID 数组。例如 C 留过意向且老陈已确认时为 `["seal"]`。任务办妥后为空数组。 |

**C 的接法。** 在继承任务壳的场景里，把现有的长按完成信号连接到下面的方法。提前松手只清本场景的长按进度。读取、写入、返回都可以独立于地图节点运行。

```gdscript
extends "res://src/ui/map_task_shell.gd"

func _ready() -> void:
    super()
    %Seal.disabled = "seal" not in entry["available"]

func on_seal_hold_completed() -> void:
    if submit("seal"):
        leave()
```

两个方案、取样等中间步骤也能存档。现场可以在成功后先播放老陈递刀、村民收起契纸等本地动作再 `leave()`。筹码入槽、灯火、水色和春季节点由地图统一播放。重复点击、过期按钮、条件不足、写盘失败均返回 false，本次数值、版本和动画队列维持原状。[任务壳](../game/src/ui/map_task_shell.gd) · [GameStore 实现](../game/src/store/game_store.gd)

## 本章交付的读数与结算

| 字段 | 进入第一章 | 变化依据 |
| --- | --- | --- |
| `clarity` 水质澄澈度 | 20，Ⅳ 类 · 浊水 | 0–30 浊水，31–60 微清，61–85 澄碧，86–100 镜明。采样只记录点位。 |
| `warmth` 山村烟火气 | −1 表示待走访 | 老陈确认两笔账后首次记为 35。四阶采用同一区间，依次为冷灶、暖灯、喧市、归乡。 |
| `tokens` 基金筹码 | 0 | 立契到账 6 枚，每次节点升级消耗 2 枚。 |
| `vetoes` 生态否决次数 | 0 | 成立基金时开放 2 次。成立基金的签约印与后续使用否决权分别记账。 |
| `spring`、`nodes`、`nextRebate` | false、各 0 级、0 枚 | 立契后开启真实春季。节点建成后显示下季预计反哺，预计金额与当前余额分开。 |

**已经接入的动作**如下。同一个任务的每个动作最多接受一次。B 可以在开春后补做。C 可以先留意向，正式落印才读取老陈是否已确认。

| 任务 ID | 可提交动作 | 已接受时的变化顺序 |
| --- | --- | --- |
| `chen_accounts` | `compensation`、`work_note`，顺序自由 | 先记本张账页。贴齐时再写 `warmth = 35` → `done = true`。 |
| `reservoir_sample` | `sample` → `file_record` | 分别记 `sampled` 和 `done`，地图给出取样回声，澄澈度保持本局值。 |
| `fund_charter` | `pledge` → `seal` | 留意向记 `pledged`。正式落印依次记 `done` → 筹码 6 → 否决 2 → 开春。 |

**真实春季的节点**沿用同一个读写接口。点节点手记可提交 `level_1` 或 `level_2`。后一等级要求前一等级已建成，明确的目标等级能避免连点重复扣款。预览春季只读。

| 节点 / 目标等级 | 额外门槛 | 水质 / 烟火变化 | 该节点建成后的每季反哺 |
| --- | --- | --- | --- |
| `bamboo` 1 / 2 | 无 / 水质 ≥ 31 | +25、+10 / +15、+15 | 0 / 2 |
| `school` 1 | 无 | +10、+10 | 2 |
| `workshop` 1 | 烟火 ≥ 31 | +5、+20 | 2 |
| `tea_house` 1 / 2 | 水质 ≥ 61 / 烟火 ≥ 61 | +10、+15 / +15、+15 | 2 / 3 |

从春季初值对 `bamboo` 提交 `level_1`，整笔存档直接得到筹码 4、竹林 1 级、水质 45、烟火 45。玩家回图看到的先后是**扣筹码 → 竹林显现 → 水纹变化 → 村窗亮灯**。下季反哺仍为 0，因此这一笔没有反哺动画。茶宿升二级时，自身反哺从 2 增到 3，全村的预计反哺增加 1。[可执行节点配表](../game/src/sim/map_growth.gd) · [原始数值配表](upstream.md)

## 给后续任务写数值规则

现场提交稳定的动作名。该动作可否执行、能改哪些值、各改多少，写在本点的模拟规则里。进入 `apply(tx, op)` 前由 `available(state)` 校验条件。框架在副本上执行整笔规则，按下面方法的**实际调用顺序**记录变化。[结算对象](../game/src/sim/map_settlement.gd) · [规则入口](../game/src/sim/chapter_map.gd)

A、B、C 的规则、地图入口和存档字段已登记。各人在自己的 `res://tasks/<id>/rules.gd` 内维护布尔字段 `INITIAL_RECORD`（含 `done`）、可用动作 `available(state)` 和结算 `apply(tx, op)`。将来添加第四个任务时，新建 `res://tasks/<id>/` 并放入清单和规则，在 `chapter_map.json` 的 `pins` 添入位置即可。读取旧档时，本点新加的字段按初值补齐。[A 的规则示例](../game/tasks/chen_accounts/rules.gd) · [内容与点位接入](map-integration.md)

| 规则内接口 | 用法 |
| --- | --- |
| `tx.set_progress(field, value)` | 写绝对值，例如老陈首次确认后 `tx.set_progress("warmth", 35)`。 |
| `tx.add_progress(field, delta)` | 按本局最新值加减，例如竹林首级 `tx.add_progress("clarity", 25)`。支持水质、烟火、筹码、否决和预计反哺。 |
| `tx.mark(key)` | 保存本点已有的布尔标记，例如 `done`。 |
| `tx.set_node_level(level)`、`tx.open_spring()` | 保存节点级别或开启春季，同时产生相应的地图事件。 |

水质、已记录的烟火限定在 0–100。烟火首次读数使用绝对值。扣款后筹码或反哺为负、否决次数越出 0–2、未知数值字段会使整笔结算失败。已到上限还加分时，队列只保留实际变化的字段。当前可玩范围覆盖本章走访接口与春季节点投资。后续的季末发放和三季事件卡也可按 `upstream.md` 的正负值接入同一接口。

## 地图端怎样按顺序播放

```mermaid
sequenceDiagram
    participant T as 任务现场
    participant S as GameStore
    participant R as 本点模拟规则
    participant M as 二维主地图
    T->>S: read_map_task(id)
    S-->>T: state、record、available
    T->>S: submit_map_task(id, op)
    S->>R: 校验前置并在副本上按序结算
    R-->>S: 最终状态和有序变化
    S->>S: 写入检查点并将整批事件入队
    S-->>T: true
    T-->>M: leave / return_requested
    loop 逐条播放
        M->>S: next_map_feedback()
        M->>M: 播放当前事件
        M->>S: acknowledge_map_feedback(revision, index)
    end
```

每个成功动作使存档的 `revision` 加 1。该动作内的变化按从 0 开始的 `index` 编号，连续提交按成功调用的先后入队。例如竹林的水质事件为 `{"id":"bamboo","op":"level_1","revision":7,"index":2,"group":"progress","key":"clarity","before":20,"after":45,"last":false}`，具体版本号取决于本局操作历史。

地图收到 `map_feedback_available` 后读取队首。水质按增减播放清色或泥色水纹，烟火按增减点亮或收暗屋舍，筹码沿地图与托盘之间流动，否决使用朱砂印记，开春点亮四节点。地图只确认当前 `(revision, index)`。任务现场、手记或春季预览遮住主图时先排队，回地图后开始播放。地图上的阶段读数取 `map_display_snapshot()`，任务读取的 `state` 始终是已经保存的最新数值。

水滴仪和灯笼在自己的动画中显示本次前后读数，播完后恢复阶梯名称。可对照同一轮竹林投资的水纹和屋舍反馈。[水质变化实机图](../game/screenshots/chapter_map_clarity_feedback.png) · [烟火变化实机图](../game/screenshots/chapter_map_warmth_feedback.png)

本章存档为 `user://upstream_chapter_map.json`。同一进程内换场景后，尚未确认的队首动画可以重新起播。完全退出再启动会直接显示已保存的最终状态。旧第一章存档自动补齐版本、节点和反哺字段。重新打开旧任务或重播画面都不会再发奖励。[二维地图播放器](../game/src/ui/chapter_map.gd) · [主地图回归测试](../game/tests/chapter_map_test.gd)

## 三人联调验收

1. A 贴一张离开、回来补齐。回地图看暖灯，点按读数为 35。B 单独采样、归档后，水质仍为 20。
2. C 可用演练状态 `fund_charter ready` 独立落印。重复落印只成功一次。返回地图后按落印、资金、否决、开春的顺序播放。
3. 真实春季投资竹林首级，逐项核对 4 枚、1 级、45、45。切换水墨／彩铅／青绿和放大地图，名签、地标及反馈应跟随同一张图纸。
4. 在仓库根目录运行 `godot --headless --path game --script res://tests/chapter_map_test.gd`。用图形窗口运行同一脚本并加 `-- --screenshots` 可保存实机截图。
