extends Node3D

const SLOPE := preload("res://tasks/spring_thunder/assets/north_slope.glb")
const SEAL_GLB := preload("res://assets/field_desk/register/village_seal.glb")
const WATER_SHADER := preload("res://tasks/spring_thunder/water.gdshader")
const NIGHT := preload("res://components/field_env/env_rainy_night.tscn")
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const FONT := preload("res://assets/fonts/village_print.otf")
const VILLAGERS := [
	preload("res://tasks/spring_thunder/assets/xiaolin.glb"),
	preload("res://tasks/spring_thunder/assets/kangbo.glb"),
	preload("res://tasks/spring_thunder/assets/chen.glb"),
	preload("res://tasks/spring_thunder/assets/liping.glb"),
	preload("res://tasks/spring_thunder/assets/tea_farmer.glb"),
]
const STOPS := [Vector3(-4, 0, 2), Vector3(1, 0, 1), Vector3(6, 0, 0), Vector3(8, 0, -4)]
const SEAL_REST_POS := Vector3(8.84, 1.036, -5.24)
const SEAL_STAMP_POS := Vector3(8.66, 1.044, -5.32)

var winter := false
var sample_drawn := false
var _people := Node3D.new()
var _winter_visit := Node3D.new()
var _night_fill := Node3D.new()
var _weather: Node3D
var _regrowth: Node3D
var _fresh_water: MeshInstance3D
var _retest_seal: Node3D
var _retest_ring: MeshInstance3D
var _retest_stamp_mark: Label3D
var _water_material := ShaderMaterial.new()
var _rigs: Array[FieldNpcRig] = []
var _rain: CPUParticles3D
var _dawn: Tween


func approach(index: int) -> Vector3:
	return STOPS[index]


func focus_eye(index: int) -> Vector3:
	if index == 3:
		return Vector3(8.02, 1.70, -3.68)
	return approach(index) + Vector3(0.28, 1.53, 2.0)


func focus_look(index: int) -> Vector3:
	if index == 3:
		return Vector3(8.08, 1.16, -5.70)
	return approach(index) + Vector3(0.0, 0.96, -1.32)


func _ready() -> void:
	_people.name = "NightPeople"
	_winter_visit.name = "WinterVisit"
	_night_fill.name = "NightLights"
	add_child(_people)
	add_child(_winter_visit)
	add_child(_night_fill)
	var slope := SLOPE.instantiate() as Node3D
	add_child(slope)
	_regrowth = slope.find_child("WinterRegrowth", true, false)
	if _regrowth:
		# Move winter bamboo regrowth behind the far dam crest so poles grow on the hillside rather than in water.
		_regrowth.position += Vector3(0.0, 1.85, -12.5)
	for child: Node in slope.find_children("Dam_水源林地*", "Node3D", true, false):
		(child as Node3D).position += Vector3(0.0, 1.85, -12.5)
	_apply_surface(slope, "ForestFloor", FieldPropKit.qingshan_pbr("forest", Color("#a49c81"), 0.91, Vector3.ONE * 0.48))
	_apply_surface(slope, "Track", FieldPropKit.qingshan_pbr("footpath", Color("#baa783"), 0.8, Vector3.ONE * 0.72))
	_apply_surface(slope, "Timber", FieldPropKit.qingshan_pbr("timber", Color("#a78a69"), 0.91, Vector3.ONE * 1.8))
	_apply_surface(slope, "Thatch", FieldPropKit.qingshan_pbr("thatch", Color("#baa26d"), 0.94, Vector3.ONE * 1.0))
	var lantern_mat := _mat(Color("#ffe0a3"), 0.72)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color("#ffc57a")
	lantern_mat.emission_energy_multiplier = 0.85
	_apply_surface(slope, "Honey", lantern_mat)
	_add_villager(0, _people, "Xiaolin", Vector3(-4.36, 0, 0.58), 13)
	_add_villager(1, _people, "Kangbo", Vector3(-3.51, 0, 0.17), -15)
	_add_villager(2, _people, "Chen", Vector3(1.00, 0, -0.54), -8)
	_add_villager(3, _people, "Liping", Vector3(5.99, 0, -1.30), 9)
	_add_villager(4, _winter_visit, "TeaFarmer", Vector3(7.08, 0, -6.34), 20)
	_finish_dam(slope)
	_make_lake()
	_make_station()
	_label(self, "巡山护水", Vector3(6.07, 2.07, -1.633), 0.0039, Color("#ebe1bd"))
	for loc: Vector3 in [Vector3(-5.40, 1.48, 0.79), Vector3(0.26, 1.48, -0.48), Vector3(7.64, 1.48, -1.45)]:
		var lamp := OmniLight3D.new()
		lamp.position = loc
		lamp.light_color = Color("#ffce8e")
		lamp.light_energy = 1.85
		lamp.omni_range = 5.8
		lamp.omni_attenuation = 1.1
		_night_fill.add_child(lamp)
	_make_rain()
	_set_weather()


