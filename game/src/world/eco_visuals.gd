extends Node3D
## Dynamic 3D visual dashboard for Upstream (T09):
## - Nitrogen/phosphorus particles flowing downstream along creek Curve3D
## - Golden upstream fund particles flowing back toward signed households
## - Swimming light-lip fish in Longwu Reservoir (Class III: 0, II: 6, I: 20)
## - Per-household bamboo plot tint (fertilized vs clean) + detected urea fertilizer sacks
## - Warm eaves lanterns & Interlude night lamp

const SimConfig = preload("res://src/sim/config.gd")

signal flow_finished

const MAX_NITROGEN: int = 2000
const MAX_GOLD: int = 600
const MAX_FISH: int = 20

var _creek_curve := Curve3D.new()
var _creek_length: float = 1.0

var _nitrogen_mm := MultiMeshInstance3D.new()
var _gold_mm := MultiMeshInstance3D.new()
var _fish_mm := MultiMeshInstance3D.new()

var _nitrogen_count: int = 0
var _gold_count: int = 0
var _fish_count: int = 0

var _nitrogen_phases: PackedFloat32Array = PackedFloat32Array()
var _nitrogen_offsets: PackedVector3Array = PackedVector3Array()
var _gold_phases: PackedFloat32Array = PackedFloat32Array()
var _gold_offsets: PackedVector3Array = PackedVector3Array()

var _plots: Dictionary = {}        # id -> { "bamboo_mat": StandardMaterial3D, "sack": Node3D, "lantern": OmniLight3D, "lantern_orb": MeshInstance3D }
var _interlude_lamp: OmniLight3D
var _flow_active: bool = false
var _flow_elapsed: float = 0.0
var _flow_duration: float = 5.0
var _time: float = 0.0
var _last_view: Dictionary = {}


func setup(surface: RefCounted, house_markers: Node3D) -> void:
	_build_creek_curve(surface)
	_build_nitrogen_particles()
	_build_gold_particles()
	_build_reservoir_fish()
	_build_household_props(surface, house_markers)
	apply_world_view(GameStore.world_view())


func get_creek_curve() -> Curve3D:
	return _creek_curve


func apply_world_view(view: Dictionary) -> void:
	_last_view = view
	var fert_plots: Array = view.get("fertilizedPlots", [])
	var det_plots: Array = view.get("detectedPlots", [])
	var gold_flow: float = float(view.get("goldFlow", 0.0))
	var water_class: int = int(view.get("waterClass", 4))
	var is_night: bool = bool(view.get("night", false))

	_nitrogen_count = clampi(roundi(float(view.get("riverLoad", 0.0)) * 2.0), 0, MAX_NITROGEN)
	_nitrogen_mm.multimesh.visible_instance_count = _nitrogen_count

	# Golden upstream particles: goldFlow * 6
	_gold_count = clampi(int(round(gold_flow * 6.0)), 0, MAX_GOLD)
	_gold_mm.multimesh.visible_instance_count = _gold_count

	# Fish in Longwu Reservoir: Class III+ -> 0, II -> 6, I -> 20
	match water_class:
		1:
			_fish_count = 20
		2:
			_fish_count = 6
		_:
			_fish_count = 0
	_fish_mm.multimesh.visible_instance_count = _fish_count

	# Per-household plot color, fertilizer bags, and eaves lanterns
	var households: Dictionary = GameStore.sim.get("households", {})
	for id: String in _plots:
		var p: Dictionary = _plots[id]
		var pid := "plot_" + id.substr(1)
		var is_fert := pid in fert_plots
		var is_det := pid in det_plots
		var mat: StandardMaterial3D = p["bamboo_mat"]
		# Fertilized bamboo shifts 20% toward sickly yellow-green; clean turns Qinglv jade green
		var target_col := Color(0.45, 0.54, 0.24) if is_fert else Color(0.18, 0.44, 0.30)
		var tw := create_tween()
		tw.tween_property(mat, "albedo_color", target_col, 1.5)
		p["sack"].visible = is_det
		var h_state: Dictionary = households.get(id, {})
		var signed := (not h_state.is_empty()) and h_state.get("signed") != null
		var evicted := (not h_state.is_empty()) and bool(h_state.get("evicted", false))
		var lantern: OmniLight3D = p["lantern"]
		var orb: MeshInstance3D = p["lantern_orb"]
		var h_val: float = float(h_state.get("horizon", 1.0))
		lantern.visible = (signed or is_night) and not evicted
		lantern.omni_range = clampf(7.0 + h_val * 3.5, 8.0, 26.0)
		lantern.light_energy = 1.6 if is_night else (0.9 if signed else 0.0)
		orb.visible = signed and not evicted

	if _interlude_lamp != null:
		_interlude_lamp.visible = is_night


