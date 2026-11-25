extends Node3D
## Geography comes from the survey. Household IDs are fictional content anchors.
## Translates GameStore.world_view() into visible 3D ecological changes (fog, water, fish, particles, lighting).

signal household_selected(id: String)

const HOUSE_SCENE = preload("res://scenes/world/house_hotspot.tscn")
const EcoVisualsScript = preload("res://src/world/eco_visuals.gd")
const PrologueDirectorScript = preload("res://src/world/prologue_director.gd")

# Sun elevation, bearing, colour and energy, ambient colour/energy, sky energy, haze, reflection tint.
const LIGHT := [
	[-42., 112., Color("#fff1d9"), 1.05, Color("#bfcedf"), .54, 1.0, Color("#91adbf"), .00018, Color("#f4f9ff")],
	[-21., -82., Color("#ffd8b2"), .88, Color("#d6d7cd"), .66, .89, Color("#dbcbbd"), .00043, Color("#e8cdb4")],
	[-8., 72., Color("#ecb49a"), .41, Color("#aab9cf"), .46, .30, Color("#8796ac"), .00049, Color("#79889f")],
	[-60., -35., Color("#d4e3e6"), .36, Color("#d4e1df"), .82, .70, Color("#b4c7c5"), .00088, Color("#b6c6c7")],
]

const XUAN_MIST := Color(0.933, 0.933, 0.886)

@export var exhibit_mode := false

var mood := 0
var eco_visuals: Node3D
var prologue_director: Node3D

var _stream_mat: ShaderMaterial
var _reservoir_mat: ShaderMaterial
var _cur_pollution: float = 0.75
var _target_pollution: float = 0.75
var _cur_fog_density: float = 0.0014
var _target_fog_density: float = 0.0014
var _cur_fog_color: Color = XUAN_MIST
var _target_fog_color: Color = XUAN_MIST
var _cur_night: float = 0.0
var _target_night: float = 0.0
var _eco_atmosphere_active: bool = true
var _low_fps_timer: float = 0.0
var _degrade_level: int = 0

@onready var rig = $CameraRig
@onready var reservoir: MeshInstance3D = $Civic/Reservoir_Longwu
@onready var stream_mesh: MeshInstance3D = $Civic/Roads_stream


func _ready() -> void:
	var entrances: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/household_entrances.json"))
	for marker: Marker3D in $HouseMarkers.get_children():
		var id := String(marker.name)
		if exhibit_mode or not GameStore.content.households.has(id):
			continue
		var house := HOUSE_SCENE.instantiate()
		house.name = id
		house.household_id = id
		house.transform = marker.transform
		var size: Vector3 = marker.get_meta("house_size")
		house.set_meta("house_size", size)
		house.get_node("CollisionShape3D").shape.size = size
		house.get_node("CollisionShape3D").position.y = size.y * 0.5
		house.get_node("Name").position.y = size.y + 2.0
		house.selected.connect(household_selected.emit)
		$Houses.add_child(house)
		var door := FieldInteractionPoint.new()
		door.name = "Door"
		door.action_id = id
		house.add_child(door)
		# The authored door is often on a side wall or an inner courtyard.
		var entry: Dictionary = entrances[id]
		door.position = Vector3(entry.position[0], 1.3, entry.position[1])
		door.rotation.y = atan2(entry.outward[0], entry.outward[1])
		var step := door.to_global(Vector3(0, 0, 1.2))
		step.y = rig.surface.floor_height(Vector2(step.x, step.z))
		door.approach_offset = door.to_local(step)
		door.reach = 4.5

	rig.view_changed.connect(_on_view_changed)
	$Waterfront.fit_to_survey($Landscape, $Civic)
	_reservoir_mat = reservoir.mesh.surface_get_material(0).duplicate() as ShaderMaterial
	reservoir.material_override = _reservoir_mat
	$Waterfront.setup_reflection(rig.camera, _reservoir_mat)
	if stream_mesh != null and stream_mesh.mesh != null:
		var base_s := stream_mesh.mesh.surface_get_material(0)
		if base_s is ShaderMaterial:
			_stream_mat = base_s.duplicate() as ShaderMaterial
			_stream_mat.set_shader_parameter("brightness_boost", 0.15)
			stream_mesh.material_override = _stream_mat

	eco_visuals = EcoVisualsScript.new()
	eco_visuals.name = "EcoVisuals"
	add_child(eco_visuals)
	eco_visuals.setup(rig.surface, $HouseMarkers)

	prologue_director = PrologueDirectorScript.new()
	prologue_director.name = "PrologueDirector"
	add_child(prologue_director)
	prologue_director.setup(rig.surface, rig)
	prologue_director.beat_changed.connect(_on_prologue_beat_changed)

	if exhibit_mode:
		eco_visuals.hide()
	else:
		GameStore.world_view_changed.connect(_on_world_view_changed)
		GameStore.phase_changed.connect(_on_phase_changed)
	set_mood(0)
	_apply_interpolated_atmosphere(1.0)


