extends Node3D

var motes := CPUParticles3D.new()
var droplet := QuadMesh.new()
var mood := 0


func _ready() -> void:
	var wing := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(0,0,.22),Vector3(-.95,.05,-.1),Vector3(0,0,-.26),
		Vector3(0,0,.22),Vector3(0,0,-.26),Vector3(.95,.05,-.1),
		Vector3(0,0,-.22),Vector3(-.18,0,-.52),Vector3(.18,0,-.52)])
	wing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var plumage := ShaderMaterial.new()
	plumage.shader = preload("res://src/world/qingshan/birds.gdshader")
	wing.surface_set_material(0,plumage)
	var flock := MultiMesh.new()
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.use_custom_data = true
	flock.mesh = wing
	flock.instance_count = 18
	var centers := [Vector3(120,96,40),Vector3(-220,108,180),Vector3(1420,175,-400),Vector3(-400,102,380)]
	for i in flock.instance_count:
		var f := fposmod(sin(i*127.1+31.7)*43758.5453,1.)
		var g := fposmod(sin(i*269.5+18.3)*43758.5453,1.)
		var pos: Vector3 = centers[i%4] + Vector3((f-.5)*90.,g*38.,(g-.5)*90.)
		flock.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
		flock.set_instance_custom_data(i,Color(float(i%2),g,f,g))
	flock.custom_aabb = AABB(Vector3(-660,80,-665),Vector3(2350,145,1330))
	var birds := MultiMeshInstance3D.new()
	birds.multimesh = flock
	birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(birds)

	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.vertex_color_use_as_albedo = true
	light.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	droplet.material = light
	motes.mesh = droplet
	motes.emitting = false
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.amount = 220
	motes.lifetime = 2.8
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(10,4,10)
	motes.scale_amount_min = .50
	motes.scale_amount_max = 1.2
	add_child(motes)
	set_mood(0)


func set_mood(index: int) -> void:
	mood = index
	var rain := mood == 3
	droplet.size = Vector2(.009,.14) if rain else Vector2(.017,.017)
	motes.direction = Vector3(.13,-1,0) if rain else Vector3(.6,-.18,.3)
	motes.spread = 5. if rain else 40.
	motes.gravity = Vector3(0,-.8,0) if rain else Vector3.ZERO
	motes.initial_velocity_min = 6.5 if rain else .13
	motes.initial_velocity_max = 8.0 if rain else .50
	motes.color = Color(.79,.84,.85,.32) if rain else Color(.98,.90,.66,.31)


func follow(eye: Vector3, walking: bool) -> void:
	motes.visible = walking
	motes.emitting = walking
	if walking:
		motes.global_position = eye + Vector3.UP*(4. if mood == 3 else 1.5)
