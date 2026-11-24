# A · 烟火 · 公告栏｜把老陈的账算平

**你交付塔边市场的一整次走访。** 老陈担心停药后笋少卖一笔，又要多付人工。玩家亲手把两笔账落在纸上，老陈才肯交出缺口柴刀。这是第一幕镜头 3。[剧情原稿](../upstream.md)

> 接入方式以[使用说明](../task-link-usage.md)和[通信开发手册](../task-link.md)为准。本任务的全部文件放在 `game/tasks/chen_accounts/`，现场只通过 `TaskLink` 读数值、提交和返回。地图上的入口由地图负责人安排，开发时用文末的演练命令进入。文中提到而仓库里还没有的底图和道具图，做好后放进本任务目录。

| 本任务的文件 | 位置 |
| --- | --- |
| 现场场景与脚本 | `game/tasks/chen_accounts/` 内，场景路径写进清单的 `scene` |
| 清单、文案与规则 | `game/tasks/chen_accounts/task.json`、`game/tasks/chen_accounts/rules.gd` |
| 专属素材与验证 | `game/tasks/chen_accounts/` 内、`game/tests/chen_accounts_test.gd` |

- [ ] 从「烟火 · 公告栏」进塔边市场。用 `market`、`desk_chen` 和 `chen_worried` 建立场景。对白、纸条文字加在本点内容表，案头排出两个清晰落点。
- [ ] 林地栏用「林地流转保底补偿」，写清不低于自营且约增收 20%。用工栏用「人工除草务工帖」。拖放或选中再点均能贴，放错栏时给玩家重放机会。
- [ ] 有效贴入分别调用 `TaskLink.submit("compensation")`、`TaskLink.submit("work_note")`，两张可交换次序。只贴一张就离开，回访用 `entry.record` 的同名布尔量恢复位置。
- [ ] 进场用 `TaskLink.entry("chen_accounts")` 读本局数值及已贴账页。两张贴齐时读取 `entry.record.done`，切到 `chen_relieved`、响算盘、递 `notched_billhook`，再让玩家自己返回地图，返回时调用 `TaskLink.leave()`。规则一次把烟火气记为 35，地图自动播放窗灯反馈。回访展示确认的账页和信物。
- [ ] 分别验证两种贴法、误投、只贴一张退出重开、完成后连点和回访。水质仍是 20，筹码由 C 落印时到账。截一张老陈与账桌同框的实机图。

**素材。** 入口底图取公用场景目录的 `market.png`。本点可准备老陈两态、账本、两张方案、算盘和缺口柴刀。 三人都使用同一目录里的风格参考。[风格参考目录](../images/第一章风格基准/) · [素材放置位置](../map-art-direction.md) · [可选提示词](../art-prompts.md)

清单写好 `scene` 后，从仓库根目录可单跑 A。把末尾换成 `fresh` 或 `done` 可分别演练初访、回访。预设定义在本任务清单的 `fixtures` 里。

```sh
godot --path game --script res://tests/task_preview.gd -- chen_accounts partial
```