func get_house_node(id: String) -> Node3D:
	return $Houses.get_node_or_null(id) as Node3D


func get_reservoir_anchor() -> Vector3:
	var bay: Array = rig.sites.back().orbit
	return Vector3(bay[0], bay[1], bay[2])


func _on_view_changed(index: int, walking: bool) -> void:
	if _degrade_level < 2:
		$Sun.directional_shadow_max_distance = 155.0 if walking else 1050.0
	for house in $Houses.get_children():
		house.show_marker(index == rig.sites.size(), walking)


func _on_phase_changed(phase: int) -> void:
	if phase == GameStore.Phase.PROLOGUE:
		_eco_atmosphere_active = true
	elif phase == GameStore.Phase.INTERLUDE:
		_eco_atmosphere_active = true
		set_mood(3) # Rainy night for Xiaolin's interlude
		_target_night = 1.0
		_cur_night = 1.0
		_apply_interpolated_atmosphere(1.0)
	elif phase == GameStore.Phase.TITLE:
		_eco_atmosphere_active = true
		set_mood(0)
	elif phase == GameStore.Phase.ENDING:
		_eco_atmosphere_active = true
		set_mood(0)
		_on_world_view_changed(GameStore.world_view())
		_apply_interpolated_atmosphere(1.0)
	elif phase == GameStore.Phase.LOOK or phase == GameStore.Phase.ROUND_INTRO:
		_eco_atmosphere_active = true
		if mood == 3:
			set_mood(0)


func _on_prologue_beat_changed(beat_id: String, _steerable: bool) -> void:
	if beat_id == "arrival":
		set_mood(0)
		_cur_fog_density = _target_fog_density
	elif mood != 3:
		set_mood(3)


func _on_world_view_changed(view: Dictionary) -> void:
	eco_visuals.apply_world_view(view)
	var c: float = float(view.get("c", 60.0))
	var avg_h: float = float(view.get("avgHorizon", 1.5))
	var is_night: bool = bool(view.get("night", false))

	# Spec: k = smoothstep(15, 75, C)
	_target_pollution = smoothstep(15.0, 75.0, c)

	# Spec: t = smoothstep(0.5, 4, avgHorizon); fog far = lerp(250, 2200, t)
	var t := smoothstep(0.5, 4.0, avg_h)
	var fog_far := lerpf(260.0, 2200.0, t)
	# Convert far visibility to Godot exponential fog density (~2.2 / far)
	_target_fog_density = clampf(1.9 / fog_far, 0.00018, 0.0042)
	var arrival := GameStore.phase == GameStore.Phase.PROLOGUE and mood == 0
	eco_visuals.visible = not arrival
	_reservoir_mat.set_shader_parameter("grazing_reflection", 1.0 if arrival else 0.0)
	if GameStore.phase == GameStore.Phase.TITLE:
		# Title opens with mist framing the valley
		_target_fog_density = maxf(_target_fog_density, 0.00095)
	elif arrival:
		# Keep the far bank legible across the reservoir during the approach.
		_target_fog_density = float(LIGHT[0][8])
	var preset: Array = LIGHT[mood]
	var clear_fog: Color = preset[7]
	_target_fog_color = XUAN_MIST.lerp(clear_fog, t * 0.65)
	_target_night = 1.0 if is_night else 0.0


