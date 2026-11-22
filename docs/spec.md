# 《上游》开发规格书

Nov 17, 2026 · @bo sim

> 2026-11-17 技术路线修订。团队已确认使用 **Godot**。基座采用 Godot 4.7.2 标准版、GDScript 和 Compatibility 渲染器，项目入口为 `game/project.godot`。技术目录、启动和协作方式见根目录 `README.md`。下方的结构类型记法用于表达数据契约，落地代码使用 GDScript。玩法规则、内容字段和任务编号继续作为开发依据。

## 当前可玩规则 · 四幕圆桌（2026-11-21）

**水质、善水池余额和常住人数是玩家随时看得见的三项结果。** 八户的「视野」H 是把三者连起来的数值。一户能等得越久，越愿意接受托管，也越可能守约。少用的肥要过一年才能在库水里看出来。水清会带来鱼、蛙和客人。接待挣的钱当季就能付给上游，欠款则会缩短农户的视野。客人超出村里的承载量，排水和退租会把这笔快钱的另一面留给以后。

### 一张号牌值多少

开局水库污染指数 C 为 60（Ⅳ类），善水池有 33 万元，常住 24 人。这些数字和定居规则均为游戏设定。常住人数等于 24 加已迁入的新住民，访客单列，签约以户计。一个回合或一次章末回访代表半年，「来客」取该季代表接待批次的人数，每个名额的收入折算为半年反哺。

| 玩家能影响的事 | 结算口径 |
| --- | --- |
| 谁愿意守约 | H 范围为 0.5—5 年。解决本户急需 +1，按时补偿 +0.25，领足护水工资 +0.5，欠补偿或工资 −1，同季欠两项只扣一次。已签约也可回访补办援助、安排岗位。H 达 3 年时常态偷施肥率降为零 |
| 谁会来 | 按季初水质，Ⅰ／Ⅱ／Ⅲ／Ⅳ／Ⅴ类分别有 24／16／8／0／0 人想来。可挂 4、12、24 个号，实际来客取需求和号牌数中的较小值。接待力为 8 + 护水员数 × 2 + 新住民数 + 已建湿地的 4 个位置 |
| 谁给上游付钱 | 每名实到客位回流 0.12 万，每名新住民每季回流 0.15 万。集市、民宿、夜学的额外分成按实到人数折算，满 12 位拿足。资金先到账，再付固定费用、设施养护、工资和合同补偿。一次性捐款单列 |
| 哪一瓶水会变差 | 竹林基准负荷为施肥面积 × 4。来客每人增加 0.25，超载的每人再加 3。旅游议案的负荷按实到客位折算，仅作用于来客排水。合计负荷限制在 0—100，进入长度为 2 的队列。每季 C 更新为 0.6 × 旧 C + 0.4 × 到达负荷 |
| 谁愿意留下 | 水质达Ⅱ类或更好、有客来、至少一户履约且工资补偿付清，一季可留下一名新住民。水质跌至Ⅳ类、来客超载或当季欠薪欠补，已有新住民会走一人。新住民在 0—12 人之间，每次迁入都增加一个接待位 |
| 把工程养下去 | 截水沟、湿地和共管闸要付养护费。当季养护费只付了一部分，下一季这些工程的减排量按实际支付比例折算。轮值、农业分成和游客排水按各自规则继续结算 |

**一手具体的取舍。** 村里有 12 个接待位、16 人想来时，开 12 个号正好接满。挂 24 个号会实到 16 人。多接的四人当季多交 0.48 万元，客满分成已经拿足。当季因此多排 13 点负荷。未碰负荷上下限且其他操作相同时，两季后单这一批水就会把 C 推高 5.2。这一季也失去了留住新住民的机会。

### 四次章末圆桌

第一幕保留六季走访、五张村委事件卡和小林的夜晚。2017 年水质公示后，三位代表才围桌议下一阶段的长约。后三幕各先调查一个现场，再开会。序章和换位插章承接角色体验。标题的「试玩旺季」用固定种子重放第一幕、第一场议事和三季回访，并选定第二幕「量旧梁、开手作集」，直接把独立试玩交到村口。

| 章末 | 在席的人与争议 | 可表决的三种约定 | 什么会让代表改口 |
| --- | --- | --- | --- |
| 水 · 2017 冬 | 康伯要喝水，陈家要还贷款，周嫂要一张能拿给买家的水样单 | 沿沟轮值／笋筐提留／合修截水沟 | 水质到Ⅲ类，周嫂才支持笋筐订单。修沟时，陈家还要看付完工料能否留足下季开支 |
| 人 · 2022 秋 | 阿芬看后厨排水，老蒋护旧梁，丽萍想在家门口卖竹篮 | 预约入村／开周末手作集／合建后院湿地 | 量过旧梁，老蒋支持集市。看过隔油池，阿芬支持湿地。会前只来得及查一处 |
| 远 · 2026 秋 | 周嫂想给萤留一段黑路，林岚要送孩子上学，阿杰考虑研学收入 | 留整段暗夜／先开共乘校车／小团夜学养接送 | 查过接送线，阿杰愿意开校车。标出暗夜绕行线，周嫂才愿意带团。全村平均视野达 2.5 年，阿杰愿意做长期夜学 |
| 下一个十年 · 2035 春 | 小林的女儿守饮水口，陈家等灌溉，周嫂得把钥匙交给下一班 | 先保饮水／按田轮灌／五村共管闸 | 走过末端田渠，守闸人才肯轮灌。共管闸要看五村水尺，也能凭此前积下的村民视野争取支持 |

每次提案都同时亮出三席的立场、启动款、持续收支和受影响的人家。至少两票赞成且善水池付得出启动款，才能落印。各章第一案都可零启动费通过。落印后连看三个半年，各季可重新放号。前两次回访采的是旧水，第三次才采到落印当季的负荷。合同、收入、养护负担、留村人和在途负荷跨章继承。年代之间用代表性时段取样，全局实际结算 18 次。

第一幕公示的是 2017 年的库岸。2036 年交班按以下顺序落款。末三季至少两季超载且水质Ⅲ类或更差，得「客满的周末」。其余Ⅳ类或更差，得「坝口的水桶」。水质达Ⅱ类且新增住民少于三人，得「水清，屋静」。水质达Ⅱ类、留下至少三人，且按现有号牌估出的经常收入覆盖下季应付，得「山里多了一把家门钥匙」。其余得「账本还有下一页」。最终账单记录水样、池底余额、欠补户数和常住人数。

### 溪口赶集

每场圆桌落印后，三个代表季都可以到溪口亲自开市。按季初水质决定有多少人上门。家人、学生、徒步客、篾匠等结伴而来，整队安排行程，能提前看到下一队的来意。可拖人到地点、点击实景或路牌，也可按 1／2／3 指路。客人会等到玩家作决定。也可以在开市前交给村里，继续按 4／12／24 个号牌结算。

| 去处 | 每位来客的后果 |
| --- | --- |
| 竹编棚 | 六把凳子，每季只用一次。入溪负荷在基础值上减 0.20，合意的客人额外留下 0.06 万 |
| 老街面摊 | 每人多回流 0.06 万，多排 0.65 负荷。想吃面的人再多留 0.06 万。村里一旦超载，仍按每多一人加 3 负荷 |
| 回程桥 | 整队改日再来，本季不占位、不产生收入和排水。凳子和接待位留给后面的人 |

