extends Node3D
## The loose visit record sits beside the closed book. Its paper and clip are Blender meshes.
const SLIP := preload("res://assets/field_desk/register/reading_slip.glb")
const PRINT := preload("res://assets/field_desk/register/reading_slip.webp")
const HAND := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")

var handwriting_font := FontVariation.new()
var _location: Label3D
var _count: Label3D
var _copy: Dictionary


func _ready() -> void:
	_copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_register.json"))
	var model := SLIP.instantiate()
	add_child(model)
	var surface := model.find_child("ReadingSlip", true, false) as MeshInstance3D
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = PRINT
	ink.albedo_color = Color(0.97, 0.95, 0.89, 1.0)
	ink.roughness = 0.94
	ink.metallic_specular = 0.08
	surface.material_override = ink
	handwriting_font.base_font = HAND
	handwriting_font.variation_embolden = .13
	handwriting_font.spacing_glyph = -1
	_location = _handwriting(-1.08, -.23, .0041, -1.4, Color("24322e"))
	_count = _handwriting(-1.04, .70, .0041, .8, Color("425047"))


func _handwriting(x: float, z: float, pixel: float, angle: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = handwriting_font
	label.font_size = 56
	label.pixel_size = pixel
	label.modulate = color
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.position = Vector3(x, .046, z)
	label.rotation.x = -PI / 2.0
	label.rotate_y(deg_to_rad(angle))
	add_child(label)
	return label


func configure(site_name: String, visited_count: int, total: int) -> void:
	_location.text = site_name if not site_name.is_empty() else _copy.map_name
	_count.text = _copy.count % [visited_count, total]
	if total > 0 and visited_count == total:
		_count.text += "　" + String(_copy.completed)
