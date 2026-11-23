extends Node
## Global GameStore Autoload: single source of truth for simulation state, phase flow, and auto-save.

const ContentCatalog = preload("res://src/content/content_catalog.gd")
const SimConfig = preload("res://src/sim/config.gd")
const SimStep = preload("res://src/sim/step.gd")
const SimSelectors = preload("res://src/sim/selectors.gd")
const StoryRunner = preload("res://src/story/story_runner.gd")
const Progress = preload("res://src/sim/progress.gd")
const Roundtable = preload("res://src/sim/roundtable.gd")
const MarketScenario = preload("res://src/sim/market_scenario.gd")
const MarketDay = preload("res://src/sim/market_day.gd")
const ChapterMap = preload("res://src/sim/chapter_map.gd")

const SAVE_PATH := "user://upstream_save.json"
const META_PATH := "user://upstream_meta.json"

signal phase_changed(phase: Phase)
signal state_changed(sim: Dictionary)
signal map_feedback_available
signal map_checkpoint_loaded
signal world_view_changed(view: Dictionary)
signal offer_resolved(result: Dictionary)
signal round_settled(report: Dictionary)
signal market_party_directed(index: int, route: String)
signal data_mode_changed(enabled: bool)
signal mute_changed(muted: bool)
signal notice_requested(message: String)
signal sfx_requested(kind: String)

enum Phase {
	BOOT, TITLE, PROLOGUE, ROUND_INTRO, LOOK, WALK, DIALOG, OFFER,
	COUNCIL, ARCHIVE, FLOW, INTERLUDE, YEAR_END, ENDING, LEDGER,
	UPSTREAM, TEASER, FIELDWORK, ROUND_TABLE, MINUTES, FOLLOWUP_FLOW, MARKET_DAY,
}

var phase: Phase = Phase.BOOT
var sim: Dictionary = {}
var focus: String = ""
var active_card_id: String = ""
var last_offer: Dictionary = {}
var last_report: Dictionary = {}
var data_mode: bool = false
var muted: bool = false
var asked_this_visit: bool = false
var audio_unlocked: bool = false
var prologue_completed: bool = false
var debug_override: Dictionary = {}
var content := ContentCatalog.new()
var save_path := SAVE_PATH
var map_save_path := "user://upstream_chapter_map.json"
var _map_slot := ""
var _map_presented: Dictionary = {}
var _map_feedback: Array[Dictionary] = []
var meta_path := META_PATH
var _resume_phase := Phase.ROUND_INTRO
var _demo := false


func _ready() -> void:
	content.load_all()
	for err in content.errors:
		push_error(err)
	_load_meta()
	sim = SimStep.initial_state(_generate_seed())


func set_phase(next_phase: Phase) -> void:
	if phase == next_phase:
		return
	if next_phase != Phase.DIALOG and next_phase != Phase.OFFER:
		focus = ""
	if next_phase == Phase.PROLOGUE or next_phase == Phase.TITLE:
		set_data_mode(false)
	phase = next_phase
	phase_changed.emit(phase)
	world_view_changed.emit(world_view())


func set_data_mode(enabled: bool) -> void:
	if phase in [Phase.BOOT, Phase.TITLE, Phase.PROLOGUE]:
		enabled = false
	if data_mode == enabled:
		return
	data_mode = enabled
	data_mode_changed.emit(data_mode)


func toggle_mute() -> void:
	set_muted(not muted)


func set_muted(value: bool) -> void:
	if muted == value:
		return
	muted = value
	mute_changed.emit(muted)


func unlock_audio() -> void:
	audio_unlocked = true


func dispatch(action: Dictionary) -> Dictionary:
	if action.get("type") == "mapTask":
		var accepted := submit_map_task(String(action.get("id", "")), String(action.get("op", "")))
		return {"state": sim, "applied": accepted}
	var old_rank := int(Progress.record(sim)["rank"])
	var result := SimStep.step(sim, action, null, content.cards)
	sim = result["state"]
	if result.has("offer"):
		last_offer = result["offer"]
		offer_resolved.emit(last_offer)
	if result.has("report"):
		last_report = result["report"]
		round_settled.emit(last_report)
	state_changed.emit(sim)
	world_view_changed.emit(world_view())
	var new_rank := int(Progress.record(sim)["rank"])
	if new_rank > old_rank:
		var journal: Dictionary = content.ui["journal"]
		notice_requested.emit(String(journal["promotion"]) % [journal["ranks"][new_rank], journal["abilities"][new_rank]])
	return result