开集时用村里接得住的人数估算基础摊钱，取其 85% 与本季应付金额中的较小值，向下取到 0.1 万，作为当集筹款约定。场上的入账条只算来客摊钱。钱凑够、位置接满或最后一队离开时可以敲锣。提前敲锣，等候的队伍一起过回程桥。收摊时将摊钱和新住民回流一起送入善水池，按原顺序付给上游。当天超载会惊走溪口的白鹭，库水仍由两季前的水样决定。两次后续结算之后，取水时可以追溯到这场集。途中离开会保存已经指路的队伍。交班时，最后一季若由玩家亲自开市，按实收的客位、摊钱和新一季的来客需求估算能续付多少补偿。

### 专员靠什么成长

手记直接从本局发生过的事算经验。第一次问清一户的近况 +1，首次解决本户急需 +2，每份章内现场记录 +1，每次通过章末议案 +2。亲自开市时，凑齐当集非零筹款约定且守住接待位，每章首次记 +1。重复点对话、换号牌、翻开手记都不增加经验。村民的 H 仍由他们各自承担的得失决定。

| 累计经验 | 能力 | 在游戏里的作用 |
| ---: | --- | --- |
| 0 | 初来驻村 | 每半年的三点脚力，八户里要挑三次敲门 |
| 3 | 熟路人 | 从下一季起可走访四次，当季脚力照旧 |
| 8 | 水情调查员 | 手记用在途负荷算出未来两个半年的 C 和等级，能看清今天的混水来自哪一季 |
| 14 | 圆桌召集人 | 联办方为每项有启动费的章末议案最多分担 1 万，直接抵工料。零启动费议案没有配款 |

模拟常量和十二项议案的定价在 `game/src/sim/config.gd`，代表、现场证据和纪要在 `game/data/chapters.json`。下文保留第一幕切片的任务编号，现行章末流程和数值采用此节。复验结果见 [平衡报告](../tools/balance_report.md)。

## 内容润色稿接入（2026-11-17）

用户提供的 Gemini 润色稿已原文归档为 [设计内容稿](design-content.md)。本次采用其中的章节名称、人物关系、信物、人物台词和剧情分镜。实现仍使用已确认的 Godot 与三人分工，六回合切片的可执行规则沿用本规格。

基座已接入 `game/data/households.json` 的八户草稿，通过八座房屋打开人物与信物预览。该预览使用 DIALOG 阶段承载内容，T06/T10 接入脚力、知识等级和正式对话时再按「游戏流程」控制可见信息。预览中的房屋位置用于调试内容，正式相邻关系由 T07 的场景契约落实。

| 润色稿中的变化 | 当前采用方式与待确认项 |
| --- | --- |
| 序章「一滴雨·甜笋与苦茶」、第一幕「水·四十三道门槛」、插章「小林之夜·提灯还是摸黑」 | 采用新名称、三段冲突、父子关系和信物线索。切片仍按下方时长预算制作 |
| 序章 3—4 分钟、插章 8 分钟，同时宣称切片 12—15 分钟 | 两项相加后留给六回合的时间不足。T12/T13 需要按切片预算剪辑，具体对白长度由内容负责人验收 |
| “13 张卡” | 第一幕仍为五张可玩卡，其余八张进入内容规划与预告，不进入第一幕随机牌池 |
| E06 A 视野 −1.5、B 视野归零、C 聘请小林妻子 | 当前规则分别为 −1、最低 0.5、按家庭单元雇护水员。T03/T13 联调前确认文案与机制的表述一致性 |
| 叙事中的 800 元学费、陈家 3 万元贷款 | 保留在草稿人物内容中。模拟金额仍统一放在 config，急需金额与援助覆盖范围待 T02/T05 对齐 |
| R4 必然爆发最严重蓝藻、第一回合即可提供护水员 | 结算根据队列和玩家行为生成，岗位仍由 R3 的 E04 解锁。剧情触发条件随实际模拟状态判断 |
| 八块面积与施肥负荷 | 2 + 2 + 4 + 1 + 1 + 1.5 + 2 + 1.5 = 15，竹林全部施肥的负荷为 60。接待排水另计 |
| 四幕历史与结局 | 当前四幕采用章末圆桌与三季回访。沙盒、潜行及完整版七种结局仍属扩展稿 |

人物与场景对白作为虚构内容使用。真实档案继续按来源资料核对，润色稿中的真实事件描述需核实后进入正式档案表。

## 怎么用这份文档

这是《上游 Upstream》黑客松版的**唯一开发依据**。它把设计文档里的玩法、落地方案里的技术路线合并成一份，并把所有“待定”的地方定了下来。和其他文档冲突时，以本文档为准。

**交给 Astra 的方式**：把本文档导出为 Markdown，放到项目的 `docs/spec.md`，在 AGENTS.md 里加一句“以 docs/spec.md 为准”；然后按最后一节「开发任务单」一张一张派任务。

### 这一版做什么

| 项 | 内容 |
| --- | --- |
| 游戏类型 | 生态模拟经营 + 叙事探索，单人 |
| 平台 | 桌面浏览器（Chrome、Edge、Safari 最新版），横屏；手机能打开但不保证体验 |
| 时长 | 旧版第一幕切片目标为 12—15 分钟。四幕版增加了可手动推进的回访，端到端体验时长待真人试玩 |
| 包含 | 序章、第一幕 6 回合、R3 换位插章、四场章末圆桌、三次会前调查、每次圆桌后的三季回访、2036 总账与四次决议回望 |
| 后续范围 | 第二三幕长篇剧情、生灵图鉴、完整手艺线、多人议事会和自由沙盒 |
| 加分项（时间够再做） | 现场扫码投票、英文版、分享卡 |
| 信息呈现 | 地图常显水质、资金与常住人数，详细推算收进手记。真实事实只出现在带出处的档案里 |

## 复用清单：不从零开发

原则：**玩法借用已经被成熟游戏验证过的机制，技术用成熟的开源组件和 CC0 素材**。自己写的只有三样：三条流的规则、青绿山水的着色、青山村的内容。

不建议直接修改一个现成游戏来做：它的画风和界面会把“屏幕即仪表盘”和青绿山水压掉，而这两样恰恰是作品的辨识度。在组件层面复用，收益最大。

### 玩法：每个机制都有成熟游戏做过

| 我们的机制 | 借鉴哪个游戏 | 借什么 |
| --- | --- | --- |
| 事件卡三选一 | Reigns | 一次只给一张卡、选完立刻看到后果的节奏，卡面极简 |
| E02 签约方式、E04 巡库方式这类长期规矩 | Frostpunk 的法典 | 一经选定就长期生效，卡面上写清“从此以后” |
| 十年账单 | Papers, Please 的每日家庭账单 | 一行一个人、一句话的得失，不显示分数 |
| 视野图标（几重山） | Stardew Valley 的好感心 | 用一排小图标表示关系状态，一眼看懂 |
| 敲门对话 | 80 Days、Heaven's Vault | 用 ink 写分支对话，编剧不碰代码 |
| 序章「一滴雨·甜笋与苦茶」 | Flower | 无常驻界面、无失败，以水路引导 |
| 屏幕即仪表盘 | Terra Nil、Dorfromantik | 修复得越好，画面越美；进度就是风景 |

### 技术：用现成组件

