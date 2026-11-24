extends RefCounted
## Loads and validates all content tables (households, cards, ledger, facts, prologue, story, ui).

const SimTypes = preload("res://src/sim/types.gd")
const SimEndings = preload("res://src/sim/endings.gd")
const Config = preload("res://src/sim/config.gd")

const HOUSEHOLD_IDS: Array[String] = ["h01", "h02", "h03", "h04", "h05", "h06", "h07", "h08"]
const TEXT_FIELDS: Array[String] = ["name", "who", "needText", "keepsake", "quote", "arc"]

var households: Dictionary = {}
var cards: Dictionary = {}
var chapters: Dictionary = {}
var ledger: Array[Dictionary] = []
var facts: Array[Dictionary] = []
var prologue: Dictionary = {}
var teaser: Dictionary = {}
var story: Dictionary = {}
var ui: Dictionary = {}
var chapter_map: Dictionary = {}
var chapter_atlas: Dictionary = {}
var map_tasks: Dictionary = {}
var errors: PackedStringArray = []


func load_all() -> void:
	errors = PackedStringArray()
	load_households()
	load_cards()
	load_chapters()
	load_ledger()
	load_facts()
	load_prologue()
	load_story()
	load_ui()
	load_chapter_map()


func load_chapter_map() -> void:
	chapter_map.clear()
	chapter_atlas.clear()
	map_tasks.clear()
	var data: Variant = _parse_json("res://data/chapter_map.json")
	if not data is Dictionary or not data.get("copy") is Dictionary or not data.get("pins") is Array or not data.get("nodes") is Array:
		errors.append("chapter_map: expected copy, pins and nodes")
		return
	var atlas: Variant = _parse_json(data.get("atlas", ""))
	if not atlas is Dictionary or not atlas.get("editions") is Array or not atlas.get("landmarks") is Array:
		errors.append("chapter_atlas: missing editions or landmarks")
		return
	chapter_atlas = atlas
	for pin in data["pins"] + data["nodes"]:
		if not pin is Dictionary or not pin.get("id") is String:
			errors.append("chapter_map: missing point ID")
			return
		for key in ["anchor", "label"]:
			var uv: Variant = pin.get(key)
			if not uv is Array or uv.size() != 2 or not (uv[0] is float or uv[0] is int) or not (uv[1] is float or uv[1] is int):
				errors.append("chapter_map.%s: expected two coordinates" % key)
				return
			if not Rect2(0, 0, 1, 1).has_point(Vector2(uv[0], uv[1])):
				errors.append("chapter_map.%s: point outside artwork" % key)
				return
	for pin in data["pins"]:
		var id: String = pin["id"]
		var task: Variant = _parse_json("res://tasks/%s/task.json" % id)
		if not task is Dictionary or task.get("id") != id or map_tasks.has(id):
			errors.append("chapter_map: invalid or repeated task %s" % id)
			return
		for key in ["pin", "place", "name", "brief", "result", "art"]:
			if str(task.get(key, "")).strip_edges().is_empty():
				errors.append("tasks/%s: missing %s" % [id, key])
				return
		map_tasks[id] = task
	chapter_map = data


func load_households(path: String = "res://data/households.json") -> void:
	households.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	var issues := validate_households(parsed)
	if not issues.is_empty():
		errors.append_array(issues)
		return
	for record: Dictionary in parsed:
		households[record["id"]] = record


func load_cards(path: String = "res://data/cards.json") -> void:
	cards.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	var issues := validate_cards(parsed)
	if not issues.is_empty():
		errors.append_array(issues)
		return
	for card: Dictionary in parsed:
		cards[card["id"]] = card


func load_ledger(path: String = "res://data/ledger.json") -> void:
	ledger.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	var issues := validate_ledger(parsed)
	if not issues.is_empty():
		errors.append_array(issues)
		return
	for row: Dictionary in parsed:
		ledger.append(row)


