extends Node
## The one surface shared by a map and its task scenes. See docs/task-link.md.
## A map begins a visit and later collects what was saved. A task scene reads its
## entry, submits actions and leaves. Neither side loads the other's scripts.

## A submitted action was saved. Its changes wait in the feedback queue.
signal settled
## Another save slot replaced the values on display.
signal checkpoint_loaded
## A task hosted inside the map asked to close. The host removes it.
signal left(task: String)

const ChapterVolumes = preload("res://src/store/chapter_volumes.gd")
const Registry = preload("res://src/sim/task_registry.gd")
const Rules = preload("res://src/sim/chapter_map.gd")
const FieldPacks = preload("res://src/link/field_resource_packs.gd")
const DEFAULT_ORDER := 100.0
const ACT_CHAPTERS: Array[Dictionary] = [
	{"min": 1, "max": 3, "act": "第一幕", "year": "2015", "headline": "齐备三证以立公账"},
	{"min": 4, "max": 5, "act": "第二幕", "year": "2015–2017", "headline": "公账启封与惊蛰复测"},
	{"min": 6, "max": 8, "act": "第三幕", "year": "2018–2021", "headline": "旧梁新生与手艺共创"},
	{"min": 9, "max": 11, "act": "第四幕", "year": "2022–2024", "headline": "自然好邻居与双线守望"},
	{"min": 12, "max": 13, "act": "终幕", "year": "2024–2025", "headline": "双总监章程与五村同饮"},
]
const ENDING_CATALOG := {
	"true_upstream": {
		"title": "青山自己养活了自己",
		"opening": "龙坞Ⅰ类碧水长流，石扶梯穹宇萤年年夏夜同频明灭。百余位新村民在学堂与市集安顿下来，黄湖五村带着善水基金 2.0 的账本走向下一个十年。",
	},
	"clear_guardian": {
		"title": "碧水长守，炊烟渐暖",
		"opening": "龙坞守住了Ⅰ类碧水。只是长桌边还留着几张空凳，周三夜校也有人只在门外张望。五村章程签下了，邻里间下一顿热饭仍得有人去请。",
	},
	"lesson_in_waves": {
		"title": "警钟与重来",
		"opening": "扉页一行朱批触目惊心：「毁水只需一个周末，养水却要整整三年。」青山从不是一劳永逸的奖杯，五村公约得从尚未复原的泥岸重新兑现。",
	},
}

var _field_packs := FieldPacks.new()
var _visit: Dictionary = {}
var _returned: Dictionary = {}
var _map_views: Dictionary = {}
var _serial := 0
var _volumes: ChapterVolumes
var _bound_id := 1
var _bound_map := ""
var _bound_visits := ""
var _readable_volume := false


func _ready() -> void:
	GameStore.map_feedback_available.connect(settled.emit)
	GameStore.map_checkpoint_loaded.connect(checkpoint_loaded.emit)
	GameStore.volume_write_check = _allow_volume_write
	OldVisit.volume_write_check = _allow_volume_write
	configure_volume_storage(GameStore.map_save_path, OldVisit.save_path)


# ---- Map side ----------------------------------------------------------------

## Bind the original pair and restore the durable selection. Tests and previews
## can pass paths under their private directory without touching the player's books.
func configure_volume_storage(legacy_map: String, legacy_journal: String) -> bool:
	if not active().is_empty() or legacy_map.is_empty() or legacy_journal.is_empty() or legacy_map == legacy_journal:
		return false
	var storage := ChapterVolumes.new(legacy_map, legacy_journal)
	var catalog := storage.index()
	var id := int(catalog.get("active", 1))
	var readable := not catalog.is_empty() and storage.readable(id)
	if not readable and _volumes != null and legacy_map == _volumes.legacy_map and legacy_journal == _volumes.legacy_visits:
		_readable_volume = false
		return false
	if _volumes == null or legacy_map != _volumes.legacy_map or legacy_journal != _volumes.legacy_visits:
		_map_views.clear()
	_volumes = storage
	_readable_volume = readable
	if id == 1 and GameStore.map_save_path == legacy_map and OldVisit.save_path == legacy_journal:
		# A normal first launch used to load only the travel journal. Preserve the
		# lazy chapter snapshot (including the independent six-season simulation).
		_bound_id = 1
		_bound_map = legacy_map
		_bound_visits = legacy_journal
	else:
		_bind_volume(id)
	return readable


func _check_volume_paths() -> void:
	if _volumes == null or GameStore.map_save_path != _bound_map or OldVisit.save_path != _bound_visits:
		configure_volume_storage(GameStore.map_save_path, OldVisit.save_path)


