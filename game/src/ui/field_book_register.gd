extends Node3D
## The back of the front board and the first bound leaf carry the two register prints.

const LEFT_PRINT := "res://assets/field_desk/register/left.webp"
const RIGHT_PRINT := "res://assets/field_desk/register/right.webp"
const SEAL_MODEL := "res://assets/field_desk/register/village_seal.glb"
const PAGE := Vector2(3.64, 5.17)
const KEEP := Vector2(.5, .82)
const START := Vector2(.5, .80)
const STAMP_PAD := Vector2(.776, .778)
const SEAL_REST := Vector2(.95, .755)

var left: Node3D
var right: Node3D
var hinge := Node3D.new()
var _seal: Node3D
var _bookmark: MeshInstance3D
var _focus_ring: MeshInstance3D
var _impression: MeshInstance3D
var _seal_ink: Label3D
var _location: Label3D
var _scope: Label3D
var _error: Label3D
var _font: Font
var _words: Dictionary
var _large_type := false


func setup(cover: Node3D, font: Font, pen: Font) -> void:
	_font = font
	_words = JSON.parse_string(FileAccess.get_file_as_string("res://data/book_progress.json"))
	left = Node3D.new()
	left.name = "CoverPastedown"
	cover.add_child(left)
	left.position = Vector3(1.91, -.079, 0)
	left.rotation.z = PI
	hinge.name = "RegisterBinding"
	add_child(hinge)
	hinge.position = Vector3(-1.89, .316, 0)
	right = Node3D.new()
	right.name = "RegisterLeaf"
	hinge.add_child(right)
	right.position.x = 1.90
	_add_page(left, LEFT_PRINT, false)
	_add_page(right, RIGHT_PRINT, true)
	_location = _handwritten(left, Vector2(.52, .63), .0036, Color("3d423b"), pen, -1.0)
	_scope = _handwritten(right, Vector2(.50, .53), .0033, Color("454640"), pen, .7)
	_error = _handwritten(right, Vector2(.50, .65), .0028, Color("984031"), pen, -1.3)
	_bookmark = _bookmark_tail()
	left.add_child(_bookmark)
	_bookmark.position = _on_page(Vector2(.235, KEEP.y), false) + Vector3.UP * .017
	_focus_ring = _ring(.97, .382, .018, Color("9d3829"))
	right.add_child(_focus_ring)
	_focus_ring.position = _on_page(START, true) + Vector3.UP * .016
	_impression = _ring(.266, .26, .022, Color("af4936"))
	right.add_child(_impression)
	_impression.position = _on_page(STAMP_PAD, true) + Vector3.UP * .019
	_seal_ink = _ink(right, STAMP_PAD, .0033, Color("a44130"))
	_seal_ink.position.y = _impression.position.y + .002
	_seal_ink.text = "青山"
	var packed := load(SEAL_MODEL) as PackedScene
	_seal = packed.instantiate() as Node3D
	right.add_child(_seal)
	reset()
	set_active(false)


func _on_page(uv: Vector2, binding_left: bool) -> Vector3:
	var gutter := uv.x if binding_left else 1.0 - uv.x
	var curl := .046 * exp(-gutter * 16.0) + .016 * exp(-(1.0 - gutter) * 15.0)
	return Vector3((uv.x - .5) * PAGE.x, curl, (uv.y - .5) * PAGE.y)