func world_view() -> Dictionary:
	var is_night := phase == Phase.INTERLUDE
	var view := SimStep.world_view(sim, is_night)
	for key in debug_override:
		view[key] = debug_override[key]
	if debug_override.has("c"):
		view["waterClass"] = SimStep.water_class_of(float(view["c"]))
		view["frogLayers"] = SimSelectors.frog_layers_for_class(int(view["waterClass"]))
	return view


func set_debug_override(patch: Dictionary) -> void:
	for k in patch:
		if patch[k] == null:
			debug_override.erase(k)
		else:
			debug_override[k] = patch[k]
	world_view_changed.emit(world_view())


func clear_debug_override() -> void:
	debug_override.clear()
	world_view_changed.emit(world_view())


func start_new_game(skip_prologue: bool = false, seed_value: int = -1) -> void:
	_demo = false
	unlock_audio()
	clear_debug_override()
	var s := seed_value if seed_value >= 0 else _generate_seed()
	sim = SimStep.initial_state(s)
	focus = ""
	active_card_id = ""
	last_offer = {}
	last_report = {}
	state_changed.emit(sim)
	if skip_prologue:
		save_game()
		set_phase(Phase.ROUND_INTRO)
	else:
		set_phase(Phase.PROLOGUE)


func continue_saved_game() -> bool:
	if not load_game():
		return false
	_demo = false
	unlock_audio()
	clear_debug_override()
	focus = ""
	active_card_id = ""
	last_offer = {}
	state_changed.emit(sim)
	set_phase(_resume_phase)
	return true


func start_market_demo() -> void:
	_demo = true
	unlock_audio()
	clear_debug_override()
	sim = MarketScenario.at_fork(77, content.cards)
	active_card_id = ""
	last_offer = {}
	last_report = sim["reports"].back()
	state_changed.emit(sim)
	set_phase(Phase.MARKET_DAY)


func advance_from_prologue() -> void:
	mark_prologue_completed()
	save_game()
	set_phase(Phase.ROUND_INTRO)


func advance_from_round_intro() -> void:
	set_phase(Phase.LOOK)
	if bool(sim.get("pendingKnock", false)):
		sim["pendingKnock"] = false
		var hud_copy: Dictionary = content.ui.get("hud", {})
		notice_requested.emit(String(hud_copy.get("knockNotice", "")))


func begin_walk() -> void:
	if phase == Phase.LOOK:
		sfx_requested.emit("paper")
		set_phase(Phase.WALK)


func inspect_household(id: String) -> void:
	visit_household(id)


func visit_household(id: String) -> bool:
	if not content.households.has(id):
		return false
	if phase != Phase.LOOK and phase != Phase.WALK:
		return false
	if int(sim.get("walkLeft", 0)) <= 0:
		var hud_copy: Dictionary = content.ui.get("hud", {})
		notice_requested.emit(String(hud_copy.get("walkExhausted", "本回合脚力已用尽，请回村委议事")))
		return false
	if phase == Phase.LOOK:
		set_phase(Phase.WALK)
	dispatch({"type": "knock", "id": id})
	sfx_requested.emit("knock")
	focus = id
	asked_this_visit = false
	last_offer = {}
	set_phase(Phase.DIALOG)
	return true


func perform_dialog_action(action_tag: String) -> void:
	if focus.is_empty():
		return
	match action_tag:
		"ask":
			if not asked_this_visit:
				asked_this_visit = true
				dispatch({"type": "visit", "id": focus, "option": "ask"})
		"resolveNeed":
			dispatch({"type": "visit", "id": focus, "option": "family"})
			sfx_requested.emit("chime")
		"offer":
			open_offer()
		"leave":
			leave_household()


func open_offer() -> void:
	if phase == Phase.DIALOG and not focus.is_empty():
		last_offer = {}
		sfx_requested.emit("paper")
		set_phase(Phase.OFFER)


func close_offer() -> void:
	if phase == Phase.OFFER:
		set_phase(Phase.DIALOG)


func propose_offer(tier: float, help_need: bool, assign_guard: bool) -> Dictionary:
	if focus.is_empty():
		return {}
	var res := dispatch({
		"type": "offer",
		"id": focus,
		"tier": tier,
		"helpNeed": help_need,
		"guard": assign_guard,
	})
	var offer: Dictionary = res.get("offer", {})
	if String(offer.get("kind", "")) in ["accept", "supported"]:
		sfx_requested.emit("seal")
	else:
		sfx_requested.emit("paper")
	return offer


