# 《上游 Upstream》主线任务全景拓扑与工程对接规范（Quest Dependency Map）

> **文档目的**：定义《上游 Upstream》全流程 **14 个主线任务（前导 `00` + 主线 `01`～`13`）** 的有向无环前置图（DAG）、4 道历史因果汇合门控、精确到每一笔 `Settlement` 的数值演进曲线，以及与 `TaskLink` v2 和云端协作台的一一映射关系。

---

## 一、全流程主线前置依赖拓扑图（DAG）

```mermaid
flowchart TD
    T00["00 · old_walk (2014冬)<br/>老青山村七处旧址踏勘"]

    subgraph ACT1["第一幕 · 水《四十三道门槛》(2015春 – 2017冬)"]
        T01["01 · chen_accounts<br/>老陈账桌｜把老陈的账算平 (market)"]
        T02["02 · reservoir_sample<br/>库岸取样｜一盏茶的来水 (lake · LW-N1)"]
        T03["03 · fund_charter<br/>竹坡第一印｜托付第一片竹林 (王家/樟树坪)"]
        T04["04 · shanshui_ledger<br/>善水基金｜礼堂里的第一笔公账 (hall)"]
        T05["05 · spring_thunder<br/>春雷夜巡｜四十三户的最后一关 (lake/北坡竹林)"]
    end

    subgraph ACT2["第二幕 · 人《破礼堂与金溪水》(2018春 – 2022秋)"]
        T06["06 · east_hall_beam<br/>破礼堂的新大梁｜融设计图书馆 (library)"]
        T07["07 · nature_school_bell<br/>废弃小学的上课铃｜青山自然学校 (nature/小微湿地)"]
        T08["08 · craft_and_stay<br/>紫铜丝与竹花篮｜村口的手艺与灯火 (market)"]
        T09["09 · good_neighbor_pact<br/>自然好邻居｜钱往上流的第一道渠 (visitor)"]
    end

    subgraph ACT3["第三幕 · 远《萤火虫与校车》(2023夏 – 2025夏)"]
        T10["10 · viral_weekend<br/>爆红周末的刹车｜一票否决印 (lake/石扶梯溪谷)"]
        T11["11 · longwuli_home<br/>龙坞里的晚饭｜一百位新村民 (龙坞里/school)"]
        T12["12 · dual_directors_charter<br/>双总监与萤火虫校车｜未来乡村定型 (school/library/nature)"]
    end

    subgraph ACT4["终幕 · 下一个十年《五村同饮一江水》(2025秋 – 2035春)"]
        T13["13 · five_villages_river<br/>五村同饮一江水｜善水基金 2.0 (hall)"]
    end

    T00 -.->|空间基线认知| T01
    T00 -.->|空间基线认知| T02
    T00 -.->|空间基线认知| T03

    T01 -->|seal 前置: 保底与工钱张榜| T03
    T01 -->|硬前置: 护林生计账页| T04
    T02 -->|硬前置: LW-N1 水样基线单| T04
    T03 -->|硬前置: 王家第一份林权委托契| T04

    T04 -->|硬前置: 33万信托启动款到账| T05

    T05 -->|硬前置: 500亩停药 & 水质反转| T06
    T05 -->|硬前置: 500亩停药 & 水质反转| T07

    T06 -->|硬前置: 传统材料库与美学顾问就位| T08
    T07 -->|硬前置: 自然学校运营主体与环保标准| T09
    T08 -->|硬前置: 竹编工坊与零直排民宿盈利| T09

    T09 -->|硬前置: 知名度爆发后流量大考| T10
    T09 -->|硬前置: 百名青年创客迁入磨合| T11

    T10 -->|硬前置: 石扶梯/库岸生态红线守住| T12
    T11 -->|硬前置: 共居公约与职业经理人落地| T12

    T12 -->|硬前置: 双顾问章程 & 二期800亩合拢| T13
```

---

