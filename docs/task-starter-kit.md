# 任务开发启动样板（Task Starter Kit）

> 本文档面向并行开发 **04–13 号主线任务** 的 AI 与开发者，提供开箱即用的最小目录骨架、场景节点树、GDScript 模板、10 项无头测试模板以及 Blender 一行命令。直接复制修改 `<id>` 即可开工，无需从零摸索。
>
> 配套阅读：[代理工作规则](../game/tasks/AGENTS.md) · [村图坐标与 cue 词汇表](cue-and-map-registry.md) · [TaskLink 契约手册](task-link.md)

---

## 1. 标准任务包目录结构

```text
game/tasks/<id>/
  task.json                # 任务清单（含 map_pin、reveal_after、fixtures、keepsake）
  rules.gd                 # 静态纯规则（INITIAL_RECORD / available / apply）
  <id>.tscn                # 唯一现场场景（组装公共组件栈）
  <id>.gd                  # 现场主控脚本（制表符缩进）
  assets/
    <npc>_avatar.webp      # 320×320 圆形水墨头像（portrait_badge.py 生成）
    <npc>.glb              # 48 骨骼 MakeHuman NPC（npc_builder.py 生成，≤ 4 MB）
    <scene>.glb            # 场景模型（可选，≤ 12 MB）
    ...                    # 本任务独有贴图/纸页/专有音效（勿复制共享材质或公共 WAV）
game/tests/<id>_test.gd    # 10 项自动化无头测试
```

---

## 2. 模板 A：`task.json`（含分阶段显隐与信物）

将 `<id>`、坐标 `point` 和 `reveal_after` 替换为 [cue-and-map-registry.md](cue-and-map-registry.md) 中的权威值：

```json
{
  "id": "shanshui_ledger",
  "order": 4,
  "scene": "shanshui_ledger.tscn",
  "sites": ["hall"],
  "rules": "rules.gd",
  "requires": {
    "approve": ["chen_accounts", "reservoir_sample", "fund_charter"]
  },
  "map_pin": {
    "point": [1540, 1490],
    "reveal_after": ["chen_accounts", "reservoir_sample", "fund_charter"],
    "reveal_on_spring": false,
    "avatar": "assets/director_avatar.webp",
    "title": "善水第一笔公账",
    "subtitle": "筹码 · 旧礼堂 · 信托启动",
    "who": "村委主任",
    "place": "村委旁旧文化礼堂",
    "summary": "三项凭据已齐，走进旧礼堂核对首笔 33 万慈善信托资金与分账章程。",
    "objectives": [
      {"key": "checked", "text": "核对核算账页、水样报告与王家首印"},
      {"key": "done", "text": "长按盖印启封公账，到账善水启动筹码"}
    ],
    "enter_label": "前往礼堂",
    "resume_label": "继续查账",
    "revisit_label": "回看公账"
  },
  "keepsake": {
    "id": "shanshui_first_ledger",
    "title": "善水基金第一笔公账",
    "subtitle": "2015 年冬 · 三证合一 · 33 万信托启动款",
    "unlock_key": "done",
    "summary": "核算账页、LW-N1 水样单与王家首印齐备，善水基金正式落地青山村。"
  },
  "fixtures": {
    "ready": {
      "warmth": 35,
      "tasks": {
        "chen_accounts": {"compensation": true, "work_note": true, "done": true},
        "reservoir_sample": {"sampled": true, "spot": "LW-N1", "done": true},
        "fund_charter": {"pledged": true, "done": true}
      }
    },
    "done": {
      "warmth": 39,
      "tokens": 33,
      "tasks": {
        "shanshui_ledger": {"checked": true, "done": true}
      }
    }
  }
}
```

---

## 3. 模板 B：`rules.gd`（含 `warmth == -1` 防护与标准 `cue`）