func _bind_volume(id: int) -> void:
	_map_views.clear()
	_bound_id = id
	_bound_map = _volumes.map_path(id)
	_bound_visits = _volumes.visits_path(id)
	_visit.clear()
	_returned.clear()
	OldVisit.save_path = _bound_visits
	GameStore.map_save_path = _bound_map
	GameStore.begin_chapter_map()


func _allow_volume_write(path: String) -> bool:
	# Existing isolated consumers can still override an individual save path.
	if path != _bound_map and path != _bound_visits:
		return true
	var catalog := _volumes.index(false)
	return _readable_volume and not catalog.is_empty() and int(catalog.active) == _bound_id


## Ordered main-story volumes, including the original save as number one.
func volumes() -> Array[Dictionary]:
	_check_volume_paths()
	var catalog := _volumes.index()
	var result: Array[Dictionary] = []
	for id: int in catalog.get("ids", []):
		result.append({"id": id, "active": id == catalog.active})
	return result


func new_volume() -> bool:
	if not active().is_empty():
		return false
	_check_volume_paths()
	var id := _volumes.create()
	if id == 0:
		return false
	_readable_volume = true
	_bind_volume(id)
	return true


func switch_volume(id: int) -> bool:
	if not active().is_empty():
		return false
	_check_volume_paths()
	if not _volumes.select(id):
		return false
	if id != _bound_id or not _readable_volume:
		_readable_volume = true
		_bind_volume(id)
	return true


func tasks() -> Dictionary:
	return Registry.manifests()


## Enterable tasks registered at a map site. The default entry comes first.
func tasks_at(site: String) -> Array[String]:
	var found: Array[String] = []
	for id: String in tasks():
		if site in tasks()[id].get("sites", []) and ResourceLoader.exists(_scene(id)):
			found.append(id)
	found.sort_custom(func(a: String, b: String) -> bool:
		var first: float = tasks()[a].get("order", DEFAULT_ORDER)
		var second: float = tasks()[b].get("order", DEFAULT_ORDER)
		return first < second or (first == second and a < b))
	return found


## Each 3D station has one explicit manifest owner, even when several stories share a map site.
func task_at_station(station: String) -> String:
	if station.is_empty():
		return ""
	var match_id := ""
	for id: String in tasks():
		if tasks()[id].get("exploration_station", "") != station:
			continue
		if not match_id.is_empty():
			return ""
		match_id = id
	return match_id


## Transient camera/foot position while returning between maps in this volume.
func remember_map_view(map_scene: String, view: Dictionary) -> void:
	_map_views[map_scene] = view.duplicate(true)


func map_view(map_scene: String) -> Dictionary:
	return _map_views.get(map_scene, {}).duplicate(true)