func _add_page(page: Node3D, path: String, binding_left: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COLS := 20
	for i in COLS:
		var u := float(i) / COLS
		var next := float(i + 1) / COLS
		for uv in [Vector2(u, 0), Vector2(next, 0), Vector2(next, 1),
				Vector2(u, 0), Vector2(next, 1), Vector2(u, 1)]:
			surface.set_uv(uv)
			surface.add_vertex(_on_page(uv, binding_left))
	surface.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(path) as Texture2D
	mat.roughness = .98
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var print := MeshInstance3D.new()
	print.mesh = surface.commit()
	print.material_override = mat
	page.add_child(print)
	# The unprinted back is exposed when the title leaf turns over onto the left.
	var back := MeshInstance3D.new()
	back.mesh = print.mesh
	var reverse := StandardMaterial3D.new()
	reverse.albedo_texture = preload("res://assets/field_desk/panorama/rag_paper.webp")
	reverse.albedo_color = Color("d6cab0")
	reverse.cull_mode = BaseMaterial3D.CULL_FRONT
	reverse.roughness = 1.0
	back.material_override = reverse
	page.add_child(back)


func _ink(parent: Node3D, uv: Vector2, pixel: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = _font
	label.font_size = 52
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	label.double_sided = false
	label.rotation.x = -PI * .5
	label.position = _on_page(uv, parent == right) + Vector3.UP * .012
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = PAGE.x * .82 / pixel
	parent.add_child(label)
	return label


func _colored_mesh(surface: SurfaceTool, color: Color) -> MeshInstance3D:
	var object := MeshInstance3D.new()
	object.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	object.material_override = mat
	object.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return object


func _handwritten(page: Node3D, uv: Vector2, pixel: float, ink: Color, pen: Font, angle: float) -> Label3D:
	var label := _ink(page, uv, pixel, ink)
	label.font = pen
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.position.x -= PAGE.x * .38
	label.line_spacing = 9.0
	label.rotate_y(deg_to_rad(angle))
	return label


func _bookmark_tail() -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [Vector2(-.072,-.21), Vector2(.072,-.21), Vector2(.072,.19),
			Vector2(-.072,-.21), Vector2(.072,.19), Vector2(0,.11),
			Vector2(-.072,-.21), Vector2(0,.11), Vector2(-.072,.19)]:
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(p.x, 0, p.y))
	return _colored_mesh(surface, Color("7a4c32"))


func _ring(rx: float, rz: float, stroke: float, color: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 72:
		for piece: Vector2 in [Vector2(0,0), Vector2(1,0), Vector2(1,1),
				Vector2(0,0), Vector2(1,1), Vector2(0,1)]:
			var a := (float(i) + piece.x) / 72.0 * TAU
			var rag := .007 * sin(a * 7.0) + .006 * cos(a * 11.0)
			var inset := piece.y * stroke
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(cos(a) * (rx + rag - inset), 0, sin(a) * (rz + rag - inset)))
	return _colored_mesh(surface, color)


func set_record(location_line: String, has_visits: bool, scope_line: String) -> void:
	_location.text = location_line
	_scope.text = scope_line if not scope_line.is_empty() else str(_words.reset if has_visits else _words.map_only)


func set_error(message: String) -> void:
	_error.text = message


func fit_text(narrow: bool) -> void:
	if _large_type == narrow:
		return
	_large_type = narrow
	for label: Label3D in [_location, _scope, _error]:
		var pixel := .0036 if label == _location else (.0033 if label == _scope else .0028)
		if narrow:
			pixel *= 1.20
		label.pixel_size = pixel
		label.width = PAGE.x * .82 / pixel


func set_active(value: bool) -> void:
	visible = value
	left.visible = value


func focus_action(id: String) -> void:
	_bookmark.visible = id == "keep"
	_focus_ring.visible = id == "start"


func action_position(id: String) -> Vector3:
	if id == "keep":
		return left.to_global(_on_page(KEEP, false))
	return right.to_global(_on_page(START, true))


func bounds(id: String) -> PackedVector3Array:
	var points := PackedVector3Array()
	var page := left if id == "keep" else right
	var uv := KEEP if id == "keep" else START
	for d in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		points.append(page.to_global(_on_page(uv + Vector2(.31, .092) * d, page == right)))
	return points


func seal_bounds() -> PackedVector3Array:
	var points := PackedVector3Array()
	for x in [-.34, .34]:
		for z in [-.31, .31]:
			for y in [0.0, .84]:
				points.append(_seal.to_global(Vector3(x, y, z)))
	return points


func reset() -> void:
	hinge.rotation.z = 0.0
	_seal.top_level = false
	_error.text = ""
	focus_action("")
	stamp(0.0)


func stamp(t: float) -> void:
	var rest := _on_page(SEAL_REST, true)
	var target := _on_page(STAMP_PAD, true)
	var beside_book := Vector3(PAGE.x * .69, -.30, rest.z)
	var reach := smoothstep(0.0, .43, t)
	var lift := sin(reach * PI) * .66 + (1.0 - smoothstep(.43, .61, t)) * reach * .40
	var withdraw := smoothstep(.69, 1.0, t)
	_seal.position = rest.lerp(target, reach).lerp(beside_book, withdraw) + Vector3.UP * (lift + sin(withdraw * PI) * .67)
	_seal.rotation = Vector3(deg_to_rad(-7.0) * (1.0 - reach + withdraw), -.12, deg_to_rad(3.0) * (1.0 - reach + withdraw))
	_impression.visible = t >= .61
	_seal_ink.visible = _impression.visible
	_seal.visible = true


func turn_leaf(t: float) -> void:
	# The ink goes with the paper, while the wooden stamp stays on the desk.
	if not _seal.top_level:
		var pose := _seal.global_transform
		_seal.top_level = true
		_seal.global_transform = pose
	hinge.rotation.z = (PI - .025) * smoothstep(0.0, .76, t)