func accept_counter(tier: float) -> Dictionary:
	if focus.is_empty():
		return {}
	var res := dispatch({"type": "acceptCounter", "id": focus, "tier": tier})
	if String(res.get("offer", {}).get("kind", "")) == "accept":
		sfx_requested.emit("seal")
	return res.get("offer", {})


func leave_household() -> void:
	if phase == Phase.DIALOG or phase == Phase.OFFER:
		focus = ""
		last_offer = {}
		set_phase(Phase.WALK)


func return_to_council() -> void:
	if phase != Phase.LOOK and phase != Phase.WALK:
		return
	dispatch({"type": "endWalk"})
	var next_card := SimStep.card_for_round(sim)
	if not next_card.is_empty() and content.cards.has(next_card):
		active_card_id = next_card
		sfx_requested.emit("card_flip")
		set_phase(Phase.COUNCIL)
	else:
		active_card_id = ""
		_start_flow_settlement()


func choose_card_option(option_key: String) -> void:
	if phase != Phase.COUNCIL or active_card_id.is_empty():
		return
	dispatch({"type": "chooseCard", "cardId": active_card_id, "option": option_key})
	sfx_requested.emit("card_flip")
	set_phase(Phase.ARCHIVE)


func advance_from_archive() -> void:
	if phase != Phase.ARCHIVE:
		return
	_start_flow_settlement()


func _start_flow_settlement() -> void:
	var res := dispatch({"type": "settle"})
	var rep: Dictionary = res.get("report", {})
	if bool(rep.get("donation", false)):
		var hud_copy: Dictionary = content.ui.get("hud", {})
		notice_requested.emit(String(hud_copy.get("donationCaption", "")))
	set_phase(Phase.FLOW)


func finish_flow_animation() -> void:
	if phase == Phase.FOLLOWUP_FLOW:
		set_phase(Phase.MINUTES)
		return
	if phase != Phase.FLOW:
		return
	var settled_round: int = int(last_report.get("round", 0))
	if settled_round == 3 and not bool(sim.get("interludeDone", false)):
		set_phase(Phase.INTERLUDE)
		return
	if bool(sim.get("finished", false)):
		save_game(Phase.YEAR_END)
		set_phase(Phase.YEAR_END)
		return
	save_game()
	set_phase(Phase.ROUND_INTRO)


func choose_interlude(choice: String) -> void:
	if phase != Phase.INTERLUDE:
		return
	dispatch({"type": "interlude", "choice": choice})
	save_game()
	set_phase(Phase.ROUND_INTRO)


func advance_from_year_end() -> void:
	if phase == Phase.YEAR_END:
		set_phase(Phase.ENDING)


func advance_from_ending() -> void:
	if phase == Phase.ENDING:
		_open_chapter()


func _open_chapter() -> void:
	var chapter := Roundtable.current_chapter(sim)
	var destination := Phase.LEDGER
	if not chapter.is_empty():
		destination = Phase.FIELDWORK if Roundtable.needs_fieldwork(sim, chapter) else Phase.ROUND_TABLE
	save_game(destination)
	set_phase(destination)


func record_field_note(chapter: String, note: String) -> void:
	if phase != Phase.FIELDWORK:
		return
	if dispatch({"type": "investigate", "chapter": chapter, "note": note}).get("applied", false):
		sfx_requested.emit("paper")
		_open_chapter()


func vote_on_motion(chapter: String, motion: String) -> void:
	if phase != Phase.ROUND_TABLE:
		return
	if dispatch({"type": "adoptMotion", "chapter": chapter, "motion": motion}).get("applied", false):
		save_game(Phase.MINUTES)
		sfx_requested.emit("seal")
		set_phase(Phase.MINUTES)


func close_minutes() -> void:
	if phase == Phase.MINUTES and int(sim["minutes"].back()["seasons"]) == SimConfig.FOLLOWUP_SEASONS:
		_open_chapter()


func can_set_guest_limit() -> bool:
	if phase == Phase.MINUTES:
		return int(sim["minutes"].back()["seasons"]) < SimConfig.FOLLOWUP_SEASONS
	return phase in [Phase.LOOK, Phase.WALK, Phase.ROUND_TABLE]


func set_guest_limit(limit: int) -> void:
	if can_set_guest_limit() and limit in SimConfig.GUEST_LIMITS:
		dispatch({"type": "guestLimit", "limit": limit})
		if phase in [Phase.ROUND_TABLE, Phase.MINUTES]:
			save_game(phase)