## What a map loads before it changes scene: the task scene first, then the
## resources that scene only reaches through its own tables.
func resources(task: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if not _scene(task).is_empty():
		paths.append(_scene(task))
		for extra: String in tasks()[task].get("preload", []):
			paths.append(Registry.resolve(task, extra))
	return paths


## Call before loading the resources declared for a field. The full build is already ready.
func prepare_field_resources(task: String, progress := Callable()) -> bool:
	return await _field_packs.prepare(task, progress)


## The archive exhibits and the old village share the same optional download.
func prepare_village_resources(progress := Callable()) -> bool:
	return await _field_packs.prepare("village_exhibits", progress)


## Mount the 3D village before loading its scene and embedded character resources on Web.
func prepare_exploration_resources(progress := Callable()) -> bool:
	return await _field_packs.prepare("village_exploration", progress)


## Manifest-declared task pins rendered directly on the panoramic village map.
func map_pins(source_state: Dictionary = {}) -> Array[Dictionary]:
	var snap: Dictionary = display_snapshot() if source_state.is_empty() else Rules.restore(source_state)
	var pins: Array[Dictionary] = []
	for id: String in tasks():
		var manifest: Dictionary = tasks()[id]
		var pin_data: Variant = manifest.get("map_pin")
		if not (pin_data is Dictionary) or not ResourceLoader.exists(_scene(id)):
			continue
		var pin: Dictionary = pin_data
		var point: Variant = pin.get("point", [])
		if not (point is Array) or point.size() < 2:
			continue
		var reveal_after: Variant = pin.get("reveal_after", [])
		if reveal_after is Array and not reveal_after.is_empty():
			var revealed := true
			for dep_raw: Variant in reveal_after:
				var dep := String(dep_raw)
				if not bool(snap.get("tasks", {}).get(dep, {}).get("done", false)):
					revealed = false
					break
			if not revealed:
				continue
		if bool(pin.get("reveal_on_spring", false)) and not bool(snap.get("spring", false)):
			continue
		var record: Dictionary = snap.get("tasks", {}).get(id, {}).duplicate(true)
		var done := bool(record.get("done", false))
		var avail: Array = Rules.available(snap, id) if Rules.RULES.has(id) else []
		var objectives: Array[Dictionary] = []
		for raw_obj: Variant in pin.get("objectives", []):
			if not (raw_obj is Dictionary):
				continue
			var obj: Dictionary = raw_obj
			var met := false
			if obj.has("key"):
				met = bool(record.get(String(obj["key"]), false))
			elif obj.has("requires"):
				var dep := String(obj["requires"])
				met = bool(snap.get("tasks", {}).get(dep, {}).get("done", false))
			objectives.append({
				"text": String(obj.get("text", "")),
				"done": met,
			})
		var started := false
		for key: String in record:
			var val: Variant = record[key]
			if key != "done" and ((val is bool and val) or (val is int and val > 0) or (val is String and not val.is_empty())):
				started = true
				break
		var status := "done" if done else ("active" if not avail.is_empty() else "waiting")
		if not done and String(record.get("stance", "")) == "refused":
			status = "refused"
		elif not done and not started and not avail.is_empty():
			status = "new"
		var badge := "✓" if done else ("…" if status == "waiting" else "!")
		var avatar_rel := String(pin.get("avatar", ""))
		var avatar_path := Registry.resolve(id, avatar_rel) if not avatar_rel.is_empty() else ""
		var action_label := String(pin.get("revisit_label", "回访现场")) if done else (String(pin.get("resume_label", "继续走访")) if started else String(pin.get("enter_label", "前往现场")))
		var note := ""
		if status == "refused":
			note = String(pin.get("refused_note", ""))
		elif status == "waiting":
			var advice: Variant = manifest.get("advice")
			if advice is Dictionary:
				note = String(advice.get("text", ""))
		pins.append({
			"id": id,
			"order": float(manifest.get("order", DEFAULT_ORDER)),
			"point": [float(point[0]), float(point[1])],
			"avatar": avatar_path,
			"title": String(pin.get("title", manifest.get("name", id))),
			"subtitle": String(pin.get("subtitle", "")),
			"who": String(pin.get("who", "")),
			"place": String(pin.get("place", manifest.get("place", ""))),
			"summary": String(pin.get("summary", manifest.get("brief", ""))),
			"objectives": objectives,
			"status": status,
			"badge": badge,
			"done": done,
			"available": avail,
			"record": record,
			"action_label": action_label,
			"note": note,
		})
	pins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.order < b.order or (a.order == b.order and String(a.id) < String(b.id)))
	return pins


func map_pin(task: String, source_state: Dictionary = {}) -> Dictionary:
	for pin: Dictionary in map_pins(source_state):
		if pin.id == task:
			return pin
	return {}


## Structured display metadata (act, stage-aware year tag, title, place, scroll eyebrow) derived from a task manifest.
func task_meta(task: String, source_state: Dictionary = {}) -> Dictionary:
	var manifest: Dictionary = tasks().get(task, {})
	if manifest.is_empty():
		return {}
	var snap: Dictionary = snapshot() if source_state.is_empty() else Rules.restore(source_state)
	var record: Dictionary = snap.get("tasks", {}).get(task, {})
	var order := int(manifest.get("order", DEFAULT_ORDER))
	var act_info := _act_for_order(order)
	var pin: Dictionary = manifest.get("map_pin", {}) if manifest.get("map_pin") is Dictionary else {}
	var ks: Dictionary = manifest.get("keepsake", {}) if manifest.get("keepsake") is Dictionary else {}
	var title := String(pin.get("title", manifest.get("name", task)))
	var subtitle := String(pin.get("subtitle", ""))
	var place := String(pin.get("place", manifest.get("place", "")))
	var year_tag := _resolve_period_tag(manifest, record, String(ks.get("subtitle", "")), String(act_info.get("year", "")))
	var eyebrow_parts := PackedStringArray()
	if not String(act_info.get("act", "")).is_empty():
		eyebrow_parts.append(String(act_info.act))
	if not year_tag.is_empty():
		eyebrow_parts.append(year_tag)
	if not subtitle.is_empty():
		eyebrow_parts.append(subtitle)
	return {
		"id": task,
		"order": order,
		"act_name": String(act_info.get("act", "")),
		"year_tag": year_tag,
		"title": title,
		"subtitle": subtitle,
		"place": place,
		"eyebrow": " · ".join(eyebrow_parts),
	}


