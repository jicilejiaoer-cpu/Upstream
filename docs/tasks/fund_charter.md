# 任务三：《竹坡第一印》· 王家走访与托付第一片竹林（`fund_charter`）

## 1. 任务入口与地图发布
- 在全景走访图（`village_hub`）的竹坡位置，通过通用清单声明 `map_pin`（`TaskLink.map_pins()`）以 **2D 水墨风格人物头像 + 朱红感叹号 `!`** 发布任务（等待老陈前置时切为 `…`，完成后切为松绿 `✓`）。
- 点击头像弹出 **任务详情与目标单**（`FieldTaskCard`），展示任务背景、人物/地点、实时勾选目标列表及婉拒/前置提示，点「登门走访 / 继续走访 / 回访老樟树」即可直接进入 3D 现场。

## 2. 3D 角色、屋中线索与剧情分支
- **4 位带关节动画的 3D 角色**（Blender 5.2 建模导出 + `character_rig.gd` 驱动坐/站姿态、呼吸、眉眼、点头、摇头拒签、指账、拱手与鼓掌）：
  - `wang_kangyun.glb`（首户王康云）、`fieldworker_npc.glb`（驻村人员）、`villager_rep.glb`（村民代表）、`trust_witness.glb`（公益信托见证人）。
- **王家旧屋 4 处可探索 3D 线索**（点击 3D 物件或左上角线索条均可察看）：
  1. **半空除草剂桶与嫩冬笋篮**（`clue_herbicide_basket.glb`）：桶身贴手写「今年少打半遍」，揭示王康云其实护水，只怕停药后杂草砍不动与减产。
  2. **孙女开春寄宿学费单**（`clue_tuition_slip.glb`）：1,600 元学费单与 1,840 元卖笋收条，揭示开春急需现钱的紧要关口。
  3. **缠布条的旧竹山砍刀与补丁背心**（`clue_billhook_vest.glb`）：揭示他反感空口画饼，死守祖传林权绝不卖山。
  4. **茶盏下压着的 Ⅳ 类水质告示**（`clue_water_notice.glb`）：自家也喝苦水，但怕独自带头签字背锅。
- **多轮互动对话与三条走向**：
  - **遭到拒绝（合账闭门）**：未摸清实情且反复强催，王康云摇头拒签（`refuse_close`），通过 `TaskLink.submit("refuse")` 持久化 `stance = "refused"`。不卡死：可留在屋里察看线索后重新开口，也可返回村图后再登门（王康云会记住上回冲突）。
  - **勉强应承**：按规矩讲清条款但未体谅具体难处，留记后按基础结算（烟火保持 `35`）。
  - **推心置腹（额外烟火 `+6`）**：结合屋中线索设身处地回应学费、林权证与村口公开立契，在老樟树下请王康云亲自向乡亲现身说法；落印完成时额外获得 **青山烟火 `+6`（`35 → 41`）**。

## 3. 规则、资金归属与凭据约定
- 委托契明确写明委托标的为 **林地承包经营权**，以及 **每年不低于原先竹林经营收益的生态补偿**。
- **资金归属**：本任务签约前后资金余额（`tokens`）**严格不变**（无论 0、8 还是 33 均保持原值）；首笔 33 万元启动资金归任务四（善水基金礼堂建账）。
- 盖印沿用现有 `spring = true`、`vetoes = 2` 规则与 `requires: {"seal": ["chen_accounts"]}`，龙坞水库取样（`reservoir_sample`）保持可选。
- 完成后手记明确留记 `王家带头签约，竹林纳入护水管理`，委托契作为任务四善水基金礼堂查账凭据，且禁止重复签约。

## 4. 本地验证与演练命令

```sh
# 1. 无窗口导入素材
godot --headless --path game --editor --import

# 2. 契约、任务三全链路、全景图与转场测试
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/fund_charter_test.gd
godot --headless --path game --script res://tests/village_hub_test.gd
godot --headless --path game --script res://tests/field_arrival_test.gd
godot --headless --path game --script res://tests/field_records_test.gd
godot --headless --path game --script res://tests/chapter_map_test.gd

# 3. 预设演练（refused / partial / ready / empathy_ready / funded_ready / done / done_funded）
godot --path game --script res://tests/task_preview.gd -- fund_charter empathy_ready
```
