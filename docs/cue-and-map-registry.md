# 村图图钉坐标分配表、标准 `cue` 词汇表与手记信物规范

> 本文档是 **00–13 号全流程主线任务** 在全景村图（`village_hub`）与 `TaskLink` 核心侧之间的唯一权威约定。所有并行开发任务包的 AI 与开发者均须按本表分配 `map_pin` 坐标、阶段显隐门控（`reveal_after`）与 `tx.cue()` 事件名，避免多人合并时互相遮挡点击热区或产生孤立事件。

---

## 一、全局 `map_pin` 地理坐标分配与分阶段显隐表

全景图地理范围：`[5000, 2500]`（见 `game/data/field_atlas.json`）。七处固定地标及标签热区位置如下，任何任务图钉不得落入其碰撞盒内：

| 固定地标 ID | 名称 | 地理坐标 `[x, y]` | 标签偏移 `(px)` | 避让说明 |
| --- | --- | --- | --- | --- |
| `market` | 塔边旧菜场 | `[1325, 1951]` | `[-52, +10]` | 标签向左下延伸至 `x≈1080..1310, y≈1955..2015` |
| `school` | 塔边小学旧厂院 | `[1633, 1951]` | `[+8, +47]` | 标签向下延伸至 `y≈2050` |
| `hall` | 村委旁旧文化礼堂 | `[1549, 1660]` | `[-48, -20]` | 标签向左上延伸至 `x≈1340..1540, y≈1600..1650` |
| `library` | 东坞旧礼堂 | `[2159, 1694]` | `[+12, +56]` | 标签向正下延伸至 `y≈1830` |
| `visitor` | 村口竹料场 | `[2270, 1527]` | `[-17, -42]` | 标签向正上延伸至 `y≈1410` |
| `nature` | 东坞小学 | `[2350, 1574]` | `[+68, -19]` | 标签向右上延伸至 `x≈2620` |
| `lake` | 龙坞旧库岸 | `[3408, 1309]` | `[-49, -29]` | 标签向左上延伸至 `x≈3180..3390` |

### 01–13 号任务 `map_pin` 权威分配表

> **显隐铁律**：`TaskLink.map_pins()` 已原生支持 `map_pin.reveal_after`（前置任务全部 `done` 后才在村图显示）和 `map_pin.reveal_on_spring`（开春后显示）。**第二、三、终幕任务必须配置 `reveal_after`**，确保开局村图只展示第一幕初访图钉，不拥挤、不剧透、不误触。

| 序号 | 任务 ID | `order` | 建议 `point` | `reveal_after`（何时在村图出现） | 所属幕次与状态 |
| --- | --- | --- | --- | --- | --- |
| 00 | `old_walk` | `0` | 无（7 处地标默认入口） | 常驻 | 前导（已实装） |
| 01 | `chen_accounts` | `1` | `[1020, 1770]` | `[]`（开局即现） | 第一幕（已实装） |
| 02 | `reservoir_sample` | `2` | `[3560, 1180]` | `[]`（开局即现） | 第一幕（已实装） |
| 03 | `fund_charter` | `3` | `[2820, 1060]` | `[]`（开局即现） | 第一幕（已实装） |
| 04 | `shanshui_ledger` | `4` | `[1540, 1490]` | `["chen_accounts", "reservoir_sample", "fund_charter"]` | 第一幕汇合门控一 |
| 05 | `spring_thunder` | `5` | `[3180, 950]` | `["shanshui_ledger"]` | 第一幕收官门控二 |
| 06 | `east_hall_beam` | `6` | `[1880, 1570]` | `["spring_thunder"]` | 第二幕 · 融设计图书馆 |
| 07 | `nature_school_bell` | `7` | `[2900, 1550]` | `["spring_thunder"]` | 第二幕 · 青山自然学校 |
| 08 | `craft_and_stay` | `8` | `[960, 2410]` | `["east_hall_beam"]` | 第二幕 · 紫铜竹编与茶宿 |
| 09 | `good_neighbor_pact` | `9` | `[2220, 1150]` | `["nature_school_bell", "craft_and_stay"]` | 第二幕汇合门控三 |
| 10 | `viral_weekend` | `10` | `[3940, 1450]` | `["good_neighbor_pact"]` | 第三幕 · 石扶梯一票否决 |
| 11 | `longwuli_home` | `11` | `[1980, 2330]` | `["good_neighbor_pact"]` | 第三幕 · 龙坞里百位新村民 |
| 12 | `dual_directors_charter` | `12` | `[2580, 2050]` | `["viral_weekend", "longwuli_home"]` | 第三幕汇合门控四 |
| 13 | `five_villages_river` | `13` | `[1160, 1210]` | `["dual_directors_charter"]` | 终幕 · 五村善水基金 2.0 |

### 漫游支线

实景漫游使用清单的 `exploration_station` 绑定固定驻点。这两项选玩现场不占 13 个主线序号。图上随进度显示，在现场查看时仍按清单前置结算。

| 任务 | 驻点 | 图钉坐标 | 村图显示时机 |
| --- | --- | --- | --- |
| `spring_sanctuary` · 青山四景 | `ravine` | `[2400, 720]` | 春雷夜巡结束后 |
| `watershed_council` · 礼堂议事 | `auditorium` | `[1590, 1060]` | 善水第一笔公账办妥后 |