| 要解决的问题 | 用什么 | 省掉什么 |
| --- | --- | --- |
| 项目骨架 | Godot 标准版 + GDScript | 编辑器、运行环境与资源导入配置 |
| 3D 渲染与场景组织 | Godot | 渲染循环、场景树管理 |
| 加载 GLB、镜头、材质、天空、3D 标注 | Godot glTF 导入器、Camera3D、WorldEnvironment、Label3D | 模型导入与场景基础设施 |
| 后处理（色调、颗粒、暗角） | WorldEnvironment + ShaderMaterial | 基础渲染管线 |
| 游戏状态共享 | GameStore Autoload + signal | 全局状态入口与通知 |
| 对话与插章剧情 | 保留 ink 稿件与标签约定，T05 接入支持 Godot 的 Ink 运行时 | 剧情创作与游戏逻辑解耦 |
| 调试面板 | Godot Inspector、Debugger 和开发构建专用 Control | 基础调试工具 |
| 声音 | AudioStreamPlayer + AudioServer 总线 + Tween | 音频加载、混音、淡入淡出 |
| 树、石头、草、灌木 | Quaternius Stylized Nature MegaKit、Kenney Nature Kit（都是 CC0） | 大部分植被和地表建模 |
| 完整版的自由漫游（本版不做） | CharacterBody3D 和 Godot 物理 | 角色移动与碰撞基础设施 |

由此，Astra 在 Blender 里只需要做**民居、礼堂、水厂、毛竹**这些素材包里没有的东西，并把 CC0 素材统一重新着色成青绿调色板。所有第三方素材和库记入 CREDITS.md。

## 游戏流程

整局游戏是一个线性状态机，由 `GameController` 统一调度。每回合对应半年：R1 = 2015 上半年，R2 = 2015 下半年，依此类推，R6 = 2017 下半年。

```text
BOOT → TITLE → PROLOGUE
  → [回合循环 r = 1..6]
       ROUND_INTRO → LOOK → WALK ⇄ (DIALOG → OFFER) → COUNCIL → ARCHIVE → FLOW
       若 r == 3：FLOW → INTERLUDE → 下一回合
  → YEAR_END → ENDING（2017 库岸）
  → ROUND_TABLE（水）→ MINUTES（三季）
  → [人、远、下一个十年：FIELDWORK → ROUND_TABLE → MINUTES（三季）]
  → LEDGER（2036）→ UPSTREAM → TEASER（本局决议回望）→ TITLE
```

| 状态 | 屏幕上是什么 | 玩家能做什么 | 什么时候进下一步 |
| --- | --- | --- | --- |
| BOOT | 宣纸底色 + 加载进度（一笔墨线从左画到右） | 无 | 场景、数据、字体加载完 |
| TITLE | 俯瞰山谷，满屏雾，标题“上游” | 开始 / 跳过序章（玩过一次后才显示）/ 静音 | 点击开始 |
| PROLOGUE | 第三人称跟随一滴雨 | 方向键或拖动，控制雨滴左右偏移 | 茶盏倾覆、泼墨转场与字幕结束 |
| ROUND\_INTRO | 卷轴式标题“2015 · 春”，1.5 秒 | 点击可跳过 | 自动 |
| LOOK | 俯瞰镜头；上回合的颗粒还在溪里漂 | 旋转缩放镜头；悬停房子看户名；按住 D 看数字 | 点“出门”按钮，或直接点一座房子 |
| WALK | 同上，右上角显示 3 个脚印（脚力） | 点房子 → 镜头飞到门口，进 DIALOG | 脚力用完，或点“回村委” |
| DIALOG | 门口镜头 + 底部对话框 | 选对话项；点“谈条件”进 OFFER | 点“告辞”回 WALK |
| OFFER | 条件卡面板 | 选补偿档 + 附加条件，点“提出” | 对方给出接受 / 还价 / 拒绝后回 DIALOG |
| COUNCIL | 村委会议室，一张事件卡 | 三选一 | 选定后自动。本回合无卡则跳过 COUNCIL 和 ARCHIVE |
| ARCHIVE | 卡片翻面，显示真实档案和出处 | 点“继续” | 点击 |
| FLOW | 5 秒结算动画：颗粒往下、金光往上、雾升降、水色变化 | 无 | 动画结束 |
| INTERLUDE | 插章「小林之夜·提灯还是摸黑」 | 二选一 | 选完后淡出 |
| YEAR\_END | “2017 年末·水质公示”的告示栏画面 | 点击继续 | 点击 |
| ENDING | 结局镜头 + 结局名 | 无 | 6 秒后自动 |
| LEDGER | 十年账单，逐行出现 | 点击加速 | 全部出现后点击 |
| UPSTREAM | “你喝的水，从哪里来？” + 一张青山村真实数据卡 | 点击继续 | 点击 |
| TEASER | 按本局四次决议重访村中地点 | 可跳过 | 播完回 TITLE |

任何时候按 Esc 打开菜单：继续、重新开始、静音。每回合开始时自动存一次档，刷新页面可以接着玩。

## 玩法规则

玩家要让库水变清、补偿付得出，也让人愿意在村里过日子。脚力、善水池、村口号牌和圆桌上的一票都能改变这三项结果。

### 走访

- 每回合 3 点脚力，敲一次门花 1 点。同一户一回合内可以敲多次。脚力不累积到下回合。
- 每户有“了解程度”，只升不降：
  - 0 级（没去过）：只知道姓名和地块大小。
  - 1 级（去过 1 次）：知道他的眼前急需和要花多少钱；视野显示为模糊的范围（真实值 ±1 年）。
  - 2 级（去过 2 次，可以跨回合）：视野显示准确值。
- 对话选项固定 4 个：问问近况（可提升了解程度）、聊聊家里（触发该户的特殊剧情）、谈条件、告辞。
- 康伯的急需是“被尊重”：选“聊聊家里”听他讲完建礼堂的事，就算解决了急需，不花钱。

### 谈条件

玩家选一个补偿档位，可以加附加条件，然后点“提出”。

| 条件卡 | 效果 | 何时可用 |
| --- | --- | --- |
| 补偿 80% / 100% / 120% | 签约后每回合付：档位 × 地块面积 × 0.5（万元） | 始终 |
| 帮急需 | 立刻从善水池付出该户的急需金额，该户视野 +1。不管签不签都算数，每户只能用一次 | 了解程度 ≥ 1 |
| 护水员岗位 | 该户成为护水员：每回合工资 0.5，视野每回合 +0.5 | 事件卡 E04 选了 A，且还有空位 |

对方怎么回应（先算附加条件带来的视野变化，再判定）：

1. 算底价倍数：m = clamp(1.3 − 0.1 × H, 0.8, 1.3) × 全局价格系数。
2. 档位 ≥ m：**接受**，当场签约。
3. 档位 < m，但有更高的档位 ≥ m：**还价**，台词里说出想要的档位，玩家可以点“就这么定”。
4. 连 120% 也 < m：**拒绝**，说出拒绝台词。没有任何惩罚，下次还能再谈。

签约方式由事件卡 E02 决定，默认是“信托”：

| 方式 | 怎么付钱 | 其他影响 |
| --- | --- | --- |
| 信托（默认） | 每回合按档位付 | 无 |
| 买断 | 签约时一次付 4 回合的钱，之后不再付 | 签约当下该户视野 −0.5；这块地永不施肥 |
| 只租不补 | 档位按 80% 付 | 全局价格系数 0.8；守约失败概率 ×1.5 |

### 守约与偷施肥

- 没签约的人家：每回合都施肥。
- 签了约的人家：每回合按 p = max(0, (3 − H) / 3) × 0.5 × 冲击系数 × 守约失败倍数 的概率偷偷施肥。
- 偷施肥是否被发现：有护水员，或者 E01 选了“加密监测”，就会被发现，下个 LOOK 阶段地块边出现化肥袋；否则只有水色会在一年后变差。
- 拖欠补偿：善水池不够付时，按房子编号顺序付，付不到的户本回合视野 −1。善水池可以是 0，但不会变成负数。

