extends Control
## The 1586 × 992 composition is the registered paper proof. Terrain, homes and walkers
## receive separate measurements; the seven etched 3D landmarks use this same projection.
const Walkers = preload("res://src/ui/field_atlas_walkers.gd")
const Pigment := preload("res://src/ui/field_atlas_pigment.gdshader")
const HomeInk := preload("res://src/ui/field_home_ink.gdshader")
const ATLAS := "res://assets/field_atlas/"
const HOME_INKS := [0, 2, 1, 0, 3, 2, 3]
const DATA := "res://data/field_atlas.json"
const PEN := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")
const SHEET := Vector2(1586, 992)
const PLATE := Rect2(54, 154, 1478, 704)
const PORTRAIT_LABELS := {"market": Vector2(.17,.72), "school":Vector2(.36,.79), "hall":Vector2(.22,.53),
	"library":Vector2(.48,.68), "visitor":Vector2(.40,.40), "nature":Vector2(.67,.55), "lake":Vector2(.82,.39)}

var atlas: Dictionary
var tokens := 0
var warmth := -1
var clarity := 20
var capital := 0
var water_mix := 0.0
var building_mix := 0.0
var restored_sites: Dictionary = {}
var motion: Walkers
var _valley: TextureRect
var _pigment: ShaderMaterial
var _first_repairs := 0.0
var _later_repairs := 0.0
var _yards: Node2D
var _inks: ShaderMaterial
var _homes: Array[Texture2D] = []
var _wash: Tween
var _has_reading := false
var stage_text := ""
var view_zoom := 1.0
var _copy: Dictionary


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	atlas = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_panorama.json"))
	# The terrain lies below the homes, engraved place names and moving figures.
	var backing := Control.new()
	backing.name = "PaperAndTerrain"
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.show_behind_parent = true
	add_child(backing)
	_valley = _backing_print(backing, "valley_winter")
	_pigment = ShaderMaterial.new()
	_pigment.shader = Pigment
	_pigment.set_shader_parameter("clear_print", load(ATLAS + "valley_clear.webp"))
	_valley.material = _pigment
	_yards = Node2D.new()
	_yards.name = "Homes"
	_yards.show_behind_parent = true
	_inks = ShaderMaterial.new()
	_inks.shader = HomeInk
	_inks.set_shader_parameter("building_zones", load(ATLAS + "homes/materials.png"))
	_yards.material = _inks
	add_child(_yards)
	_yards.draw.connect(_draw_homes)
	for i in 5:
		_homes.append(load(ATLAS + "homes/%d.webp" % i))
	motion = Walkers.new()
	motion.name = "Walkers"
	add_child(motion)
	motion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	motion.prepare(atlas)
	EntryPreferences.reduced_motion_changed.connect(_motion_changed)


func _backing_print(backing: Control, id: String) -> TextureRect:
	var printed := TextureRect.new()
	printed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	printed.texture = load(ATLAS + id + ".webp")
	printed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backing.add_child(printed)
	return printed


func _motion_changed(reduce: bool) -> void:
	if reduce and _wash and _wash.is_running():
		_wash.kill()
		_blend_water(_water_amount(clarity))


func set_readings(balance: int, people: int, water: int, invested: int, completed: float) -> void:
	var previous := clarity
	tokens = balance
	warmth = people
	clarity = clampi(water, 0, 100)
	capital = invested
	_first_repairs = maxf(smoothstep(0.0, 33.0, capital), completed)
	building_mix = maxf(smoothstep(33.0, 43.0, capital), completed)
	_later_repairs = maxf(smoothstep(43.0, 100.0, capital), smoothstep(.5, 1.0, completed))
	stage_text = _copy.new_village if building_mix >= .95 else (_copy.clear_water if clarity >= 61 else _copy.first_visit)
	_inks.set_shader_parameter("warmth", clampf(warmth / 100.0, 0.0, 1.0))
	_yards.queue_redraw()
	motion.set_warmth(warmth)
	if not _has_reading or clarity != previous:
		if _wash:
			_wash.kill()
		var tint := _water_amount(clarity)
		if _has_reading and not EntryPreferences.reduced_motion and is_visible_in_tree():
			_wash = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_wash.tween_method(_blend_water, water_mix, tint, .85)
			if clarity > previous:
				motion.show_ripple()
		else:
			_blend_water(tint)
	_has_reading = true
	queue_redraw()