func _apply_surface(slope: Node3D, id: String, material: Material) -> void:
	var surface := slope.find_child("Surface_" + id, true, false) as MeshInstance3D
	if surface:
		surface.material_override = material


func _finish_dam(slope: Node3D) -> void:
	# Apply the shared landscape PBRs on the landmark's original multi-material meshes.
	var kinds := {"stone": "stone", "graybrick": "brick", "pave": "paving",
		"soil": "earth", "white": "plaster", "wood": "timber"}
	var shared := {}
	for part: Node in slope.find_children("Dam_*", "MeshInstance3D", true, false):
		var piece := part as MeshInstance3D
		for i in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(i)
			if not finish: continue
			var kind: String = kinds.get(finish.resource_name.trim_prefix("DamFinish_"), "")
			if kind.is_empty(): continue
			if not shared.has(kind):
				shared[kind] = FieldPropKit.qingshan_pbr(kind, Color("#afbaa9"), 0.9, Vector3.ONE * 0.47)
			piece.set_surface_override_material(i, shared[kind])


func _add_villager(index: int, parent: Node3D, id: String, feet: Vector3, yaw: float) -> void:
	var person := (VILLAGERS[index] as PackedScene).instantiate() as Node3D
	person.name = id
	person.position = feet
	person.rotation_degrees.y = yaw
	parent.add_child(person)
	_rigs.append(FieldNpcRig.new(person, &"idle", index * 0.19))


func set_winter(enabled: bool, animate := false) -> void:
	if winter == enabled:
		return
	winter = enabled
	if _fresh_water:
		_set_weather(animate and not EntryPreferences.reduced_motion)


func set_sample_drawn(drawn: bool) -> void:
	sample_drawn = drawn
	if _fresh_water:
		_fresh_water.visible = drawn


func set_retest_stamped(stamped: bool) -> void:
	if _retest_stamp_mark:
		_retest_stamp_mark.visible = stamped
	if _retest_ring and stamped:
		FieldPropKit.update_progress_ring(_retest_ring, 0.0)
	if _retest_seal and stamped:
		_retest_seal.position = SEAL_REST_POS


func set_seal_progress(p: float) -> void:
	if _retest_ring:
		FieldPropKit.update_progress_ring(_retest_ring, p, 0.048, 0.068)
	if _retest_seal:
		if p <= 0.001:
			_retest_seal.position = SEAL_REST_POS
		else:
			var lift := SEAL_REST_POS.lerp(SEAL_STAMP_POS + Vector3(0.0, 0.11, 0.0), clampf(p * 1.4, 0.0, 1.0))
			if p > 0.72:
				var t := clampf((p - 0.72) / 0.28, 0.0, 1.0)
				lift.y = lerpf(SEAL_STAMP_POS.y + 0.11, SEAL_STAMP_POS.y, t)
			_retest_seal.position = lift


func set_station_pose(station_index: int, pose: StringName) -> void:
	var groups := [[0, 1], [2], [3], [4]]
	var rig_indices: Array = groups[clampi(station_index, 0, 3)]
	for idx: int in rig_indices:
		if idx >= 0 and idx < _rigs.size():
			_rigs[idx].set_pose(pose, EntryPreferences.reduced_motion)


