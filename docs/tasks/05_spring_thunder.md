# 任务 05：`spring_thunder` — 春雷夜巡｜四十三户的最后一关

| 字段 | 配置值 |
| :--- | :--- |
| **任务 ID** | `spring_thunder`（目录：`game/tasks/spring_thunder/`） |
| **所属幕次** | 第一幕 · 水《四十三道门槛》收束高潮（2016 春夜 – 2017 冬复测 · 门控二） |
| **前置条件 (`requires`)** | **硬前置**：`["shanshui_ledger"]`（须先有 33 万元善水公账资金池托底） |
| **解锁后续** | 结束第一幕，同步开启第二幕双线：`06_east_hall_beam` 与 `07_nature_school_bell` |
| **注册地点 (`sites`)** | `["lake"]`（上游北坡毛竹林夜雨巡径 & 龙坞水库 `LW-N1` 复测岸线） |
| **关键人物** | **小林（`h02`）**、**康伯（`h01`）**、**陈家大户（`h03`）**、**丽萍（`h05`）**、老茶农 |
| **核心数值结算** | 推荐托底线：`tokens -6`（`33 → 27`）、`warmth +8`（`41 → 49`）、三年复测 **`clarity +32`（`20 → 52`，跨越Ⅳ类浊水进入Ⅲ类改善高段）** |

---

## 一、青山村真实史料依据与叙事定位

