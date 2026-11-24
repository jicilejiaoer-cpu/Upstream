# C · 王家走访｜托付第一片竹林

**你交付从王家旧屋到村口老樟树的一整次竹林托付走访。** 以王康云带头签约为人物原型，玩家先在王家旧屋摊开竹林账册，核对王家把林地承包经营权按期委托给善水基金管理、每年依约获得不低于原收益生态补偿的约定并留下意向；老陈确认保底和除草工钱后，再在同一场景内转到老樟树下长按落印签下委托契。

> 接入方式以[使用说明](../task-link-usage.md)和[通信开发手册](../task-link.md)为准。本任务的全部文件放在 `game/tasks/fund_charter/`，现场只通过 `TaskLink` 读数值、提交和返回。村图的七个地点里没有王家和樟树，本任务清单不写 `sites`，保留独立演练入口。
>
> **资金归属修订**：王家签契前后资金余额保持不变（不改写 `tokens`）。第一笔 33 万元启动捐赠由任务四「善水基金｜礼堂里的第一笔公账」在老陈账桌、库岸取样与王家竹林托付三项前置齐备后登记。开春、水质、烟火与 2 次生态否决印沿用既有规则。

| 本任务的文件 | 位置 |
| --- | --- |
| 现场场景与脚本 | `game/tasks/fund_charter/fund_charter.tscn`、`game/tasks/fund_charter/fund_charter.gd` |
| 清单、文案与规则 | `game/tasks/fund_charter/task.json`、`game/tasks/fund_charter/content.json`、`game/tasks/fund_charter/rules.gd` |
| 专属 3D 模型、贴图与音效 | `game/tasks/fund_charter/assets/` |
| 自动化验证与实机图 | `game/tests/fund_charter_test.gd`、`game/screenshots/fund_charter*.png` |

- [x] 王家旧屋摆放 3D 榆木旧桌、线装竹林账册、老木算盘、首户试点意向单、粗陶茶盏与毛笔。玩家核对竹林年收账和经营权委托补偿条款后提交 `TaskLink.submit("pledge")`。老陈尚未确认保底和工钱时也能留意向，中途退出再进可接续。
- [x] 进场用 `TaskLink.entry("fund_charter")` 读取 `entry.record`、`entry.progress`、`entry.done` 和 `entry.available`。已留意向时按 `"seal" in entry.available` 判断可否落印，前置 `chen_accounts` 写在清单 `requires` 里，规则脚本不出现别的任务 ID。条件未满足时提示先回公告栏确认老陈的保底补偿与人工除草帖。
- [x] 在同一个场景里以显示/隐藏子节点切到村口老樟树石木长案，展开 3D《龙坞水源地竹林经营权委托契》、青瓷印泥盒与梨木「生态底线」契印。玩家可用鼠标、触屏或键盘（空格／回车）长按契印；提前松手立即清空进度并收回木印，允许重试。
- [x] 长按满进度后调用 `TaskLink.submit("seal")`。成功后落朱砂印并展开《王家走访手记》，契面写清竹林经营权托付与生态补偿约定，手记留下「王家带头签约，竹林纳入护水管理」，作为第四项「善水基金」查账用第三份材料。签约前后资金余额相等，开春与 2 次生态否决印开启，库岸取样可在此后补做。
- [x] 回访直接展示已盖印的委托契、王家手记与当前本局资金余额；重复落印、已有余额（如 33 万）签约、中途退出续办与读档重开均只生成一份委托契。提交契面与王家手记的实机图。

## 独立演练与验证

从仓库根目录运行：

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/fund_charter_test.gd
```

按不同进度预设单跑本任务（离开现场后回到全景村图）：

```sh
godot --path game --script res://tests/task_preview.gd -- fund_charter fresh
godot --path game --script res://tests/task_preview.gd -- fund_charter partial
godot --path game --script res://tests/task_preview.gd -- fund_charter ready
godot --path game --script res://tests/task_preview.gd -- fund_charter funded_ready
godot --path game --script res://tests/task_preview.gd -- fund_charter done
```