func _set_weather(animate := false) -> void:
	if _dawn:
		_dawn.kill()
	var old_env: Environment
	var old_light := 0.0
	var old_color := Color.WHITE
	if _weather:
		var light := _weather.get_child(1) as DirectionalLight3D
		old_light = light.light_energy
		old_color = light.light_color
		old_env = (_weather.get_node("WorldEnvironment") as WorldEnvironment).environment
		remove_child(_weather)
		_weather.queue_free()
	_weather = (DAY if winter else NIGHT).instantiate() as Node3D
	add_child(_weather)
	if animate and old_env:
		var sky_node := _weather.get_node("WorldEnvironment") as WorldEnvironment
		var next_sky := sky_node.environment.duplicate() as Environment
		sky_node.environment = next_sky
		var sunlight := _weather.get_child(1) as DirectionalLight3D
		_dawn = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		for key: String in ["background_energy_multiplier", "ambient_light_color", "ambient_light_energy", "fog_light_color", "fog_density"]:
			var goal: Variant = next_sky.get(key)
			next_sky.set(key, old_env.get(key))
			_dawn.tween_property(next_sky, NodePath(key), goal, 1.0)
		_dawn.tween_property(sunlight, "light_energy", sunlight.light_energy, 1.0).from(old_light)
		_dawn.tween_property(sunlight, "light_color", sunlight.light_color, 1.0).from(old_color)
	_people.visible = not winter
	_night_fill.visible = not winter
	_winter_visit.visible = winter
	_fresh_water.visible = sample_drawn
	if _regrowth:
		_regrowth.visible = winter
	_water_material.set_shader_parameter("water_tint", Color("#547a7a") if winter else Color("#294952"))
	var reduced := EntryPreferences.reduced_motion
	_water_material.set_shader_parameter("wind", 0.0 if reduced else 1.0)
	_rain.emitting = not winter and not reduced
	_rain.visible = _rain.emitting


func _make_lake() -> void:
	var lake := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(134, 33)
	lake.mesh = plane
	lake.position = Vector3(0, -0.48, -23.2)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_material.shader = WATER_SHADER
	lake.material_override = _water_material
	add_child(lake)


