extends RefCounted
## Native meshes keep the paper, beads and keepsake in the same lit 3D space,
## while Lao Chen and architectural surfaces share Qingshan's rigged MakeHuman & PBR look.

const CHEN_MODEL := preload("res://tasks/chen_accounts/assets/chen_elder.glb")
const TEX_PLASTER := preload("res://assets/textures/qingshan/plaster.webp")
const NRM_PLASTER := preload("res://assets/textures/qingshan/normal-plaster.webp")
const TEX_ROOF := preload("res://assets/textures/qingshan/roof.webp")
const NRM_ROOF := preload("res://assets/textures/qingshan/normal-roof.webp")
const TEX_TIMBER := preload("res://assets/textures/qingshan/timber.webp")
const NRM_TIMBER := preload("res://assets/textures/qingshan/normal-timber.webp")
const TEX_STONE := preload("res://assets/textures/qingshan/stoneBlock.webp")
const NRM_STONE := preload("res://assets/textures/qingshan/normal-stoneBlock.webp")
const TEX_EARTH := preload("res://assets/textures/qingshan/earth.webp")
const TEX_BARK := preload("res://assets/textures/qingshan/bark.webp")

static var _material_cache: Dictionary = {}
static var _leaf_mesh_cache: ArrayMesh = null
static var _bead_mesh_cache: SphereMesh = null


