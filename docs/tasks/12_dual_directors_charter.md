# 任务 12：`dual_directors_charter` — 双总监与萤火虫校车｜未来乡村定型

| 字段 | 配置值 |
| :--- | :--- |
| **任务 ID** | `dual_directors_charter`（目录：`game/tasks/dual_directors_charter/`） |
| **所属幕次** | 第三幕 · 远《萤火虫与校车》收束高潮（2024 – 2025 夏 · 门控四） |
| **前置条件 (`requires`)** | **硬门控（双线汇合）**：`["viral_weekend", "longwuli_home"]` 全部 `done` |
| **解锁后续** | 结束第三幕，解锁终幕大结局 `13_five_villages_river` |
| **注册地点 (`sites`)** | `["school", "library", "nature"]`（青山学堂木伞始发站 · 融设计图书馆 · 自然学校联席） |
| **关键人物** | 自然学校校长（**环境顾问**）、张设计师（**美学顾问**）、**陈家大户（`h03`）**、**小林大女儿（`h02`）**、**阿杰（`h08`）** |
| **核心数值结算** | 善水二期 800 亩扩面配套 **`tokens -5`**（`49 → 44`）；全域Ⅰ类生态巅峰与穹宇萤同步闪耀 **`clarity +8`**（`88 → 96`）；社区共治圆满 **`warmth +2`**（`98 → 100`） |

---

## 一、青山村真实史料依据与叙事定位

### 1.1 历史依据
- **「环境顾问 + 美学顾问」双顾问把关制度**：青山村在长期实践中沉淀出全国独树一帜的专业共治机制——由**青山自然学校团队担任“环境顾问”**（负责水源水质、生物多样性评估及入驻项目环保一票否决），由**融设计图书馆团队担任“美学顾问”**（负责村落公共建筑、导视系统与民居外立面的在地风貌把关，杜绝千村一面的城市化贴皮与刺眼霓虹）。
- **善水基金信托二期（+800 余亩山林）**：继首期 500 余亩核心汇水区见效后，善水基金启动二期信托扩容，将周边另外 **800 余亩**山林纳入生态保护，实现水源涵养林连片成网。
- **石扶梯「穹宇萤」同步发光生态奇观**：龙坞水库及石扶梯区域记录到 9 种野生哺乳动物、13 种鸟类，并在夏夜溪谷重现成片**同步明灭发光**的国家珍稀物种**穹宇萤（*Pygoluciola qingyu*）**——这种对水质（Ⅰ类清流）、土壤湿度及暗夜无光污染要求极苛刻的生灵，成为青山村十年治水最有生命力的自然勋章。

### 1.2 叙事定位
第三幕的诗意高潮与制度收束。如果十年前驻村员离开，村子可能还会退回老路；而今天通过确立**双顾问章程**与**二期 800 亩扩面**，个人奔走正式升华为**“人走制度在”**的长效治理，并在漫谷同步闪烁的萤火虫微光中迎来全剧最静谧动人的视觉高潮。

---

## 二、3D 现场布局与三步核心操作

### 2.1 场景推进（黄昏联席议事台 → 夏夜青山学堂校车 → 石扶梯暗夜静音溪谷）
1. **善水二期 800 亩签约 · 昔日反对者的转身（动作 `expand_phase_two`）**
   - 黄昏时分的青山学堂连廊下，当年在春雷夜攥着 3 万元贷款单抗拒停药的**陈家大户（`h03`）**，如今主动带着后山十几户林农走上台前：
     > “头一期五百亩刚签那会儿，我还当你们是城里人瞎折腾。这几年水清了，我家竹笋贴上‘善水源头生态笋’标牌比从前化肥催出来的多卖四成！二期这八百亩山林，算我老陈头一个报名！”
   - 玩家核对《善水基金信托二期 800 亩扩面图》并拨付配套管护启动金（`tokens -5`）。
2. **联署《青山村环境与美学双顾问治理章程》（动作 `sign_directors`）**
   - 桌案左右分别摊开环境顾问（青山自然学校）与美学顾问（融设计图书馆）的职责印鉴，玩家将两套把关规则正式载入村规民约：
     - **环境顾问印**：凡涉水涉林及商业接待项目，须经水质负荷与暗夜生物多样性核准，永久承继生态一票否决权；
     - **美学顾问印**：凡公共建筑、店招导视与老宅改造，须沿用竹、木、夯土、青瓦等在地肌理，严控夜间高色温眩光。
