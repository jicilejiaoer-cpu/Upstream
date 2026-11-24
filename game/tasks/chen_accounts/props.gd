extends RefCounted
## Native meshes keep the paper, beads and keepsake in the same lit 3D space.

static func material(color: String, grain := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.96
	if grain >= 1.0:
		mat.albedo_texture = preload("wood.webp")
		mat.uv1_scale = Vector3(2,2,1)
	elif color in ["e0d2aa", "ebddb5"]:
		mat.albedo_texture = preload("paper.webp")
		mat.albedo_color = Color("b0a38d")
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


static func oval(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 12
	var item := shape(parent, pos, sphere, mat)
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


static func market(parent: Node3D, font: Font, words: Dictionary) -> void:
	var earth := material("8e8c72", 0.3)
	var plaster := material("c4bba2", 0.3)
	var timber := material("625545")
	var tile := material("666b67")
	box(parent, Vector3(0, -0.10, -1), Vector3(22, 0.2, 17), earth)
	for i in 9:
		box(parent, Vector3(-7.5 + i * 1.9, 1.3, -5), Vector3(1.88, 2.6, 0.35), plaster)
		box(parent, Vector3(-7.5 + i * 1.9, 0.3, -4.77), Vector3(1.8, 0.6, 0.2), material("878474"))
	for i in 28:
		var roof := box(parent, Vector3(-8 + i * 0.6, 2.72, -4.8), Vector3(0.58, 0.13, 1.65), tile)
		roof.rotation_degrees.x = -18
	for x in [-4.1, 4.2]:
		rod(parent, Vector3(x, 0, -2.5), Vector3(x, 3.5, -2.5), 0.085, timber)
	box(parent, Vector3(0, 3.32, -2.65), Vector3(8.5, 0.10, 1.2), material("7b8068"))
	box(parent, Vector3(3.6, 1.55, -4.5), Vector3(1.9, 1.0, 0.14), timber)
	label(parent, words.notice, Vector3(3.6, 1.6, -4.4), 37, font, false, Color("dfd0ad"))
	# A quiet market stall behind the working table.
	box(parent, Vector3(-4.0, 0.75, -3.3), Vector3(2.1, 0.14, 1), timber)
	for i in 12:
		var shoot := CylinderMesh.new()
		shoot.top_radius = 0.01
		shoot.bottom_radius = 0.12
		shoot.height = 0.38 + (i % 3) * 0.07
		shape(parent, Vector3(-4.75 + (i % 6) * 0.28, 1.0, -3.5 + (i / 6) * 0.35), shoot, material("8c8154"))
	label(parent, words.stall, Vector3(-4, 1.7, -3.8), 38, font, false)
	# Bamboo at the edge of the yard; restrained sage rather than saturated green.
	for i in 9:
		var x := 5.0 + float(i % 3) * 0.48
		var z := -4.0 + float(i / 3) * 0.5
		rod(parent, Vector3(x, 0, z), Vector3(x - 0.25, 4.4, z), 0.045, material("6e7960"))
		for j in 4:
			var leaf := oval(parent, Vector3(x - 0.5, 2.3 + j * 0.5, z), Vector3(1.1, 0.035, 0.17), material("6c7757"))
			leaf.rotation_degrees.z = 22 + j * 12


static func table(parent: Node3D) -> void:
	var wood := material("776044")
	var dark := material("4f4536")
	for i in 8:
		box(parent, Vector3(0, 0.8 + (i % 3) * 0.004, -1.94 + i * 0.55), Vector3(7.4, 0.17, 0.537), wood)
	for x in [-3.15, 3.15]:
		for z in [-1.6, 1.6]:
			box(parent, Vector3(x, 0.36, z), Vector3(0.18, 0.75, 0.18), dark)
	# Peg heads, repaired end boards and fine nicks make an old working surface.
	for x in [-3.5, 3.5]:
		box(parent, Vector3(x, 0.81, 0), Vector3(0.2, 0.18, 4.2), dark)
		for z in [-1.6, 0.0, 1.6]:
			oval(parent, Vector3(x, 0.907, z), Vector3(0.075, 0.006, 0.075), material("3d3c34"))
	for i in 45:
		box(parent, Vector3(sin(i * 73.0) * 3.3, 0.898, cos(i * 31.0) * 1.9), Vector3(0.08 + (i % 4) * 0.07, 0.002, 0.006), dark)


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
	for i in 9:
		var x := -0.55 + i * 0.137
		rod(root, Vector3(x, 0, -0.43), Vector3(x, 0, 0.43), 0.012, material("b19a66"))
		for j in 7:
			var z := -0.37 + j * 0.105 if j < 2 else 0.02 + (j - 2) * 0.083
			beads.append(oval(root, Vector3(x, 0.015, z), Vector3(0.115, 0.09, 0.07), material("704a30")))
	return {"root": root, "beads": beads}


static func billhook(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(-2.5, 0.98, -0.65)
	root.rotation_degrees.y = -18
	rod(root, Vector3(0, 0, 0.1), Vector3(0, 0, 0.72), 0.065, material("6a4630"))
	for z in [0.2, 0.5]:
		oval(root, Vector3(0, 0.06, z), Vector3(0.025, 0.008, 0.025), material("b1a68a"))
	# Concave blade outline includes a visible notch rather than a painted symbol.
	var outline := PackedVector2Array([Vector2(-0.055,0.15),Vector2(-0.12,-0.58),Vector2(-0.05,-0.91),Vector2(0.13,-1.04),Vector2(0.34,-0.97),Vector2(0.20,-0.79),Vector2(0.13,-0.78),Vector2(0.20,-0.46),Vector2(0.12,-0.38),Vector2(0.20,-0.29),Vector2(0.16,0.15)])
	var indices := Geometry2D.triangulate_polygon(outline)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		tool.set_normal(Vector3.UP)
		tool.set_uv(outline[index])
		tool.add_vertex(Vector3(outline[index].x, 0.025, outline[index].y))
	shape(root, Vector3.ZERO, tool.commit(), material("65675f", 0.0))
	return root


static func chen(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(-2.25, 0, -1.8)
	var indigo := material("57666b", 0.35)
	var seam := material("788181", 0.2)
	var skin := material("ae8d6d", 0.15)
	var crease := material("705f4e", 0.15)
	var hair := material("7b7d73", 0.3)
	box(root, Vector3(0, 0.52, 0), Vector3(1.2, 0.14, 0.7), material("65513c"))
	oval(root, Vector3(0, 1.25, 0), Vector3(1.04, 1.02, 0.55), indigo)
	for x in [-0.24, 0.24]:
		oval(root, Vector3(x, 0.47, 0.26), Vector3(0.35, 0.85, 0.4), material("5b6059"))
		oval(root, Vector3(x, 0.1, 0.44), Vector3(0.36, 0.16, 0.58), material("42453e"))
	var head := Node3D.new()
	root.add_child(head)
	head.position = Vector3(0, 2.03, 0.1)
	head.rotation_degrees.x = 11
	oval(head, Vector3.ZERO, Vector3(0.52, 0.66, 0.47), skin)
	oval(head, Vector3(0, 0.23, -0.025), Vector3(0.55, 0.25, 0.46), hair)
	for i in 12:
		rod(head, Vector3(-0.24+i*0.043,0.29,0.07), Vector3(-0.21+i*0.04,0.23,0.19),0.009,material("a5a391"))
	for x in [-0.26, 0.26]:
		oval(head, Vector3(x, -0.01, 0), Vector3(0.1, 0.18, 0.08), skin)
	oval(head, Vector3(0, -0.02, 0.23), Vector3(0.095, 0.19, 0.13), skin)
	var brows: Array[MeshInstance3D] = []
	for x in [-0.115, 0.115]:
		oval(head, Vector3(x, 0.045, 0.212), Vector3(0.074, 0.025, 0.018), material("393d38"))
		var brow := box(head, Vector3(x, 0.10, 0.213), Vector3(0.12,0.022,0.018), hair)
		brow.rotation_degrees.z = -signf(x) * 17
		brows.append(brow)
		for j in 3:
			rod(head, Vector3(x-0.045,-0.015-j*0.025,0.21),Vector3(x+0.035,-0.025-j*0.025,0.22),0.003,crease)
	rod(head, Vector3(-0.075, -0.15, 0.205), Vector3(0.075, -0.15, 0.205), 0.008, crease)
	for x in [-0.16, 0.16]:
		var collar := box(root, Vector3(x, 1.7, 0.27), Vector3(0.24, 0.25, 0.035), seam)
		collar.rotation_degrees.z = signf(x) * 27
	box(root, Vector3(0,1.28,0.28),Vector3(0.035,0.75,0.025),seam)
	for i in 4:
		oval(root,Vector3(0.06,1.52-i*0.17,0.3),Vector3(0.035,0.035,0.016),material("aca18b"))
	box(root, Vector3(-0.29,1.35,0.265),Vector3(0.22,0.22,0.025),seam)
	for side in [-1.0,1.0]:
		rod(root,Vector3(side*0.42,1.58,0),Vector3(side*0.62,1.0,0.4),0.16,indigo)
		rod(root,Vector3(side*0.62,1.0,0.4),Vector3(side*0.4,1.0,0.83),0.13,indigo)
		oval(root,Vector3(side*0.4,1.01,0.91),Vector3(0.24,0.10,0.28),skin)
		for finger in 4:
			rod(root,Vector3(side*0.4-0.07+finger*0.044,1.01,0.94),Vector3(side*0.4-0.07+finger*0.044,1.0,1.13),0.023,skin)
	return {"root":root,"head":head,"brows":brows}
