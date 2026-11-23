extends Control

signal feedback_played(event: Dictionary)
const Rules = preload("res://src/sim/chapter_map.gd")
const GrowthHUD = preload("res://src/ui/growth_hud.gd")
const Pins = preload("res://src/ui/chapter_map_pins.gd")
const TASK_SCENE := "res://scenes/map_tasks/%s.tscn"
const Art = preload("res://src/ui/chapter_map_art.gd")

@onready var hud: GrowthHUD = $GrowthHUD
@onready var pins: Pins = $Pins
@onready var host: Control = $TaskHost
@onready var shade: ColorRect = $Shade

var catalog: Dictionary
var copy: Dictionary
var state: Dictionary
var spring_view := false
var preview := false
var selected_id := ""
var active_task: Control
var last_control: Control
var atlas: Dictionary
var edition_texture: Texture2D
var feedback_tween: Tween
var pending_investment := ""


func _ready() -> void:
	GameStore.begin_chapter_map()
	catalog = GameStore.content.chapter_map
	copy = catalog["copy"]
	atlas = GameStore.content.chapter_atlas
	state = GameStore.map_display_snapshot()
	spring_view = state["spring"]
	pins.atlas = atlas
	for node: Dictionary in catalog["nodes"]:
		pins.spring_points.append(Vector2(node["anchor"][0], node["anchor"][1]))
	_setup_atlas()
	pins.selected.connect(_select_point)
	pins.landmark_selected.connect(_show_landmark)
	hud.inspect_requested.connect(_inspect)
	hud.switch_requested.connect(_switch_view)
	hud.back_requested.connect(_back)
	%Close.text = copy["close"]
	%Close.pressed.connect(_close_card)
	%Enter.pressed.connect(_confirm_card)
	GameStore.map_feedback_available.connect(_play_next)
	GameStore.map_checkpoint_loaded.connect(_on_checkpoint)
	_refresh()
	_play_next.call_deferred()


func _setup_atlas() -> void:
	var choices: OptionButton = $AtlasTools/Edition
	choices.tooltip_text = copy["atlasEdition"]
	for i in atlas["editions"].size():
		var item: Dictionary = atlas["editions"][i]
		choices.add_item(item["title"])
		if item["id"] == atlas["default"]:
			choices.select(i)
	edition_texture = load(atlas["editions"][choices.selected]["texture"])
	choices.item_selected.connect(func(index: int) -> void:
		edition_texture = load(atlas["editions"][index]["texture"])
		_refresh()
	)
	var landmarks: MenuButton = $AtlasTools/Landmarks
	landmarks.text = copy["landmark"]
	for i in atlas["landmarks"].size():
		landmarks.get_popup().add_item(atlas["landmarks"][i]["name"], i)
	landmarks.get_popup().id_pressed.connect(_show_landmark)
	$AtlasTools/Out.tooltip_text = copy["zoomOut"]
	$AtlasTools/In.tooltip_text = copy["zoomIn"]
	$AtlasTools/Full.text = copy["fullMap"]
	$AtlasTools/Out.pressed.connect(func() -> void: pins.step_zoom(-1, pins.size * 0.5))
	$AtlasTools/In.pressed.connect(func() -> void: pins.step_zoom(1, pins.size * 0.5))
	$AtlasTools/Full.pressed.connect(pins.full_map)
	pins.zoom_changed.connect(_zoom_changed)
	_zoom_changed(1.0)


func _zoom_changed(value: float) -> void:
	$AtlasTools/Scale.text = copy["zoomPercent"] % roundi(value * 100)
	$AtlasTools/Out.disabled = value <= 0.75
	$AtlasTools/In.disabled = value >= 5


func _on_checkpoint() -> void:
	if feedback_tween:
		feedback_tween.kill()
		feedback_tween = null
	hud.highlight(pins.effect, 0.0)
	pins.effect = ""
	state = GameStore.map_display_snapshot()
	spring_view = state["spring"]
	_refresh()
	_play_next()


func _refresh() -> void:
	preview = spring_view and not state["spring"]
	var shown := _shown_state()
	hud.present(shown, spring_view, preview)
	pins.water_level = Rules.tier(shown["clarity"])
	pins.hearth_level = Rules.tier(shown["warmth"])
	var entries: Array = []
	if spring_view:
		for node: Dictionary in catalog["nodes"]:
			var gate := _gate(node, shown)
			var done := Rules.Growth.offer(shown, node["id"]).is_empty()
			var locked := not done and Rules.available(shown, node["id"]).is_empty()
			entries.append(_mark(node, node["name"], gate, done, locked))
	else:
		for pin: Dictionary in catalog["pins"]:
			var task: Dictionary = GameStore.content.map_tasks[pin["id"]]
			var record: Dictionary = state["tasks"][pin["id"]]
			entries.append(_mark(pin, task["pin"], _status(record), record["done"], false))
	pins.set_marks(edition_texture, entries)