3. **夏夜静音互动 ·《萤火虫与校车》（动作 `watch_fireflies`）**
   - 夜幕低垂，涂着水墨山谷纹样的**青山研学共乘校车**（由阿杰与周嫂协同调度）稳稳停在青山学堂木伞下，接上本村孩童与夜学访客驶抵石扶梯溪谷外围无灯步道口，由已成长为青年自然导师的**小林大女儿**带队步入溪畔。
   - **沉浸式静音交互（「熄灭所有光源，静候五秒」）**：
     - 界面浮现极简纸签提示：*“请按 `[Space]` 或轻触屏幕关掉手电与屏幕微光，把夏夜还给溪谷。”*
     - 玩家熄灯后，环境音仅余潺潺溪水与清脆蛙鸣；3 秒静默后，竹林溪石间亮起第一点黄绿微光，紧接着成百上千只**穹宇萤**以奇妙的同频呼吸节律**同步明灭闪烁**（GPU 粒子与柔和辉光着色器），如一条流动的银河铺满山谷。
   - 驻村手记自动翻开新页，以手写体落笔：**`「龙坞水质稳居国家Ⅰ类（96），同步发光穹宇萤重现石扶梯溪谷，善水二期八百亩合拢」`**。

---

## 三、`task.json` 标准配置与验收矩阵

```json
{
  "id": "dual_directors_charter",
  "order": 12,
  "scene": "dual_directors_charter.tscn",
  "rules": "rules.gd",
  "sites": ["school", "library", "nature"],
  "requires": {
    "expand_phase_two": ["viral_weekend", "longwuli_home"],
    "sign_directors": ["viral_weekend", "longwuli_home"],
    "watch_fireflies": ["viral_weekend", "longwuli_home"]
  },
  "map_pin": {
    "point": [2245, 1635],
    "avatar": "assets/portraits/firefly_guide_avatar.webp",
    "title": "双总监与萤火虫校车",
    "subtitle": "双顾问立制 · 二期800亩 · 穹宇萤星海",
    "who": "环境与美学双顾问 · 陈家大户 · 小林女儿",
    "place": "青山学堂 / 融设计图书馆 / 石扶梯暗夜溪谷",
    "summary": "经受住流量冲击与新老磨合后，陈家大户主动领衔善水基金二期 800 亩山林扩面，融设计图书馆与青山自然学校正式联署「美学+环境」双顾问长效章程。搭上夏夜校车走进无灯溪谷，关掉手电，静候绝迹多年的同步发光穹宇萤。",
    "objectives": [
      {"requires": "viral_weekend", "text": "在爆红周末守住龙坞库岸与石扶梯溪谷生态红线"},
      {"requires": "longwuli_home", "text": "完成龙坞里新老村民融合与绿水公司职业经理人聘任"},
      {"key": "phase_two_expanded", "text": "与带头报名的陈家大户核定善水基金二期 800 亩山林扩面管护"},
      {"key": "directors_signed", "text": "联署确立自然学校（环境顾问）与融设计图书馆（美学顾问）双把关章程"},
      {"key": "done", "text": "乘夜学共乘校车赴石扶梯静音溪谷熄灯守候，记录穹宇萤同步发光奇观"}
    ],
    "enter_label": "出席联席议事",
    "resume_label": "继续行程",
    "revisit_label": "重看夏夜萤谷"
  },
  "advice": {
    "text": "需同时完成「爆红周末的刹车」与「龙坞里的晚饭」，兼顾生态底线与社区共融后方可定型长效章程。"
  },
  "fixtures": {
    "ready": {
      "clarity": 88,
      "warmth": 98,
      "tokens": 49,
      "nextRebate": 8,
      "vetoes": 1,
      "spring": true,
      "tasks": {
        "viral_weekend": {"crisis_inspected": true, "ajie_guided": true, "ajie_mode": "appointment_guide", "resolution": "cast_veto", "done": true},
        "longwuli_home": {"frictions_resolved": true, "dinner_shared": true, "done": true}
      }
    },
    "done": {
      "clarity": 96,
      "warmth": 100,
      "tokens": 44,
      "nextRebate": 8,
      "vetoes": 1,
      "spring": true,
      "tasks": {
        "viral_weekend": {"crisis_inspected": true, "ajie_guided": true, "ajie_mode": "appointment_guide", "resolution": "cast_veto", "done": true},
        "longwuli_home": {"frictions_resolved": true, "dinner_shared": true, "done": true},
        "dual_directors_charter": {"phase_two_expanded": true, "directors_signed": true, "done": true}
      }
    }
  }
}
```