func _resolve_period_tag(manifest: Dictionary, record: Dictionary, keepsake_subtitle: String, fallback: String) -> String:
	var raw_periods: Variant = manifest.get("periods")
	if raw_periods is Array and not (raw_periods as Array).is_empty():
		var matched := ""
		for entry_raw: Variant in raw_periods:
			if not (entry_raw is Dictionary):
				continue
			var item: Dictionary = entry_raw
			var label := String(item.get("label", "")).strip_edges()
			if label.is_empty():
				continue
			var cond := String(item.get("when", "")).strip_edges()
			if cond.is_empty() or bool(record.get(cond, false)):
				matched = label
		if not matched.is_empty():
			return matched
	return _extract_period(keepsake_subtitle, fallback)


## Current act progress summary and ordered list of visible pending task pins for the village guide bar.
func act_guide(source_state: Dictionary = {}) -> Dictionary:
	var snap: Dictionary = display_snapshot() if source_state.is_empty() else Rules.restore(source_state)
	var all_manifests := tasks()
	var total_tasks := 0
	var total_done := 0
	var act_counts: Array[Dictionary] = []
	for ch: Dictionary in ACT_CHAPTERS:
		act_counts.append({"done": 0, "total": 0})
	for id: String in all_manifests:
		var manifest: Dictionary = all_manifests[id]
		if manifest.get("optional", false) or not (manifest.get("map_pin") is Dictionary):
			continue
		var order := int(manifest.get("order", DEFAULT_ORDER))
		var idx := _act_index_for_order(order)
		if idx < 0:
			continue
		total_tasks += 1
		act_counts[idx].total += 1
		if bool(snap.get("tasks", {}).get(id, {}).get("done", false)):
			total_done += 1
			act_counts[idx].done += 1

	var current_idx := ACT_CHAPTERS.size() - 1
	var all_done := total_tasks > 0 and total_done >= total_tasks
	if not all_done:
		for i in ACT_CHAPTERS.size():
			if act_counts[i].total > 0 and act_counts[i].done < act_counts[i].total:
				current_idx = i
				break

	var visible_pins := map_pins(snap).filter(func(pin: Dictionary) -> bool: return not all_manifests[pin.id].get("optional", false))
	var pending_pins: Array[Dictionary] = []
	for pin: Dictionary in visible_pins:
		if not bool(pin.get("done", false)):
			pending_pins.append({
				"id": String(pin.id),
				"title": String(pin.title),
				"point": pin.point,
				"status": String(pin.status),
				"order": float(pin.order),
			})
	pending_pins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var wa := 1 if String(a.status) == "waiting" else 0
		var wb := 1 if String(b.status) == "waiting" else 0
		if wa != wb:
			return wa < wb
		return float(a.order) < float(b.order) or (float(a.order) == float(b.order) and String(a.id) < String(b.id)))

	var next_id := ""
	var next_title := ""
	var next_point: Array = []
	if not pending_pins.is_empty():
		next_id = String(pending_pins[0].id)
		next_title = String(pending_pins[0].title)
		next_point = pending_pins[0].point
	elif not visible_pins.is_empty():
		var last_pin: Dictionary = visible_pins[visible_pins.size() - 1]
		next_id = String(last_pin.id)
		next_title = String(last_pin.title)
		next_point = last_pin.point

	var ch: Dictionary = ACT_CHAPTERS[current_idx]
	var done_in_act := int(act_counts[current_idx].done)
	var total_in_act := int(act_counts[current_idx].total)
	var label := "十年回响 · 2015–2035 · 青山长流 (%d/%d)" % [total_done, total_tasks] if all_done else "%s · %s · %s (%d/%d)" % [
		String(ch.act), String(ch.year), String(ch.headline), done_in_act, total_in_act
	]
	return {
		"act_index": ACT_CHAPTERS.size() if all_done else current_idx,
		"act_name": "十年回响" if all_done else String(ch.act),
		"year": "2015–2035" if all_done else String(ch.year),
		"headline": "青山长流" if all_done else String(ch.headline),
		"done_in_act": total_done if all_done else done_in_act,
		"total_in_act": total_tasks if all_done else total_in_act,
		"total_done": total_done,
		"total_tasks": total_tasks,
		"all_done": all_done,
		"label": label,
		"next_pin_id": next_id,
		"next_pin_title": next_title,
		"next_pin_point": next_point,
		"pending_pins": pending_pins,
	}