func start_flow_animation(duration: float = 5.0) -> void:
	_flow_active = true
	_flow_elapsed = 0.0
	_flow_duration = maxf(0.1, duration)


func stop_flow_animation() -> void:
	_flow_active = false


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var speed_mult := 3.2 if _flow_active else 0.38
	_update_nitrogen(delta * speed_mult)
	_update_gold(delta * speed_mult)
	_update_fish(delta)
	if _flow_active:
		_flow_elapsed += delta
		if _flow_elapsed >= _flow_duration:
			_flow_active = false
			flow_finished.emit()


func _build_creek_curve(surface: RefCounted) -> void:
	# Follows the visible village creek from the 8-household cluster past school/fields toward Longwu valley.
	var waypoints := [
		Vector2(-490.0, 295.0),
		Vector2(-455.0, 315.0),
		Vector2(-415.0, 345.0),
		Vector2(-355.0, 370.0),
		Vector2(-300.0, 320.0),
		Vector2(-240.0, 220.0),
		Vector2(-180.0, 110.0),
		Vector2(-120.0, -30.0),
		Vector2(-20.0, -140.0),
		Vector2(140.0, -220.0),
		Vector2(360.0, -310.0),
		Vector2(680.0, -390.0),
		Vector2(1050.0, -420.0),
		Vector2(1310.0, -420.0),
	]
	_creek_curve.clear_points()
	for pt: Vector2 in waypoints:
		var y: float = surface.terrain_height(pt) + 1.4
		_creek_curve.add_point(Vector3(pt.x, y, pt.y))
	_creek_curve.bake_interval = 12.0
	_creek_length = maxf(1.0, _creek_curve.get_baked_length())


func _build_nitrogen_particles() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.58
	mesh.height = 1.15
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.76, 0.92, 0.24, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(0.68, 0.88, 0.18)
	mat.emission_energy_multiplier = 1.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_NITROGEN
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-800, 30, -700), Vector3(2500, 160, 1300))

	_nitrogen_mm.name = "NitrogenParticles"
	_nitrogen_mm.multimesh = mm
	_nitrogen_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nitrogen_mm)

	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	_nitrogen_phases.resize(MAX_NITROGEN)
	_nitrogen_offsets.resize(MAX_NITROGEN)
	for i in MAX_NITROGEN:
		_nitrogen_phases[i] = rng.randf()
		_nitrogen_offsets[i] = Vector3(rng.randf_range(-7.5, 7.5), rng.randf_range(0.0, 3.2), rng.randf_range(-7.5, 7.5))


func _build_gold_particles() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.05
	mesh.height = 2.1
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.86, 0.36, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.24)
	mat.emission_energy_multiplier = 1.9
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_GOLD
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-800, 30, -700), Vector3(2500, 160, 1300))

	_gold_mm.name = "GoldFlowParticles"
	_gold_mm.multimesh = mm
	_gold_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gold_mm)

	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	_gold_phases.resize(MAX_GOLD)
	_gold_offsets.resize(MAX_GOLD)
	for i in MAX_GOLD:
		_gold_phases[i] = rng.randf()
		_gold_offsets[i] = Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(1.6, 7.0), rng.randf_range(-9.0, 9.0))