func load_chapters(path: String = "res://data/chapters.json") -> void:
	chapters.clear()
	var parsed: Variant = _parse_json(path)
	if not parsed is Dictionary:
		errors.append("%s: expected chapter dictionary" % path)
		return
	for id: String in Config.CHAPTERS:
		var chapter: Dictionary = parsed.get(id, {})
		for key in ["name", "subtitle", "year", "place", "question", "situation", "photo"]:
			if str(chapter.get(key, "")).strip_edges().is_empty():
				errors.append("%s.%s: missing %s" % [path, id, key])
		var seats: Array = chapter.get("seats", [])
		if seats.size() != 3:
			errors.append("%s.%s: expected three speakers" % [path, id])
		for seat: Dictionary in seats:
			_check_text_fields(seat, ["name", "role", "line"], id)
		for motion: String in Config.MOTIONS[id]:
			_check_text_fields(chapter.get("motions", {}).get(motion, {}), ["title", "detail", "result"], id + "." + motion)
		for note: String in Config.FIELD_NOTES[id]:
			_check_text_fields(chapter.get("notes", {}).get(note, {}), ["title", "detail", "finding"], id + "." + note)
		var photo_path := "res://assets/textures/qingshan/ref-%s.webp" % chapter.get("photo", "")
		if not ResourceLoader.exists(photo_path):
			errors.append("%s.%s: missing photograph" % [path, id])
	chapters = parsed


func _check_text_fields(row: Dictionary, keys: Array, context: String) -> void:
	for key: String in keys:
		if str(row.get(key, "")).strip_edges().is_empty():
			errors.append("chapters.%s: missing %s" % [context, key])


func load_facts(path: String = "res://data/facts.json") -> void:
	facts.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	var issues := validate_facts(parsed)
	if not issues.is_empty():
		errors.append_array(issues)
		return
	for fact: Dictionary in parsed:
		facts.append(fact)


func load_prologue(path: String = "res://data/prologue.json") -> void:
	prologue.clear()
	teaser.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	if not parsed is Dictionary or not parsed.has("prologue") or not parsed.has("teaser"):
		errors.append("%s: expected prologue and teaser sections" % path)
		return
	prologue = parsed["prologue"]
	teaser = parsed["teaser"]


func load_story(path: String = "res://data/story.json") -> void:
	story.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	var issues := validate_story(parsed)
	if not issues.is_empty():
		errors.append_array(issues)
		return
	story = parsed


func load_ui(path: String = "res://data/ui.json") -> void:
	ui.clear()
	var parsed: Variant = _parse_json(path)
	if parsed == null:
		return
	if not parsed is Dictionary:
		errors.append("%s: expected a JSON object" % path)
		return
	ui = parsed