### 回合结算（FLOW 阶段，顺序不可调换）

1. **守约判定**：确定本回合哪些地块施肥。
2. **负荷**：n = 4 × 施肥地块面积之和 × 本回合负荷倍数。
3. **延迟**：n 进入长度为 2 的队列，队头的值到达水库。
4. **水库**：C ← 0.6 × C + 0.4 × 到达量；按阈值更新水质等级。
5. **善水池**：先加每回合固定收入，再付护水员工资，再付补偿（不够就拖欠）。
6. **视野**：按下表更新，结果限制在 0.5—5 之间。
7. **触发检查**：水质升了一级且数据已公开 → 全村视野 +0.5；数据已公开且水质首次达到Ⅲ类或更好 → 公益捐款到账，善水池 +10（只触发一次）。

| 发生了什么 | 视野变化 |
| --- | --- |
| 帮他解决了眼前急需 | 本户 +1（一次性，当场生效） |
| 是护水员 | 本户每回合 +0.5 |
| 已签约且补偿按时发放 | 本户每回合 +0.25 |
| 邻居过半已签约（邻居关系见数值配置） | 本户每回合 +0.5 |
| 补偿被拖欠 | 本户 −1 |
| 事件卡效果 | 见「事件卡排程与效果」 |

## 事件卡排程与效果

第一幕用 5 张卡，每回合最多一张，只有第 4、5 回合的顺序由玩家行为决定。卡面文字来自内容表；下面的效果是游戏规则，写进 `effects` 字段。

| 回合 | 卡 | 触发条件 |
| --- | --- | --- |
| R1 | E01 祠堂前的死鱼与蓝藻 | 固定 |
| R2 | E02 祖宗的竹山怎么流转 | 固定 |
| R3 | E04 谁来提灯巡夜 | 固定 |
| R4 | E06 春雷夜的化肥袋 | 此前有偷施肥被发现；否则换成 E05 |
| R5 | E05 红黑榜要不要钉上墙 或 E06 | R4 没用到的那张；E06 要求有偷施肥被发现，否则本回合无卡 |
| R6 | 无 | 结算后进入 YEAR\_END |

| 卡 | 选项 | 效果 |
| --- | --- | --- |
| E01 | A 全面禁用，村干部巡山 | 下回合负荷倍数 0.7；全村视野 −0.5 |
| E01 | B 补贴有机肥，先试点 | 善水池 −3；全局价格系数 ×0.95（永久） |
| E01 | C 先加密监测 | 善水池 −1；开启“监测”（偷施肥会被发现；E05 选 A 时额外加成） |
| E02 | A 按市价一次性买断 | 签约方式改为“买断” |
| E02 | B 信托托管，补偿高于自营 | 签约方式保持“信托”；全村视野 +0.5 |
| E02 | C 只租不补 | 签约方式改为“只租不补” |
| E04 | A 雇本村人当护水员 | 护水员空位 2 个（在谈条件时作为附加条件使用）；开启“监测” |
| E04 | B 委托专业公司 | 每回合固定支出 1.5；守约失败倍数 ×0.5；开启“监测”；全村视野 −0.25 |
| E04 | C 招募志愿者 | 每回合固定支出 0.5；守约失败倍数 ×0.8；开启“监测”；全村视野 +0.25 |
| E06 | A 按合同扣掉今年补偿 | 当事户视野 −1，本回合不付他的补偿；守约失败倍数 ×0.8 |
| E06 | B 收回他的地 | 当事户视野 −2、解约且不能再签；他的邻居视野 −0.5；这块地归集体，永不施肥、不付补偿 |
| E06 | C 坐下来帮他算账 | 善水池 −3；当事户视野 +1.5；有护水员空位就自动雇他；陈家视野 −0.5 |
| E05 | A 每月在村务栏公开 | 开启“数据公开”；全村视野 +0.5（若已开启监测，再 +0.5） |
| E05 | B 只在两委内部通报 | 全村视野 −0.25 |
| E05 | C 等稳定达标再公开 | 水质首次达到Ⅲ类或更好时自动开启“数据公开”，但没有那一次的 +0.5 |

规则细节：

- 签约方式只影响之后新签的人家，已经签约的按原条件。
- E06 的“当事户”是最近一次被发现偷施肥的人家；卡面文字里的人名、台词按当事户替换（内容表给每户各写一句）。
- 真实档案只摘录资料包 `03_事件卡.csv` 的“真实结果”和“出处”列，并去掉其中的真实村民姓名（例如 E04 改为“设护水员岗位，由本村村民上岗”）。

## 序章、插章与结局

### 序章「一滴雨·甜笋与苦茶」（2 分钟左右，没有失败）

| 段落 | 时长 | 画面 | 玩家操作 |
| --- | --- | --- | --- |
| 入村航拍 | 14 秒 | 从龙坞水库上空降到水面，掠过西岸栈道，向右压弯越过民居屋顶，沿村道飞入雾中，接冬末的第一滴雨 | 无，重玩时可随序章跳过 |
| 落下 | 10 秒 | 从冬末雷云落下，穿过枯黄竹叶，远处传来三轮车与争执声 | 无 |
| 竹林 | 30 秒 | 掠过小林夫妇关于学费、药费与施肥的争执；雨滴经过地块染上黄绿 | 左右偏移，最多偏离路径 3 米 |
| 山溪 | 40 秒 | 沿 creek\_path 顺流而下，与其他发绿的水滴汇合 | 同上 |
| 水库 | 20 秒 | 汇入浑绿水库，穿插康伯与陈家在坝口争水、泼水的镜头 | 无 |
| 茶杯 | 15 秒 | 切到 cam\_prologue\_end，祖孙喝苦茶，小林伸手打翻茶盏，以剪影表现父子冲突 | 无 |
| 拉远 | 10 秒 | 茶汤定格并泼墨转场；浓雾覆盖山谷，字幕“这一次，你不能只做一滴顺流而下的水。” | 点击进入 R1 |

常驻界面与教程文字在序章隐藏。雨声、风声、溪水承载环境，人物争执与祖孙对话按内容表播放，尾声落一声古琴。对白字幕与最终破题文字在 T12 统一处理。

### 插章「小林之夜·提灯还是摸黑」（R3 结算后，约 1 分钟）

夜景，第一人称站在小林家门口，只有一盏灯。学费催缴单、背面的溪蟹画与半袋化肥构成场景的三件信物。丽萍的提灯劝说以她已成为护水员为触发条件。画面上依次出现 4 行内心独白（来自内容表），然后二选一。按小林此时是否已签约，分两个版本：

| 版本 | 选项 | 结果 |
| --- | --- | --- |
| 已签约 | 上山 | R4 他一定偷施肥（不再按概率判）；有监测就会被发现 |
| 已签约 | 回屋 | R4 他一定不偷施肥；视野 +0.5 |
| 未签约 | 照常上山 | 无变化 |
| 未签约 | 明早去敲专员的门 | R4 开始时他主动上门，以当前签约方式、100% 档位签约（善水池不够付时仍签，并按拖欠处理）；视野 +0.5 |

选完不显示任何评价文字，直接淡出。

### 结局（YEAR\_END 时按顺序判定，取第一个符合的）