func _build_reservoir_fish() -> void:
	# Stylized elongated fish body for Longwu Reservoir
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.24
	mesh.height = 1.45
	mesh.radial_segments = 6
	mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.94, 0.90)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.75, 0.72)
	mat.emission_energy_multiplier = 0.45
	mesh.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_FISH
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(1293, 126, -483), Vector3(34, 5, 34))

	_fish_mm.name = "ReservoirFish"
	_fish_mm.multimesh = mm
	_fish_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fish_mm)


func _build_household_props(surface: RefCounted, house_markers: Node3D) -> void:
	var sack_mat := StandardMaterial3D.new()
	sack_mat.albedo_color = Color(0.93, 0.92, 0.84)
	sack_mat.roughness = 0.85
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.32, 0.62, 0.22)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color(0.38, 0.68, 0.16)
	stripe_mat.emission_energy_multiplier = 0.35

	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.albedo_color = Color(1.0, 0.82, 0.46)
	orb_mat.emission_enabled = true
	orb_mat.emission = Color(1.0, 0.76, 0.34)
	orb_mat.emission_energy_multiplier = 1.8

	for marker: Marker3D in house_markers.get_children():
		var id := String(marker.name)
		if not (id in SimConfig.HOUSEHOLD_IDS):
			continue
		var holder := Node3D.new()
		holder.name = "Plot_" + id
		holder.position = marker.position
		add_child(holder)

		var size: Vector3 = marker.get_meta("house_size", Vector3(12, 8, 12))
		var offset_dir := Vector3(cos(marker.rotation.y), 0.0, -sin(marker.rotation.y)).normalized()
		var plot_center := marker.position + offset_dir * (maxf(size.x, size.z) * 0.55 + 4.5)
		var plot_y: float = surface.terrain_height(Vector2(plot_center.x, plot_center.z))

		# Stylized bamboo plot cluster that tints yellow-green when fertilized
		var bamboo_mat := StandardMaterial3D.new()
		bamboo_mat.albedo_color = Color(0.54, 0.62, 0.24)
		bamboo_mat.roughness = 0.82
		var grove := Node3D.new()
		grove.position = Vector3(plot_center.x, plot_y, plot_center.z)
		add_child(grove)
		var stalk_mesh := CylinderMesh.new()
		stalk_mesh.top_radius = 0.18
		stalk_mesh.bottom_radius = 0.28
		stalk_mesh.height = 8.5
		stalk_mesh.radial_segments = 6
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 2.6
		crown_mesh.height = 3.2
		crown_mesh.radial_segments = 8
		crown_mesh.rings = 4
		for k in 5:
			var ang := TAU * float(k) / 5.0
			var r := 2.4 if k > 0 else 0.0
			var stalk := MeshInstance3D.new()
			stalk.mesh = stalk_mesh
			stalk.material_override = bamboo_mat
			stalk.position = Vector3(cos(ang) * r, 4.2, sin(ang) * r)
			grove.add_child(stalk)
			var crown := MeshInstance3D.new()
			crown.mesh = crown_mesh
			crown.material_override = bamboo_mat
			crown.position = Vector3(cos(ang) * r, 8.6, sin(ang) * r)
			grove.add_child(crown)

		# Detected fertilizer sack prop beside plot
		var sack := Node3D.new()
		sack.position = Vector3(plot_center.x - offset_dir.x * 2.5, plot_y + 0.65, plot_center.z - offset_dir.z * 2.5)
		sack.visible = false
		add_child(sack)
		var bag_body := MeshInstance3D.new()
		var bag_mesh := BoxMesh.new()
		bag_mesh.size = Vector3(1.6, 1.1, 2.2)
		bag_body.mesh = bag_mesh
		bag_body.material_override = sack_mat
		sack.add_child(bag_body)
		var bag_band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(1.66, 0.35, 0.75)
		bag_band.mesh = band_mesh
		bag_band.material_override = stripe_mat
		bag_band.position.y = 0.1
		sack.add_child(bag_band)

		# Eaves warm lantern for signed households
		var lantern := OmniLight3D.new()
		lantern.light_color = Color(1.0, 0.82, 0.52)
		lantern.omni_range = 14.0
		lantern.light_energy = 0.9
		lantern.position = Vector3(0.0, size.y + 1.5, 0.0)
		lantern.visible = false
		holder.add_child(lantern)

		var orb := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = 0.55
		om.height = 1.1
		orb.mesh = om
		orb.material_override = orb_mat
		orb.position = Vector3(0.0, size.y + 1.2, 0.0)
		orb.visible = false
		holder.add_child(orb)

		_plots[id] = {
			"bamboo_mat": bamboo_mat,
			"sack": sack,
			"lantern": lantern,
			"lantern_orb": orb,
		}

		# Dedicated doorway warm lamp for h02 (Xiaolin's night interlude)
		if id == "h02":
			_interlude_lamp = OmniLight3D.new()
			_interlude_lamp.light_color = Color(1.0, 0.74, 0.38)
			_interlude_lamp.omni_range = 32.0
			_interlude_lamp.light_energy = 3.2
			_interlude_lamp.position = Vector3(0.0, 4.2, 11.5)
			_interlude_lamp.visible = false
			holder.add_child(_interlude_lamp)