## 二、四道历史因果汇合门控（Convergence Gates）

为杜绝“不治水先搞旅游、不算账空喊口号”的失真叙事，全流程设立 **4 道硬性汇合门控**：

1. **门控一：`04_shanshui_ledger`（善水基金第一笔公账）**
   - **前置条件**：`chen_accounts` **AND** `reservoir_sample` **AND** `fund_charter` 全部 `done == true`。
   - **历史逻辑**：万向信托与阿里公益拨付 33 万元慈善信托资金必须“三证合一”——**算得平的农户生计账（老陈）** + **测得准的污染源基线（`LW-N1`）** + **村民自愿托付经营权的首印（王康云）**，缺一不可。
2. **门控二：`05_spring_thunder` → 开启第二幕双线（`06` & `07`）**
   - **前置条件**：`shanshui_ledger` 办妥，且在 `05` 中完成 43 户 500 亩核心区停药托底与三年复测。
   - **历史逻辑**：严守青山村真实先后顺序——**先治水固本，后引凤筑巢**。只有龙坞水库跨越浊水拐点，品物流形设计师团队（2018）与自然学校团队（2019）才真正扎根。
3. **门控三：`09_good_neighbor_pact`（自然好邻居反哺公约）**
   - **前置条件**：`nature_school_bell` **AND** `craft_and_stay` 全部 `done == true`。
   - **历史逻辑**：只有“生态认证与日常管理主体（自然学校）”与“真正挣到钱的本土业态（紫铜竹编工坊 + 溪畔生态民宿）”同时跑通，60 户商户自愿拿出 5%–10% 营收反哺上游才合情合理。
4. **门控四：`12_dual_directors_charter`（双总监与萤火虫校车）→ 开启终幕（`13`）**
   - **前置条件**：`viral_weekend` **AND** `longwuli_home` 全部 `done == true`。
   - **历史逻辑**：未来乡村既要经受住**外部流量与商业资本冲击（守住石扶梯穹宇萤栖息地）**，也要经受住**内部百名新村民与老村民的日常磨合**，将个人奔走沉淀为“环境+美学双顾问”长效制度后，方能向黄湖五村输出“善水基金 2.0”。

---

## 三、全主线数值演进与状态结算总表

> 水质分级严格对齐 `game/src/sim/chapter_map.gd`：`0–30` Ⅳ类、`31–60` Ⅲ类、`61–85` Ⅱ类、**`86–100` Ⅰ类国家饮用水源标准**。下表展示标准推荐路线（共情托底 + 拍印护水）与保底路线的完整数值轨迹，全程无任何越界风险。