## Resolve the village map's bottom primary button so it aligns with the active red quest marker,
## shows "继续·地点名" only for an unfinished task in progress, and labels finished destinations "回访".
func primary_entry(source_state: Dictionary = {}) -> Dictionary:
	var snap: Dictionary = display_snapshot() if source_state.is_empty() else Rules.restore(source_state)
	var guide := act_guide(snap)
	var all_tasks := tasks()
	var records: Dictionary = snap.get("tasks", {})
	var last_task := OldVisit.last_task
	var last_site := OldVisit.last_site

	var last_is_story: bool = not last_task.is_empty() and all_tasks.has(last_task) and not all_tasks[last_task].get("optional", false) and all_tasks[last_task].get("map_pin") is Dictionary
	var last_done: bool = bool(records.get(last_task, {}).get("done", false)) if last_is_story else false
	var last_sites: Array = all_tasks[last_task].get("sites", []) if last_is_story and all_tasks[last_task].get("sites") is Array else []
	var last_site_valid: bool = last_is_story and (last_site.is_empty() or last_site in last_sites)

	# 1. Unfinished story task currently in progress: resume in place.
	if last_is_story and not last_done:
		var resume_pin := map_pin(last_task, snap)
		if not resume_pin.is_empty():
			var place := OldVisit.site_name(last_site) if (not last_site.is_empty() and last_site in last_sites) else ""
			if place.is_empty():
				place = _short_place(String(resume_pin.get("place", "")), String(resume_pin.get("title", "")))
			var title := String(resume_pin.get("title", place))
			return {
				"mode": "resume_task",
				"task_id": last_task,
				"site": last_site,
				"title": title,
				"label": "继续·%s　→" % place,
				"compact_label": "继续·%s" % place,
				"tooltip": "继续当前走访：%s" % title,
				"last_task_completed": false,
			}

	var has_story_progress := int(guide.get("total_done", 0)) > 0 or last_is_story
	if not has_story_progress:
		for id: String in all_tasks:
			if all_tasks[id].get("optional", false) or not (all_tasks[id].get("map_pin") is Dictionary):
				continue
			var rec: Dictionary = records.get(id, {})
			for key: String in rec:
				var val: Variant = rec[key]
				if (val is bool and val) or (val is int and val > 0) or (val is String and not val.is_empty()):
					has_story_progress = true
					break
			if has_story_progress:
				break

	var pending: Array = guide.get("pending_pins", [])
	# 2. Active story progression with a pending red quest pin: point directly to it.
	if has_story_progress and not pending.is_empty():
		var next_id := String(guide.get("next_pin_id", ""))
		var next_title := String(guide.get("next_pin_title", ""))
		var new_act := int(guide.get("done_in_act", 0)) == 0 and int(guide.get("act_index", 0)) > 0
		var full_label := ("前往下一章·%s　→" if new_act else "前往·%s　→") % next_title
		var compact := "前往·%s" % next_title
		var act_name := String(guide.get("act_name", ""))
		return {
			"mode": "next_task",
			"task_id": next_id,
			"site": "",
			"title": next_title,
			"label": full_label,
			"compact_label": compact,
			"tooltip": ("%s · %s" % [act_name, next_title]) if not act_name.is_empty() else next_title,
			"last_task_completed": last_is_story and last_done and last_site_valid,
		}

	# 3. All story chapters completed: clearly label as revisit.
	if bool(guide.get("all_done", false)):
		var target_id := last_task if (last_is_story and not map_pin(last_task, snap).is_empty()) else String(guide.get("next_pin_id", ""))
		var target_pin := map_pin(target_id, snap) if not target_id.is_empty() else {}
		if not target_pin.is_empty():
			var target_title := String(target_pin.get("title", ""))
			return {
				"mode": "revisit_task",
				"task_id": target_id,
				"site": "",
				"title": target_title,
				"label": "回访·%s　→" % target_title,
				"compact_label": "回访·%s" % target_title,
				"tooltip": "回访已完成现场：%s" % target_title,
				"last_task_completed": last_is_story and last_done and last_site_valid,
			}

	# 4. No story progress yet, but player has walked around the old village: resume old walk.
	if not last_site.is_empty():
		var walk_place := OldVisit.site_name(last_site)
		return {
			"mode": "resume_walk",
			"task_id": "",
			"site": last_site,
			"title": walk_place,
			"label": ("继续·%s　→" % walk_place) if not walk_place.is_empty() else "",
			"compact_label": ("继续·%s" % walk_place) if not walk_place.is_empty() else "",
			"tooltip": ("继续走访旧址：%s" % walk_place) if not walk_place.is_empty() else "",
			"last_task_completed": false,
		}

	# 5. Fresh save: enter village.
	return {
		"mode": "enter_walk",
		"task_id": "",
		"site": OldVisit.FIRST_SITE,
		"title": "",
		"label": "",
		"compact_label": "",
		"tooltip": "",
		"last_task_completed": false,
	}


func _short_place(place: String, fallback: String) -> String:
	var cleaned := place.strip_edges()
	if cleaned.is_empty():
		return fallback
	for sep: String in ["·", "/", "与", "、"]:
		if sep in cleaned:
			var head := cleaned.split(sep)[0].strip_edges()
			if not head.is_empty():
				return head
	return cleaned