| 顺序 | 结局 | 条件 | 结局镜头 |
| --- | --- | --- | --- |
| 1 | 水源危机 | 水质Ⅳ类或更差 | 送水车开进村，人们拎着桶排队 |
| 2 | 见青山 | 水质Ⅱ类或更好，且平均视野 ≥ 2.5 | 雾降到最低，群山全部清晰，水里有鱼 |
| 3 | 生态孤岛 | 水质Ⅱ类或更好，但平均视野 < 2.5 | 水很清，村里的路上没有人，几户人家的灯熄了 |
| 4 | 还在路上 | 其余（水质Ⅲ类） | 雾散了一半，溪边有了稀疏的蛙声 |

2017 年库岸镜头之后进入第一场章末圆桌。四次决议及回访都完成后再翻开总账。

### 十年账单

- 共 11 行：8 户人家各一行，再加“水库”“善水池”“你”各一行。
- 每户从内容表 `ledger` 里按优先级取第一条条件成立的句子。可用的条件字段见「内容数据格式」。
- 逐行淡入，每行间隔 1.2 秒；不显示分数。

### 「你的上游」和预告

- 大字“你喝的水，从哪里来？”，下方是一张青山村真实数据卡，从内容表 `facts` 里随机取一条，必须带出处和年份。
- 回望以本局通过的四项议案剪出四处村景，使用真实保存的议案标题与落印后的记录。

## 数值配置总表

所有数值只写在 `game/src/sim/config.gd` 一个文件里，代码其他地方不得出现魔法数字。金额单位是万元，是游戏抽象，不对应真实账目。下面就是初始配置的数据契约，GDScript 中按相同字段和值定义。

```ts
export const CONFIG = {
  rounds: 6,
  walkPoints: 3,
  yieldPerArea: 0.5,            // 每单位竹林半年自营收入
  tiers: [0.8, 1.0, 1.2],
  floor: { base: 1.3, slope: 0.1, min: 0.8, max: 1.3 },
  recoverYears: 3,              // T
  defectBase: 0.5,
  shockMultiplier: 2,
  loadPerArea: 4,
  delayRounds: 2,
  reservoirDecay: 0.6,          // C ← decay*C + (1-decay)*arrival
  c0: 60,
  classThresholds: [20, 35, 50, 70], // <20 Ⅰ，<35 Ⅱ，<50 Ⅲ，<70 Ⅳ，其余 Ⅴ
  fund0: 33,
  guardWage: 0.5,
  buyoutRounds: 4,
  leasePriceMod: 0.8,
  leaseDefectMult: 1.5,
  donationOnce: 10,
  horizon: {
    min: 0.5, max: 5,
    helpNeed: 1, guardPerRound: 0.5, paidPerRound: 0.25,
    neighborsHalfSigned: 0.5, arrears: -1,
    dataPublicClassUp: 0.5,
  },
  endings: { goodHorizon: 2.5 },
} as const;

export const HOUSEHOLDS = [
  { id: 'h01', name: '康伯', area: 2,   horizon: 2,   need: { kind: 'listen' } },
  { id: 'h02', name: '小林', area: 2,   horizon: 0.5, need: { kind: 'money', cost: 0.3 } },
  { id: 'h03', name: '陈家', area: 4,   horizon: 1,   need: { kind: 'money', cost: 2 } },
  { id: 'h04', name: '阿芬', area: 1,   horizon: 3,   need: { kind: 'money', cost: 3 } },
  { id: 'h05', name: '丽萍', area: 1,   horizon: 1,   need: { kind: 'job' } },
  { id: 'h06', name: '老蒋', area: 1.5, horizon: 1.5, need: { kind: 'listen' } },
  { id: 'h07', name: '周嫂', area: 2,   horizon: 2,   need: { kind: 'money', cost: 1 } },
  { id: 'h08', name: '阿杰', area: 1.5, horizon: 1,   need: { kind: 'job' } },
] as const;

// 邻居关系：Blender 布景时地块位置要符合这个相邻关系
export const NEIGHBORS = {
  h01: ['h02', 'h07'], h02: ['h01', 'h03'], h03: ['h02', 'h04'], h04: ['h03', 'h05'],
  h05: ['h04', 'h06'], h06: ['h05', 'h08'], h07: ['h01', 'h08'], h08: ['h06', 'h07'],
} as const;
```

急需的三种类型：`money` 用“帮急需”条件卡付钱解决；`listen` 用对话选项“聊聊家里”解决；`job` 用“护水员岗位”解决。解决时都算一次“帮急需”（视野 +1）。

## 技术架构与目录

技术栈为 **Godot 标准版 + GDScript**。Compatibility 渲染器用于桌面开发和后续 Web 导出。界面与画面读取 GameStore，游戏操作通过 `dispatch()` 进入模拟层 `step()`，模拟逻辑独立于场景树。

| 层 | 负责 | 用什么 |
| --- | --- | --- |
| 场景资产（离线） | 地形、民居、礼堂、毛竹、镜头点；输出 scene.glb + scene_contract.json | Blender + GLB，场景契约在 T07 接入 |
| 模拟 `src/sim/` | 全部规则和数值 | 独立的 GDScript 逻辑，返回新状态 |
| 状态 `src/store/` | GameState、流程、dispatch、存档 | GameStore Autoload + signal |
| 画面 `scenes/world/`、`src/world/` | 场景、镜头、雾、水、粒子、后处理 | Node3D、Camera3D、WorldEnvironment、ShaderMaterial、MultiMesh |
| 剧情 `src/story/` | 敲门对话、插章、独白 | ink 原稿与 StoryRunner，运行时接入见 T05 |
| 界面 `scenes/ui/`、`src/ui/` | 所有文字界面 | CanvasLayer + Control 场景 + Theme |
| 声音 `src/audio/` | 环境声、分层音乐 | AudioStreamPlayer、AudioServer、Tween |

T01 使用 Godot 内建能力。第三方插件在对应任务中选定版本并记录于 CREDITS.md。引擎版本固定于 `.godot-version`，导出模板使用相同版本。静态网站部署使用 Godot Web 导出产物。

```text
game/
├── project.godot               项目入口、主场景、GameStore Autoload
├── export_presets.cfg          Web 导出预设
├── scenes/
│   ├── main.tscn               场景组合与流程入口
│   ├── world/                 valley.tscn、后续镜头与序章场景
│   └── ui/                    ui_root.tscn、后续各流程界面、Theme
├── assets/
│   ├── models/                测试 GLB，后续 scene.glb 与 props
│   ├── textures/
│   ├── audio/
│   └── fonts/                 后续字体子集
├── data/                      UI 文案、后续事件卡/账单/事实卡和剧情产物
├── src/
│   ├── main.gd                组合场景与界面信号
│   ├── sim/                   config、types、rng、step、negotiate、settle、effects、selectors、endings
│   ├── store/game_store.gd    GameStore Autoload
│   ├── world/                 镜头、水、雾、粒子与调试映射
│   ├── story/ink/             households.ink、interlude.ink
│   ├── ui/                    UI 控制脚本
│   ├── audio/                 Mixer
│   └── content/               内容加载与校验
├── tests/                     无窗口运行的测试入口
└── screenshots/               验收截图
content/source/                CSV 原稿
tools/                         后续内容构建与平衡脚本
```

ink 每户入口仍为 `h01_visit` … `h08_visit`。外部函数与 action 标签沿用「内容数据格式」的约定，StoryRunner 翻译为 Action 后交给 GameStore。T05 需先验证所选 Godot Ink 运行时对外部函数和标签的支持。

## 核心类型与接口