| 序号 | 任务目录 / ID | 幕次与年份 | 注册 `sites` | 动作级 `requires` | 规则结算明细（`rules.gd`） | 办妥后推荐读数 (`clarity` / `warmth` / `tokens` / `vetoes`) | 状态 |
| :---: | :--- | :--- | :--- | :--- | :--- | :--- | :---: |
| 00 | `old_walk` | 序章 · 2014冬 | 7 大地标 | 无 | 纯踏勘无数值变动 | `20` / `-1` / `0` / `0` | 已实装 |
| 01 | `chen_accounts` | 一幕 · 2015春 | `["market"]` | 无 | `warmth = 35`；获`缺口柴刀` | `20` / `35` / `0` / `0` | 已实装 |
| 02 | `reservoir_sample` | 一幕 · 2015春 | `["lake"]` | 无 | 记 `spot = "LW-N1"`（延迟法则：不改水质） | `20` / `35` / `0` / `0` | 已实装 |
| 03 | `fund_charter` | 一幕 · 2015春 | *(微地标)* | `{"seal": ["chen_accounts"]}` | `open_spring()`, `vetoes = 2`, 共情 `warmth +6`；`tokens` 零变动 | `20` / `41`*(或35)* / `0` / `2` | 已实装 |
| 04 | `shanshui_ledger` | 一幕 · 2015秋 | `["hall"]` | `{"seal_ledger": ["chen_accounts", "reservoir_sample", "fund_charter"]}` | **`tokens +33`**（万向信托首期启动款入账） | `20` / `41` / `33` / `2` | 待开发 |
| 05 | `spring_thunder` | 一幕 · 2016–17 | `["lake"]` | `{"patrol_xiaolin": ["shanshui_ledger"], "retest_water": ["shanshui_ledger"]}` | 托底三户 `tokens -6`、`warmth +8`；三年复测 **`clarity +32`** | `52`*(Ⅲ类)* / `49` / `27` / `2` | 新规划 |
| 06 | `east_hall_beam` | 二幕 · 2018春 | `["library"]` | `{"inspect_beam": ["spring_thunder"], "raise_beam": ["spring_thunder"]}` | 礼堂修缮配套 `tokens -4`；榫卯共修 **`warmth +12`** | `52` / `61` / `23` / `2` | 新规划 |
| 07 | `nature_school_bell` | 二幕 · 2019秋 | `["nature"]` | `{"plan_school": ["spring_thunder"], "ring_bell": ["spring_thunder"]}` | 改造配套 `tokens -4`、`nextRebate +3`；小微湿地 **`clarity +16`**、`warmth +4` | `68`*(Ⅱ类)* / `65` / `19` / `2` | 新规划 |
| 08 | `craft_and_stay` | 二幕 · 2020秋 | `["market"]` | `{"co_create_basket": ["east_hall_beam"], "open_market": ["east_hall_beam"]}` | 工坊与茶宿合规分成 **`tokens +8`**、**`warmth +10`** | `68` / `75` / `27` / `2` | 新规划 |
| 09 | `good_neighbor_pact` | 二幕 · 2022秋 | `["visitor"]` | `{"draft_pact": ["nature_school_bell", "craft_and_stay"], "hang_plaque": ["nature_school_bell", "craft_and_stay"]}` | 60户反哺闭环 **`tokens +10`**、`nextRebate +5`、`clarity +10`、`warmth +8` | `78`*(Ⅱ类高)* / `83` / `37` / `2` | 新规划 |
| 10 | `viral_weekend` | 三幕 · 2023夏 | `["lake"]` | `{"guide_ajie": ["good_neighbor_pact"], "veto_camp": ["good_neighbor_pact"]}` | 拍印护水 `vetoes -1`、**`clarity +10`（跨过 `86` 达Ⅰ类水！）**、疏导阿杰 `warmth +5` | **`88`*(Ⅰ类!)*** / `88` / `37` / `1` | 新规划 |
| 11 | `longwuli_home` | 三幕 · 2023–24 | `["school"]` | `{"share_dinner": ["good_neighbor_pact"], "hire_manager": ["good_neighbor_pact"]}` | 百名新村民共居 **`warmth +10`**；绿水公司运营 **`tokens +12`** | `88` / `98` / `49` / `1` | 新规划 |
| 12 | `dual_directors_charter` | 三幕 · 2025夏 | `["school", "library", "nature"]` | `{"sign_directors": ["viral_weekend", "longwuli_home"], "watch_fireflies": ["viral_weekend", "longwuli_home"]}` | 二期 800 亩配套 `tokens -5`；穹宇萤回归 **`clarity +8`**、`warmth +2` | **`96`*(Ⅰ类巅峰)*** / `100` / `44` / `1` | 新规划 |
| 13 | `five_villages_river` | 终幕 · 2025–35 | `["hall"]` | `{"convene_villages": ["dual_directors_charter"], "seal_shanshui_v2": ["dual_directors_charter"]}` | 五村联署善水基金 2.0，写入终局结局档位与十年回响志 | `96` / `100` / `44` / `1` | 新规划 |

---

## 四、`TaskLink` v2 清单与契约开发铁律