## Complete keepsake journal wall (all 13 slots, unlocked state, player choice summaries, and ending archive).
func keepsake_gallery(source_state: Dictionary = {}) -> Dictionary:
	var snap: Dictionary = snapshot() if source_state.is_empty() else Rules.restore(source_state)
	var manifests := tasks()
	var ids: Array[String] = []
	for id: String in manifests:
		var ks: Variant = manifests[id].get("keepsake")
		if ks is Dictionary and not ks.is_empty() and not manifests[id].get("optional", false):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var oa := float(manifests[a].get("order", DEFAULT_ORDER))
		var ob := float(manifests[b].get("order", DEFAULT_ORDER))
		return oa < ob or (oa == ob and a < b))

	var records: Dictionary = snap.get("tasks", {})
	var items: Array[Dictionary] = []
	var unlocked_count := 0
	var history_lines: Array[String] = []
	var ending_archive := {
		"unlocked": false,
		"tier": "",
		"title": "",
		"opening": "",
		"clarity": 0,
		"warmth": 0,
		"tokens": 0,
		"vetoes": 0,
		"rebate": 0,
		"history_lines": [],
	}

	for i in ids.size():
		var id := ids[i]
		var manifest: Dictionary = manifests[id]
		var ks: Dictionary = manifest.keepsake
		var pin: Dictionary = manifest.get("map_pin", {}) if manifest.get("map_pin") is Dictionary else {}
		var record: Dictionary = records.get(id, {})
		var unlock_key := String(ks.get("unlock_key", "done"))
		var unlocked := bool(record.get(unlock_key, false))
		var done := bool(record.get("done", false))
		if unlocked:
			unlocked_count += 1
		var subtitle := String(ks.get("subtitle", ""))
		var year_short := _extract_year_short(subtitle)
		var avatar_rel := String(pin.get("avatar", ""))
		var avatar_path := Registry.resolve(id, avatar_rel) if not avatar_rel.is_empty() else ""
		var choice_summary := _describe_record_choice(record) if (unlocked or done) else ""
		if not choice_summary.is_empty() and (unlocked or done):
			history_lines.append("%02d · %s：%s" % [i + 1, String(ks.get("title", "")), choice_summary])
		items.append({
			"index": i + 1,
			"task_id": id,
			"id": String(ks.get("id", id)),
			"title": String(ks.get("title", id)),
			"subtitle": subtitle,
			"year": year_short,
			"summary": String(ks.get("summary", "")),
			"unlocked": unlocked,
			"done": done,
			"avatar": avatar_path,
			"task_title": String(pin.get("title", manifest.get("name", id))),
			"choice_summary": choice_summary,
		})
		if record.has("ending_tier") and done and not String(record.get("ending_tier", "")).is_empty():
			var tier := String(record.get("ending_tier", ""))
			var info: Dictionary = ENDING_CATALOG.get(tier, ENDING_CATALOG["clear_guardian"])
			ending_archive = {
				"unlocked": true,
				"tier": tier,
				"title": String(info.title),
				"opening": String(info.opening),
				"clarity": int(record.get("ending_clarity", snap.get("clarity", 0))),
				"warmth": int(record.get("ending_warmth", snap.get("warmth", 0))),
				"tokens": int(record.get("ending_tokens", snap.get("tokens", 0))),
				"vetoes": int(record.get("ending_vetoes", snap.get("vetoes", 0))),
				"rebate": int(record.get("ending_rebate", snap.get("nextRebate", 0))),
				"history_lines": [],
			}

	ending_archive["history_lines"] = history_lines.duplicate()
	return {
		"items": items,
		"unlocked_count": unlocked_count,
		"total_count": items.size(),
		"ending": ending_archive,
	}


func _act_index_for_order(order: int) -> int:
	for i in ACT_CHAPTERS.size():
		if order >= int(ACT_CHAPTERS[i].min) and order <= int(ACT_CHAPTERS[i].max):
			return i
	return -1


func _act_for_order(order: int) -> Dictionary:
	var idx := _act_index_for_order(order)
	return ACT_CHAPTERS[idx] if idx >= 0 else {"act": "走访", "year": "", "headline": ""}


func _extract_period(subtitle: String, fallback: String) -> String:
	var cleaned := subtitle.strip_edges()
	if cleaned.is_empty():
		return fallback
	var parts := cleaned.split("·")
	var first := parts[0].strip_edges()
	return first if not first.is_empty() else fallback


func _extract_year_short(subtitle: String) -> String:
	var re := RegEx.create_from_string("(20\\d{2}(?:[–-]20\\d{2})?)")
	var m := re.search(subtitle)
	return m.get_string(1) if m != null else ""