礼堂沙盘用公账的 33 枚启动筹码推演。投筹、否决、营建和十年评定记在本任务的选择记录里。四景则记录风物印记和博物手记。

> **自动门禁**：以上 13 组坐标已通过 `1586×992` 全景画板碰撞校验（与 7 处地标、地标标签及任意其他任务图钉均保持 ≥ 6 px 安全间距）。`game/tests/task_link_test.gd` 会在每次提交时自动重跑该碰撞校验，修改坐标后请务必运行 `task_link_test.gd` 与 `village_hub_test.gd`。

---

## 二、标准 `tx.cue()` 事件词汇表

`rules.gd` 通过 `tx.cue(name, data := {})` 向地图上报一次性叙事演出，名字统一使用 **英文过去式蛇形短语**。核心侧在 `village_hub.gd` 的 `_react(event)` 中按以下词表逐步挂载村图演出，各任务不得自创随意命名：

| 任务 ID | 标准 `cue` 名称 | 推荐 `data` 负载 | 村图演出语义 |
| --- | --- | --- | --- |
| `chen_accounts` | `chen_accounts_settled` | `{}` | 塔边菜场暖灯亮起、烟火首次入账 |
| `reservoir_sample` | `sample_filed` | `{"spot": "LW-N1"}` | 龙坞北溪入库口标牌落钉、水质基线归档 |
| `fund_charter` | `charter_sealed` | `{"empathy": int}` | 老樟树坪朱砂印落、善水基金委托契成立 |
| `shanshui_ledger` | `shanshui_funded` | `{"tokens": 33}` | 礼堂公账入库、33 万慈善信托启动款到账 |
| `spring_thunder` | `pesticide_banned` | `{"households": 43}` | 龙坞上游 500 亩停药合拢、库水初清波纹 |
| `east_hall_beam` | `library_beam_raised` | `{}` | 东坞旧礼堂新大梁落位、向融设计图书馆演进 |
| `nature_school_bell` | `nature_school_opened` | `{}` | 东坞小学钟响、小微湿地净水生效 |
| `craft_and_stay` | `craft_market_opened` | `{}` | 塔边竹编工坊与溪畔茶宿灯火点亮 |
| `good_neighbor_pact` | `neighbor_pact_hung` | `{"merchants": 60, "tokens": int}` | 访客中心挂牌、60 户营收按 `7 + nextRebate` 实额反哺入池 |
| `viral_weekend` | `ecological_veto_stamped` | `{"vetoes_left": int}` | 石扶梯溪谷护水红线拍印、水质跨过 Ⅰ 类 |
| `longwuli_home` | `new_villagers_settled` | `{}` | 龙坞里共居公约落地、新老村民灯火相连 |
| `dual_directors_charter` | `fireflies_returned` | `{}` | 800 亩二期合拢、夏夜穹宇萤群回飞 |
| `five_villages_river` | `five_villages_signed` | `{"ending": String}` | 五村联署善水基金 2.0、开启终局回响志 |

---

## 三、全局养成数值边界与 `warmth = -1` 铁律

在 `game/src/sim/map_settlement.gd` 中受契约强制保护的全局进度边界如下：

| 键名 | 范围 / 初值 | 特别注意 |
| --- | --- | --- |
| `clarity` | `0..100`（初值 `20`） | 挡位：`0–30` Ⅳ类 / `31–60` Ⅲ类 / `61–85` Ⅱ类 / `86–100` Ⅰ类 |
| `warmth` | `-1`（未记）或 `0..100` | **红线**：`warmth == -1` 时调用 `tx.add_progress("warmth", +N)` 会**整笔作废**！仅首个建立烟火的任务（`chen_accounts`）用 `set_progress("warmth", 35)`，其余后置任务须在 `requires` 中确保 `chen_accounts` 已完成，或先检查 `tx.state["warmth"] >= 0` 再增量写入。 |
| `tokens` | `>= 0`（初值 `0`） | 扣款导致小于 0 会整笔作废；涉及支出的动作必须在 `available(state)` 中预检余额 |
| `vetoes` | `0..2`（初值 `0`） | 由 `fund_charter` 赋予 2 次生态底线否决印，`viral_weekend` 消耗 1 次 |
| `nextRebate` | `>= 0`（初值 `0`） | 长效生态反哺增量，由 `nature_school_bell`、`craft_and_stay`（护林份额）、`good_neighbor_pact` 与节点升级累加，并在 T09、T12 汇合门控真实兑现为 `tokens`（T10 暴雨妥协扣减） |
| `spring` | `bool`（初值 `false`） | 只能通过 `tx.open_spring()` 开启，禁止调用 `set_progress("spring", true)` |

---

## 四、手记信物与文档留档规范（面向 `field_records`）

后续任务若产出需要在「村志 / 走访手记」留档的信物或文字记录，统一在 `task.json` 的可选字段 `keepsake` 中声明元数据。村图的「青山村志 → 走访信物」按任务记录里的 `unlock_key` 收录，回访时仍可翻阅。

```json
"keepsake": {
  "id": "shanshui_charter",
  "title": "善水基金第一笔公账",
  "subtitle": "2015 年冬 · 三证合一 · 33 万信托启动款",
  "unlock_key": "done",
  "summary": "核算账页、LW-N1 水样单与王家首印齐备，善水基金正式落地青山村。"
}
```