func _update_nitrogen(step_delta: float) -> void:
	if _nitrogen_count <= 0:
		return
	var mm := _nitrogen_mm.multimesh
	var speed := step_delta * 0.095
	for i in _nitrogen_count:
		var p := fposmod(_nitrogen_phases[i] + speed, 1.0)
		_nitrogen_phases[i] = p
		var pos := _creek_curve.sample_baked(p * _creek_length) + _nitrogen_offsets[i]
		pos.y += sin(_time * 2.4 + float(i) * 0.7) * 0.55
		var pulse := 1.0 + (0.35 if _flow_active else 0.0) + 0.15 * sin(_time * 3.1 + float(i))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * pulse), pos))


func _update_gold(step_delta: float) -> void:
	if _gold_count <= 0:
		return
	var mm := _gold_mm.multimesh
	var speed := step_delta * 0.115
	for i in _gold_count:
		# Flows REVERSE (upstream: 1.0 -> 0.0)
		var p := fposmod(_gold_phases[i] - speed, 1.0)
		_gold_phases[i] = p
		var pos := _creek_curve.sample_baked(p * _creek_length) + _gold_offsets[i]
		pos.y += 1.4 + sin(_time * 3.2 + float(i) * 1.1) * 0.85
		var pulse := 0.9 + (0.45 if _flow_active else 0.0) + 0.2 * sin(_time * 4.0 + float(i))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * pulse), pos))


func _update_fish(_delta: float) -> void:
	if _fish_count <= 0:
		return
	var mm := _fish_mm.multimesh
	# The school circles in open water immediately in front of the sampling deck.
	for i in _fish_count:
		var fi := float(i)
		var radius := 3.5 + fmod(fi * 2.7, 6.5)
		var angle := _time * (0.28 + fmod(fi * 0.07, 0.22)) + fi * 1.35
		var cx := 1310.0 + cos(fi * 2.1) * 5.0
		var cz := -466.0 + sin(fi * 1.7) * 5.0
		var pos := Vector3(cx + cos(angle) * radius, 128.64 + .09*sin(angle*1.7+fi), cz + sin(angle) * radius)
		var heading := -angle
		var basis := Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, PI * 0.5)
		mm.set_instance_transform(i, Transform3D(basis, pos))