```gdscript
extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"checked": false, "choice": "", "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["shanshui_ledger"]
	if task["done"]:
		return []
	return ["approve"] if task["checked"] else ["check"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "check":
		tx.mark("checked")
		tx.note("choice", String(tx.args.get("choice", "standard")))
		return
	if op == "approve":
		tx.mark("done")
		tx.add_progress("tokens", 33)
		# 红线：warmth == -1 时不能调 add_progress，否则整笔结算作废
		if int(tx.state.get("warmth", -1)) >= 0:
			tx.add_progress("warmth", 4)
		tx.cue("shanshui_funded", {"tokens": 33})
```

---

## 4. 模板 C：可漫游 3D 任务场景骨架（`.tscn` 树 + `.gd`）

### 推荐节点层级

```text
Root (Node3D, script = res://tasks/<id>/<id>.gd)
├── Env (instance: res://components/field_env/env_daylight_spring.tscn)
├── Stage (Node3D)                        # 地形、建筑、道具与 NPC
│   ├── Targets (Node3D)                  # FieldRoamController 自动挂热点与落脚光环
│   └── NpcRoot (instance: assets/<npc>.glb)
├── Fieldworker (instance: res://characters/fieldworker/fieldworker.tscn)
├── Camera3D
├── Roam (Node, script = res://components/field_visit/roam_controller.gd)
└── HudLayer (CanvasLayer, layer = 10)
    └── HUD (Control, full_rect, mouse_filter = 2, theme = task_theme.tres)
        ├── WorldPins (Control, full_rect, mouse_filter = 2)
        ├── InteractionHUD (instance: res://components/field_visit/interaction_hud.tscn)
        ├── MeterStrip (instance: res://components/field_visit/meter_strip.tscn)
        ├── TopRightActions (instance: res://components/field_visit/top_right_actions.tscn)
        ├── JournalDrawer (instance: res://components/field_visit/journal_drawer.tscn)
        ├── HoldSealDock (instance: res://components/field_visit/hold_seal_dock.tscn)
        └── DialogueOverlay (instance: res://components/field_dialogue/dialogue_overlay.tscn)
```

> **Z-Order 顺序**：`DialogueOverlay` 放在 `HudLayer/HUD` 最末或 `HoldSealDock` 正下方（`HoldSealDock` 在右下角 `bottom -218..-296` 与对话字幕区错开），两者不会互遮。

### 现场主控脚本骨架（`<id>.gd`）