func _water_amount(reading: float) -> float:
	var anchors: Array = atlas.reference_clarity
	var washes: Array = atlas.clear_mix
	if reading < anchors[0]:
		return lerpf(-.16, washes[0], reading / float(anchors[0]))
	if reading > anchors[2]:
		return lerpf(washes[2], 1.17, inverse_lerp(anchors[2], 100, reading))
	if reading <= anchors[1]:
		return lerpf(washes[0], washes[1], clampf(inverse_lerp(anchors[0], anchors[1], reading), 0, 1))
	return lerpf(washes[1], washes[2], clampf(inverse_lerp(anchors[1], anchors[2], reading), 0, 1))


func _blend_water(t: float) -> void:
	water_mix = t
	_pigment.set_shader_parameter("clarity", t)


func plate_rect() -> Rect2:
	var s := size / SHEET
	return Rect2(PLATE.position * s, PLATE.size * s)


func world_point(xy: Array) -> Vector2:
	var plate := plate_rect()
	return plate.position + Vector2(xy[0] / atlas.extent[0], xy[1] / atlas.extent[1]) * plate.size


func unit_scale() -> Vector2:
	return size / SHEET


func narrow() -> bool:
	return get_parent().size.x < get_parent().size.y * .91


func site_restoration(id: String) -> float:
	return float(restored_sites.get(id, building_mix))


func site_label(id: String) -> String:
	var site: Dictionary = atlas.sites[id]
	return site.new_name if site_restoration(id) >= .55 else site.old_name


func pin_center(id: String) -> Vector2:
	if narrow():
		return size * PORTRAIT_LABELS[id]
	var site: Dictionary = atlas.sites[id]
	return world_point(site.point) + Vector2(site.offset[0], site.offset[1]) * unit_scale()


func font_size_for_site() -> int:
	var s := size.x / SHEET.x
	var original := maxi(10, roundi((40.0 if narrow() else 17.0) * s))
	return maxi(4, roundi(original / maxf(1.0, view_zoom / 1.65)))


func image_box(id: String) -> Rect2:
	var site: Dictionary = atlas.sites[id]
	var s := unit_scale()
	# On a phone the illustrated slips are spaced outward from the same geographic pins.
	var extra := 1.32 if narrow() else 1.0
	var limit := Vector2(site.width, 39) * s * extra / maxf(1.0, view_zoom / 2.0)
	var foot := pin_center(id) - Vector2(0, 3.0 * s.y)
	return Rect2(foot - Vector2(limit.x * .5, limit.y), limit)


func label_rect(id: String) -> Rect2:
	var font_size := font_size_for_site()
	var words := site_label(id)
	var w := PEN.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var h := PEN.get_height(font_size)
	var mid := pin_center(id) + Vector2(0, 9.0 * unit_scale().y / maxf(1.0, view_zoom / 1.65))
	return Rect2(mid - Vector2(w, h) * .5, Vector2(w, h))


func fit() -> void:
	var plate := plate_rect()
	_valley.position = plate.position
	_valley.size = plate.size
	_yards.queue_redraw()
	motion.fit(plate)
	queue_redraw()