func _make_station() -> void:
	var glass := _mat(Color(0.73, 0.86, 0.82, 0.39), 0.17)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rim := _mat(Color("#85a19a"), 0.23)
	var lid := _mat(Color("#53645a"), 0.66)
	var porcelain := _mat(Color("#e5d5b3"))
	var type_ink := Color("#37362b")
	var scale_ink := _mat(Color("#5e7165"))
	for index in 2:
		var x := 7.70 + index * 0.57
		var z := -5.55
		_cylinder(_winter_visit, Vector3(x, 1.27, z), 0.17, 0.17, 0.48, glass)
		_cylinder(_winter_visit, Vector3(x, 1.54, z), 0.17, 0.099, 0.065, glass)
		_cylinder(_winter_visit, Vector3(x, 1.04, z), 0.167, 0.172, 0.022, rim)
		_cylinder(_winter_visit, Vector3(x, 1.505, z), 0.169, 0.169, 0.011, rim)
		_cylinder(_winter_visit, Vector3(x, 1.568, z), 0.102, 0.102, 0.023, rim)
		_cylinder(_winter_visit, Vector3(x, 1.594, z), 0.105, 0.105, 0.052, lid)
		# Enamel sample graduations remain visible above both waterlines.
		for tick in 6:
			var marker := MeshInstance3D.new()
			var tick_mesh := BoxMesh.new()
			tick_mesh.size = Vector3(0.078 if tick % 2 == 0 else 0.047, 0.006, 0.003)
			marker.mesh = tick_mesh
			marker.material_override = scale_ink
			marker.position = Vector3(x - 0.035, 1.155 + tick * 0.056, z + 0.169)
			marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_winter_visit.add_child(marker)
		var tint := Color("#7d6848") if index == 0 else Color("#629a8e")
		var liquid := _cylinder(_winter_visit, Vector3(x, 1.205, z), 0.161, 0.161, 0.35, _mat(tint, 0.28))
		if index == 1:
			_fresh_water = liquid
			_fresh_water.name = "FreshWater"
		var slip := BoxMesh.new()
		slip.size = Vector3(0.41, 0.13, 0.015)
		var tag := MeshInstance3D.new()
		tag.mesh = slip
		tag.position = Vector3(x, 1.104, -5.327)
		tag.material_override = porcelain
		_winter_visit.add_child(tag)
		var year_label := "2015 留样" if index == 0 else "2017 复测"
		_label(_winter_visit, year_label, tag.position + Vector3(0, 0, 0.009), 0.00135, type_ink)
	_label(_winter_visit, "LW-N1\n北溪入库口", Vector3(9.05, 1.42, -6.58), 0.0024, Color("#ede4c8"))

	# Physical retest report sheet + wooden village seal + 3D progress ring on right-front tabletop.
	var sheet_mesh := BoxMesh.new()
	sheet_mesh.size = Vector3(0.32, 0.008, 0.24)
	var sheet := MeshInstance3D.new()
	sheet.name = "RetestSheet"
	sheet.mesh = sheet_mesh
	sheet.material_override = _mat(Color("#efe2c3"), 0.96)
	sheet.position = Vector3(8.66, 1.036, -5.36)
	_winter_visit.add_child(sheet)

	var hdr := Label3D.new()
	hdr.text = "2017 复测单\nLW-N1 · Ⅲ类"
	hdr.font = FONT
	hdr.font_size = 34
	hdr.pixel_size = 0.00105
	hdr.outline_size = 0
	hdr.modulate = type_ink
	hdr.rotation_degrees.x = -90.0
	hdr.position = Vector3(8.66, 1.043, -5.40)
	_winter_visit.add_child(hdr)

	_retest_stamp_mark = Label3D.new()
	_retest_stamp_mark.name = "RetestStampMark"
	_retest_stamp_mark.text = "复测核实"
	_retest_stamp_mark.font = FONT
	_retest_stamp_mark.font_size = 32
	_retest_stamp_mark.pixel_size = 0.00110
	_retest_stamp_mark.outline_size = 0
	_retest_stamp_mark.modulate = Color("#9b2c20")
	_retest_stamp_mark.rotation_degrees.x = -90.0
	_retest_stamp_mark.position = Vector3(8.66, 1.044, -5.30)
	_retest_stamp_mark.visible = false
	_winter_visit.add_child(_retest_stamp_mark)

	_retest_seal = SEAL_GLB.instantiate() as Node3D
	_retest_seal.name = "RetestSeal"
	var combined := AABB()
	var has_mesh := false
	for child in _retest_seal.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		combined = mi.get_aabb() if not has_mesh else combined.merge(mi.get_aabb())
		has_mesh = true
	if has_mesh and combined.size.y > 0.001:
		var s := 0.11 / combined.size.y
		_retest_seal.scale = Vector3(s, s, s)
	_retest_seal.position = SEAL_REST_POS
	_winter_visit.add_child(_retest_seal)

	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.78, 0.22, 0.15, 0.90)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_retest_ring = MeshInstance3D.new()
	_retest_ring.name = "RetestProgressRing"
	_retest_ring.material_override = rmat
	_retest_ring.position = Vector3(SEAL_STAMP_POS.x, 1.046, SEAL_STAMP_POS.z)
	_retest_ring.visible = false
	_winter_visit.add_child(_retest_ring)


func _mat(tint: Color, roughness := 0.92) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	return mat


func _cylinder(parent: Node3D, pos: Vector3, bottom: float, top: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 32
	mesh.rings = 1
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _label(parent: Node3D, words: String, pos: Vector3, size: float, ink: Color) -> void:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 45
	label.pixel_size = size
	label.outline_size = 0
	label.modulate = ink
	label.position = pos
	parent.add_child(label)


func _make_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.amount = 160
	_rain.lifetime = 0.69
	_rain.preprocess = 0.69
	_rain.position = Vector3(1, 4.5, -1)
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(10, 0.12, 4)
	_rain.direction = Vector3(-0.08, -1, 0.03)
	_rain.spread = 2
	_rain.initial_velocity_min = 7.0
	_rain.initial_velocity_max = 9.0
	_rain.gravity = Vector3(0, -1, 0)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.006, 0.12, 0.006)
	var mat := _mat(Color(0.62, 0.72, 0.76, 0.37))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = mat
	_rain.mesh = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