func _describe_record_choice(record: Dictionary) -> String:
	if record.has("ending_tier"):
		var tier := String(record.get("ending_tier", ""))
		var title := String(ENDING_CATALOG.get(tier, {}).get("title", "五村共治落印"))
		return "达成结局「%s」· 封卷水质 %d · 烟火 %d · 善水筹码 %d" % [
			title, int(record.get("ending_clarity", 0)), int(record.get("ending_warmth", 0)), int(record.get("ending_tokens", 0))
		]
	if record.has("stance") and record.has("pledged"):
		var stance := String(record.get("stance", ""))
		var refusals := int(record.get("refusals", 0))
		var base := "老樟树下推心置腹落定首印，林权证留存王家" if stance == "empathetic" else ("按章说明权责后落定首印，林权证留存王家" if stance == "cautious" else "老樟树下首印落定，护水公约破冰启程")
		return base + ("（曾遭婉拒后再访破冰）" if refusals > 0 else "")
	if record.has("xiaolin_choice") and record.has("chen_choice"):
		var parts := PackedStringArray()
		match String(record.get("xiaolin_choice", "")):
			"advance": parts.append("善水预支工钱稳住小林")
			"report": parts.append("公告通报严守停药规矩")
		match String(record.get("chen_choice", "")):
			"charter_fleet": parts.append("以五年凭证展期并筹组运料车队")
			"buyout_force": parts.append("折价买断清结旧账")
		if bool(record.get("liping_hired", false)):
			parts.append("聘丽萍入巡山护水队")
		return "；".join(parts) if not parts.is_empty() else "四十三户停药两载，北溪复测水色转清"
	if record.has("approach") and record.has("beam_repaired"):
		match String(record.get("approach", "")):
			"respect_craft": return "敬请老蒋掌墨，依鲁班杖古法燕尾榫修稳百年主梁"
			"contract_push": return "依租约工期赶工修缮，沿用木杖三道老墨线"
		return "旧礼堂十一开间主梁修稳，融入设计图书馆新生"
	if record.has("maker_share") and record.has("homestay_eco"):
		var maker := int(record.get("maker_share", 0))
		var workshop := int(record.get("workshop_share", 0))
		var forest := int(record.get("forest_share", 0))
		var share_str := "竹篮十份定价：手艺人 %d 份 · 工坊 %d 份 · 护林 %d 份" % [maker, workshop, forest] if maker > 0 else "紫铜竹编走出山谷"
		return share_str + "；茶宿接通三级隔油池"
	if record.has("ajie_mode") and record.has("resolution"):
		var parts := PackedStringArray()
		match String(record.get("ajie_mode", "")):
			"appointment_guide": parts.append("引导阿杰撤野营定位、改推实名预约")
			"ban_filming": parts.append("当场叫停直播控流")
		match String(record.get("resolution", "")):
			"cast_veto": parts.append("拍下朱砂一票否决印守住Ⅰ类水与萤火泥岸")
			"compromise_rectify": parts.append("先妥协后遇暴雨油污，出资 12 筹码清淤补救")
		return "；".join(parts) if not parts.is_empty() else "守住龙坞库岸生态承载力红线"
	if record.has("compensation") and record.has("work_note"):
		return "林地保底与人工劈草工钱分栏记清，解开老陈心结"
	if record.has("sampled") and record.has("spot"):
		var spot := String(record.get("spot", ""))
		return "北溪入库口留取基线水样" + ("（编号 %s）" % spot if not spot.is_empty() else " LW-N1 入档")
	if record.has("evidence_placed") and record.has("items_checked"):
		return "三证核验入档，万向慈善信托首笔 33 万元启动款入公账"
	if record.has("wetland_built") and record.has("school_planned"):
		return "弃用商业酒店方案，建成深坝头人工湿地与青山自然学校首堂水源课"
	if record.has("pact_drafted") and record.has("wall_hung"):
		return "逐条议定反哺公约，六十户村民与商户留印挂牌共建"
	if record.has("dinner_shared") and record.has("frictions_resolved"):
		return "化解新老邻里摩擦，长桌晚饭签定十点收声、长辈留座与双向夜校约定"
	if record.has("directors_signed") and record.has("creek_arrived"):
		return "环境与美学双顾问联署章程，石扶梯夏夜校车见证穹宇萤归来"
	return "已完成本段青山走访并归档留存"


## Call just before showing the task scene. `site` is the place that was chosen,
## `home` the scene to return to (empty when the map keeps hosting the task) and
## `back` the caption for the task's return button.
func begin(task: String, options: Dictionary = {}) -> bool:
	if not tasks().has(task):
		return false
	var site := String(options.get("site", ""))
	_serial += 1
	_visit = {
		"task": task, "serial": _serial,
		"site": site if site in tasks()[task].get("sites", []) else "",
		"home": String(options.get("home", ProjectSettings.get_setting("application/run/main_scene"))),
		"back": String(options.get("back", "")),
	}
	return true