static func pbr(tex: Texture2D, nrm: Texture2D = null, tint := Color.WHITE, rough := 0.92, uv_scale := Vector3.ONE, triplanar := true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.roughness = rough
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.uv1_world_triplanar = triplanar
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if nrm:
		mat.normal_enabled = true
		mat.normal_texture = nrm
		mat.normal_scale = 0.60
	return mat


static func material(color: String, grain := 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color, grain]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.96
	if grain >= 1.0:
		mat.albedo_texture = preload("wood.webp")
		mat.uv1_scale = Vector3(2, 2, 1)
	elif color in ["e0d2aa", "ebddb5"]:
		mat.albedo_texture = preload("paper.webp")
		mat.albedo_color = Color("b0a38d")
	_material_cache[key] = mat
	return mat


static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return shape(parent, pos, mesh, mat)


static func shape(parent: Node3D, pos: Vector3, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	parent.add_child(item)
	item.position = pos
	return item


static func _shared_bead_mesh() -> SphereMesh:
	if _bead_mesh_cache == null:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 16
		sphere.rings = 8
		_bead_mesh_cache = sphere
	return _bead_mesh_cache


static func oval(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var item := shape(parent, pos, _shared_bead_mesh(), mat)
	item.scale = size
	return item


static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	var item := shape(parent, (a + b) / 2.0, mesh, mat)
	var direction := (b - a).normalized()
	item.quaternion = Quaternion(Vector3.UP, direction)
	return item


static func label(parent: Node3D, text: String, pos: Vector3, size: int, font: Font, flat := true, color := Color("403e32")) -> Label3D:
	var item := Label3D.new()
	item.text = text
	item.font = font
	item.font_size = size
	item.pixel_size = 0.0035
	item.modulate = color
	item.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.outline_size = 0
	item.no_depth_test = false
	item.shaded = false
	parent.add_child(item)
	item.position = pos
	if flat:
		item.rotation_degrees.x = -90
	return item


static func _bamboo_spray(parent: Node3D, origin: Vector3, culm_mat: Material, leaf_transforms: Array[Transform3D], seed_idx: int) -> void:
	# Multi-segment Moso culm with internode rings and folded lanceolate leaf pairs.
	var h := 4.4 + float(seed_idx % 3) * 0.35
	var lean := Vector3(-0.24 - float(seed_idx % 2) * 0.08, 0.0, float((seed_idx % 3) - 1) * 0.09)
	var ring_mat := material("7b8667", 0.2)
	var prev := origin
	for seg in range(1, 7):
		var t := float(seg) / 6.0
		var cur := origin + Vector3(lean.x * t * t, h * t, lean.z * t * t)
		rod(parent, prev, cur, lerpf(0.048, 0.022, t), culm_mat)
		if seg < 6:
			var ring := CylinderMesh.new()
			ring.top_radius = lerpf(0.054, 0.028, t)
			ring.bottom_radius = ring.top_radius
			ring.height = 0.024
			ring.radial_segments = 8
			shape(parent, cur, ring, ring_mat)
		prev = cur
	for j in 5:
		var ly := origin.y + h * (0.48 + float(j) * 0.11)
		var base := Vector3(origin.x + lean.x * 0.55, ly, origin.z + lean.z * 0.55)
		var yaw := float(seed_idx * 47 + j * 71)
		for side in [-1.0, 1.0]:
			var twig_end := base + Vector3(cos(deg_to_rad(yaw)) * 0.45 * side, 0.14, sin(deg_to_rad(yaw)) * 0.38)
			rod(parent, base, twig_end, 0.008, culm_mat)
			for k in 3:
				var lt := 0.45 + float(k) * 0.24
				var lp := base.lerp(twig_end, lt)
				var rot := Basis.from_euler(Vector3(deg_to_rad(14.0 + float(k) * 6.0), deg_to_rad(yaw + side * (28.0 + float(k) * 18.0)), deg_to_rad(side * 12.0)))
				leaf_transforms.append(Transform3D(rot, lp))


static func _lanceolate_leaf(length: float, width: float) -> ArrayMesh:
	if _leaf_mesh_cache != null:
		return _leaf_mesh_cache
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3.ZERO
	var mid := Vector3(length * 0.45, width * 0.32, 0.0)
	var tip := Vector3(length, -0.05, 0.0)
	var left := Vector3(length * 0.45, 0.0, width)
	var right := Vector3(length * 0.45, 0.0, -width)
	for pt in [a, left, tip, a, tip, mid, a, mid, tip, a, tip, right]:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(pt)
	_leaf_mesh_cache = tool.commit()
	return _leaf_mesh_cache


static func market(parent: Node3D, font: Font, words: Dictionary) -> void:
	var earth := pbr(TEX_EARTH, null, Color(0.80, 0.77, 0.67), 0.96, Vector3(0.32, 0.32, 0.32))
	var plaster := pbr(TEX_PLASTER, NRM_PLASTER, Color(0.84, 0.81, 0.73), 0.94, Vector3(0.42, 0.42, 0.42))
	var stone := pbr(TEX_STONE, NRM_STONE, Color(0.82, 0.80, 0.74), 0.90, Vector3(0.50, 0.50, 0.50))
	var timber := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.52, 0.45, 0.36), 0.84, Vector3(0.65, 0.65, 0.65))
	var tile := pbr(TEX_ROOF, NRM_ROOF, Color(0.70, 0.73, 0.74), 0.86, Vector3(0.75, 0.75, 0.75))
	var canopy := material("737a62", 0.2)
	box(parent, Vector3(0, -0.10, -1), Vector3(22, 0.2, 17), earth)
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(1.88, 2.6, 0.35)
	var plinth_mesh := BoxMesh.new()
	plinth_mesh.size = Vector3(1.8, 0.6, 0.2)
	for i in 9:
		shape(parent, Vector3(-7.5 + i * 1.9, 1.3, -5), wall_mesh, plaster)
		shape(parent, Vector3(-7.5 + i * 1.9, 0.3, -4.77), plinth_mesh, stone)
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(0.58, 0.13, 1.65)
	for i in 28:
		var roof := shape(parent, Vector3(-8 + i * 0.6, 2.72, -4.8), roof_mesh, tile)
		roof.rotation_degrees.x = -18
	for x in [-4.1, 4.2]:
		rod(parent, Vector3(x, 0, -2.5), Vector3(x, 3.5, -2.5), 0.085, timber)
	box(parent, Vector3(0, 3.32, -2.65), Vector3(8.5, 0.10, 1.2), canopy)
	box(parent, Vector3(3.6, 1.55, -4.5), Vector3(1.9, 1.0, 0.14), timber)
	label(parent, words.notice, Vector3(3.6, 1.6, -4.4), 37, font, false, Color("dfd0ad"))
	# A quiet market stall behind the working table.
	box(parent, Vector3(-4.0, 0.75, -3.3), Vector3(2.1, 0.14, 1), timber)
	var shoot_mat := material("8c8154")
	for i in 12:
		var shoot := CylinderMesh.new()
		shoot.top_radius = 0.01
		shoot.bottom_radius = 0.12
		shoot.height = 0.38 + (i % 3) * 0.07
		shape(parent, Vector3(-4.75 + (i % 6) * 0.28, 1.0, -3.5 + (i / 6) * 0.35), shoot, shoot_mat)
	label(parent, words.stall, Vector3(-4, 1.7, -3.8), 38, font, false)
	# Restrained Moso bamboo cluster at the yard edge matching Qingshan's botanical style.
	var culm_mat := pbr(TEX_BARK, null, Color(0.50, 0.59, 0.42), 0.86, Vector3(1.2, 1.2, 1.2))
	var leaf_mat := material("5b6a4b", 0.2).duplicate() as StandardMaterial3D
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaf_transforms: Array[Transform3D] = []
	for i in 7:
		var x := 4.9 + float(i % 3) * 0.56
		var z := -4.1 + float(i / 3) * 0.58
		_bamboo_spray(parent, Vector3(x, 0.0, z), culm_mat, leaf_transforms, i)
	if not leaf_transforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _lanceolate_leaf(0.34, 0.042)
		mm.instance_count = leaf_transforms.size()
		for i in leaf_transforms.size():
			mm.set_instance_transform(i, leaf_transforms[i])
		var foliage := MultiMeshInstance3D.new()
		foliage.name = "BambooLeaves"
		foliage.multimesh = mm
		foliage.material_override = leaf_mat
		parent.add_child(foliage)


static func table(parent: Node3D) -> void:
	var wood := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.66, 0.54, 0.39), 0.86, Vector3(0.45, 0.45, 0.45))
	var dark := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.44, 0.38, 0.30), 0.88, Vector3(0.55, 0.55, 0.55))
	var plank_mesh := BoxMesh.new()
	plank_mesh.size = Vector3(7.4, 0.17, 0.537)
	for i in 8:
		shape(parent, Vector3(0, 0.8 + (i % 3) * 0.004, -1.94 + i * 0.55), plank_mesh, wood)
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.18, 0.75, 0.18)
	for x in [-3.15, 3.15]:
		for z in [-1.6, 1.6]:
			shape(parent, Vector3(x, 0.36, z), leg_mesh, dark)
	# Peg heads, repaired end boards and fine nicks make an old working surface.
	var peg_mat := material("3d3c34")
	for x in [-3.5, 3.5]:
		box(parent, Vector3(x, 0.81, 0), Vector3(0.2, 0.18, 4.2), dark)
		for z in [-1.6, 0.0, 1.6]:
			oval(parent, Vector3(x, 0.907, z), Vector3(0.075, 0.006, 0.075), peg_mat)
	var nick_mm := MultiMesh.new()
	nick_mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	nick_mm.mesh = unit_box
	nick_mm.instance_count = 45
	for i in 45:
		var pos := Vector3(sin(i * 73.0) * 3.3, 0.898, cos(i * 31.0) * 1.9)
		var sc := Vector3(0.08 + (i % 4) * 0.07, 0.002, 0.006)
		nick_mm.set_instance_transform(i, Transform3D(Basis.from_scale(sc), pos))
	var nicks := MultiMeshInstance3D.new()
	nicks.name = "TableNicks"
	nicks.multimesh = nick_mm
	nicks.material_override = dark
	parent.add_child(nicks)


