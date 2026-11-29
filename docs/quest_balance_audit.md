# 《上游 Upstream》主线 01–13 关数值审计报告与调优方案

> **阶段说明**：本报告第一阶段只读审计与调优方案基于 `fb6a77d` 入库；**第二阶段代码调优、全景村图回流联动、预设与单关测试刷新以及 `game/tests/balance_matrix_test.gd` 全路线回归已全部落地实施并通过验证**（保留下文审计基线与演进对照以供溯源）。

---

## 一、代码实际数值账本（00–13 关）

以下数据逐行核对自全部 14 个任务的 `task.json` 与 `rules.gd`，以及核心模拟层 [map_settlement.gd](../game/src/sim/map_settlement.gd) 和 [chapter_map.gd](../game/src/sim/chapter_map.gd)。

全局初始状态（`ChapterMap.initial_state()`）：`clarity = 20`（Ⅳ类）、`warmth = -1`（未访）、`tokens = 0`、`vetoes = 0`、`spring = false`、`nextRebate = 0`。

| 序号 | 任务 ID | `order` / `sites` | 实际 `requires`（全部受控动作） | `rules.gd` 实际分支与数值变动 | `cue` 事件 | `warmth < 0` 保护 |
| :---: | :--- | :--- | :--- | :--- | :--- | :---: |
| 00 | `old_walk` | `0` / 7 地标 | 无 | 纯踏勘，无规则与数值变动 | 无 | — |
| 01 | `chen_accounts` | `1` / `["market"]` | 无 | `compensation` + `work_note` 齐备：`warmth = 35`（`set_progress`） | **无** | 无需（首次设值） |
| 02 | `reservoir_sample` | **缺失（落为 100）** / `["lake"]` | 无 | `sample`（记 `spot = "LW-N1"`）→ `file_record`；五项指标均 `+0` | **无** | — |
| 03 | `fund_charter` | **缺失（落为 100）** / 省略（微地标） | `seal: [01]` | `refuse`（计次 `+1`）；`pledge`（记 `empathy` 0–3, `stance`）；`seal`：`vetoes = 2`、`open_spring()`；若 `empathy >= 2` 则 `warmth +6`，否则 `+0` | **无** | 有（`apply` 判 `>= 0`） |
| 04 | `shanshui_ledger` | `4` / `["hall"]` | `place_evidence`, `seal_ledger`: `[01, 02, 03]` | `seal_ledger`：`tokens +33` | `shanshui_funded` `{"tokens": 33}` | — |
| 05 | `spring_thunder` | `5` / `["lake"]` | 全部 4 动作：`[04]` | ① `patrol_xiaolin`：`advance` → `tokens -2, warmth +5`；`report` → `tokens +0, warmth -4`<br>② `settle_chen_loan`：`charter_fleet` → `tokens -2, warmth +2`；`buyout_force` → `tokens -2, warmth -2`<br>③ `hire_liping`：`tokens -2, warmth +1`<br>④ `retest_water`：`clarity +32` | `pesticide_banned` `{"households": 43}` | 有（`available` 拦 `< 0`） |
| 06 | `east_hall_beam` | `6` / `["library"]` (`restored_site`) | 全部 3 动作：`[05]` | `negotiate_craft`：`respect_craft` → `warmth +8`；`contract_push` → `warmth +2`<br>`raise_beam (seal)`：`tokens -4, warmth +4` | `library_beam_raised` | 有（`available` 拦 `< 0`） |
| 07 | `nature_school_bell` | `7` / `["nature"]` (`restored_site`) | 全部 3 动作：`[05]` | `plan_school (rammed_earth_campus)`：`tokens -4, nextRebate +3`（`hotel_style` 仅标记退回）<br>`build_wetland (flow)`：`clarity +16`<br>`ring_bell (ring)`：`warmth +4` | `nature_school_opened` | 有（`available` 拦 `< 0`） |
| 08 | `craft_and_stay` | `8` / `["market"]` (`restored_site`) | 全部 3 动作：`[06]` | `co_create_basket (split)`：`maker ∈ [6,8], workshop ∈ [1,3], forest ∈ [1,3], sum=10`，**无论怎么分均固定** `warmth +5, tokens +4`<br>`upgrade_homestay (plaque)`：`warmth +3, tokens +4`（`concrete_lot` 仅标记退回）<br>`open_market (light)`：`warmth +2` | `craft_market_opened` | 有（`available` 拦 `< 0`） |
| 09 | `good_neighbor_pact` | `9` / `["visitor"]` (`restored_site`) | 全部 3 动作：`[07, 08]` | `hang_plaque (door)`：`tokens +10, nextRebate +5, clarity +10, warmth +8`（`objection_mask` 无数值影响） | `neighbor_pact_hung` `{"merchants": 60}` | 有（`available` 拦 `< 0`） |
| 10 | `viral_weekend` | `10` / `["lake"]` | 全部 3 动作：`[09]` | `guide_ajie`：`appointment_guide` → `warmth +5`；`ban_filming` → `warmth -4`<br>`veto_camp`：<br>• `cast_veto`（需 `vetoes > 0` 且未妥协）：`vetoes -1, clarity +10`<br>• `compromise`：仅标记 `compromise_accepted = true`（无数值变动）<br>• `compromise_rectify`：`tokens -12, clarity +4`（不扣 `vetoes`） | 仅 `cast_veto` 发 `ecological_veto_stamped` `{"vetoes_left": int}` | 有（`available` 拦 `< 0`） |
| 11 | `longwuli_home` | `11` / `["school"]` (`restored_site`) | 全部 3 动作：`[09]` | `share_dinner (sign)`：`warmth +6`<br>`hire_manager (hire)`：`warmth +4, tokens +12` | `new_villagers_settled` | 有（`available` 拦 `< 0`） |
| 12 | `dual_directors_charter` | `12` / `["school", "library", "nature"]` | 全部 3 动作：`[10, 11]` | `expand_phase_two (fund)`：`tokens -5`<br>`watch_fireflies (observe)`：`clarity +8, warmth +2` | `fireflies_returned` | **缺失（漏洞）** |
| 13 | `five_villages_river` | `13` / `["hall"]` | 全部 2 动作：`[12]` | `seal_shanshui_v2`：不改五项读数；写入终局档位：<br>• `clarity >= 86 && warmth >= 85` → `true_upstream`<br>• `clarity >= 86 && warmth < 85` → `clear_guardian`<br>• `clarity < 86` → `lesson_in_waves` | `five_villages_signed` `{"ending": String}` | 无需（不改 `warmth`） |