func _draw() -> void:
	if not _valley or size.x <= 0:
		return
	var s := unit_scale()
	for id: String in atlas.sites:
		var info: Dictionary = atlas.sites[id]
		var at := world_point(info.point)
		var center := pin_center(id)
		var elbow := Vector2(lerpf(at.x, center.x, .45), at.y)
		var end := center - Vector2(0, 5.0 * s.y)
		var ink := Color("3d5649b8")
		var width := maxf(.85, 1.05 * s.x)
		if info.provisional:
			draw_dashed_line(at, elbow, ink, width, 3.0 * s.x, true, true)
			draw_dashed_line(elbow, end, ink, width, 3.0 * s.x, true, true)
			draw_arc(at, 3.2 * s.x, 0, TAU, 20, Color("2e6256cc"), width, true)
			draw_circle(at, 1.5 * s.x, Color("2e6256cc"), true, -1.0, true)
		else:
			draw_polyline(PackedVector2Array([at, elbow, end]), ink, width, true)
			draw_arc(at, 4.4 * s.x, 0, TAU, 20, Color("9c382578"), width * 0.85, true)
			draw_circle(at, 2.75 * s.x, Color("9c3825"), true, -1.0, true)
		var bounds := label_rect(id)
		var font_size := font_size_for_site()
		var baseline := bounds.position + Vector2(0, PEN.get_ascent(font_size))
		# Rasterize lettering at its final screen size while the paper moves beneath it.
		draw_set_transform(baseline, 0, Vector2.ONE / view_zoom)
		var screen_font := roundi(font_size * view_zoom)
		draw_string_outline(PEN, Vector2.ZERO, site_label(id), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font,
			maxi(2, roundi(2.4 * s.x)), Color("f6efdc"))
		draw_string(PEN, Vector2.ZERO, site_label(id), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font, Color("1c2f2a"))
		draw_set_transform(Vector2.ZERO)


func _draw_homes() -> void:
	var s := unit_scale()
	for index: int in atlas.houses.size():
		var house: Dictionary = atlas.houses[index]
		var at := world_point(house.point)
		var palette: int = HOME_INKS[(index * 5 + floori(index / 7.0)) % HOME_INKS.size()]
		var stagger := (index * 23 % 71) / 71.0
		# Keep historic yards and ordinary repaired homes among current self-builds.
		var modern := 0.0
		if index % 7 in [1, 2, 4, 5]:
			modern = smoothstep(stagger * .48, stagger * .48 + .52, _later_repairs)
		if modern < .999:
			_draw_early_home(house, index, at, s, palette, stagger, 1.0 - modern)
		if modern > .001:
			var kind := 3 if index % 7 in [1, 4] else 4
			_home(kind, at, house.late_width + (6.5 if kind == 3 else 5.0), s, modern, house.flip, palette)


func _draw_early_home(house: Dictionary, index: int, at: Vector2, s: Vector2, palette: int, stagger: float, alpha: float) -> void:
	var kind: int = house.late_kind
	var progress := building_mix
	if not house.early:
		if progress > .48:
			_home(kind, at, house.late_width, s, alpha * smoothstep(.48, 1.0, progress), house.flip, palette)
		return
	var repaired := smoothstep(stagger * .6, stagger * .6 + .4, _first_repairs)
	var width: float = house.width * lerpf(.89, 1.0, repaired)
	var new_width: float = house.late_width
	if kind == 0:
		if index % 4 == 0 or _later_repairs == 0.0:
			_home(0, at, width, s, alpha, house.flip, palette, repaired)
			return
		kind = 2 if index % 3 == 0 else 1
		new_width += 2.0 if kind == 2 else 0.0
		progress = _later_repairs
	progress = smoothstep(stagger * .62, stagger * .62 + .38, progress)
	if progress <= .001:
		_home(0, at, width, s, alpha, house.flip, palette, repaired)
	elif progress >= .999:
		_home(kind, at, new_width, s, alpha, house.flip, palette)
	else:
		var lower := 1 if kind == 2 and progress >= .5 else 0
		var upper := 1 if kind == 2 and progress < .5 else kind
		var blend := progress * 2.0 - lower if kind == 2 else progress
		_home(lower, at, width, s, alpha * (1.0 - blend), house.flip, palette, repaired)
		_home(upper, at, new_width, s, alpha * blend, house.flip, palette)


func _home(kind: int, at: Vector2, width: float, s: Vector2, alpha: float, flip: bool, palette: int, repaired: float = 1.0) -> void:
	var tex := _homes[kind]
	var height_limit := 25.0 if kind >= 3 else 19.0
	var dimensions := tex.get_size() * minf(width / tex.get_width(), height_limit / tex.get_height()) * s
	var parcel := Color(palette / 3.0, kind / 4.0, repaired, alpha * .92)
	_yards.draw_set_transform(at, 0, Vector2(-1 if flip else 1, 1))
	_yards.draw_texture_rect(tex, Rect2(Vector2(-dimensions.x * .5, -dimensions.y), dimensions), false, parcel)
	_yards.draw_set_transform(Vector2.ZERO)