```gdscript
extends Node3D

const TASK := "shanshui_ledger"

@onready var player: Fieldworker = $Fieldworker
@onready var cam: Camera3D = $Camera3D
@onready var roam: FieldRoamController = $Roam
@onready var world_pins: Control = $HudLayer/HUD/WorldPins
@onready var targets: Node3D = $Stage/Targets
@onready var interaction_hud: FieldInteractionHUD = $HudLayer/HUD/InteractionHUD
@onready var meter_strip: FieldMeterStrip = $HudLayer/HUD/MeterStrip
@onready var top_actions: FieldTopRightActions = $HudLayer/HUD/TopRightActions
@onready var journal: FieldJournalDrawer = $HudLayer/HUD/JournalDrawer
@onready var seal_dock: FieldHoldSealDock = $HudLayer/HUD/HoldSealDock
@onready var dialogue: FieldDialogueOverlay = $HudLayer/HUD/DialogueOverlay

var entry: Dictionary = {}
var _npc_rig: FieldNpcRig
var _ambience: AudioStreamPlayer
var _sfx_stamp: AudioStreamPlayer


func _ready() -> void:
	entry = TaskLink.entry(TASK)

	# 1. 绑定右上角 A1 图标（手记 + 村图）与标准抽屉
	top_actions.set_map_back_text(String(entry.get("back", "")))
	top_actions.map_requested.connect(_leave_task)
	journal.bind_top_actions(top_actions)
	journal.shortcut_pressed.connect(func(sid: String) -> void:
		top_actions.set_journal_open(false)
		roam.approach_hotspot(sid, true)
	)

	# 2. 绑定统一水墨对话与长按盖印条
	dialogue.choice_selected.connect(_on_choice)
	dialogue.advance_requested.connect(_on_advance)
	seal_dock.hold_completed.connect(_on_seal_completed)
	seal_dock.hold_cancelled.connect(func(_n: int) -> void:
		dialogue.show_beat("村委主任", "落印要按稳，莫急着松手。", [], {"capture_confirm_keys": false})
	)

	# 3. 绑定 3D 漫游控制器（传入 dialogue 自动避让底部互动提示）、NPC 骨骼与共享音效
	roam.setup(player, cam, world_pins, targets, _ground_y, _is_walkable, Rect2i(-16, -16, 32, 32), 0.5, interaction_hud, dialogue)
	roam.hotspot_arrived.connect(_on_hotspot_arrived)
	roam.register_hotspot("desk", Vector3(0.0, 1.0, 0.0), Vector2(0.0, 1.8), "礼堂公账案", {
		"primary": true,
		"focus_eye": Vector3(0.0, 1.9, 1.7),
		"focus_look": Vector3(0.0, 0.9, 0.0),
		"focus_fov": 42.0,
	})
	roam.teleport(Vector2(0.0, 4.2), 0.0)
	roam.update_camera(1.0)

	var npc_node := get_node_or_null("Stage/NpcRoot") as Node3D
	if npc_node:
		_npc_rig = FieldNpcRig.new(npc_node, &"idle")

	_ambience = FieldAudio.make_player(self, FieldAudio.AMBIENCE_BAMBOO, FieldAudio.AMBIENCE_DB, "Ambience")
	_sfx_stamp = FieldAudio.make_player(self, FieldAudio.SFX_STAMP, FieldAudio.SFX_DB, "StampSfx")
	FieldAudio.play_ambience(_ambience)

	_refresh_hud()


func _refresh_hud() -> void:
	entry = TaskLink.entry(TASK)
	var rec: Dictionary = entry.get("record", {})
	var done := bool(rec.get("done", false))
	meter_strip.set_standard_readings(entry.get("progress", {}), "公账已启封" if done else "")
	journal.set_header("善水第一笔公账", "已完成" if done else "查账中")
	journal.set_steps([
		{"done": bool(rec.get("checked", false)), "text": "核对三项前置凭据"},
		{"done": done, "text": "长按加盖公账启封印"},
	])
	journal.set_shortcuts([{"id": "desk", "label": "前往公账案"}], 1)


func _on_hotspot_arrived(hotspot_id: String) -> void:
	if hotspot_id != "desk":
		return
	var avail: Array = entry.get("available", [])
	if "check" in avail:
		seal_dock.visible = false
		dialogue.show_beat("村委主任", "三份单据都在案上，你先细细核一遍。", [
			{"id": "check", "label": "核对无误，留底归档", "primary": true},
			{"id": "back", "label": "先退一步看看"},
		])
	elif "approve" in avail:
		seal_dock.visible = true
		seal_dock.configure(true, "长按加盖公账启封印")
		dialogue.show_beat("村委主任", "账平据全，按住印章把第一笔公账落定吧。", [
			{"id": "back", "label": "暂且退开"},
		], {"capture_confirm_keys": false})
	else:
		seal_dock.visible = false
		dialogue.show_beat("村委主任", "公账既已启封，往后每笔支出都会公开贴在村口。", [
			{"id": "leave", "label": "返回村图", "primary": true},
		])


func _on_choice(choice_id: String) -> void:
	match choice_id:
		"check":
			if TaskLink.submit("check", {"choice": "standard"}):
				_refresh_hud()
				_on_hotspot_arrived("desk")
		"back":
			seal_dock.visible = false
			dialogue.hide_dialogue()
			roam.exit_focus()
		"leave":
			_leave_task()


func _on_advance() -> void:
	dialogue.hide_dialogue()


func _on_seal_completed() -> void:
	if TaskLink.submit("approve"):
		FieldAudio.play_sfx(_sfx_stamp)
		seal_dock.visible = false
		_refresh_hud()
		dialogue.show_beat("村委主任", "好！三十三万启动款入公账，开春就能动起来了。", [
			{"id": "leave", "label": "带着公账回村图", "primary": true},
		])


func _leave_task() -> void:
	TaskLink.remember("hall")
	TaskLink.leave()


func _ground_y(_x: float, _z: float) -> float:
	return 0.0


func _is_walkable(x: float, z: float) -> bool:
	return absf(x) <= 6.5 and z >= -4.0 and z <= 6.5
```

