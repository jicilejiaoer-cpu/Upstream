# 任务 04：`shanshui_ledger` — 善水基金｜礼堂里的第一笔公账

| 字段 | 配置值 |
| :--- | :--- |
| **任务 ID** | `shanshui_ledger`（目录：`game/tasks/shanshui_ledger/`） |
| **所属幕次** | 第一幕 · 水《四十三道门槛》（2015 年秋 · 门控一） |
| **协作台任务 ID** | `task-146a2892-5b8d-4bcb-8d27-0b7229592c93`（待认领，三项前置齐备后开工） |
| **前置条件 (`requires`)** | **硬门控（三证合一）**：`["chen_accounts", "reservoir_sample", "fund_charter"]` 全部 `done` |
| **解锁后续** | 硬前置 `05_spring_thunder`；激活春季节点建设资金池（`COST = 2`） |
| **注册地点 (`sites`)** | `["hall"]`（村委旁旧文化礼堂 · 门边公开账桌） |
| **关键人物** | 村委记账员、公益信托见证代表（万向信托）、老陈、王康云、门外探头查账的村民 |
| **核心数值结算** | **`tokens +33`**（首期 33 万元慈善信托启动资金一次性入账）；`clarity` 与 `warmth` 保持原值 |

---

## 一、青山村真实史料依据与叙事定位