下面用结构类型记法描述数据契约，Godot 实现使用 GDScript 的 Dictionary、枚举或 RefCounted 类型。内容和存档字段保持以下命名，GDScript 函数与变量采用 snake_case，例如 initial_state、card_for_round、world_view、set_phase。接口变更需同步更新本文档。

### 模拟数据契约

```ts
export type HouseholdId = 'h01' | 'h02' | 'h03' | 'h04' | 'h05' | 'h06' | 'h07' | 'h08';
export type Tier = 0.8 | 1.0 | 1.2;
export type ContractMode = 'trust' | 'buyout' | 'lease';
export type WaterClass = 1 | 2 | 3 | 4 | 5;

export interface HouseholdState {
  id: HouseholdId;
  horizon: number;                  // 0.5—5
  knowledge: 0 | 1 | 2;
  needResolved: boolean;
  signed: null | { tier: Tier; mode: ContractMode; round: number };
  guard: boolean;
  evicted: boolean;                 // E06 选 B
  defectCount: number;
  detectedCount: number;
  arrearsCount: number;
  forcedNextRound: null | 'defect' | 'comply'; // 插章结果
}

export interface Flags {
  monitoring: boolean;
  dataPublic: boolean;
  dataPublicDelayed: boolean;
  donationDone: boolean;
}

export interface GameState {
  seed: number;
  round: number;                    // 1—6
  walkLeft: number;
  households: Record<HouseholdId, HouseholdState>;
  creekQueue: number[];             // 长度 = CONFIG.delayRounds
  c: number;
  waterClass: WaterClass;
  bestClass: WaterClass;
  fund: number;
  fixedPerRound: number;            // 每回合固定收支，负数为支出
  priceMod: number;
  defectMult: number;
  loadMultNext: number;
  contractMode: ContractMode;
  guardSlots: number;
  flags: Flags;
  lastDetected: HouseholdId | null; // E06 的当事户
  cardsDrawn: string[];
  reports: RoundReport[];           // 每回合一份，给画面和账单用
}

export interface RoundReport {
  round: number;
  fertilized: HouseholdId[];
  defected: HouseholdId[];
  detected: HouseholdId[];
  load: number;
  arrival: number;
  cBefore: number;
  cAfter: number;
  classBefore: WaterClass;
  classAfter: WaterClass;
  inflow: number;
  outflow: number;
  arrears: HouseholdId[];
  horizonDelta: Partial<Record<HouseholdId, number>>;
  donation: boolean;
}

export type Action =
  | { type: 'visit'; id: HouseholdId; option: 'ask' | 'family' }
  | { type: 'offer'; id: HouseholdId; tier: Tier; helpNeed: boolean; guard: boolean }
  | { type: 'acceptCounter'; id: HouseholdId; tier: Tier }
  | { type: 'chooseCard'; cardId: string; option: 'a' | 'b' | 'c' }
  | { type: 'interlude'; choice: 'go' | 'stay' | 'knock' }
  | { type: 'endWalk' }
  | { type: 'settle' };

export type OfferResult =
  | { kind: 'accept' }
  | { kind: 'counter'; tier: Tier }
  | { kind: 'refuse' };

export type Effect =
  | { op: 'fund'; value: number }
  | { op: 'fixedPerRound'; value: number }
  | { op: 'horizonAll'; value: number }
  | { op: 'horizonAllIfFlag'; flag: keyof Flags; value: number }
  | { op: 'horizonId'; id: HouseholdId; value: number }
  | { op: 'horizonTarget'; value: number }
  | { op: 'horizonNeighborsOfTarget'; value: number }
  | { op: 'loadMultNext'; value: number }
  | { op: 'priceMod'; mul: number }
  | { op: 'defectMult'; mul: number }
  | { op: 'contractMode'; value: ContractMode }
  | { op: 'guardSlots'; value: number }
  | { op: 'flag'; name: keyof Flags }
  | { op: 'skipTargetPayment' }
  | { op: 'evictTarget' }
  | { op: 'hireTargetIfSlot' };
```

### 对外函数

```ts
// sim：纯函数，不修改传入的 state
export function initialState(seed: number): GameState;
export function step(state: GameState, action: Action, rng: Rng):
  { state: GameState; offer?: OfferResult; report?: RoundReport };
export function cardForRound(state: GameState): string | null;
export function avgHorizon(state: GameState): number;
export function waterClassOf(c: number): WaterClass;
export function endingOf(state: GameState): 'crisis' | 'green' | 'island' | 'onTheWay';
export function ledgerLines(state: GameState, content: Content): string[];
export function worldView(state: GameState): WorldView;

// store：Godot GameStore Autoload，全局唯一的状态来源
export type Phase =
  | 'BOOT' | 'TITLE' | 'PROLOGUE' | 'ROUND_INTRO' | 'LOOK' | 'WALK' | 'DIALOG' | 'OFFER'
  | 'COUNCIL' | 'ARCHIVE' | 'FLOW' | 'INTERLUDE' | 'YEAR_END' | 'ENDING' | 'LEDGER'
  | 'UPSTREAM' | 'TEASER';
export interface GameStore {
  sim: GameState;
  phase: Phase;
  focus: HouseholdId | null;     // 正在拜访的人家
  lastOffer: OfferResult | null;
  lastReport: RoundReport | null;
  dataMode: boolean;             // 按住 D
  dispatch(action: Action): void; // 调用 step()，再按「游戏流程」推进 phase
  setPhase(p: Phase): void;
}

// world：读取 GameStore 发布的 world_view(sim)
export interface WorldView {
  c: number;
  waterClass: WaterClass;
  avgHorizon: number;
  fertilizedPlots: string[];     // plot_XX
  detectedPlots: string[];       // 显示化肥袋
  goldFlow: number;              // 本回合流入上游的钱
  frogLayers: 0 | 1 | 2 | 3;
  night: boolean;
}
// Godot 场景与脚本：Valley、CameraRig、HeightFog、Water、FlowParticles、Props、Effects、Prologue
// FLOW 阶段由 FlowParticles 播放 5 秒动画，结束后发信号由流程控制器推进
```

随机数用可设种子的 mulberry32，种子存在 state 里；同一种子、同一串操作，结果必须完全一致。

## 画面映射与渲染

画面只做一件事：把 `worldView(sim)` 的几个数字变成看得见的变化。能用现成效果的全部用现成的，自己只写一个宣纸纹理后处理。所有变化用 1.5 秒平滑过渡，不要跳变。

| 画面参数 | 怎么算 | 用什么实现 |
| --- | --- | --- |
| 能看多远（雾） | t = smoothstep(0.5, 4, 平均视野)；雾远端 = lerp(250, 2200, t) 米，近端 = 远端 × 0.35；雾色为宣纸白 | Godot 深度雾或等效的距离雾 shader。视野越远，远山一重重显出来（场景契约里的 fog\_min、fog\_max 本版不用） |
| 水库水色 | k = smoothstep(15, 75, C)；颜色 = mix(清水, 浊水, k)；反射强度 = 1 − k | Godot 水面 ShaderMaterial，清浊程度驱动颜色与反射参数 |
| 溪水 | 同上的 k，整体亮 15% | Godot StandardMaterial3D 或 ShaderMaterial + 滚动法线贴图 |
| 鱼 | Ⅲ类 0 条，Ⅱ类 6 条，Ⅰ类 20 条 | MultiMeshInstance3D，简单绕圈游动 |
| 施肥地块 | 竹叶颜色往黄绿偏 20% | 改材质颜色 |
| 氮磷颗粒 | 每片施肥地发射「面积 × 8」颗；沿溪流曲线往下，每回合走完一半路程 | Godot Curve3D（由 creek\_path 生成）+ MultiMeshInstance3D；上限 2000 颗 |
| 金色光点 | 数量 = 本回合流入的钱 × 6，沿同一条曲线反向走 | 同上，叠加发光 |
| 化肥袋 | 被发现偷施肥的地块边放一个 | 道具模型 |
| 画面饱和度 | Ⅴ类 0.75 → Ⅰ类 1.0 | 全屏 CanvasItem shader 的色相饱和度调整 |
| 夜景（插章） | 环境光降到 20%，门口一盏暖色点光源 | 改灯光参数 |