### 1.1 历史依据
2015 年底至 2017 年，青山村善水基金迎来最艰难的**核心汇水区 43 户、500 余亩毛竹林**全面流转与禁药管护攻坚期。据 TNC 监测与驻村纪实：
- 毛竹林停止施用化肥和除草剂后，**头一年最难熬**——山上杂草疯长、春笋个头变小，而地下暗渠残留的氮磷还需两年雨水置换才能排净，水库表面一时看不出明显变清；
- 只要核心区有少数大户或困难户在早春惊蛰雷雨前夜顶不住生计压力偷偷撒肥（春雨一冲即可催发雷笋，同时将高浓度氨氮直冲水库），整片汇水区的前功便会付诸东流；
- 善水基金通过**聘请本村留守妇女与竹农担任专职巡山护水员及人工劈草队**，让护水劳务费直接补贴困难家庭，最终实现 500 亩核心区零违规用药，至 **2018 年龙坞水库水质实现历史性反转并稳居国家Ⅰ类水**。
- **史料参考**：[TNC 龙坞善水基金项目记录](https://www.tnc.org.cn/content/details33_933.html) · [九处地标：龙坞水库水源林植被恢复对照](../../demos/qingshan-landmarks/地标设计索引.md#龙坞水库)。

### 1.2 叙事定位
第一幕的情感与机制总高潮，把《开发规格书》中的“插章·小林之夜”与八户人物困境融入可漫游 3D 现场，检验玩家是否真正掌握**“用善水公账兜底眼前急难，而非靠道德指责与罚单护水”**，并亲手在同一个 `LW-N1` 水口见证“延迟之河”的首次回清。

---

## 二、3D 现场分区与两阶段交互流程

本任务在一个场景内通过子节点显隐与环境光过渡（严守单任务单场景规则，不调用 `change_scene`），呈现**「2016 惊蛰雷雨夜北坡竹林」→「2017 冬晴日龙坞库岸 `LW-N1`」**的时空跨越：

### 阶段一：2016 惊蛰春雷夜 · 北坡三处生计托底
玩家操控披雨衣打手电的驻村员，沿泥泞竹山步道巡查三处灯火点：

1. **北坡竹径 · 小林与半袋复合肥（动作 `patrol_xiaolin`）**
   - **现场细节**：春雷闷响，小林（`h02`）蹲在自家竹坡界石旁，脚边放着半袋未拆封的复合肥，手里攥着一张背面画着溪蟹水彩画的 **800 元女儿学费催缴单**与老父康伯的抓药单：
     > “专员，我也知道化肥伤水……可竹子等得起三年，我闺女开学交学费等得起三年吗？”
   - **玩家抉择**：
     - **选项 A `["assist"]`（推荐 · 善水劳务预支兜底）**：从善水公账签发《春季人工劈草工钱预支单》（消耗 **`tokens -2`**），当场兜住 800 元学费与药费，并提起康伯 1981 年挑担筑水库大坝的心血。小林红着眼眶扛回化肥袋；老铁匠**康伯（`h01`）**撑伞迎出院门，将生漆金缮修补好的**裂纹粗陶茶盏**郑重赠予玩家（结算 **`warmth +5`**）。
     - **选项 B `["reprimand"]`（按章训诫记过）**：强行收缴化肥并张榜通报。虽保住当晚不撒肥（`tokens` 不扣），但邻里寒心（结算 **`warmth -4`**）。
2. **机耕道口 · 陈家大户的柴油三轮车（动作 `settle_chen_loan`）**
   - **现场细节**：承包 **40 亩**陡坡竹山的大户陈老板（`h03`）靠在满载化肥的柴油三轮车旁，拍着 **3 万元信用社农机贷款到期通知单**与铜算盘：*“四十亩山头背着信用社利息，不让催笋我就退租撂荒！”*
   - **玩家抉择**：
     - **选项 A `["charter_fleet"]`（推荐 · 托管收益质押展期 + 雇佣生态清运车队）**：出具善水基金五年期保底流转凭证协助其办理信用社展期，并以 **`tokens -2`** 雇佣其三轮车队承担全村人工割草青料清运。陈家拨响算盘当场签下最后 40 亩陡坡，**43 户 500 亩核心区正式合拢**（结算 **`warmth +2`**）。
     - **选项 B `["buyout_force"]`（强压折价流转）**：消耗 `tokens -2` 勉强签下，但陈家赌气外出包工（结算 **`warmth -2`**）。
3. **山脚竹棚 · 留守母亲丽萍的夜灯（动作 `hire_liping`）**
   - **现场细节**：刚从余杭纺织厂辞掉夜班回村带娃的丽萍（`h05`）在竹棚灯下编着半只蔑竹花篮。
   - **玩家操作**：从善水公账拨付首批本村护水岗位薪资（消耗 **`tokens -2`**），向丽萍发放**「龙坞水源地巡山护水员」红袖标与巡查记录簿**（结算 **`warmth +1`**），让留守母亲在家门口体面挣钱、守护山林。

### 阶段二：2017 冬 · 重返 `LW-N1` 二次复测（动作 `retest_water`）
- 三处巡查全部办妥后，雨声渐歇，画面浮现四季流转字幕：`「四十三户停药履约 · 第七百三十天 · 2017 年冬」`，环境光切换为冬日晴朗晨光，竹林地表由焦黄裸土恢复为青翠林下草灌（对齐 `demos/qingshan-landmarks` 龙坞水库后期模型）。
- 玩家走下石阶回到 **`LW-N1` 北溪入库口**，老茶农早已捧着 2015 年那份泛黄的基线监测单等候：
  - 玩家舀起一瓶 2017 年冬库水，与案头 2015 年留样照片并排比色——水体由浑浊青灰转为清亮微碧，氨氮指标大幅回落！
  - 加盖 **`复测改善`** 印章：结算 **`clarity +32`（`20 → 52`，稳步跨入Ⅲ类并逼近Ⅱ类清流）**。老茶农泡开新茶：*“等了快三年，茶汤里的土腥涩气总算退干净了！”*
- **尾声伏笔**：返程山路上，一位背着传统手工艺速写本的设计师正驻足仰望漏雨的**东坞旧礼堂**（引出 `06`），而废弃**东坞小学**院门前也停下了自然教育团队的测绘车（引出 `07`）。

---

## 三、规则脚本（`rules.gd`）设计规范

```gdscript
extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {
	"xiaolin_mode": "",
	"chen_mode": "",
	"liping_hired": false,
	"retested": false,
	"done": false
}

static func available(state: Dictionary) -> Array:
	var r: Dictionary = state["tasks"]["spring_thunder"]
	if r["done"]:
		return []
	var ops: Array = []
	if String(r["xiaolin_mode"]).is_empty():
		ops.append("patrol_xiaolin")
	if String(r["chen_mode"]).is_empty():
		ops.append("settle_chen_loan")
	if not r["liping_hired"]:
		ops.append("hire_liping")
	if ops.is_empty():
		return ["retest_water"]
	return ops
```

- **数值安全校验**：进入本任务前 `shanshui_ledger` 已确保 `tokens >= 33`（即便玩家在二维图集升级了部分春季节点，规则在扣减前校验 `tx.state["tokens"] >= 2`）；`clarity` 由 `20` 增至 `52`（落在 `0–100` 合法区间）。

---

## 四、`task.json` 标准配置与验收矩阵

```json
{
  "id": "spring_thunder",
  "order": 5,
  "scene": "spring_thunder.tscn",
  "rules": "rules.gd",
  "sites": ["lake"],
  "requires": {
    "patrol_xiaolin": ["shanshui_ledger"],
    "settle_chen_loan": ["shanshui_ledger"],
    "hire_liping": ["shanshui_ledger"],
    "retest_water": ["shanshui_ledger"]
  },
  "map_pin": {
    "point": [3320, 1080],
    "avatar": "assets/portraits/xiaolin_avatar.webp",
    "title": "春雷夜巡 · 四十三户",
    "subtitle": "夜雨托底 · 500亩停药 · 三年复测",
    "who": "北坡竹农 · 小林、陈家大户与丽萍",
    "place": "北坡毛竹林 / 龙坞水库 LW-N1",
    "summary": "2016 年惊蛰春雷将至，停药头一年的生计压力到了临界点。带上善水公账夜巡北坡，为困难竹农兜底学费、化解农机贷并聘请本村护水员，守住 500 亩核心区，静待三年后的库岸复测。",
    "objectives": [
      {"requires": "shanshui_ledger", "text": "完成旧文化礼堂善水基金 33 万元公账入账"},
      {"key": "liping_hired", "text": "在春雷夜巡中妥善安顿小林学费、陈家贷款，并聘请丽萍担任巡山护水员"},
      {"key": "done", "text": "三年期满重返 LW-N1 水口完成二次取水比色，见证龙坞库水回清"}
    ],
    "enter_label": "提灯夜巡",
    "resume_label": "继续巡山",
    "revisit_label": "回看复测单"
  },
  "advice": {
    "text": "请先在旧文化礼堂办妥「善水基金」首笔 33 万元公账，手里有了真金白银才能上山为农户兜底。"
  },
  "fixtures": {
    "ready": {
      "clarity": 20,
      "warmth": 41,
      "tokens": 33,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "shanshui_ledger": {"evidence_placed": true, "items_checked": 3, "done": true}
      }
    },
    "ready_retest": {
      "clarity": 20,
      "warmth": 49,
      "tokens": 27,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "shanshui_ledger": {"evidence_placed": true, "items_checked": 3, "done": true},
        "spring_thunder": {"xiaolin_mode": "assist", "chen_mode": "charter_fleet", "liping_hired": true}
      }
    },
    "done": {
      "clarity": 52,
      "warmth": 49,
      "tokens": 27,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "shanshui_ledger": {"evidence_placed": true, "items_checked": 3, "done": true},
        "spring_thunder": {"xiaolin_mode": "assist", "chen_mode": "charter_fleet", "liping_hired": true, "retested": true, "done": true}
      }
    }
  }
}
```