---

## 二、与 `docs/quest_dependency_map.md` 及配套文档的逐项差异

| 编号 | 差异类型 | 文档描述 | 代码现状 | 影响与建议 |
| :---: | :--- | :--- | :--- | :--- |
| D1 | **终局三档可达性严重矛盾** | [docs/tasks/13_five_villages_river.md](tasks/13_five_villages_river.md) 与 [five_villages_river/task.json](../game/tasks/five_villages_river/task.json) `ready_lesson` fixture 设定妥协线以 `clarity=80, vetoes=0, nextRebate=5` 进入反思结局 `lesson_in_waves`。 | 实际 13 关最低 `clarity` 为 **`90`**（`20+32+16+10+4+8`），永远 `>= 86`；`vetoes` 永不为 `0`（仅 `1` 或 `2`）；`nextRebate` 恒为 `8`。**`lesson_in_waves` 在全部 384 条真实路线中 0% 可达**。 | **P0 必改**：调整妥协分支的水质与回流结算，使 `lesson_in_waves` 真实可达并校准 T13 fixtures。 |
| D2 | **T13 `ready_guardian` fixture 数值失真** | `ready_guardian` 标注 `report + buyout_force + ban_filming + cast_veto`，但写着 `clarity: 88, tokens: 36, warmth: 78`。 | 按现行规则运行该组合，实际结果为 `clarity: 96, tokens: 46, warmth: 78`（`report` 省了 2 筹码，且 T12 固定加了 `+8` 水质）。 | 第二阶段按新平衡统一刷新 T13 fixtures。 |
| D3 | **T02 / T03 缺失 `order` 字段** | [quest_dependency_map.md](quest_dependency_map.md#L120) 与 [cue-and-map-registry.md](cue-and-map-registry.md#L29-L30) 要求 01–13 的 `order` 为 `1`～`13`。 | [reservoir_sample/task.json](../game/tasks/reservoir_sample/task.json) 与 [fund_charter/task.json](../game/tasks/fund_charter/task.json) 均未写 `order`，导致 `TaskLink` 回落到 `100.0`，在图钉与地点任务排序中排到 13 关之后。 | **P1 建议补齐**：分别补写 `"order": 2` 与 `"order": 3`（纯清单元信息，零存档影响）。 |
| D4 | **文档总表 `requires` 漏列动作** | [quest_dependency_map.md](quest_dependency_map.md#L96-L105) 对 T04–T12 仅列出了部分动作的 `requires`。 | 实际 `task.json` 对 T04–T12 的**全部**动作均加了 `requires`，比文档总表更严谨。 | 同步更新文档总表以代码为准。 |
| D5 | **文档状态栏与示例坐标/数值滞后** | ① `quest_dependency_map.md` 总表仍将 T04 标为「待开发」、T05–T13 标为「新规划」；② 第 4.2 节示例写 T04 `point: [1585, 1620]`（实际与注册表为 `[1540, 1490]`）；③ [game/tasks/AGENTS.md](../game/tasks/AGENTS.md#L131-L132) 中 T04 示例代码写了 `warmth +4`（实际代码与文档总表均为 `+0`）；④ [05_spring_thunder.md](tasks/05_spring_thunder.md#L67-L71) 的字段名 `xiaolin_mode`/`chen_mode`/`retested` 与实际代码 `xiaolin_choice`/`chen_choice`/`chen_settled` 不同。 | 全部 13 关已实装，且实际 `rules.gd` 与 `cue-and-map-registry.md` 保持一致。 | 同步回填 `quest_dependency_map.md`（不改动已发布的 `INITIAL_RECORD` 字段名）。 |
| D6 | **T01–T03 未发标准 `cue` & 无 `keepsake`** | [cue-and-map-registry.md](cue-and-map-registry.md#L52-L54) 定义了 `chen_accounts_settled`、`sample_filed`、`charter_sealed`；`quest_dependency_map.md` 第 4.3 节列出了 T01–T03 信物。 | T01–T03 `rules.gd` 均未发 `cue`，`task.json` 也未配 `keepsake`；另 `village_hub.gd` 的 `_react()` 未消费 T05 `pesticide_banned` 与 T06 `library_beam_raised`。 | 本次以数值规则为主，是否顺带补 `cue` 属可选项。 |

---

## 三、六大数值风险与体验问题深度排查

对现行 13 关规则穷举 **384 条完整路径**（64 种分支组合 × 6 种 Act2/Act3 并行顺序），核心数据如下：

- **现行结局分布**：`true_upstream` **180/384 (46.9%)**、`clear_guardian` **204/384 (53.1%)**、`lesson_in_waves` **0/384 (0.0%)**。
- **终态数值区间**：`clarity ∈ [90, 96]`、`warmth ∈ [66, 100]`、`tokens ∈ [32, 46]`、`vetoes ∈ [1, 2]`、`nextRebate ∈ [8, 8]`。
- **全流程资金最低谷**：主线正常游玩最低为 **`19`**（T07 结束后）；即便混玩旧版 `chapter_map` 将全部 6 级春季节点升满（额外消耗 `12`），最低余额仍为 **`7`**。

### (a) 理想共情/托底路线演进曲线（现状）

| 节点 | `clarity` | `warmth` | `tokens` | `vetoes` | `nextRebate` | 备注 |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `00` 初始 | 20 (Ⅳ类) | -1 | 0 | 0 | 0 | — |
| `01` 老陈账桌 | 20 | **35** | 0 | 0 | 0 | 首次建立烟火 |
| `02` 库岸取样 | 20 | 35 | 0 | 0 | 0 | 延迟法则，不改水质 |
| `03` 竹坡第一印 | 20 | **41** (+6) | 0 | **2** | 0 | `spring = true` |
| `04` 善水公账 | 20 | 41 | **33** (+33) | 2 | 0 | 33 万信托到账 |
| `05` 春雷夜巡 | **52** (+32, Ⅲ类) | **49** (+8) | **27** (-6) | 2 | 0 | 三户托底 + 复测 |
| `06` 破礼堂大梁 | 52 | **61** (+12) | **23** (-4) | 2 | 0 | 老蒋掌墨 + 修缮 |
| `07` 自然学校铃 | **68** (+16, Ⅱ类) | **65** (+4) | **19** (-4) | 2 | **3** (+3) | 资金低谷 `19`；开启回流 |
| `08` 紫铜丝竹篮 | 68 | **75** (+10) | **27** (+8) | 2 | 3 | 工坊 + 茶宿 + 市集 |
| `09` 自然好邻居 | **78** (+10) | **83** (+8) | **37** (+10) | 2 | **8** (+5) | 60 户签约 |
| `10` 爆红周末 | **88** (+10, Ⅰ类!) | **88** (+5) | 37 | **1** (-1) | 8 | 拍印护水，首破 86 |
| `11` 龙坞里晚饭 | 88 | **98** (+10) | **49** (+12) | 1 | 8 | 新老共居 + 聘经理 |
| `12` 双总监校车 | **96** (+8) | **100** (+2) | **44** (-5) | 1 | 8 | 刚好触顶 100 |
| `13` 五村同饮 | 96 | 100 | 44 | 1 | 8 | `true_upstream` |

### (b) 保守 / 整改 / 强硬路线排查

1. **全强硬 + T10 妥协路线（现状）**：T03 谨慎（`+0`）→ T05 通报小林（`T+0, W-4`）+ 强买陈家（`T-2, W-2`）→ T06 拿租约压老蒋（`W+2`）→ T10 禁拍阿杰（`W-4`）+ 放行营地后整改（`T-12, C+4, V 不变`）→ 终态 **`C=90, W=66, T=34, V=2, R=8`** → 依然进入 **`clear_guardian`**（而非反思结局 `lesson_in_waves`）！
2. **“妥协营地仍拿真结局”的叙事崩坏**：若前九关全理想，仅在 T10 向瀑布咖啡馆妥协酿成暴雨油污（`compromise_rectify`），终态 **`C=90, W=100, T=32, V=2, R=8`**，居然拿到完美真结局 **`true_upstream`《青山自己养活了自己》**！
3. **T08 竹篮分账是“空心交互”**：[craft_and_stay/rules.gd](../game/tasks/craft_and_stay/rules.gd#L71-L87) 允许玩家调节 6 种合法分账比例（`maker 6–8 / workshop 1–3 / forest 1–3`），但无论怎么调，一律固定给 `warmth +5, tokens +4, nextRebate +0`，毫无策略回报差异。
4. **T05 通报小林省 2 筹码**：`report` 不扣 `tokens` 而 `advance` 扣 2 筹码，结果强硬路线的最终资金（`46`）比共情路线（`44`）多 2 枚；这一点与 [05_spring_thunder.md](tasks/05_spring_thunder.md#L41) 设定的“省钱但寒心”道德困境一致，**建议保留**。

### (c) 并行分支互换顺序排查

- **Act 1（01/02/03 互换）**：`03` 的 `seal` 被 `requires` 锁在 `01` 之后，故终态完全一致。
- **Act 2（`06→07→08` / `07→06→08` / `06→08→07`）**：仅过程资金低谷略有差异（`19` vs `23`），进入 T09 前五项指标 100% 一致。小瑕疵：若先做 `07` 再做 `08`，[craft_and_stay.gd](../game/tasks/craft_and_stay/craft_and_stay.gd#L85) 的 `FieldMeterStrip` 未显示已开启的 `nextRebate`。
- **Act 3（`10→11` vs `11→10`）**：现行 384 条路径中 `order_diffs == 0`（零顺序差）；且 `10→11` 在 T11 冷萃茶处会触发 `water_tier == 3` 的彩蛋文案「龙坞Ⅰ类泉水」。**设计红线**：后续调优中任何改动都必须继续保证 `warmth` 在 T11 前不提前撞 100 上限，且 `nextRebate` 兑现只发生在门控汇合点（T09、T12），确保互换顺序绝不产生套利或终态漂移。

### (d) `tokens` 负值卡死与 `warmth == -1` 增量作废漏洞

1. **`tokens` 负值与卡死**：
   - 正常全流程最低余额 **`19`**，极端全升满旧图集节点（`-12`）后最低余额仍为 **`7`**，**绝无正常流程卡死风险**。
   - **代码防御细节**：[east_hall_beam/rules.gd](../game/tasks/east_hall_beam/rules.gd#L64-L68) 在 `apply()` 的 `seal` 分支未显式再写 `if int(tx.state["tokens"]) >= COST:`（仅靠 `available()` 与 `map_settlement.gd` 兜底），建议补齐与 T07/T10/T12 对齐的防御写法。
2. **`warmth == -1` 边界漏洞（实锤 1 处）**：
   - T03、T05–T11 全部检查了 `warmth >= 0`（或 `< 0` 拦截），**唯独 [dual_directors_charter/rules.gd](../game/tasks/dual_directors_charter/rules.gd#L17-L58) 完全缺少 `warmth` 保护**！
   - 若精简 fixture 或异常旧档仅置前置任务 `done = true` 而保留默认 `warmth = -1`，玩家在石扶梯静候 5 秒观萤后调用 `tx.add_progress("warmth", 2)` 会触发 `map_settlement.gd:53` 的 `valid = false`，**整笔结算静默作废并卡死在 T12 无法通关**！

### (e) `nextRebate`（季度回流 / “钱往上流”）机制闭环排查

当前代码里，`nextRebate` **完全没有形成“钱往上流”的玩法闭环，只是一个只加不兑现的静态装饰数**：

1. **零兑现**：全流程仅 T07 (`+3`)、T09 (`+5`) 写入 `nextRebate`，从 2019 年到 2025 年横跨六年，**从未有任何一笔结算把 `nextRebate` 真正兑现进 `tokens`**。T07 文案承诺“今后每季研学所得回流三枚”，T11 文案提到“每季给村集体和善水基金的保底分红”，实际全靠写死的常数（`+10`、`+12`），与 `nextRebate` 零联动。
2. **零路线差异**：全部 384 条路径终盘 `nextRebate` 恒等于 **`8`**（与玩家在 T08 的护林分账、T10 的生态守约/油污危机完全无关）。
3. **村图主画面隐身**：
   - [field_map_footer.gd](../game/src/ui/field_map_footer.gd#L88-L100) 顶部栏仅显示 资金/烟火/水质，`nextRebate` 藏在点击「资金」后的二级手记页底行（[field_records.gd](../game/src/ui/field_records.gd#L87)）。
   - [village_hub.gd](../game/src/ui/village_hub.gd#L247-L272) 的 `_react()` 对 `["progress", "nextRebate"]` 完全无响应；[field_panorama.gd](../game/src/ui/field_panorama.gd#L223-L228) 对 `fund_return` 甚至写死了 `"+10 枚"` 文案。
4. **连带地图视觉发现**：[field_illustration.gd](../game/src/ui/field_illustration.gd#L95-L98) 直接用当前 `tokens` 余额做 `smoothstep(0, 33)` / `smoothstep(33, 43)` / `smoothstep(43, 100)` 驱动民居修缮与阶段标题（`村巷新貌` 需 `tokens >= 43`），导致花钱护水（`33 → 19`）时民居视觉反退，且 T10 整改线终盘余额 `32 < 43` 永远达不到 `村巷新貌`。若通过 `nextRebate` 真实回流让理想线终盘筹码升至 **`52`**（妥协线 **`37`**），正好在不动 `field_illustration.gd` 的前提下让理想线清晰跨过 `43` 进入「村巷新貌」、妥协线留在「库水回清」。

### (f) 三档终局区分度、86/85 门槛与 `warmth` 上限 100 审计

1. **`lesson_in_waves`（`clarity < 86`）完全不可达**：因为 T10 `compromise` 暴雨油污不扣水质、`compromise_rectify` 给 `+4`（`78 → 82`），随后 T12 又固定给 `+8`（`82 → 90 >= 86`），导致 T12 预留的非Ⅰ类手记文案 `copy.note` 与 T13 反思结局 `lesson_in_waves` 同时成为死分支。
2. **`vetoes == 0` 永不触发**：T03 给 `2` 枚否决印，全流程仅 T10 `cast_veto` 消耗 `1` 枚（留 `1` 枚恰可象征 T12 环境顾问“永久保有生态否决权”的制度传承）；但 `viral_weekend` 的 `no_veto` 分支仅在特殊 fixture 下可达。
3. **`warmth` 上限零余量 + 85 门槛容错过宽**：
   - 理想路线刚好落到 `100`（零余量，一旦 T08 给手艺人最高分成加 1 分就会溢出截断）。
   - 全流程 5 个情感/强硬抉择点总分差为 `34` 分（`66..100`），距离 `85` 门槛有高达 **15 分宽容带**——哪怕玩家同时在 T05 通报小林（`-9`）**并且**在 T06 拿租约压老蒋（`-6`），依然以 **`85` 分压线进真结局 `true_upstream`**。

---

## 四、《数值关系整理与调优方案》

本方案遵循**“最小改动面、严守任务/核心/地图隔离、保留全部核心史实数字与 `86 / 85` 终局门槛、100% 兼容旧存档”**四项原则。

### 4.1 建议保留的数值公式（不动）

以下 8 个任务的 `rules.gd` 数值结构合理、与史实及文案严丝合缝，**建议原样保留**：

- **`01_chen_accounts`**：`warmth = 35`（首次建立烟火基准）。
- **`02_reservoir_sample`**：`+0`（坚守“延迟之河”法则，仅立点位 `LW-N1`）；*仅补 `task.json` 的 `"order": 2`*。
- **`03_fund_charter`**：`vetoes = 2`、`open_spring()`、共情 `warmth +6`（谨慎 `+0`）、`tokens` 零变动；*仅补 `task.json` 的 `"order": 3`*。
- **`04_shanshui_ledger`**：`tokens +33`（33 万元慈善信托首期款一次性入账）。
- **`05_spring_thunder`**：托底 `-2/-2/-2`、烟火 `+5/+2/+1` vs 强硬通报 `T+0, W-4` / 强买 `T-2, W-2`、复测 `clarity +32`（`20 → 52` 进 Ⅲ 类）。保留 `report` 省 2 筹码但重挫烟火的道德权衡。
- **`06_east_hall_beam`**：`respect_craft +8` / `contract_push +2`、封顶 `tokens -4, warmth +4`；*仅在 `apply()` 补一行显式 `tokens >= COST` 防御检查*。
- **`07_nature_school_bell`**：`tokens -4, nextRebate +3`、小微湿地 `clarity +16`（`52 → 68` 进 Ⅱ 类）、铜铃 `warmth +4`。
- **`13_five_villages_river`**：保留 `CLASS_I_WATER = 86` 与 `THRIVING_WARMTH = 85` 双门槛不变，不改动终局判定公式，彻底对齐 [docs/tasks/13_five_villages_river.md](tasks/13_five_villages_river.md)。

### 4.2 需要微调的 `rules.gd` 清单（仅改 5 个任务规则，不动核心 sim 层）

| 任务 `rules.gd` | 具体改动 | 解决的问题 | 对齐文案 / 史实 |
| :--- | :--- | :--- | :--- |
| **T08** [craft_and_stay/rules.gd](../game/tasks/craft_and_stay/rules.gd) | 激活竹篮 10 份分账的帕累托三方博弈：<br>• `maker` (`6 / 7 / 8`) → `warmth` **`+3 / +5 / +6`**<br>• `workshop` (`1 / 2 / 3`) → 当季 `tokens` **`+3 / +4 / +5`**<br>• `forest` (`1 / 2 / 3`) → 长效 `nextRebate` **`+0 / +1 / +2`** | 消除空心分账，让三栏比例各自对应真实收益；且默认推荐 `7/2/1` 维持 `W+5, T+4, R+0` 与现行完全一致。 | `content.json` 未写死具体筹码/烟火数，完全吻合；可选在 `craft_and_stay.gd` 的 `FieldMeterStrip` 补上 `每季回流 %d`。 |
| **T09** [good_neighbor_pact/rules.gd](../game/tasks/good_neighbor_pact/rules.gd) | 门控三（2022 秋）`hang_plaque (door)`：<br>• `tokens` 改为 **`+(7 + nextRebate)`**（首次把 T07+T08 建立的季度回流真实兑现入善水池；标配 `7 + 3 = +10`，若 T08 提高护林份额则 `+11 / +12`）<br>• `nextRebate +5`（`3 → 8`，最高 `10`）、`clarity +10` 不变<br>• `warmth` 由 `+8` 微调为 **`+6`** | ① 在门控汇合点完成第一次“钱往上流”真实兑现且 100% 顺序无关；<br>② 释放烟火预算，消除 `100` 上限挤压并收紧 `85` 真结局区分度。 | 默认路线入池仍为 `+10`（吻合 `60 户 / 5%-10%` 设定）；`cue("neighbor_pact_hung", {"merchants": 60, "tokens": payout})` 可携带真实入账数供村图扩展。 |
| **T10** [viral_weekend/rules.gd](../game/tasks/viral_weekend/rules.gd) | 妥协与暴雨分支（`cast_veto` 不变）：<br>• `compromise`（暴雨油污冲进溪口）：新增 **`clarity -6`**（`78 → 72`）、**`nextRebate -mini(3, nextRebate)`**（`8 → 5`，口碑与研学受损），并记新增字段 `"storm_applied": true`<br>• `compromise_rectify`：保持 `tokens -12`、`clarity +4`（`72 → 76`，离 86 差 10 点）；若遇旧档 `compromise_accepted && !storm_applied` 则自动补扣净差 `clarity -2` 与 `nextRebate -mini(3, nextRebate)` | ① 让暴雨油污在读数上即时爆发；<br>② 经 T12 `+8` 后水质停在 **`84 < 86`**（Ⅱ类），**彻底打通反思结局 `lesson_in_waves` 与 T12 非Ⅰ类手记**；<br>③ 让 `nextRebate` 降至 `5`，与 T13 `ready_lesson` 原案严丝合缝。 | `viral_weekend/content.json` 原文案“拨 12 筹码”“只回升 4 点，到 %d／%s”“离 86 的Ⅰ类线还有 %d 点”**全部天然成立**；仅在 `storm` 补一句提示水质跌落与回流受损。 |
| **T11** [longwuli_home/rules.gd](../game/tasks/longwuli_home/rules.gd) | 略微收紧烟火预算以对齐双 `96` 巅峰与零溢出：<br>• `share_dinner (sign)`：`warmth` `+6 → +5`<br>• `hire_manager (hire)`：`warmth` `+4 → +3`，`tokens +12` 不变 | 使标准理想路线终盘烟火为 **`96`**（`maker=8` 为 `97 <= 100`，零 clamp 溢出），保持 T10/T11 互换顺序 100% 路径无关。 | `content.json` 全部通过 `%d` 动态读取，零硬编码冲突。 |
| **T12** [dual_directors_charter/rules.gd](../game/tasks/dual_directors_charter/rules.gd) | ① **修复 `warmth == -1` 漏洞**：在 `watch_fireflies (observe)` 写 `if int(tx.state["warmth"]) >= 0: tx.add_progress("warmth", 2)`<br>② **门控四第二次回流兑现**：`expand_phase_two (fund)` 仍扣 `tokens -5`；`watch_fireflies (observe)` 完结 2025 年度账期时，若 `nextRebate > 0` 则 **`tx.add_progress("tokens", int(tx.state["nextRebate"]))`**（理想线 `44 + 8 = 52`，妥协线 `32 + 5 = 37`）<br>③ `clarity +8` 保持不变 | ① 根除 `warmth == -1` 结算作废隐患；<br>② 在门控汇合点完成“生态回流覆盖二期 800 亩管护成本并净盈余”的机制高潮，且 100% 顺序无关；<br>③ 理想线筹码 `52 > 43` 自动在村图进入「村巷新貌」，妥协线 `37 < 43` 留在「库水回清」。 | 800 亩、5 筹码启动金文案完全不变；手记 `note` / `note_first` 均按实际 `clarity` 准确显示 `96 (Ⅰ类)` 或 `84 (Ⅱ类)`。 |

### 4.3 调优后全路线矩阵仿真验证（2,304 条路线全覆盖）

通过脚本对调优后模型穷举全部 **2,304 条路线**（`T03 × T05小林 × T05陈家 × T06 × T08(6种分账) × T10阿杰 × T10营地 × 6种并行顺序`），结果如下：

- **三档结局分布**（沿用原 `86 / 85` 门槛）：
  - `true_upstream`（真结局《青山自己养活了自己》）：**258 / 2,304 (11.2%)**
  - `clear_guardian`（良结局《碧水长守，炊烟渐暖》）：**894 / 2,304 (38.8%)**
  - `lesson_in_waves`（反思结局《警钟与重来》）：**1,152 / 2,304 (50.0%)**
- **终态数值范围**：`clarity ∈ [84, 96]`、`warmth ∈ [60, 97]`、`tokens ∈ [36, 57]`、`vetoes ∈ [1, 2]`、`nextRebate ∈ [5, 10]`。
- **安全性与不变式**：
  - 资金最低谷：`19`（正常）/ `7`（叠加旧图集全 6 级节点 `-12`），**0 次负值/卡死**；
  - 上限溢出：**`warmth` 溢出 `0` 次、`clarity` 溢出 `0` 次**；
  - 并行互换一致性（`06/07/08` 及 `10/11` 互换）：**`0` 处顺序偏差（100% 路径无关）**。

#### 典型路线终盘对照表（T08 默认 `7/2/1`，除非注明）

| 玩家路线 | `clarity` | `warmth` | `tokens` | `vetoes` | `nextRebate` | 终局档位 |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| 1. 全理想共情 + 拍印护水（`7/2/1`） | **96** (Ⅰ类) | **96** | **52** | 1 | 8 | **`true_upstream`** |
| 2. 全理想 + 惠农分账（`8/1/1`） | 96 | **97** | 51 | 1 | 8 | **`true_upstream`** |
| 3. 全理想 + 极高护林回流（`6/1/3`） | 96 | 94 | **55** | 1 | **10** | **`true_upstream`** |
| 4. 单次失误（如 T05 通报小林 `-9` 或 T10 禁拍 `-9`） | 96 | **87** | 54 / 52 | 1 | 8 | **`true_upstream`**（宽容单次失误） |
| 5. 两次轻度失误（T03 谨慎 `-6` + T05 强买 `-4`） | 96 | **86** | 52 | 1 | 8 | **`true_upstream`**（压线） |
| 6. 两次中重度失误（T03 谨慎 + T06 压老蒋 `-12`） | 96 | **84** | 52 | 1 | 8 | **`clear_guardian`** |
| 7. 两次重度失误（T05 双强硬 `-13` 或 T05+T06 `-15`） | 96 | **83 / 81** | 54 | 1 | 8 | **`clear_guardian`** |
| 8. T10 放行营地妥协整改 + 全程理想共情 | **84** (Ⅱ类) | 96 | **37** | 2 | **5** | **`lesson_in_waves`** |
| 9. 全强硬 + T10 妥协整改（最坏路线） | **84** (Ⅱ类) | **60** | **40** | 2 | **5** | **`lesson_in_waves`** |

---

### 4.4 可选的地图侧联动增强（第二阶段待决策）

若希望“钱往上流”在**全景村图**上也获得直观视觉兑现（属于**地图侧**文件，严格遵守 `TaskLink` 隔离，不动核心 sim 层接口）：

1. [field_panorama.gd](../game/src/ui/field_panorama.gd#L223-L228) & [village_hub.gd](../game/src/ui/village_hub.gd#L261-L262)：将 `fund_return` 的角标从硬编码 `"+10 枚"` 改为读取 `cue` 负载的 `tokens`（兼容无负载旧事件回落 `"+10 枚"`），并可在 `village_hub.gd` `_react()` 为 `["progress", "nextRebate"]` 增加轻量读数提示，或在 `field_map_footer.gd` 的「资金」悬浮详情/副读数中附带 `每季回流 +%d`。
2. （纯任务侧，不动地图）在 [craft_and_stay.gd](../game/tasks/craft_and_stay/craft_and_stay.gd#L85) 中，当 `entry.progress.nextRebate > 0` 时在 `FieldMeterStrip` 同步显示 `每季回流 %d`，与 T07、T09–T13 统一。

---

### 4.5 新增「全路线自动化数值矩阵验证脚本」方案

**强烈建议新增** **`game/tests/balance_matrix_test.gd`**（纯无头测试脚本，可通过 `Godot --headless --path game --script res://tests/balance_matrix_test.gd` 在 2 秒内跑完），核心覆盖：

1. **全分支 × 全拓扑序矩阵**：通过 `ChapterMap.settle` / `ChapterMap.available` 实跑全部核心组合与 `Act 1` / `Act 2 (3种)` / `Act 3 (2种)` 并行互换顺序；
2. **数值边界与抗卡死断言**：验证正常路径与“叠加旧版春季节点全升满 `-12`”极端路径均零负值、零 `clamp` 溢出、零顺序差；
3. **`warmth == -1` 专项防呆探针**：逐关验证未建烟火状态不会静默作废结算；
4. **三档结局可达性断言**：验证 `true_upstream`、`clear_guardian`、`lesson_in_waves` 三档结局均可从 `initial_state()` 真实走通；
5. **旧存档兼容还原断言**：加载历史版本 JSON（缺新增字段 `storm_applied`、缺 `nextRebate`、停在 T10 `compromise_accepted` 中途态、已封卷 T13 终局态），验证 `ChapterMap.restore` 与续玩零报错、零坏档。

---

### 4.6 旧存档兼容性保障措施

- **零字段改名、零字段删除、零动作名修改**：全部 13 个任务的 `id`、`op` 动作名、`publishes_history` / `reads_history` 键名及已有 `INITIAL_RECORD` 字段与类型保持 **100% 不变**。
- **唯一新增字段带安全默认值**：仅在 `viral_weekend/rules.gd` 新增 `"storm_applied": false`（遵循 `game/tasks/AGENTS.md` 第 30 条：“新增字段给出初值即可”），`ChapterMap.restore()` 读取旧档时自动回填为 `false`，并在 `compromise_rectify` 对旧中途档做净差值兜底。
- **已完成终局旧档原样保留**：`five_villages_river` 已把封卷时的 `ending_*` 指标快照写入自身记录，更新后重翻《青山十年回响志》完全保持原样。

---

## 五、进入第二阶段前待确认事项

1. **核心规则微调范围（4.2 节）**：是否批准修改 `08 / 09 / 10 / 11 / 12` 的 `rules.gd`、补齐 `02 / 03` 的 `order`、同步刷新 fixtures / 专测 / `docs/quest_dependency_map.md`？
2. **全景村图联动（4.4 节）**：是否一并微调地图侧的 `village_hub.gd` / `field_panorama.gd` / `field_map_footer.gd`，还是仅改任务侧 + 测试 + 文档？
3. **新增矩阵回归脚本（4.5 节）**：是否新增 `game/tests/balance_matrix_test.gd`？
