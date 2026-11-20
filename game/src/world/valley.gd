extends Node3D
## Geography comes from the survey. Household IDs are fictional content anchors.

signal household_selected(id: String)

const HOUSE_SCENE = preload("res://scenes/world/house_hotspot.tscn")
# Sun elevation, bearing, colour and energy, ambient colour/energy, sky energy, haze, reflection tint.
const LIGHT := [
	[-39., -79., Color("#fff3e3"), .70, Color("#c4d2dd"), .61, .96, Color("#96afbc"), .00021, Color("#edf7f4")],
	[-21., -82., Color("#ffd8b2"), .88, Color("#d6d7cd"), .66, .89, Color("#dbcbbd"), .00043, Color("#e8cdb4")],
	[-8., 72., Color("#ecb49a"), .41, Color("#aab9cf"), .46, .30, Color("#8796ac"), .00049, Color("#79889f")],
	[-60., -35., Color("#d4e3e6"), .36, Color("#d4e1df"), .82, .70, Color("#b4c7c5"), .00088, Color("#b6c6c7")],
]
var mood := 0
@onready var rig = $CameraRig
@onready var reservoir: MeshInstance3D = $Civic/Reservoir_Longwu


func _ready() -> void:
	for marker: Marker3D in $HouseMarkers.get_children():
		var id := String(marker.name)
		if not GameStore.content.households.has(id):
			continue
		var house := HOUSE_SCENE.instantiate()
		house.name = id
		house.household_id = id
		house.transform = marker.transform
		var size: Vector3 = marker.get_meta("house_size")
		house.get_node("CollisionShape3D").shape.size = size
		house.get_node("CollisionShape3D").position.y = size.y*.5
		house.get_node("Name").position.y = size.y+2.
		house.selected.connect(household_selected.emit)
		$Houses.add_child(house)
	rig.view_changed.connect(_on_view_changed)
	reservoir.material_override = reservoir.mesh.surface_get_material(0).duplicate()
	set_mood(0)


func _on_view_changed(index: int, walking: bool) -> void:
	$Sun.directional_shadow_max_distance = 155. if walking else 1050.
	for house in $Houses.get_children():
		house.show_marker(index == rig.sites.size())


func set_mood(index: int) -> void:
	mood = posmod(index, LIGHT.size())
	$Air.set_mood(mood)
	var preset: Array = LIGHT[mood]
	var sun: DirectionalLight3D = $Sun
	var env: Environment = $WorldEnvironment.environment
	sun.rotation_degrees = Vector3(preset[0],preset[1],0.)
	sun.light_color = preset[2]
	sun.light_energy = preset[3]
	env.ambient_light_color = preset[4]
	env.ambient_light_energy = preset[5]
	env.background_energy_multiplier = preset[6]
	env.fog_light_color = preset[7]
	env.fog_density = preset[8]
	(reservoir.material_override as ShaderMaterial).set_shader_parameter("reflection_light", preset[9])
	var sky := env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("sunset", 1.0 if mood == 1 else 0.0)
	sky.set_shader_parameter("dusk", 1.0 if mood == 2 else 0.0)
	sky.set_shader_parameter("mist", 1.0 if mood == 3 else 0.0)

func _process(_delta: float) -> void:
	$Air.follow(rig.camera.global_position,rig.walking)
