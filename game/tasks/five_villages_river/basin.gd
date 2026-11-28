extends Node3D
## A 35 m contour relief of the Huanghu watershed with five independently lit inlays.

const ROUTES := ["Wangweishan", "Hushan", "Cibi", "Qingbo", "Qingshan"]
const NAMES := ["王位山", "虎山", "赐壁", "清波", "青山"]
const TRAYS := {
	"wangweishan": Vector3(-2.02, .88, -.58), "hushan": Vector3(-1.32, .88, 1.17),
	"cibi": Vector3(2.02, .88, -.58), "qingbo": Vector3(1.32, .88, 1.17),
}

var _channels: Array[MeshInstance3D] = []
var _cool := StandardMaterial3D.new()
var _signed := StandardMaterial3D.new()
var _glow_tween: Tween
var _last_answered := 0
var _last_sealed := false


func _ready() -> void:
	_cool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cool.albedo_color = Color("#66d6ca")
	_cool.cull_mode = BaseMaterial3D.CULL_DISABLED
	_signed.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_signed.albedo_color = Color("#ffe09b")
	_signed.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in ROUTES.size():
		var route: String = ROUTES[i]
		_channels.append($WoodRelief.find_child("Light" + route, true, false))
		var pin := $WoodRelief.find_child("Tag" + route, true, false) as Node3D
		_label(NAMES[i], to_local(pin.global_position) + Vector3(0, .055, -.028), -.93, .00195)
	_label("黄湖五村山水沙盘", Vector3(0, .884, .984), -PI / 2, .00175)
	_label("流域联署  ·  善水基金 2.0", Vector3(0, .884, 1.118), -PI / 2, .00083)
	_label("等高距 35 米  ·  水路示意", Vector3(0, .63, 1.255), 0, .00115)
	_label("北  ↑", Vector3(-1.99, .875, -1.09), -PI / 2, .00116)
	set_progress(0, false)


func _label(words: String, at: Vector3, tilt: float, size: float) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 64
	label.pixel_size = size
	label.modulate = Color("#fff9e6")
	label.outline_modulate = Color("#1d2b22")
	label.outline_size = 12
	label.double_sided = true
	label.position = at
	label.rotation.x = tilt
	add_child(label)


func relic_anchor(village: String) -> Vector3:
	return to_global(TRAYS[village])


func set_progress(answered: int, sealed: bool, animate := false) -> void:
	# When the fourth delegation finishes, the village reach meets the main river.
	var should_anim := animate and not EntryPreferences.reduced_motion and (answered > _last_answered or (sealed and not _last_sealed))
	_last_answered = answered
	_last_sealed = sealed
	if _glow_tween:
		_glow_tween.kill()
	if should_anim:
		_glow_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		if sealed:
			_signed.albedo_color = Color("#8ef0e2")
			_glow_tween.tween_property(_signed, "albedo_color", Color("#ffe09b"), 0.65)
		else:
			_cool.albedo_color = Color("#2f6e6a")
			_glow_tween.tween_property(_cool, "albedo_color", Color("#66d6ca"), 0.55)
	else:
		_cool.albedo_color = Color("#66d6ca")
		_signed.albedo_color = Color("#ffe09b")
	for i in _channels.size():
		var light := _channels[i]
		light.visible = sealed or i < answered or (i == 4 and answered >= 4)
		light.material_override = _signed if sealed else _cool