static func abacus(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(-2.45, 0.94, 0.7)
	root.rotation_degrees.y = -7
	var wood := material("4d3929")
	var beads: Array[MeshInstance3D] = []
	for x in [-0.65, 0.65]:
		box(root, Vector3(x, 0, 0), Vector3(0.09, 0.09, 0.95), wood)
	for z in [-0.48, 0.48, -0.12]:
		box(root, Vector3(0, 0, z), Vector3(1.4, 0.09, 0.06), wood)
	var boxwood := material("815537")
	var brass := material("b19a66")
	for i in 13:
		var x := -0.55 + i * 1.10 / 12
		rod(root, Vector3(x, 0, -0.43), Vector3(x, 0, 0.43), 0.009, brass)
		for j in 7:
			var z := -0.37 + j * 0.105 if j < 2 else 0.02 + (j - 2) * 0.083
			beads.append(oval(root, Vector3(x, 0.015, z), Vector3(0.081, 0.09, 0.07), boxwood))
	return {"root": root, "beads": beads}


static func billhook(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(-2.5, 0.98, -0.65)
	root.rotation_degrees.y = -18
	rod(root, Vector3(0, 0, 0.1), Vector3(0, 0, 0.72), 0.065, material("6a4630"))
	# Iron ferrule binding handle to tang.
	rod(root, Vector3(0, 0, 0.06), Vector3(0, 0, 0.18), 0.072, material("3e403b", 0.0))
	for z in [0.24, 0.52]:
		oval(root, Vector3(0, 0.062, z), Vector3(0.025, 0.008, 0.025), material("b1a68a"))
	# Extruded forged-iron blade with visible notch and bevel thickness.
	var outline := PackedVector2Array([Vector2(-0.055,0.15),Vector2(-0.12,-0.58),Vector2(-0.05,-0.91),Vector2(0.13,-1.04),Vector2(0.34,-0.97),Vector2(0.20,-0.79),Vector2(0.13,-0.78),Vector2(0.20,-0.46),Vector2(0.12,-0.38),Vector2(0.20,-0.29),Vector2(0.16,0.15)])
	var indices := Geometry2D.triangulate_polygon(outline)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_top := 0.036
	var y_bot := 0.016
	for index in indices:
		tool.set_normal(Vector3.UP)
		tool.set_uv(outline[index])
		tool.add_vertex(Vector3(outline[index].x, y_top, outline[index].y))
	for i in range(0, indices.size(), 3):
		for k in [0, 2, 1]:
			var idx := indices[i + k]
			tool.set_normal(Vector3.DOWN)
			tool.set_uv(outline[idx])
			tool.add_vertex(Vector3(outline[idx].x, y_bot, outline[idx].y))
	var n := outline.size()
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var edge := Vector3(b.x - a.x, 0.0, b.y - a.y)
		var side_n := Vector3(edge.z, 0.0, -edge.x).normalized()
		var t0 := Vector3(a.x, y_top, a.y)
		var t1 := Vector3(b.x, y_top, b.y)
		var b0 := Vector3(a.x, y_bot, a.y)
		var b1 := Vector3(b.x, y_bot, b.y)
		for v in [t0, b0, b1, t0, b1, t1]:
			tool.set_normal(side_n)
			tool.add_vertex(v)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("5a5d58")
	iron.roughness = 0.48
	iron.metallic = 0.52
	shape(root, Vector3.ZERO, tool.commit(), iron)
	return root


static func desk_lantern(parent: Node3D) -> OmniLight3D:
	var root := Node3D.new()
	root.name = "DeskLantern"
	root.position = Vector3(-3.08, 0.90, -1.62)
	parent.add_child(root)
	var wood := material("4d3929")
	box(root, Vector3(0, 0.04, 0), Vector3(0.32, 0.08, 0.32), wood)
	box(root, Vector3(0, 0.56, 0), Vector3(0.34, 0.06, 0.34), wood)
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0.96, 0.88, 0.70)
	shade.roughness = 0.88
	shade.emission_enabled = true
	shade.emission = Color(1.0, 0.80, 0.48)
	shade.emission_energy_multiplier = 0.55
	box(root, Vector3(0, 0.30, 0), Vector3(0.24, 0.44, 0.24), shade)
	var lamp := OmniLight3D.new()
	lamp.name = "DeskWarmLight"
	lamp.position = Vector3(-2.6, 2.25, -1.1)
	lamp.light_color = Color(1.0, 0.88, 0.68)
	lamp.light_energy = 0.35
	lamp.omni_range = 7.5
	lamp.shadow_enabled = false
	parent.add_child(lamp)
	return lamp


static func chen(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "LaoChen"
	parent.add_child(root)
	root.position = Vector3(-1.62, 0.0, -2.52)
	root.rotation_degrees.y = 14.0

	# Weathered timber market stool supporting Lao Chen behind the accounting desk.
	var stool_wood := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.50, 0.41, 0.31), 0.88, Vector3(0.8, 0.8, 0.8))
	box(root, Vector3(0.0, 0.50, -0.04), Vector3(0.92, 0.10, 0.56), stool_wood)
	for sx in [-0.34, 0.34]:
		for sz in [-0.22, 0.14]:
			box(root, Vector3(sx, 0.25, sz), Vector3(0.08, 0.50, 0.08), stool_wood)

	var model: Node3D = CHEN_MODEL.instantiate()
	model.name = "ChenElderModel"
	model.scale = Vector3.ONE * 1.42
	root.add_child(model)
	var rig := FieldNpcRig.new(model, &"seated_worried", 0.0, 0.30)
	return {"root": root, "model": model, "rig": rig}