为确保 2.5 名任务开发者并行开发、任意顺序合并零冲突，并 100% 通过 `game/tests/task_link_test.gd` 静态扫描与运行时断言，所有任务包必须遵守以下规范：

### 4.1 目录隔离与引用边界
- 每个任务独占 `game/tasks/<id>/`（含 `task.json`、`rules.gd`、场景 `.tscn`、脚本 `.gd`、自有素材）与测试脚本 `game/tests/<id>_test.gd`。
- **严禁修改公共文件**：不改 `game/src/link/`、`game/src/sim/`、`game/src/store/`、`game/src/ui/village_hub.gd`、`game/project.godot` 及其他任务目录。
- **严禁越界引用**：现场脚本只调 `TaskLink.entry(TASK)`、`TaskLink.submit(op, args)`、`TaskLink.remember(site, pose)`、`TaskLink.leave()`，不出现 `OldVisit`、`village_hub`、`field_*`、`chapter_map` 或其他任务的 `rules.gd`。仅在提示玩家“还差哪项前置未办”时只读 `entry.done["对方任务ID"]`。

### 4.2 `task.json` 标准结构（修正 `map_pin` 与动作级 `requires`）
1. **`sites` 合法枚举**：仅限 `market`、`school`、`hall`、`library`、`visitor`、`nature`、`lake` 七项（对齐 `game/data/field_atlas.json`）。若现场位于独立微地标（如王家竹坡），**省略 `sites` 字段**，切勿借用其他地标。
2. **`order` 排序规则**：`old_walk` 固定为 `0`（点击地标名牌的默认漫游入口）；各主线任务按序号设为 `1`～`13`，通过全景图上的圆形头像图钉（`TaskLink.map_pins()`）独立进场。
3. **`requires` 必须绑定具体动作名（`op`）**：`chapter_map.gd` 按 `requires[op]` 过滤 `rules.gd` 返回的 `available(state)`。当前置未完成导致 `available` 为空时，`TaskLink.map_pins()` 自动将该任务图钉渲染为赭黄等待态 `…` 并显示 `advice.text` 提示语。
4. **`map_pin` 标准字段**：地理坐标字段名必须为 **`"point": [x, y]`**（不可误写为 `pos`），配套 `avatar`、`title`、`subtitle`、`who`、`place`、`summary`、`objectives`、`enter_label`、`resume_label`、`revisit_label`。

```json
{
  "id": "shanshui_ledger",
  "order": 4,
  "scene": "shanshui_ledger.tscn",
  "rules": "rules.gd",
  "sites": ["hall"],
  "requires": {
    "place_evidence": ["chen_accounts", "reservoir_sample", "fund_charter"],
    "seal_ledger": ["chen_accounts", "reservoir_sample", "fund_charter"]
  },
  "map_pin": {
    "point": [1585, 1620],
    "avatar": "assets/portraits/accountant_avatar.webp",
    "title": "礼堂里的第一笔公账",
    "subtitle": "善水基金 · 三证归档 · 33万入账",
    "who": "村委记账员 · 万向信托见证代表",
    "place": "村委旁旧文化礼堂",
    "summary": "老陈算清了护林工钱，库岸标出了来水口，王家盖下了第一片竹林的手印。把三份实证摊上礼堂长桌，核对并入账善水基金首笔 33 万元启动资金。",
    "objectives": [
      {"requires": "chen_accounts", "text": "取得塔边市场老陈确认的护林生计账页"},
      {"requires": "reservoir_sample", "text": "取得龙坞库岸 LW-N1 水样基线监测单"},
      {"requires": "fund_charter", "text": "取得竹坡王康云带头签署的林权委托契"},
      {"key": "done", "text": "在旧文化礼堂核对三证并加盖善水基金公账收讫印"}
    ],
    "enter_label": "走进礼堂",
    "resume_label": "继续核账",
    "revisit_label": "重翻公账"
  },
  "advice": {
    "text": "礼堂立账需三证俱全：请先办妥老陈账桌、龙坞库岸取样与王家竹坡立契。"
  }
}
```