func _parse_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		errors.append("%s: file not found" % path)
		return null
	var parser := JSON.new()
	var result := parser.parse(FileAccess.get_file_as_string(path))
	if result != OK:
		errors.append("%s line %d: %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return null
	return parser.data


static func validate_households(value: Variant) -> PackedStringArray:
	var issues: PackedStringArray = []
	if not value is Array:
		return ["households: expected an array"]
	var seen: Array[String] = []
	for index in value.size():
		var record: Variant = value[index]
		var location := "households[%d]" % index
		if not record is Dictionary:
			issues.append("%s: expected an object" % location)
			continue
		var id: Variant = record.get("id")
		if not id is String or not id in HOUSEHOLD_IDS:
			issues.append("%s.id: expected h01 through h08" % location)
		elif id in seen:
			issues.append("%s.id: duplicate %s" % [location, id])
		else:
			seen.append(id)
		for field in TEXT_FIELDS:
			var text: Variant = record.get(field)
			if not text is String or text.strip_edges().is_empty():
				issues.append("%s.%s: expected non-empty text" % [location, field])
		if not record.get("draft") is bool:
			issues.append("%s.draft: expected a boolean" % location)
	for id in HOUSEHOLD_IDS:
		if not id in seen:
			issues.append("households: missing %s" % id)
	return issues


static func validate_cards(value: Variant) -> PackedStringArray:
	var issues: PackedStringArray = []
	if not value is Array:
		return ["cards: expected an array"]
	var seen: Array[String] = []
	for ci in value.size():
		var card: Variant = value[ci]
		var loc := "cards[%d]" % ci
		if not card is Dictionary:
			issues.append("%s: expected an object" % loc)
			continue
		var cid: Variant = card.get("id")
		if not cid is String or cid.strip_edges().is_empty():
			issues.append("%s.id: expected non-empty string" % loc)
		elif cid in seen:
			issues.append("%s.id: duplicate %s" % [loc, cid])
		else:
			seen.append(cid)
			loc = "cards[%s]" % cid
		for field in ["title", "situation"]:
			var text: Variant = card.get(field)
			if not text is String or text.strip_edges().is_empty():
				issues.append("%s.%s: expected non-empty text" % [loc, field])
		if not card.get("draft") is bool:
			issues.append("%s.draft: expected a boolean" % loc)
		var archive: Variant = card.get("archive")
		if not archive is Dictionary:
			issues.append("%s.archive: expected an object" % loc)
		else:
			for af in ["text", "source"]:
				var atext: Variant = archive.get(af)
				if not atext is String or atext.strip_edges().is_empty():
					issues.append("%s.archive.%s: expected non-empty text" % [loc, af])
		var options: Variant = card.get("options")
		if not options is Array or options.size() != 3:
			issues.append("%s.options: expected 3 options" % loc)
			continue
		for oi in options.size():
			var opt: Variant = options[oi]
			var oloc := "%s.options[%d]" % [loc, oi]
			if not opt is Dictionary:
				issues.append("%s: expected an object" % oloc)
				continue
			var okey: Variant = opt.get("key")
			if not okey is String or not (okey in ["a", "b", "c"]):
				issues.append("%s.key: expected a, b, or c" % oloc)
			var otext: Variant = opt.get("text")
			if not otext is String or otext.strip_edges().is_empty():
				issues.append("%s.text: expected non-empty text" % oloc)
			var effects: Variant = opt.get("effects")
			if not effects is Array:
				issues.append("%s.effects: expected an array" % oloc)
				continue
			for ei in effects.size():
				var eff: Variant = effects[ei]
				var eloc := "%s.effects[%d]" % [oloc, ei]
				if not eff is Dictionary:
					issues.append("%s: expected an object" % eloc)
					continue
				var op: Variant = eff.get("op")
				if not op is String or not (op in SimTypes.VALID_EFFECT_OPS):
					issues.append("%s.op: unknown effect op '%s'" % [eloc, str(op)])
				elif op == "flag" and not (String(eff.get("name", "")) in SimTypes.VALID_FLAGS):
					issues.append("%s.name: unknown flag '%s'" % [eloc, str(eff.get("name", ""))])
				elif op == "contractMode" and not (String(eff.get("value", "")) in SimTypes.VALID_MODES):
					issues.append("%s.value: unknown contractMode '%s'" % [eloc, str(eff.get("value", ""))])
	for req_id in ["E01", "E02", "E04", "E05", "E06"]:
		if not req_id in seen:
			issues.append("cards: missing required card %s" % req_id)
	return issues


static func validate_ledger(value: Variant) -> PackedStringArray:
	var issues: PackedStringArray = []
	if not value is Array:
		return ["ledger: expected an array"]
	var has_fallback: Dictionary = {}
	for i in value.size():
		var row: Variant = value[i]
		var loc := "ledger[%d]" % i
		if not row is Dictionary:
			issues.append("%s: expected an object" % loc)
			continue
		var who: Variant = row.get("who")
		if not who is String or not (who in SimEndings.LEDGER_ORDER):
			issues.append("%s.who: invalid target '%s'" % [loc, str(who)])
		var text: Variant = row.get("text")
		if not text is String or text.strip_edges().is_empty():
			issues.append("%s.text: expected non-empty text" % loc)
		var when: Variant = row.get("when")
		if not when is Dictionary:
			issues.append("%s.when: expected an object" % loc)
		else:
			if when.is_empty() and who is String:
				has_fallback[who] = true
			for wk in when.keys():
				if not (String(wk) in SimEndings.VALID_WHEN_KEYS):
					issues.append("%s.when.%s: unknown condition key" % [loc, str(wk)])
	for who: String in SimEndings.LEDGER_ORDER:
		if not has_fallback.get(who, false):
			issues.append("ledger: missing fallback (empty when) for %s" % who)
	return issues


static func validate_facts(value: Variant) -> PackedStringArray:
	var issues: PackedStringArray = []
	if not value is Array or value.is_empty():
		return ["facts: expected non-empty array"]
	for i in value.size():
		var row: Variant = value[i]
		var loc := "facts[%d]" % i
		if not row is Dictionary:
			issues.append("%s: expected an object" % loc)
			continue
		for field in ["text", "source"]:
			var text: Variant = row.get(field)
			if not text is String or text.strip_edges().is_empty():
				issues.append("%s.%s: expected non-empty text" % [loc, field])
	return issues


static func validate_story(value: Variant) -> PackedStringArray:
	var issues: PackedStringArray = []
	if not value is Dictionary or not value.get("knots") is Dictionary:
		return ["story: expected object with knots dictionary"]
	var knots: Dictionary = value["knots"]
	for id: String in HOUSEHOLD_IDS:
		var knot := "%s_visit" % id
		if not knots.has(knot):
			issues.append("story: missing knot %s" % knot)
	for interlude_knot in ["interlude_signed", "interlude_unsigned"]:
		if not knots.has(interlude_knot):
			issues.append("story: missing knot %s" % interlude_knot)
	return issues
