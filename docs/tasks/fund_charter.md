# C · 资金 · 王家｜让第一份约定兑现

**你交付从王家到樟树的一整项资金任务。** 玩家先看首户愿意承担什么，再把纸上意向变成有资金、有生态底线的约定。王家是地图入口，樟树是同一任务的第二个现场。[第一幕镜头 4 和开春配表](../upstream.md)

> 接入方式以[使用说明](../task-link-usage.md)和[通信开发手册](../task-link.md)为准。本任务的全部文件放在 `game/tasks/fund_charter/`，现场只通过 `TaskLink` 读数值、提交和返回。地图上的入口由地图负责人安排，开发时用文末的演练命令进入。村图的七个地点里没有王家和樟树，所以本任务的清单暂不写 `sites`。文中提到而仓库里还没有的底图和道具图，做好后放进本任务目录。

| 本任务的文件 | 位置 |
| --- | --- |
| 现场场景与脚本 | `game/tasks/fund_charter/` 内，场景路径写进清单的 `scene` |
| 清单、文案与规则 | `game/tasks/fund_charter/task.json`、`game/tasks/fund_charter/rules.gd` |
| 专属素材与验证 | `game/tasks/fund_charter/` 内、`game/tests/fund_charter_test.gd` |

- [ ] 王家初访使用 `wang`、`wang_householder`、`desk_wang`。玩家核对首户账册，明确愿意试点后调用 `TaskLink.submit("pledge")`。老陈的账尚未确认时也能做到这里，回地图能从意向接着办。
- [ ] 进场用 `TaskLink.entry("fund_charter")` 读取 `entry.record` 和 `entry.available`。已留意向时按 `"seal" in entry.available` 判断可否落印。这个前置写在清单的 `requires` 里，现场和规则都不读老陈任务的记录。条件待满足时提示回公告栏谈保底和工钱。
- [ ] 在同一个场景里切到 `camphor`、`desk_camphor`，用显示和隐藏子节点换景，不切换场景。村民代表、驻村与公益信托方展契，玩家长按生态底线印。提前松手清空长按进度，鼠标、触屏及键盘确认均可重试。
- [ ] 长按完成才调用 `TaskLink.submit("seal")`。成功后演点内契纸落印，调用 `TaskLink.leave()`。地图自动按序播放印记、六枚筹码到账、两次否决权和四节点开启。开春应见澄澈度 20、烟火气 35、筹码 6、否决印 2。
- [ ] 回访直接展开已盖章契书并读取本局余额。验证提前松手、缺老陈确认、跳过 B、重复落印、关掉重开；竹林、小学、工坊达到首级条件，茶宿写清水质 61 开放。截一张契面、印与公共筹码槽同屏的实机图。

**素材。** 入口与树下现场使用公用场景目录的 `wang.png`、`camphor.png`。筹码和印的公共 UI 图从图标目录取。本点可准备首户账册、空白契书与村民代表。 三人都使用同一目录里的风格参考。[风格参考目录](../images/第一章风格基准/) · [素材放置位置](../map-art-direction.md) · [可选提示词](../art-prompts.md)

清单写好 `scene` 后，从仓库根目录可单跑 C。预设 `ready` 在本任务清单的 `fixtures` 里直接写好了「王家有意向、老陈已确认、B 尚未调查」，不依赖 A 的现场是否完成。`partial` 可测老陈尚未确认，`done` 可测已立契回访。

```sh
godot --path game --script res://tests/task_preview.gd -- fund_charter ready
```