### 4.3 跨任务信物与手记延续索引
每项任务办妥后落入手记的关键信物，将在 `04_shanshui_ledger`（三证合拢）与 `13_five_villages_river`（五村沙盘陈列）中形成闭环呼应：

| 来源任务 | 关键信物 / 档案文书 | 后续复现节点 |
| :--- | :--- | :--- |
| `01_chen_accounts` | `缺口柴刀` + 《护林保底与人工除草核算页》 | 任务 `04` 护林生计卷宗、任务 `13` 上游村生计答疑 |
| `02_reservoir_sample` | `LW-N1 基线水样监测单`（2015 Ⅳ类水） | 任务 `04` 汇水草图定位、任务 `05`/`07`/`10`/`13` 十年水质同比 |
| `03_fund_charter` | `竹坡第一印委托契` + **2 枚朱砂生态否决印** | 任务 `04` 竹林托管凭据、任务 `10` 一票否决商业露营、任务 `13` 沙盘陈列 |
| `06_east_hall_beam` | `老蒋的鲁班木杖拓尺` + 本土五材样本盒 | 任务 `08` 竹编材料共创、任务 `12` 美学顾问章程、任务 `13` 空间修缮答疑 |
| `07_nature_school_bell` | `深坝头小微湿地水质滤单` + 自然学校铜铃 | 任务 `09` 生态认证背书、任务 `12` 环境顾问章程 |
| `08_craft_and_stay` | `紫铜丝六角孔竹花篮` + 空白杉木牌匾 | 任务 `09` 首批挂牌仪式、任务 `13` 空心村留人答疑 |
| `09_good_neighbor_pact` | 盖印版`「自然好邻居」杉木牌匾` | 任务 `10` 合规导流对照、任务 `13` 旅游村反哺答疑 |
| `11_longwuli_home` | `《龙坞里新老村民共居公约》` | 任务 `12` 社区治理并轨、任务 `13` 新老融合答疑 |
| `12_dual_directors_charter` | `《石扶梯穹宇萤同步发光观测志》` + 双顾问印信 | 任务 `13` 善水基金 2.0 生物多样性保护核心实证 |

---

## 五、云端协作台任务大厅映射表（`qingshan-board`）