func open_market_day(chapter: String, season: int) -> void:
	if phase == Phase.MINUTES and dispatch({"type": "openMarket", "chapter": chapter, "season": season}).get("applied", false):
		save_game(Phase.MARKET_DAY)
		set_phase(Phase.MARKET_DAY)


func route_market_party(index: int, route: String) -> bool:
	if phase != Phase.MARKET_DAY:
		return false
	if not dispatch({"type": "routeParty", "party": index, "route": route}).get("applied", false):
		return false
	save_game(Phase.MARKET_DAY)
	market_party_directed.emit(index, route)
	return true


func advance_council_season(chapter: String, season: int, close_gate: bool = false) -> void:
	if phase not in [Phase.MINUTES, Phase.MARKET_DAY]:
		return
	if dispatch({"type": "followUp", "chapter": chapter, "season": season, "closeGate": close_gate}).get("applied", false):
		last_report = sim["reports"].back()
		sfx_requested.emit("gong" if phase == Phase.MARKET_DAY else "paper")
		save_game(Phase.MINUTES)
		set_phase(Phase.FOLLOWUP_FLOW)


func advance_from_ledger() -> void:
	if phase == Phase.LEDGER:
		set_phase(Phase.UPSTREAM)


func advance_from_upstream() -> void:
	if phase == Phase.UPSTREAM:
		set_phase(Phase.TEASER)


func finish_teaser() -> void:
	if phase != Phase.TEASER:
		return
	if not _demo:
		mark_prologue_completed()
		clear_save()
	_demo = false
	set_phase(Phase.TITLE)


func create_story_runner() -> StoryRunner:
	var runner := StoryRunner.new()
	runner.load_story(content.story)
	runner.bind_external("horizon", func(id: String) -> float:
		return float(sim["households"][id]["horizon"]) if sim["households"].has(id) else 0.5
	)
	runner.bind_external("knowledge", func(id: String) -> int:
		return int(sim["households"][id]["knowledge"]) if sim["households"].has(id) else 0
	)
	runner.bind_external("needResolved", func(id: String) -> bool:
		return bool(sim["households"][id]["needResolved"]) if sim["households"].has(id) else false
	)
	runner.bind_external("signed", func(id: String) -> bool:
		return sim["households"].has(id) and sim["households"][id]["signed"] != null
	)
	runner.bind_external("guard", func(id: String) -> bool:
		return bool(sim["households"][id]["guard"]) if sim["households"].has(id) else false
	)
	runner.bind_external("evicted", func(id: String) -> bool:
		return bool(sim["households"][id]["evicted"]) if sim["households"].has(id) else false
	)
	return runner


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func begin_chapter_map() -> void:
	var state := ChapterMap.initial_state()
	if FileAccess.file_exists(map_save_path):
		var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_save_path))
		if payload is Dictionary and payload.get("version") == 1 and payload.get("map") is Dictionary:
			state = ChapterMap.restore(payload["map"])
	var replaced: bool = _map_slot != map_save_path or sim.get("chapterMap", {}) != state
	if replaced:
		_map_feedback.clear()
		_map_presented = state.duplicate(true)
		_map_slot = map_save_path
	sim["chapterMap"] = state
	state_changed.emit(sim)
	if replaced:
		map_checkpoint_loaded.emit()


func read_map_task(id: String) -> Dictionary:
	if not ChapterMap.RULES.has(id) and not ChapterMap.Growth.LEVELS.has(id):
		return {}
	if _map_slot != map_save_path or not sim.has("chapterMap"):
		begin_chapter_map()
	var snapshot := chapter_map_snapshot()
	return {"state": snapshot, "record": snapshot["tasks"].get(id, {}),
		"available": ChapterMap.available(snapshot, id)}


func chapter_map_snapshot() -> Dictionary:
	if not sim.has("chapterMap"):
		return ChapterMap.initial_state()
	return sim["chapterMap"].duplicate(true)


func submit_map_task(id: String, op: String) -> bool:
	if _map_slot != map_save_path or not sim.has("chapterMap"):
		begin_chapter_map()
	var result := SimStep.step(sim, {"type": "mapTask", "id": id, "op": op})
	if not result.get("applied", false):
		return false
	var next: Dictionary = result["state"]
	if not _write_checkpoint(map_save_path, {"version": 1, "map": next["chapterMap"]}):
		return false
	if _map_feedback.is_empty():
		_map_presented = chapter_map_snapshot()
	var events: Array = result["mapEvents"]
	for i in events.size():
		var event: Dictionary = events[i]
		event.merge({"revision": next["chapterMap"]["revision"], "index": i, "op": op, "last": i == events.size() - 1})
		_map_feedback.append(event)
	sim = next
	state_changed.emit(sim)
	map_feedback_available.emit()
	return true


