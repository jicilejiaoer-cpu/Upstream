extends Node3D
## The shore has a dedicated render layer for a small, local planar reflection.
const REFLECTED_SHORE := 1 << 7
const WATER_HEIGHT := 128.82
const BAY_CENTER := Vector2(1389, -500)

var _mirror: SubViewport
var _mirror_camera: Camera3D
var _view: Camera3D
var _water: MeshInstance3D
var _material: ShaderMaterial
var planar_enabled := true
var _has_reflection := false
var _refresh_in := 0.0

func fit_to_survey(landscape: Node3D, civic: Node3D) -> void:
	_water = civic.get_node("Reservoir_Longwu")
	_water.mesh = get_meta("water_mesh")
	for piece in civic.get_children():
		if String(piece.name).begins_with("LakeDeck_") or String(piece.name).begins_with("Gangway_"):
			piece.hide()
	var tiles: Dictionary = get_meta("terrain_tiles")
	for tile_name: String in tiles:
		var tile: MeshInstance3D = landscape.get_node("Terrain/"+tile_name)
		tile.material_override = tile.mesh.surface_get_material(0)
		tile.mesh = tiles[tile_name]
	var trimmed: Dictionary = get_meta("vegetation_batches")
	for path: String in trimmed:
		var batch: MultiMeshInstance3D = landscape.get_node(path)
		var rows: PackedFloat32Array = trimmed[path]
		if rows.is_empty():
			batch.hide()
			continue
		var original := batch.multimesh
		var copy := MultiMesh.new()
		copy.transform_format = original.transform_format
		copy.use_colors = original.use_colors
		copy.use_custom_data = original.use_custom_data
		copy.mesh = original.mesh
		copy.custom_aabb = original.custom_aabb
		var stride := 12 + (4 if copy.use_colors else 0) + (4 if copy.use_custom_data else 0)
		copy.instance_count = rows.size() / stride
		copy.buffer = rows
		batch.multimesh = copy

func setup_reflection(view: Camera3D, material: ShaderMaterial) -> void:
	material.set_shader_parameter("depth_field", ImageTexture.create_from_image(get_meta("depth_field")))
	material.set_shader_parameter("depth_rect", get_meta("depth_rect"))
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_view = view
	_material = material
	_mirror = SubViewport.new()
	_mirror.name = "ShoreReflection"
	_mirror.transparent_bg = true
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.handle_input_locally = false
	_mirror.gui_disable_input = true
	add_child(_mirror)
	_mirror_camera = Camera3D.new()
	_mirror_camera.cull_mask = REFLECTED_SHORE
	_mirror_camera.near = .18
	_mirror_camera.far = 750.
	_mirror.add_child(_mirror_camera)
	_material.set_shader_parameter("planar_shore", _mirror.get_texture())
	process_priority = 50

func _process(delta: float) -> void:
	if not _mirror: return
	var eye := _view.global_transform
	var xz := Vector2(eye.origin.x,eye.origin.z)
	var visible_shore := planar_enabled and _water.is_visible_in_tree() and xz.distance_squared_to(BAY_CENTER) < 520.0*520.0 and eye.origin.y > WATER_HEIGHT
	if not visible_shore:
		if _has_reflection:
			_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_material.set_shader_parameter("use_planar_shore", false)
			_has_reflection = false
		return
	var full := _view.get_viewport().get_visible_rect().size
	var size_px := Vector2i((full * minf(.5,640./maxf(full.x,1.))).round()).max(Vector2i(2,2))
	# Mirror the eye and invert its up axis to keep a right-handed camera basis.
	var flip := Vector3(1,-1,1)
	var axes := Basis(eye.basis.x*flip,-eye.basis.y*flip,eye.basis.z*flip)
	eye.origin.y = WATER_HEIGHT*2. - eye.origin.y
	var mirrored := Transform3D(axes,eye.origin)
	_refresh_in -= delta
	# Static architecture only needs another pass when the eye, light or target changes.
	if _has_reflection and _refresh_in > 0.0 and _mirror.size == size_px and \
			_mirror_camera.global_transform.is_equal_approx(mirrored) and is_equal_approx(_mirror_camera.fov,_view.fov):
		return
	_refresh_in = .35
	_mirror.size = size_px
	_mirror_camera.global_transform = mirrored
	_mirror_camera.fov = _view.fov
	_mirror_camera.keep_aspect = _view.keep_aspect
	_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _has_reflection:
		_material.set_shader_parameter("use_planar_shore",true)
		_has_reflection = true