以下主线任务已全部登记至[云端协作台](https://zhaozhaoyue.top/qingshan/board/)，并按本规范配置严格的 `deps` 前置依赖链，供团队成员与 AI 代理按序认领开工：

| 序号 | 游戏任务 ID | 协作台任务标题 | 协作台任务 ID (`task`) | 前置依赖数 (`deps`) |
| :---: | :--- | :--- | :--- | :---: |
| 01 | `chen_accounts` | 老陈账桌｜把老陈的账算平 | `task-5ddffbde-8760-4dce-87ca-34ca47410a98` | 0 |
| 02 | `reservoir_sample` | 库岸取样｜一盏茶的来水 | `task-8d69529e-a3a7-4095-b595-73cb593d83a3` | 0 |
| 03 | `fund_charter` | 王家走访｜托付第一片竹林 | `task-cf13a475-4f36-406e-b03b-18b746bda086` | 0 |
| 04 | `shanshui_ledger` | 任务四 · 善水基金｜礼堂里的第一笔公账 | `task-146a2892-5b8d-4bcb-8d27-0b7229592c93` | 3（`01`+`02`+`03`） |
| 05 | `spring_thunder` | 任务五 · 春雷夜巡｜四十三户的最后一关 | `task-d29b1661-9800-411f-b235-9bd1e3b6f81c` | 1（`04`） |
| 06 | `east_hall_beam` | 任务六 · 破礼堂的新大梁｜融设计图书馆 | `task-b7b85731-b769-4ca2-aa1e-e78b60bde322` | 1（`05`） |
| 07 | `nature_school_bell` | 任务七 · 废弃小学的上课铃｜青山自然学校 | `task-cac24bee-9999-4a8b-80da-d49bbaf4cba6` | 1（`05`） |
| 08 | `craft_and_stay` | 任务八 · 紫铜丝与竹花篮｜村口的手艺与灯火 | `task-fb1f7375-4c6b-4854-9945-a72e9bc5e4ca` | 1（`06`） |
| 09 | `good_neighbor_pact` | 任务九 · 自然好邻居｜钱往上流的第一道渠 | `task-163177d2-363a-4dd4-a399-bdd9a80148d4` | 2（`07`+`08`） |
| 10 | `viral_weekend` | 任务十 · 爆红周末的刹车｜一票否决印 | `task-09164355-bbe1-4ad9-ab3e-d82335076db2` | 1（`09`） |
| 11 | `longwuli_home` | 任务十一 · 龙坞里的晚饭｜一百位新村民 | `task-88b461e9-9fa3-4fb0-a52f-dbd75a2f19af` | 1（`09`） |
| 12 | `dual_directors_charter` | 任务十二 · 双总监与萤火虫校车｜未来乡村定型 | `task-3d8bfb01-5220-4bdb-b106-0dd53b278d5f` | 2（`10`+`11`） |
| 13 | `five_villages_river` | 任务十三 · 五村同饮一江水｜善水基金 2.0 | `task-cacc508b-0bee-4b77-807a-7db57dbe8703` | 1（`12`） |
| — | *(全流程设计文档)* | 全流程任务书｜青山村真实史料校准与 00–13 主线设计文档入库 | `task-e6da6d62-0844-4340-b33d-9f1b84ac0c18` | 0 |

---

## 六、分任务详细设计书索引

- [任务 00：`old_walk` — 老青山村走访 · 2014（前导漫游）](tasks/00_old_walk.md)
- [任务 01：`chen_accounts` — 老陈账桌｜把老陈的账算平](tasks/01_chen_accounts.md)（原清单：[chen_accounts.md](tasks/chen_accounts.md)）
- [任务 02：`reservoir_sample` — 库岸取样｜一盏茶的来水](tasks/02_reservoir_sample.md)（原清单：[reservoir_sample.md](tasks/reservoir_sample.md)）
- [任务 03：`fund_charter` — 竹坡第一印｜托付第一片竹林](tasks/03_fund_charter.md)（原清单与交接稿：[fund_charter.md](tasks/fund_charter.md) · [fund_charter_design_brief.md](tasks/fund_charter_design_brief.md)）
- [任务 04：`shanshui_ledger` — 善水基金｜礼堂里的第一笔公账](tasks/04_shanshui_ledger.md)
- [任务 05：`spring_thunder` — 春雷夜巡｜四十三户的最后一关](tasks/05_spring_thunder.md)
- [任务 06：`east_hall_beam` — 破礼堂的新大梁｜融设计图书馆](tasks/06_east_hall_beam.md)
- [任务 07：`nature_school_bell` — 废弃小学的上课铃｜青山自然学校](tasks/07_nature_school_bell.md)
- [任务 08：`craft_and_stay` — 紫铜丝与竹花篮｜村口的手艺与灯火](tasks/08_craft_and_stay.md)
- [任务 09：`good_neighbor_pact` — 自然好邻居｜钱往上流的第一道渠](tasks/09_good_neighbor_pact.md)
- [任务 10：`viral_weekend` — 爆红周末的刹车｜一票否决印](tasks/10_viral_weekend.md)
- [任务 11：`longwuli_home` — 龙坞里的晚饭｜一百位新村民](tasks/11_longwuli_home.md)
- [任务 12：`dual_directors_charter` — 双总监与萤火虫校车｜未来乡村定型](tasks/12_dual_directors_charter.md)
- [任务 13：`five_villages_river` — 五村同饮一江水｜善水基金 2.0](tasks/13_five_villages_river.md)