### 风格化着色

- 材质统一用 Godot StandardMaterial3D 的 Toon 漫反射或 3 阶明暗 ShaderMaterial；颜色只从调色板里取。
- 墨线描边：房屋、礼堂、人物用 Godot 材质 next_pass 的外扩描边 shader；地形和竹林不描边，以免画面过乱。
- 宣纸纹理：自己写一个 全屏 CanvasItem shader，把一张无缝宣纸图以正片叠底混合叠在全屏，强度 0.15。
- 后处理顺序：色相饱和度 → 宣纸纹理 → 颗粒噪点（很轻）→ 暗角。
- 灯光：一盏方向光 + 半球光；只给房屋和竹林开阴影。

### 镜头

- 俯瞰：Godot Camera3D + 镜头控制脚本，初始位置取契约里的 cam\_overview；限制缩放距离和俯仰角，镜头不能飞出山谷、不能低于地面。
- 拜访：用 Godot Tween 平滑设置镜头位置与朝向，1.2 秒飞到 door\_XX 前方 4 米、高 1.6 米的位置，看向门。
- 序章：雨滴沿溪流曲线前进，玩家输入控制横向偏移；镜头跟在雨滴后上方。雨滴用 Godot 水滴 ShaderMaterial，经过施肥地块时颜色往氮磷色插值。

### 性能

- 竹林、灌木、石头全部用实例化。帧率低于 30 时，依次关掉：反射 → 阴影 → 一半竹林实例。
- 地形不参与鼠标拾取，只拾取房子（给每座房子一个不可见的碰撞盒）。

## 界面、操作与声音

界面尽量少，平时屏幕上只有脚印和回合标签；其余界面只在对应的流程状态出现。所有文字来自内容表或 ink，组件里不写死文案。

### 界面组件

| 组件 | 位置 | 样子和行为 |
| --- | --- | --- |
| 回合标签 | 左上 | 竖排小字“二〇一五 · 春”，像画上的题款 |
| 脚印 | 右上 | 3 个墨色脚印，用掉一个变淡；旁边一枚“回村委”印章按钮 |
| 房子悬停提示 | 跟随房子 | Godot Label3D 或投影到 Control 的标注，只显示户名；已签约的户名旁加一枚小红印 |
| 对话框 | 底部，占屏高 30% | 左侧人名 + 视野图标，右侧文字和选项；内容来自 StoryRunner 运行的 ink；文字逐字出现，点击可跳过 |
| 视野图标 | 对话框内 | 5 个山形位置，每 1 年点亮一个，半年点亮半个；了解程度 1 级时显示为模糊的范围，2 级时清晰；0 级不显示 |
| 条件卡面板 | 屏幕中下 | 3 张横排的补偿档卡片 + 2 个附加条件开关 + “提出”印章。卡片上写金额；不可用的选项置灰并写原因 |
| 事件卡 | 屏幕正中 | Reigns 式单张大卡：标题、一句情境、三个选项。长期规矩类选项标上“从此以后”。选完卡片翻面，背面是真实档案 |
| 真实档案 | 卡片背面 | 顶部小字“真实的青山村”；一句结果 + 出处；假设情景用另一种底色并标明 |
| 数据模式 | 叠在 3D 上 | 按住 D：水库上方显示 C 和水质等级，每座房子上方显示视野和签约档位，左下角显示善水池余额和本回合预计支出 |
| 账单 | 全屏宣纸 | Papers, Please 式逐行出现，每行左侧户名、右侧一句话 |

字体：标题用思源宋体，正文用思源黑体，只打包用到的字；正文不小于 16 像素。按钮和卡片都能用鼠标完成，键盘只是快捷方式。

### 操作