### 1.1 历史依据
2015 年下半年，大自然保护协会（TNC）联合**万向信托**、**阿里巴巴公益基金会**等伙伴，在杭州余杭青山村正式落地国内首单水基金信托——**「万向信托·中国自然保护公益信托」（龙坞善水基金）**，首期注入 **33 万元**启动资金，专项用于龙坞水库上游汇水区水源地保护及参与流转农户的生态补偿与人工抚育劳务支出，并实行严格的专户核算与村务公开。
- **史料出处**：[TNC 青山村项目说明](https://www.tnc.org.cn/content/details33_933.html) · [2015 年万向信托负责人采访](https://finance.sina.cn/stock/jdts/2015-12-04/detail-ifxmihae8940981.d.html?vt=4) · [王康云与驻村团队回忆](https://m.thepaper.cn/newsDetail_forward_2042947)。
- **建筑依据**：采用 `old_qingshan` 中**村委旁旧文化礼堂**（砖混会堂、门廊石阶与手写木框宣传栏）三维资产；旧礼堂在现实中于 2024 年原址重建为新文化礼堂（承接终幕任务 `13`），两场礼堂议事形成跨越十年的空间呼应。

### 1.2 叙事定位
第一幕的**第一道汇合门控**。前面三次走访回答了“水从哪儿脏（`02`）”、“护水要花多少钱（`01`）”、“谁肯第一个托付竹山（`03`）”；本任务回答乡亲最关心的一句话——**“开头头一年的真金白银，到底从哪儿来、由谁管？”**

---

## 二、3D 现场布局与四步玩家操作

### 2.1 空间布置（把账桌摆在礼堂门边）
沿用旧文化礼堂砖墙、水磨石地面、木长条凳与门外宣传栏。特意将记账长桌设在**敞开的礼堂大门内侧**，让站在石阶外的村民也能探头看清每一页凭单，体现“阳光公账”的乡建质感。

### 2.2 四步核心交互流程
1. **进门迎询（建立公信力压力）**
   - 玩家操控驻村员踏上石阶走进旧文化礼堂，门边木凳挪动，竹农探头追问：*“王老哥按了手印，老陈也贴了工钱标准，可这竹山要慢慢养，头一年的保底钱和割草工钱到底落没落袋？”*
   - 门口宣传栏上仅贴着一张手写《善水基金首笔公账核验通知》，村委记账员将线装《善水基金公账》转向玩家。
2. **拼合三次走访实证（3D 案头俯视归档，动作 `place_evidence`）**
   - 桌案左侧摊开《龙坞水库上游汇水区手绘草图》与三处卷宗卡槽，玩家需将手记带入的三份实物逐一对位摆好（支持拖拽与点选；轻点可阅读手写批注；放错位置温和提示并允许拿起重放）：
     - **老陈确认账页（来自 `01`）** → 夹入 **`「护林生计与除草工价卷」`**；
     - **库岸 `LW-N1` 取样监测单（来自 `02`）** → 压在汇水草图 **`北溪入库口取样点`** 旁；
     - **王家竹林委托契（来自 `03`）** → 摆放在汇水草图 **`上游北坡竹林区`** 旁。
   - 三证归位后，触发一段细腻特写：驻村员指尖沿草图从北坡王家竹林顺溪沟划向 `LW-N1` 入库口，再连到老陈的工钱标准，直观串起“上游护林—中游测水—下游受益”的完整证据链。
3. **逐项核对公账要素并盖收讫印（动作 `seal_ledger`）**
   - 右侧红皮线装《善水基金公账》翻至第一页，玩家逐一点按核验四项核心条目（打钩确认）：
     - **来款方**：`万向信托 · 中国自然保护公益信托`（首期资助伙伴：阿里巴巴公益基金会）
     - **收款专户**：`青山村善水基金专户`
     - **入账金额**：`人民币 叁拾叁万元整（¥330,000 · 折 33 枚善水筹码）`
     - **资金用途与监督**：`专项用于龙坞水源地竹林生态补偿与人工除草抚育；生态底线由科学顾问保留一票否决权`
   - 四项核验无误后，拿起桌面木柄公章，长按（鼠标/触屏/空格）在公账首行加盖朱红 **`收讫入账`** 印（中途松手进度归零可重按）。
4. **张榜公示与返回村图演出**
   - 门外宣传栏同步贴出首张《善水基金收支公示榜（第 1 期）》，围观村民点头散去；三份走访材料仍留案头供随时翻阅。
   - 调用 `TaskLink.leave()` 返回全景村图：**3 枚靛青筹码（各记 10 万）与 3 枚赭黄筹码（各记 1 万）**依次飞入右上角资金栏，手记公账页新增明细：`「龙坞水源保护启动捐赠 +33 万元」`。
   - **离场伏笔**：村口小卖部周嫂捎来口信——开春惊蛰雷雨将至，北坡还有几十户竹林紧挨着水沟，小林家和陈家大户这两晚动静反常，引出任务 `05_spring_thunder`。

---

## 三、规则脚本（`rules.gd`）与异常防呆规范

### 3.1 状态字段与结算逻辑
- `INITIAL_RECORD`：
  ```gdscript
  const INITIAL_RECORD := {
      "evidence_placed": false,
      "items_checked": 0,
      "done": false
  }
  ```
- **动作与结算顺序**：
  - `"place_evidence"`：标记 `tx.mark("evidence_placed")`，记录 `tx.note("items_checked", 3)`；不改全局数值，支持放好三证后中途退出续办。
  - `"seal_ledger"`（须 `evidence_placed == true`）：
    1. `tx.mark("done")`
    2. `tx.add_progress("tokens", 33)`（注意：使用 `add_progress` 增量入账 `+33`，而非硬写覆盖，确保已有演练余额如 `6` 入账后准确变为 `39`，零余额入账后为 `33`！）
    3. `tx.cue("shanshui_funded", {"amount": 33})`
- **缺证进场优雅降级**：若玩家从其它调试入口在三项前置未齐时进入礼堂，保留礼堂空间自由参观，案头缺失槽位以虚线框明确写出所缺凭据名称（如*“尚缺：龙坞水库 LW-N1 水样基线监测单”*），绝不黑屏或报错。

---

## 四、`task.json` 标准配置与验收矩阵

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
    "summary": "老陈的账页算清了护林工钱，库岸瓶签标出了来水口，王家契书落下了第一户手印。去旧文化礼堂把三份实证归档核验，将善水基金首笔 33 万元启动捐赠正式记入公账。",
    "objectives": [
      {"requires": "chen_accounts", "text": "办妥塔边市场老陈账桌，取得护林生计核算页"},
      {"requires": "reservoir_sample", "text": "办妥龙坞库岸取样，取得 LW-N1 基线监测单"},
      {"requires": "fund_charter", "text": "办妥王家竹坡走访，取得第一份林权委托契"},
      {"key": "evidence_placed", "text": "在礼堂长桌将三份走访凭据对位归入汇水草图卷宗"},
      {"key": "done", "text": "核对万向信托 33 万元来款条目并加盖公账收讫印"}
    ],
    "enter_label": "走进礼堂",
    "resume_label": "继续核账",
    "revisit_label": "重翻公账"
  },
  "advice": {
    "text": "礼堂立账须三证齐备：请先完成老陈账桌、龙坞库岸取样与王家竹坡立契。"
  },
  "fixtures": {
    "missing_sample": {
      "warmth": 41,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "chen_accounts": {"compensation": true, "work_note": true, "done": true},
        "fund_charter": {"pledged": true, "done": true, "empathy": 3, "stance": "empathetic"}
      }
    },
    "ready": {
      "warmth": 41,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "chen_accounts": {"compensation": true, "work_note": true, "done": true},
        "reservoir_sample": {"sampled": true, "spot": "LW-N1", "done": true},
        "fund_charter": {"pledged": true, "done": true, "empathy": 3, "stance": "empathetic"}
      }
    },
    "partial": {
      "warmth": 41,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "chen_accounts": {"compensation": true, "work_note": true, "done": true},
        "reservoir_sample": {"sampled": true, "spot": "LW-N1", "done": true},
        "fund_charter": {"pledged": true, "done": true, "empathy": 3, "stance": "empathetic"},
        "shanshui_ledger": {"evidence_placed": true, "items_checked": 3}
      }
    },
    "done": {
      "warmth": 41,
      "tokens": 33,
      "vetoes": 2,
      "spring": true,
      "tasks": {
        "chen_accounts": {"compensation": true, "work_note": true, "done": true},
        "reservoir_sample": {"sampled": true, "spot": "LW-N1", "done": true},
        "fund_charter": {"pledged": true, "done": true, "empathy": 3, "stance": "empathetic"},
        "shanshui_ledger": {"evidence_placed": true, "items_checked": 3, "done": true}
      }
    }
  }
}
```

### 自动化测试必测项（`game/tests/shanshui_ledger_test.gd`）
1. 三种“各缺一项前置”（缺 `chen_accounts` / 缺 `reservoir_sample` / 缺 `fund_charter`）时 `entry.available` 为空，无法提交入账。
2. 三证齐备进场后提交 `place_evidence` 中途离开，重进时三份凭据保持在位。
3. 零余额与非零初始余额（如 `tokens = 6`）下提交 `seal_ledger`，分别精确变为 `33` 与 `39`；连点、重启与回访不产生重复流水；`clarity` 与 `warmth` 严格不变。