## Drop a visit that never reached its scene, or close a hosted one.
func end() -> void:
	_visit = {}


## The task on stage, or "" between visits.
func active() -> String:
	return "" if _visit.is_empty() or _visit.has("left") else String(_visit["task"])


## After a task scene changes back to the map: which task and site it came from.
## Empty on a fresh launch. Reading it clears it.
func take_return() -> Dictionary:
	var visit := _returned
	_returned = {}
	return visit


## Saved values, including changes whose animation has not played.
func snapshot() -> Dictionary:
	return GameStore.field_map_snapshot()


## Values as far as the map has shown them. Advances with acknowledge().
func display_snapshot() -> Dictionary:
	return snapshot() if GameStore.next_map_feedback().is_empty() else GameStore.map_display_snapshot()


func next_feedback() -> Dictionary:
	return GameStore.next_map_feedback()


func acknowledge(event: Dictionary) -> bool:
	return GameStore.acknowledge_map_feedback(event["revision"], event["index"])


# ---- Task side ---------------------------------------------------------------

## Everything a task scene is given. `standalone_task` names the task to assume
## when the scene is opened directly from the editor or a test.
func entry(standalone_task: String = "") -> Dictionary:
	if active().is_empty() and not begin(standalone_task):
		return {}
	var task: String = _visit["task"]
	if not _visit.has("resume"):
		_arrive(task)
	var read: Dictionary = GameStore.read_map_task(task)
	var progress: Dictionary = read["state"] if read.has("state") else snapshot()
	var done := {}
	for id: String in progress["tasks"]:
		done[id] = progress["tasks"][id].get("done", false)
	var record: Dictionary = progress["tasks"].get(task, {})
	var history := _published_history(progress["tasks"], tasks().get(task, {}).get("reads_history", []))
	progress.erase("tasks")
	return {
		"task": task, "site": _visit["site"], "resume": _visit["resume"], "back": _visit["back"],
		"progress": progress, "record": record, "done": done, "available": read.get("available", []), "history": history,
	}


## Only completed tasks can publish named scalar outcomes to a later chronicle.
func _published_history(records: Dictionary, requested: Array) -> Dictionary:
	var history := {}
	if requested.is_empty():
		return history
	for id: String in records:
		var record: Dictionary = records[id]
		if not record.get("done", false):
			continue
		var published: Dictionary = tasks().get(id, {}).get("publishes_history", {})
		for key: String in published:
			if key in requested:
				var value: Variant = record.get(published[key])
				if value is String or value is int or value is bool:
					history[key] = value
	return history


## Settle one action through this task's rules. True only once it is saved.
func submit(op: String, args: Dictionary = {}) -> bool:
	return not active().is_empty() and GameStore.submit_map_task(_visit["task"], op, args)


## Record where the player stands so that the map can stamp the site and a later
## visit can resume there.
func remember(site: String, pose: Dictionary = {}) -> void:
	if not _visit.is_empty():
		OldVisit.record_stop(site, pose, _visit["task"])


## Return to whichever map opened this task.
func leave() -> void:
	if active().is_empty():
		return
	var home: String = _visit["home"]
	if home.is_empty():
		var task: String = _visit["task"]
		_visit = {}
		left.emit(task)
		return
	# The scene may still remember its last stop while it exits.
	_visit["left"] = true
	_returned = {"task": _visit["task"], "site": _visit["site"]}
	var transition := get_node_or_null("/root/SceneTransition")
	if transition != null and transition.has_method("return_to_hub") and not bool(transition.get("busy")):
		var rollback := func() -> void:
			_returned = {}
			_visit.erase("left")
		if transition.return_to_hub(home, rollback):
			return
	if get_tree().change_scene_to_file(home) != OK:
		_returned = {}
		_visit.erase("left")


func _scene(task: String) -> String:
	return Registry.resolve(task, String(tasks().get(task, {}).get("scene", "")))


func _arrive(task: String) -> void:
	_visit["resume"] = {}
	# With no site chosen, continue where this task last stopped.
	if _visit["site"].is_empty() and OldVisit.last_task in ["", task] and OldVisit.last_site in tasks()[task].get("sites", []):
		_visit["site"] = OldVisit.last_site
		_visit["resume"] = OldVisit.walk_pose.duplicate(true)
	var stage := get_tree().current_scene
	if stage:
		stage.tree_exited.connect(_drop.bind(_visit["serial"]), CONNECT_ONE_SHOT)


func _drop(serial: int) -> void:
	if _visit.get("serial") == serial:
		_visit = {}