---

## 5. 模板 D：纯案头 / 2.5D 交互任务要点

不需要驻村员自由走动的案头任务（如 `chen_accounts`），省略 `Fieldworker` 与 `FieldRoamController`，其余 HUD 仍完全复用：
- 环境与布光：实例 `env_daylight_spring.tscn`（或按时段选 `env_rainy_night.tscn` / `env_summer_dusk.tscn`）
- 顶部左右：`FieldMeterStrip` + `FieldTopRightActions` + `FieldJournalDrawer`
- 底部对话：`FieldDialogueOverlay`
- 长按落印：`FieldHoldSealDock`（可见时传 `{"capture_confirm_keys": false}`）
- 纸张材质：`FieldPropKit.paper_mat(tex)`（严禁开启高光反光）

---

## 6. 模板 E：10 项自动化无头测试（`game/tests/<id>_test.gd`）

```gdscript
extends SceneTree
## Headless 10-point regression suite for <id>.
## Run: godot --headless --path game --script res://tests/<id>_test.gd

const TASK := "<id>"
const SCENE := "res://tasks/<id>/<id>.tscn"
const Rules = preload("res://src/sim/chapter_map.gd")

var failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)


func _run() -> void:
	var tmp := DirAccess.create_temp("upstream-" + TASK)
	var dir := tmp.get_current_dir()
	var store := root.get_node("GameStore")
	var visit := root.get_node("OldVisit")
	var prefs := root.get_node("EntryPreferences")
	var link := root.get_node("TaskLink")
	store.save_path = dir.path_join("campaign.json")
	store.map_save_path = dir.path_join("chapter.json")
	store.meta_path = dir.path_join("meta.json")
	visit.save_path = dir.path_join("visits.json")
	prefs.save_path = dir.path_join("prefs.json")
	prefs.reduced_motion = true

	# 1. Seed fixture / fresh & enter
	link.begin(TASK, {"home": ""})
	change_scene_to_file(SCENE)
	await process_frame
	await physics_frame
	var stage := current_scene
	_check(stage != null, "Scene loads cleanly")

	# 2. Verify shared HUD components exist & fit both 1280x800 and 960x600
	var top_actions := stage.find_child("TopRightActions", true, false) as FieldTopRightActions
	var journal := stage.find_child("JournalDrawer", true, false) as FieldJournalDrawer
	var dialogue := stage.find_child("DialogueOverlay", true, false) as FieldDialogueOverlay
	var meter := stage.find_child("MeterStrip", true, false) as FieldMeterStrip
	_check(top_actions != null and journal != null and dialogue != null and meter != null,
		"Scene uses unified TopRightActions, JournalDrawer, MeterStrip and DialogueOverlay")
	for vp_size in [Vector2i(1280, 800), Vector2i(960, 600)]:
		root.size = vp_size
		await process_frame
		_check(root.get_visible_rect().encloses(meter.get_global_rect()), "MeterStrip fits in %s" % [vp_size])
		_check(root.get_visible_rect().encloses(top_actions.get_global_rect()), "TopRightActions fits in %s" % [vp_size])

	# 3. Journal toggle
	top_actions.set_journal_open(true)
	await process_frame
	_check(journal.visible, "Journal opens when top-right icon toggled")
	top_actions.set_journal_open(false)
	await process_frame
	_check(not journal.visible, "Journal closes cleanly")

	# 4. Walk through actions, check hold-seal cancel/complete if applicable, check done state
	# TODO: trigger task-specific hotspots/choices/seal and assert link.snapshot().tasks[TASK].done

	# 5. Clean exit via TaskLink.leave()
	var left := []
	link.left.connect(left.append)
	top_actions.map_button.pressed.emit()
	await process_frame
	_check(left == [TASK], "Top-right map icon leaves cleanly via TaskLink.leave()")

	unload_current_scene()
	for _i in 4:
		await physics_frame
	for f in failures:
		push_error(f)
	if failures.is_empty():
		print("PASS: %s" % TASK)
	quit(0 if failures.is_empty() else 1)
```