func map_display_snapshot() -> Dictionary:
	return chapter_map_snapshot() if _map_feedback.is_empty() else _map_presented.duplicate(true)


func next_map_feedback() -> Dictionary:
	return {} if _map_feedback.is_empty() else _map_feedback.front().duplicate(true)


func acknowledge_map_feedback(revision: int, index: int) -> bool:
	if _map_feedback.is_empty():
		return false
	var head: Dictionary = _map_feedback.front()
	if head["revision"] != revision or head["index"] != index:
		return false
	ChapterMap.Settlement.project(_map_presented, head)
	if head["last"]:
		_map_presented["revision"] = revision
	_map_feedback.pop_front()
	return true


func save_game(checkpoint: Phase = Phase.ROUND_INTRO) -> void:
	if _demo:
		return
	_write_checkpoint(save_path, {"version": 2, "checkpoint": Phase.keys()[checkpoint], "sim": sim})


func _write_checkpoint(path: String, payload: Dictionary) -> bool:
	var temp_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not open checkpoint: " + error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(payload, "", true, true))
	f.flush()
	var error := f.get_error()
	f.close()
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_path), ProjectSettings.globalize_path(path))
	if error != OK:
		push_error("Could not write checkpoint: " + error_string(error))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	return error == OK


func load_game() -> bool:
	if not has_save():
		return false
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(save_path)) != OK:
		return false
	var data: Variant = parser.data
	if not data is Dictionary or not data.get("sim") is Dictionary:
		return false
	if int(data.get("version", 1)) not in [1, 2] or not data["sim"].get("households") is Dictionary:
		return false
	for id: String in SimConfig.HOUSEHOLD_IDS:
		if not data["sim"]["households"].get(id) is Dictionary:
			return false
	var checkpoint: String = data.get("checkpoint", "ROUND_INTRO")
	if checkpoint not in ["ROUND_INTRO", "YEAR_END", "FIELDWORK", "ROUND_TABLE", "MINUTES", "MARKET_DAY", "LEDGER"]:
		return false
	sim = _normalize_loaded_state(data["sim"])
	last_report = {} if sim["reports"].is_empty() else sim["reports"].back()
	_resume_phase = Phase[checkpoint]
	return true


func clear_save() -> void:
	if not _demo and has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func mark_prologue_completed() -> void:
	prologue_completed = true
	var f := FileAccess.open(meta_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"prologueCompleted": true}))
		f.close()


func _load_meta() -> void:
	if not FileAccess.file_exists(meta_path):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(meta_path)) == OK and parser.data is Dictionary:
		prologue_completed = bool(parser.data.get("prologueCompleted", false))


func _normalize_loaded_state(raw: Dictionary) -> Dictionary:
	# JSON deserializes numbers as float; restore integer fields cleanly.
	var s := raw.duplicate(true)
	s.merge(SimStep.initial_state(int(s.get("seed", 1))), false)
	s["seed"] = int(s.get("seed", 1))
	s["rngState"] = int(s.get("rngState", s["seed"]))
	s["round"] = int(s.get("round", 1))
	s["walkLeft"] = int(s.get("walkLeft", SimConfig.WALK_POINTS))
	s["waterClass"] = int(s.get("waterClass", 4))
	s["bestClass"] = int(s.get("bestClass", 4))
	s["guardSlots"] = int(s.get("guardSlots", 0))
	for id: String in SimConfig.HOUSEHOLD_IDS:
		if s["households"].has(id):
			var h: Dictionary = s["households"][id]
			h["knowledge"] = int(h.get("knowledge", 0))
			h["defectCount"] = int(h.get("defectCount", 0))
			h["detectedCount"] = int(h.get("detectedCount", 0))
			h["arrearsCount"] = int(h.get("arrearsCount", 0))
			if h["signed"] is Dictionary:
				h["signed"]["round"] = int(h["signed"].get("round", 1))
	if not raw.has("seasonWalkCapacity") and int(s["round"]) > 1:
		var capacity := Progress.walk_capacity(s)
		s["walkLeft"] = clampi(int(s["walkLeft"]) + capacity - SimConfig.WALK_POINTS, 0, capacity)
		s["seasonWalkCapacity"] = capacity
	return s


func _generate_seed() -> int:
	return int(Time.get_unix_time_from_system()) & 0x7FFFFFFF