func set_mood(index: int) -> void:
	mood = posmod(index, LIGHT.size())
	$Air.set_mood(mood)
	var preset: Array = LIGHT[mood]
	var sun: DirectionalLight3D = $Sun
	var env: Environment = $WorldEnvironment.environment
	sun.rotation_degrees = Vector3(preset[0], preset[1], 0.0)
	sun.light_color = preset[2]
	sun.light_energy = preset[3]
	env.ambient_light_color = preset[4]
	env.ambient_light_energy = preset[5]
	env.background_energy_multiplier = preset[6]
	env.fog_light_color = preset[7]
	env.fog_density = preset[8]
	_reservoir_mat.set_shader_parameter("reflection_light", preset[9])
	var sky := env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("sunset", 1.0 if mood == 1 else 0.0)
	sky.set_shader_parameter("dusk", 1.0 if mood == 2 else 0.0)
	sky.set_shader_parameter("mist", 1.0 if mood == 3 else 0.0)
	if exhibit_mode:
		_target_pollution = 0.12 if mood == 0 else 0.75
		_target_fog_density = preset[8]
		_target_fog_color = preset[7]
		_reservoir_mat.set_shader_parameter("grazing_reflection", 1.0 if mood == 0 else 0.0)
		_apply_interpolated_atmosphere(1.0)
	elif _eco_atmosphere_active:
		_on_world_view_changed(GameStore.world_view())


func _process(delta: float) -> void:
	var force_rain := mood == 3 and (exhibit_mode or GameStore.phase in [GameStore.Phase.PROLOGUE, GameStore.Phase.INTERLUDE])
	$Air.follow(rig.camera.global_position, rig.walking or force_rain)
	# 1.5s smooth ecological transitions per docs/spec.md
	var alpha := clampf(delta / 0.55, 0.0, 1.0)
	_apply_interpolated_atmosphere(alpha)
	_monitor_performance(delta)


func _apply_interpolated_atmosphere(alpha: float) -> void:
	_cur_pollution = lerpf(_cur_pollution, _target_pollution, alpha)
	_cur_fog_density = lerpf(_cur_fog_density, _target_fog_density, alpha)
	_cur_fog_color = _cur_fog_color.lerp(_target_fog_color, alpha)
	_cur_night = lerpf(_cur_night, _target_night, alpha)

	_reservoir_mat.set_shader_parameter("pollution", _cur_pollution)
	if _stream_mat != null:
		_stream_mat.set_shader_parameter("pollution", _cur_pollution)

	var env: Environment = $WorldEnvironment.environment
	var preset: Array = LIGHT[mood]
	var sun: DirectionalLight3D = $Sun
	var sky := env.sky.sky_material as ShaderMaterial

	var night_fog := Color(0.06, 0.09, 0.13)
	env.fog_light_color = _cur_fog_color.lerp(night_fog, _cur_night)
	env.fog_density = lerpf(_cur_fog_density, 0.0055, _cur_night)

	# Spec: Night (Interlude) reduces ambient to 20%
	var base_sun: float = float(preset[3])
	var base_amb: float = float(preset[5])
	var base_bg: float = float(preset[6])
	sun.light_energy = lerpf(base_sun, base_sun * 0.08, _cur_night)
	env.ambient_light_energy = lerpf(base_amb, base_amb * 0.20, _cur_night)
	env.background_energy_multiplier = lerpf(base_bg, 0.14, _cur_night)
	if _cur_night > 0.05:
		sky.set_shader_parameter("dusk", maxf(float(sky.get_shader_parameter("dusk")), _cur_night))


func _monitor_performance(delta: float) -> void:
	# T16 graceful degradation if FPS < 30 on low-end hardware (skip headless)
	if DisplayServer.get_name() == "headless":
		return
	var fps := Engine.get_frames_per_second()
	if fps > 0 and fps < 30:
		_low_fps_timer += delta
		if _low_fps_timer > 3.5 and _degrade_level < 3:
			_low_fps_timer = 0.0
			_degrade_level += 1
			match _degrade_level:
				1:
					$Waterfront.planar_enabled = false
				2:
					$Sun.shadow_enabled = false
				3:
					var groves := get_node_or_null("Landscape/Groves")
					if groves != null:
						for idx in groves.get_child_count():
							if idx % 2 == 1:
								groves.get_child(idx).visible = false
	else:
		_low_fps_timer = maxf(0.0, _low_fps_timer - delta * 0.5)