func _shown_state() -> Dictionary:
	return Rules.spring_preview() if preview else state


func _play_next() -> void:
	if feedback_tween or active_task or shade.visible or preview or not is_visible_in_tree():
		return
	var event := GameStore.next_map_feedback()
	if event.is_empty():
		return
	pins.effect = event["key"]
	if event["group"] == "task":
		var track: String = GameStore.content.map_tasks[event["id"]].get("track", "")
		pins.effect = "sample" if track == "clarity" else "note"
		if track == "tokens" and event["key"] == "done":
			pins.effect = "stamp"
	var points: Array = catalog["nodes"] if event["group"] == "node" or Rules.Growth.LEVELS.has(event["id"]) else catalog["pins"]
	for point: Dictionary in points:
		if point["id"] == event["id"]:
			pins.effect_at = Vector2(point["anchor"][0], point["anchor"][1])
			break
	pins.effect_gain = true
	if event["before"] is int and event["after"] is int:
		pins.effect_gain = event["after"] >= event["before"]
		pins.effect_count = clampi(absi(int(event["after"]) - int(event["before"])), 1, 6)
	pins.tray_x = hud.bead_row.get_global_rect().get_center().x - pins.global_position.x
	hud.show_change(event)
	var duration := 0.35 if pins.effect == "note" else 0.65
	feedback_tween = create_tween()
	feedback_tween.tween_method(_feedback_frame, 0.0, 1.0, duration)
	feedback_tween.tween_callback(_finish_feedback.bind(event))


func _feedback_frame(fraction: float) -> void:
	pins.animate_fraction(fraction)
	hud.highlight(pins.effect, fraction)


func _finish_feedback(event: Dictionary) -> void:
	feedback_tween = null
	pins.effect = ""
	if GameStore.acknowledge_map_feedback(event["revision"], event["index"]):
		var displayed := GameStore.map_display_snapshot()
		if not state["spring"] and displayed["spring"]:
			spring_view = true
		state = displayed
		_refresh()
		feedback_played.emit(event)
	_play_next.call_deferred()


func _mark(point: Dictionary, title: String, hint: String, done: bool, locked: bool) -> Dictionary:
	var entry := point.duplicate()
	entry.merge({"title": title, "hint": hint, "done": done, "locked": locked,
		"symbol": copy["markLocked"] if locked else (copy["markDone"] if done else copy["markOpen"])})
	return entry


func _status(record: Dictionary) -> String:
	if record["done"]:
		return copy["complete"]
	return copy["active"] if record.values().has(true) else copy["available"]


func _gate(node: Dictionary, shown: Dictionary) -> String:
	var offer := Rules.Growth.offer(shown, node["id"])
	if offer.is_empty():
		return copy["built"] % shown["nodes"][node["id"]]
	if shown["clarity"] < offer["waterMin"]:
		return copy["needWater"] % offer["waterMin"]
	if shown["warmth"] < offer["hearthMin"]:
		return copy["needHearth"] % offer["hearthMin"]
	if shown["tokens"] < Rules.Growth.COST:
		return copy["insufficient"] % (Rules.Growth.COST - int(shown["tokens"]))
	return copy["eligible"]


func _switch_view() -> void:
	if active_task or feedback_tween:
		return
	spring_view = not spring_view
	_refresh()
	_play_next()


func _select_point(id: String) -> void:
	if feedback_tween:
		return
	selected_id = id
	pending_investment = ""
	if spring_view:
		for node: Dictionary in catalog["nodes"]:
			if node["id"] == id:
				var shown := _shown_state()
				var offer := Rules.Growth.offer(shown, id)
				var result := ""
				if not offer.is_empty():
					result = copy["levelCost"] % [int(shown["nodes"][id]) + 1, Rules.Growth.COST]
					result += "\n" + String(copy["nodeYield"]) % [offer["water"], offer["hearth"], offer["rebate"]]
				var ops := Rules.available(shown, id)
				if not preview and not ops.is_empty():
					pending_investment = ops.front()
				_show_card("%s　·　%s" % [copy["stationSheet"], node["place"]], node["name"], node["brief"],
					result, _gate(node, shown), "site_" + id, not pending_investment.is_empty())
				%Enter.text = copy["invest"] % Rules.Growth.COST
				return
	else:
		var task: Dictionary = GameStore.content.map_tasks[id]
		var record: Dictionary = state["tasks"][id]
		var playable := ResourceLoader.exists(TASK_SCENE % id, "PackedScene")
		var note := _status(record)
		if not playable:
			note += "　·　" + String(copy["briefOnly"])
		var advice: Dictionary = task.get("advice", {})
		if not advice.is_empty() and not state["tasks"][advice["untilDone"]]["done"]:
			note += "\n" + String(advice["text"])
		_show_card("%s　·　%s" % [copy["taskSheet"], task["place"]], task["name"], task["brief"],
			"%s　%s" % [copy["result"], task["result"]], note, task["art"], playable)
		%Enter.text = copy["again"] if record["done"] else copy["enter"]