| 输入 | 作用 |
| --- | --- |
| 鼠标左键 | 点房子、按钮、卡片、对话选项 |
| 左键拖动 / 滚轮 | 俯瞰时旋转、缩放镜头 |
| 空格 / 回车 | 继续对话、确认 |
| 按住 D | 数据模式（序章里不生效） |
| ← → 或 A D 或拖动 | 序章里控制雨滴 |
| Esc | 菜单 |
| \` | 调试面板（只在开发构建中有效） |

### 声音

所有循环音轨长度一致、同时开始播放，只通过音量开关，切换时交叉淡入淡出 2 秒。

| 音轨 | 什么时候响 |
| --- | --- |
| 竹林风声 | 始终 |
| 溪水（闷 / 清亮两版） | 按水色的 k 值交叉混合 |
| 音乐底层（古琴持续音） | 始终 |
| 音乐第二层（竹笛） | 平均视野 ≥ 2 |
| 音乐第三层（弦乐） | 水质Ⅱ类或更好 |
| 蛙声 1—3 层 | Ⅲ类 1 层，Ⅱ类 2 层，Ⅰ类 3 层 |
| 夜里的虫鸣 | 插章 |
| 音效 | 敲门、盖印、翻卡、翻纸、雨声 |

素材只用自己录的或 CC0 的，每个文件的来源记到 CREDITS.md。浏览器要求用户点击后才能播声音，所以声音在标题画面点“开始”时才初始化。

## 内容数据格式

内容分两类：**对话和独白写在 ink 里**，编剧用 Inky 写、可以直接试玩；**事件卡、账单、事实卡是 JSON**，由 `content/source/*.csv` 生成。所有条目带 `draft` 字段，编剧改完改成 false。`src/content/load.gd` 在启动时校验必填字段和 effects 的 op 名，不合法就报错。

### households.json

```json
[
  { "id": "h02", "name": "小林", "who": "两个孩子的父亲，春笋是家里主要的现金",
    "needText": "下学期的学费与父亲药费",
    "keepsake": "背面画着溪蟹水彩画的学费催缴单",
    "quote": "竹子等得起三年，我闺女九月开学等得起三年吗？",
    "arc": "帮助渡过急需后，女儿在后续章节成为自然学校讲解员。", "draft": true }
]
```

`keepsake` 为信物说明，`quote` 为人物台词，`arc` 供内容组衔接后续章节。基座加载时校验八户 ID 唯一、必填文本及 draft 类型。

数值（面积、初始视野、急需金额）只在 `sim/config.gd`，内容表里不重复。

### cards.json

```json
{
  "id": "E06", "act": 1, "year": 2016, "title": "春雷夜的化肥袋",
  "situation": "巡山时，你在{target}家的竹林边发现了拆开的化肥袋。",
  "targetLines": { "h02": "学费下周就要交了。" },
  "options": [
    { "key": "a", "text": "按合同扣掉今年补偿", "longTerm": false,
      "effects": [ { "op": "horizonTarget", "value": -1 }, { "op": "skipTargetPayment" },
                   { "op": "defectMult", "mul": 0.8 } ] }
  ],
  "archive": { "text": "以劝导、补偿和务工岗位替代单纯处罚。",
               "source": "资料包事件卡 E06（出处标注为 TNC 访谈）", "hypothetical": false },
  "draft": true
}
```

- `effects` 只能用「核心类型与接口」里 Effect 类型列出的 op，数值照「事件卡排程与效果」的表。
- `{target}` 在显示时替换成当事户姓名；`targetLines` 给每户各写一句。
- `archive` 只能摘录资料包原表，不写真实村民姓名。

### ledger.json

```json
[
  { "id": "L_h02_stayed", "who": "h02", "priority": 10,
    "when": { "signed": true, "defectCountMax": 0 },
    "text": "小林家：前两年少卖了不少春笋。2016 年那个晚上，他没有上山。" },
  { "id": "L_h02_default", "who": "h02", "priority": 0, "when": {},
    "text": "小林家：竹子还是照常长。" }
]
```

- `who` 可以是 h01—h08，也可以是 `reservoir`、`fund`、`you`。
- `when` 可用的条件：`signed`、`tier`、`mode`、`helped`、`guard`、`evicted`、`defectCountMin`、`defectCountMax`、`detected`、`arrears`、`horizonMin`、`horizonMax`、`interlude`（go / stay / knock / none）、`waterClassMax`、`waterClassMin`、`ending`。多个条件为“且”。
- 每个 who 取 priority 最高且条件成立的一条；每个 who 必须有一条 `when` 为空的兜底句。

### facts.json

```json
[ { "text": "龙坞水库为青山村及周边 4000 余人提供饮用水。", "source": "资料包 01_青山村素材库 · 数据卡" } ]
```

只从资料包「数据卡」摘录，口径不一的数字用区间。

### ink 脚本约定

```ink
EXTERNAL horizon(id)
EXTERNAL knowledge(id)
EXTERNAL needResolved(id)
EXTERNAL signed(id)

=== h02_visit ===
{ knowledge("h02") == 0:
    小林搓着手，没让你进门。“签什么？地是我的，竹子也是我的。”
- else:
    “又是你。”
}
+ [问问近况] # action: ask
    -> h02_ask
+ [聊聊家里] -> h02_family
+ [谈条件] # action: offer
    -> DONE
+ [告辞] # action: leave
    -> DONE
```

- 每户一个 `hXX_visit` 入口节点；插章入口是 `interlude_signed` 和 `interlude_unsigned`。
- 可用的动作标签：`ask`（提升了解程度）、`resolveNeed`（listen 类急需）、`offer`、`leave`、`interlude:go`、`interlude:stay`、`interlude:knock`。
- T05 使用所选 Godot Ink 运行时兼容的编译器，把 ink 编译到 `game/data/story.json`；编译器与运行时版本一并记录。

## 开发任务单与完成标准

16 张任务单，一次只给 Astra 一张，做完提交 git 再派下一张。场景（Blender）按《Astra 落地方案》的 P1—P4 另开一个会话并行做；在真场景到位前，T07 用占位场景顶上，代码不等美术。

每张任务单都套这个提示词：

```
读 AGENTS.md 和 docs/spec.md。现在只做任务 Txx「…」。
- 只改和本任务相关的文件；类型、接口、名字以 spec 为准。
- 优先用 spec「复用清单」里的现成库，不要自己重写它们已有的功能。
- 完成后：跑测试和构建，有画面的截图存到 game/screenshots/，提交 git。
- 汇报：做了什么、怎么验证的、哪些地方 spec 没写清或和实际冲突（记到 TODO.md）。
```

| 编号 | 任务 | 前置 | 验收 |
| --- | --- | --- | --- |
| T01 | 项目骨架：Godot、基础场景、测试 GLB、无窗口测试入口 | 无 | 启动后看得到模型；测试命令通过 |
| T02 | 模拟核心：config、types、rng、initialState、谈判、回合结算 7 步、selectors | T01 | 单测覆盖：签约判定的三种结果；没人签约时维持Ⅳ类；全部签约后前 2 回合不变、之后下降；拖欠扣视野；同种子结果一致 |
| T03 | 事件卡效果、卡片排程、结局判定、账单选句、插章结果 | T02 | 每张卡每个选项至少一条单测；四种结局各有一个构造好的状态能跑出来 |
| T04 | 平衡脚本：1000 局、多种策略，输出 tools/balance\_report.md | T03 | 符合下方“平衡标准” |
| T05 | 内容管线：CSV → JSON、ink 编译、启动时校验；先用草稿内容 | T01 | 故意写错一个 op 名，启动会报错并指出位置 |
| T06 | store 与流程状态机、每回合自动存档 | T03 T05 | 不用任何画面，只用按钮就能从 TITLE 走到 TEASER；刷新可续档 |
| T07 | 场景加载：按契约取对象；真场景没到时，按契约生成占位场景（平面地形、方块房子、折线溪流） | T01 | 占位场景和真场景切换不用改代码；缺对象会报错 |
| T08 | 镜头：俯瞰、限制范围、飞到门口、点房子拾取 | T07 | 点任何一座房子都能平滑飞过去再飞回 |
| T09 | 画面映射：雾、水、地块变色、颗粒和金光、鱼、化肥袋、饱和度；Godot 开发调试面板 | T06 T08 | 只拖调试面板，旁人能说出“水变清了”“看得更远了”“钱在往上走” |
| T10 | 界面：回合标签、脚印、对话框（接 ink）、条件卡、事件卡与翻面、数据模式、菜单 | T06 T05 | 用鼠标完整玩完第一幕 6 回合 |
| T11 | 风格：卡通材质、描边、宣纸纹理、后处理链、调色板 | T09 | 和 P2 定稿的风格图并排对比，人工确认 |
| T12 | 序章「一滴雨·甜笋与苦茶」 | T09 | 2 分钟左右、无失败、无常驻界面；玩过一次后可跳过 |
| T13 | 插章「小林之夜·提灯还是摸黑」（两个版本） | T10 | 四种选择都正确写回模拟 |
| T14 | 结局镜头、十年账单、「你的上游」、预告 | T10 | 用不同策略玩两遍，结局和账单明显不同 |
| T15 | 声音 | T09 | 音轨随状态淡入淡出；点“开始”前无声 |
| T16 | 性能降级、构建、部署、离线备份包 | 全部 | 普通笔记本 Chrome 稳定 30 帧；首屏 10 秒内可玩；线上链接和离线包都能玩 |

### 平衡标准（T04 报告必须满足）

- 每回合只签 1 户：R6 水质多数在Ⅲ类，善水池有余。
- 每回合签 2—3 户且只给钱：善水池在 R5 前后见底。
- “优先帮急需”策略达到Ⅰ类的局数明显多于“只给钱”。
- 1000 局随机策略里，四种结局都出现过。

不满足时只调 `config.gd` 里的数，不改规则；改了什么记入报告。

### 完成标准（提交比赛前逐条打勾）

- [ ] 测试全绿，平衡报告符合标准
- [ ] 从标题到预告整局无阻断，刷新可续档
- [ ] 普通笔记本 Chrome 稳定 30 帧，首屏 10 秒内可玩
- [ ] 所有内容的 draft 都是 false，每条真实档案已由人对照资料包核对
- [ ] CREDITS.md 列全所有第三方库、模型、声音及其授权
- [ ] 游戏里没有真实村民的姓名、肖像和可识别的房屋细节，片尾有“基于公开报道的虚构创作”和来源
- [ ] 找 5 个没玩过的人试玩，卡住的地方已修
