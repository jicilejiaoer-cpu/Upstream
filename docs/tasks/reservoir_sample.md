# B · 水质 · 茶棚｜一盏茶的来水

**你交付库岸茶棚的一次可选调查。** 玩家喝到的茶有颜色，茶农请他看看杯外的水。最后留下点位和监测记录，让下一次调查能在同一个水口对得上。[茶棚走访内容表](../../game/tasks/reservoir_sample/task.json)

> 接入方式以[使用说明](../task-link-usage.md)和[通信开发手册](../task-link.md)为准。本任务的全部文件放在 `game/tasks/reservoir_sample/`，现场只通过 `TaskLink` 读数值、提交和返回。地图上的入口由地图负责人安排，开发时用文末的演练命令进入。文中提到而仓库里还没有的底图和道具图，做好后放进本任务目录。

| 本任务的文件 | 位置 |
| --- | --- |
| 现场场景与脚本 | `game/tasks/reservoir_sample/` 内，场景路径写进清单的 `scene` |
| 清单、文案与规则 | `game/tasks/reservoir_sample/task.json`、`game/tasks/reservoir_sample/rules.gd` |
| 专属素材与验证 | `game/tasks/reservoir_sample/` 内、`game/tests/reservoir_sample_test.gd` |

- [ ] 从「水质 · 茶棚」进 `reservoir`。用 `tea_farmer` 和 `tasting_cup` 引出疑问。给玩家看龙坞库岸、来水方向和一个明确可选的采样点。
- [ ] 在 `desk_reservoir` 完成取样并记上点位，成功时调用 `TaskLink.submit("sample")`。标签文字来自本点内容表；空瓶、已取样两态可读。
- [ ] 进场用 `TaskLink.entry("reservoir_sample")` 取 `entry.progress.clarity` 读本局水质，初始为 20／Ⅳ 类。对照 `creek_sketch`、`monitoring_sheet` 后调用 `TaskLink.submit("file_record")`。用 `TaskLink.leave()` 返回地图，水质和筹码保持原值。
- [ ] 中途退出时据 `entry.record.sampled` 恢复。办妥后从茶棚看同一条记录，开春也可经「本章走访」补做。
- [ ] 验证先归档会被拒、取样后读档能接着核对、重复归档和回访只保留一条记录。独立进本点就能走通。截一张水样与溪沟草图能同时辨认的实机图。

**素材。** 入口底图取公用场景目录的 `reservoir.png`。本点可准备茶农、取样瓶、溪沟草图和监测单。 三人都使用同一目录里的风格参考。[风格参考目录](../images/第一章风格基准/) · [素材放置位置](../map-art-direction.md) · [可选提示词](../art-prompts.md)

清单写好 `scene` 后，从仓库根目录可单跑 B。预设定义在本任务清单的 `fixtures` 里。`partial` 带已记点位的瓶签，`fresh` 是首次到库口，`done` 直接验收回访。

```sh
godot --path game --script res://tests/task_preview.gd -- reservoir_sample partial
```