func _inspect(key: String) -> void:
	if feedback_tween:
		return
	var shown := _shown_state()
	var detail: String = copy[key + "Detail"]
	var heading: String = copy[key]
	var art: String
	var value_text: String
	var extra := ""
	match key:
		"water", "hearth":
			var is_water := key == "water"
			var value: int = shown["clarity"] if is_water else shown["warmth"]
			var level := Rules.tier(value)
			art = GrowthHUD.WATER[maxi(level, 0)] if is_water else GrowthHUD.HEARTH[maxi(level, 0)]
			if level < 0:
				value_text = copy["unvisited"]
				extra = copy["firstRecord"]
			else:
				var rank_name: String = copy["waterNames" if is_water else "hearthNames"][level]
				value_text = "%s　·　%s" % [rank_name, copy["score"] % value]
				extra = copy["nextTier"] % Rules.THRESHOLDS[level + 1] if level < 3 else copy["topTier"]
		"fund":
			art = "celadon_token"
			value_text = copy["pieces"] % shown["tokens"]
			extra = copy["funded"] if shown["spring"] else copy["fundPending"]
		"seal":
			art = "seal_stamp"
			value_text = copy["seals"] % shown["vetoes"]
	if preview:
		extra += "\n" + String(copy["previewHint"])
	_show_card(copy["preview"] if preview else copy["taskSheet"], heading, value_text, detail, extra.strip_edges(), art, false, "icons")


func _show_card(kicker: String, heading: String, body: String, result: String, note: String, art: String, playable := false, folder := "scenes") -> void:
	last_control = get_viewport().gui_get_focus_owner()
	%Illustration.texture = Art.texture(folder, art) if not art.is_empty() else null
	%Illustration.visible = %Illustration.texture != null
	%Illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if folder == "icons" else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	%Kicker.text = kicker
	%Heading.text = heading
	%Body.text = body
	%Outcome.text = result
	%Note.text = note
	%Note.visible = not note.is_empty()
	%Enter.visible = playable
	shade.show()
	for region: Control in [pins, host, hud, $AtlasTools]:
		region.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%Close.grab_focus()


func _close_card() -> void:
	shade.hide()
	for region: Control in [pins, host, hud, $AtlasTools]:
		region.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(last_control) and last_control.is_inside_tree() and last_control.is_visible_in_tree():
		last_control.grab_focus()
	_play_next.call_deferred()


func _show_landmark(index: int) -> void:
	if feedback_tween or active_task:
		return
	var site: Dictionary = atlas["landmarks"][index]
	_show_card(copy["landmark"], site["name"], site["brief"], site["place"], "", "")


func _confirm_card() -> void:
	if spring_view:
		if not preview and not pending_investment.is_empty():
			GameStore.submit_map_task(selected_id, pending_investment)
			pending_investment = ""
			_close_card()
	else:
		_enter_task()


func _enter_task() -> void:
	var scene := load(TASK_SCENE % selected_id) as PackedScene
	if scene == null:
		return
	var instance := scene.instantiate()
	if not instance is Control or not instance.has_signal("return_requested"):
		push_error("Map task requires a Control root and return_requested signal: " + selected_id)
		instance.free()
		return
	_close_card()
	active_task = instance
	active_task.connect("return_requested", _leave_task)
	host.show()
	pins.hide()
	$AtlasTools.hide()
	hud.toggle.disabled = true
	hud.back.text = copy["close"]
	host.add_child(active_task)
	active_task.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _leave_task() -> void:
	if not active_task:
		return
	host.remove_child(active_task)
	active_task.queue_free()
	active_task = null
	host.hide()
	pins.show()
	$AtlasTools.show()
	hud.toggle.disabled = false
	hud.back.text = copy["back"]
	_refresh()
	if not pins.buttons.is_empty():
		pins.buttons[0].grab_focus()
	_play_next.call_deferred()


func _back() -> void:
	if active_task:
		_leave_task()
	else:
		get_tree().change_scene_to_file("res://scenes/main.tscn")


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if shade.visible:
			_close_card()
		elif active_task:
			_leave_task()
		elif preview:
			_switch_view()
		else:
			_back()
		get_viewport().set_input_as_handled()