---

## 7. 模板 F：Blender 公共管线一行命令

### 生成全新 48 骨骼村民 NPC + 320×320 圆形水墨头像

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --python tools/qingshan/common/npc_builder.py -- \
  --base male_elder \
  --name village_director \
  --out-glb game/tasks/shanshui_ledger/assets/director.glb \
  --out-avatar game/tasks/shanshui_ledger/assets/director_avatar.webp \
  --poses seated \
  --jacket "#253139,#526773,#9ca8aa" \
  --trousers "#242623,#4d514a,#84877d" \
  --hair "#2d2b28,#6b675e,#b6b1a4"
```

可用底模（`--base`）：`male_work`（壮年男村民）、`male_elder`（长者男村民）、`female_young`（青年女村民/设计师）。可用动画组（`--poses`）：`standing` 或 `seated`；调色参数为三段明度十六进制色带 `"暗部,中间调,高光"`。

### 仅重新渲染已有 NPC 的圆形水墨头像

在任务构建脚本中直接调用：

```python
from pathlib import Path
from tools.qingshan.common.portrait_badge import render_headshot, print_paper_badge
raw_png = Path("/tmp/npc_headshot_raw.png")
render_headshot(rig, raw_png, head_z=1.49)
print_paper_badge(raw_png, Path("game/tasks/<id>/assets/<npc>_avatar.webp"))
```

### 构建法线安全的山地 + 毛竹林

```python
import random
from tools.qingshan.common.botany import FoliageBatch, add_heightfield, make_matte_material
add_heightfield(scene, parent, "Hillside", xs, zs, height_fn, ground_mat, uv_scale=0.14)  # 自动处理 g2b 绕序，Godot 法线恒朝 +Y
foliage = FoliageBatch()
foliage.add_moso_bamboo(random.Random(42), x=-6.0, base_y=height_fn(-6.0, -4.0), z=-4.0, mat_culm=culm_mat, mat_node=node_mat, leaf_mats=[leaf_a, leaf_b])
foliage.commit(scene, parent, prefix="Bamboo_")
```

### 发布前检查 Web 端中文字体覆盖率

```sh
python3 tools/qingshan/common/check_web_font.py
```

---

## 8. 实机调优速查表（v2.1 经验沉淀）

- **`FieldPropKit.qingshan_pbr(kind)` 材质观感速查**：
  - `brick`：老青山红砖墙；`plaster`：温暖白灰内墙；`roof`：黛色小青瓦；`timber`：深棕木梁/桌案；`stone`：青石台阶与墙基。
  - `paving` / `footpath`：**均带浓绿青苔草地质感**（适合林下石径/草坪）；需要干燥院坪/黄土地面请用 `earth` 或浅染 `stone`。
  - `forest`：山坡深绿林地；`bark` / `thatch`：树干与茅草棚顶。
- **坐姿 NPC 与 0.78 m 桌案间距**：`npc_builder.py` 的 `seated` 姿态前臂位于 `y ≈ +0.72 m`，摆放于书桌后方时请将 NPC 距桌心后移 `≥ 0.94 m`、抬高 `y + 0.08~0.10 m`，防止前臂穿入桌板。
- **NPC 世界标签高度**：`roam.register_hotspot(...)` 对站立 NPC 建议将锚点设在 `y = 1.92 m`（头顶上方），避免浮动纸标挡住人物面部。
- **WebGL2 NPC 减重**：`npc_builder.py` v2.1 已默认开启 `WEBP` 内嵌贴图压缩并自动封顶贴图分辨率（衣料 ≤ 768 px、皮肤 ≤ 512 px、眉眼 ≤ 256 px），单人 GLB 体积较旧版 PNG 缩减约 60%+。

