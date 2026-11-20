extends SceneTree
## Run with the project loaded, passing the convert.mjs temporary directory after --.

const Materials = preload("res://src/world/qingshan/materials.gd")
const OUTPUT := "res://assets/models/qingshan/"
var palette := Materials.new()
var binary: FileAccess


func _initialize() -> void:
	var stage := OS.get_cmdline_user_args()[0]
	binary = FileAccess.open(stage.path_join("surfaces.bin"), FileAccess.READ)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("manifest.json")))
	var root_node := Node3D.new()
	root_node.name = "Landscape"
	var layers := {}
	for layer: String in ["Terrain", "Homes", "Furnishings", "Groves", "Understory"]:
		var node := Node3D.new()
		node.name = layer
		root_node.add_child(node)
		node.owner = root_node
		layers[layer] = node
	for record: Dictionary in manifest.meshes:
		var instance := MeshInstance3D.new()
		instance.name = record.name
		instance.mesh = _mesh(record.surfaces)
		layers[record.layer].add_child(instance, true)
		instance.owner = root_node
		if record.has("center"):
			# Both levels use the identical culling center for a gapless switch.
			var c: Array = record.center
			var box := AABB(Vector3(c[0],c[1],c[2])-Vector3(110,45,110),Vector3(220,90,220))
			instance.custom_aabb = box
			if record.lod == "near":
				instance.visibility_range_end = 185
			else:
				instance.visibility_range_begin = 185
		else:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var forms := {}
	for group: Dictionary in manifest.groups:
		forms[group.id] = _mesh(group.surfaces)
	for record: Dictionary in manifest.batches:
		var trees: bool = record.group == "canopy"
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = trees
		multi.use_colors = not trees
		multi.mesh = forms[record.group]
		var values := _read(record.rows).to_float32_array()
		multi.instance_count = values.size() / 16
		multi.buffer = values
		# The headless renderer does not calculate a MultiMesh AABB. Store it explicitly
		# around the transformed meshes, including room for the camera-facing crowns.
		var bounds := AABB()
		var local_box := multi.mesh.get_aabb()
		for i in range(0, values.size(), 16):
			var x := Vector3(values[i],values[i+4],values[i+8])
			var y := Vector3(values[i+1],values[i+5],values[i+9])
			var z := Vector3(values[i+2],values[i+6],values[i+10])
			var p := Vector3(values[i+3],values[i+7],values[i+11])
			var box := Transform3D(Basis(x,y,z),p) * local_box
			if trees:
				var r := maxf(x.length(), y.length())*.75
				box = AABB(p+Vector3(0,y.length()*.5,0)-Vector3.ONE*r,Vector3.ONE*2*r)
			bounds = box if i == 0 else bounds.merge(box)
		multi.custom_aabb = bounds
		var instance := MultiMeshInstance3D.new()
		instance.name = record.group + "_" + str(layers[record.layer].get_child_count())
		instance.multimesh = multi
		instance.visibility_range_end = record.range
		if trees or record.layer == "Understory" and not record.group.begins_with("tree_"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layers[record.layer].add_child(instance)
		instance.owner = root_node
	var packed := PackedScene.new()
	var error := packed.pack(root_node)
	if error == OK:
		error = ResourceSaver.save(packed, OUTPUT+"landscape.scn", ResourceSaver.FLAG_COMPRESS)
	root_node.free()
	if error != OK:
		push_error("Failed to save landscape: "+error_string(error))
		quit(1)
		return
	var raw := FileAccess.get_file_as_bytes(stage.path_join("height.bin"))
	var heights := PackedFloat32Array()
	heights.resize(raw.size()/2)
	for i in heights.size():
		heights[i] = raw.decode_s16(i*2)*.1
	var dem := HeightMapShape3D.new()
	dem.map_width = manifest.nearN[0]
	dem.map_depth = manifest.nearN[1]
	dem.map_data = heights
	error = ResourceSaver.save(dem, OUTPUT+"heightmap.res", ResourceSaver.FLAG_COMPRESS)
	print("Baked native landscape and elevation grid. ", error_string(error))
	quit(0 if error == OK else 1)


func _read(location: Array) -> PackedByteArray:
	binary.seek(location[0])
	return binary.get_buffer(location[1])


func _mesh(surfaces: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for record: Dictionary in surfaces:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _read(record.p).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = _read(record.n).to_vector3_array()
		arrays[Mesh.ARRAY_INDEX] = _read(record.i).to_int32_array()
		if record.has("uv"):
			arrays[Mesh.ARRAY_TEX_UV] = _read(record.uv).to_vector2_array()
		if record.has("tangent"):
			arrays[Mesh.ARRAY_TANGENT] = _read(record.tangent).to_float32_array()
		if record.has("col"):
			var bytes := _read(record.col)
			var colors := PackedColorArray()
			colors.resize(bytes.size()/4)
			for i in colors.size():
				colors[i] = Color8(bytes[i*4], bytes[i*4+1], bytes[i*4+2])
			arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1, palette.get_material(record.mat))
	return mesh
