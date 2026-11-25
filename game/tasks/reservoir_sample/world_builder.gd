extends RefCounted
## Builds the walkable 3D Longwu Reservoir north bank, old tea pavilion,
## flowing north creek inlet (LW-N1), articulated tea farmer, two-state
## sampling bottles, and tactile sampling desk with creek sketch & sheet.

const WATER_Y := -0.32
const PAVILION_Y := 0.36
const DESK_Y := 1.16

const TEX_TIMBER := preload("res://assets/textures/qingshan/timber.webp")
const NRM_TIMBER := preload("res://assets/textures/qingshan/normal-timber.webp")
const TEX_THATCH := preload("res://assets/textures/qingshan/thatch.webp")
const TEX_ROOF := preload("res://assets/textures/qingshan/roof.webp")
const NRM_ROOF := preload("res://assets/textures/qingshan/normal-roof.webp")
const TEX_STONE := preload("res://assets/textures/qingshan/stoneBlock.webp")
const NRM_STONE := preload("res://assets/textures/qingshan/normal-stoneBlock.webp")
const TEX_PAVING := preload("res://assets/textures/qingshan/paving.webp")
const TEX_FOOTPATH := preload("res://assets/textures/qingshan/footpath.webp")
const NRM_FOOTPATH := preload("res://assets/textures/qingshan/normal-footpath.webp")
const TEX_FOREST := preload("res://assets/textures/qingshan/forestFloor.webp")
const TEX_EARTH := preload("res://assets/textures/qingshan/earth.webp")
const TEX_BARK := preload("res://assets/textures/qingshan/bark.webp")
const TEX_SKY := preload("res://assets/textures/qingshan/sky.webp")
const TEX_WATER_RIPPLES := preload("res://assets/textures/qingshan/water.png")

const TEX_SKETCH := preload("res://tasks/reservoir_sample/assets/creek_sketch.webp")
const TEX_SHEET_BLANK := preload("res://tasks/reservoir_sample/assets/monitoring_sheet_blank.webp")
const TEX_SHEET_FILED := preload("res://tasks/reservoir_sample/assets/monitoring_sheet_filed.webp")
const TEX_BOTTLE_LABEL := preload("res://tasks/reservoir_sample/assets/bottle_label.webp")
const TEX_SPOT_SIGN := preload("res://tasks/reservoir_sample/assets/spot_sign_post.webp")
const TEX_PLAQUE := preload("res://tasks/reservoir_sample/assets/pavilion_plaque.webp")
const SCENE_TEA_FARMER := preload("res://tasks/reservoir_sample/assets/tea_farmer.glb")

const SHADER_SKY := preload("res://src/world/qingshan/sky.gdshader")
const SHADER_WATER := preload("res://src/world/qingshan/water.gdshader")
const SHADER_CREEK := preload("res://tasks/reservoir_sample/creek_flow.gdshader")
const SHADER_RIDGE := preload("res://tasks/reservoir_sample/distant_ridge.gdshader")
const FALLBACK_FONT := preload("res://assets/fonts/village_print.otf")


static func make_label_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Songti SC", "Source Han Serif SC", "Noto Serif CJK SC", "PingFang SC", "SimSun"])
	font.fallbacks = [FALLBACK_FONT]
	return font


static func pbr(tex: Texture2D, nrm: Texture2D = null, tint := Color.WHITE, rough := 0.92, uv_scale := Vector3.ONE, triplanar := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = uv_scale
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.58
	return m


static func solid(color: Color, rough := 0.88, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m


static func paper_mat(tex: Texture2D, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(0.92, 0.90, 0.86, 1.0)
	m.roughness = 0.98
	m.metallic = 0.0
	m.metallic_specular = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = sz
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation_degrees = rot_deg
	parent.add_child(node)
	return node


static func add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, segs := 18, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = segs
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation_degrees = rot_deg
	parent.add_child(node)
	return node


static func add_sphere(parent: Node3D, pos: Vector3, scale_v: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 12
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.scale = scale_v
	parent.add_child(node)
	return node


static func add_ring(parent: Node3D, inner: float, outer: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 36:
		var a0 := (float(i) / 36.0) * TAU
		var a1 := (float(i + 1) / 36.0) * TAU
		var p0 := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p2 := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		var p3 := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		for pt in [p0, p1, p2, p0, p2, p3]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(pt)
	var inst := MeshInstance3D.new()
	inst.mesh = tool.commit()
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


static func build_all(world_root: Node3D) -> Dictionary:
	var refs := {}
	var font := make_label_font()
	refs["font"] = font

	_build_sky_and_light(world_root)
	var water_refs := _build_terrain_and_waters(world_root)
	refs.merge(water_refs)
	_build_far_hills_and_bamboo(world_root)
	var pav_refs := _build_tea_pavilion(world_root, font)
	refs.merge(pav_refs)
	var inlet_refs := _build_north_inlet(world_root, font)
	refs.merge(inlet_refs)
	var boat_node := _build_moored_boat(world_root)
	refs["boat"] = boat_node
	return refs


static func _build_sky_and_light(parent: Node3D) -> void:
	# Match the exact Qingshan daylight & mist tone shared by old_qingshan and fund_charter.
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SHADER_SKY
	sky_mat.set_shader_parameter("panorama", TEX_SKY)
	sky_mat.set_shader_parameter("mist", 0.20)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.86, 0.90)
	env.ambient_light_sky_contribution = 0.28
	env.ambient_light_energy = 0.48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.71, 0.78, 0.77)
	env.fog_light_energy = 0.85
	env.fog_density = 0.0044
	env.fog_sky_affect = 0.14

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sunlight"
	sun.rotation_degrees = Vector3(-46.0, -36.0, 0.0)
	sun.light_color = Color(1.0, 0.92, 0.80)
	sun.light_energy = 0.66
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.80
	sun.shadow_bias = 0.055
	sun.directional_shadow_max_distance = 50.0
	parent.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
	fill.light_color = Color(0.78, 0.85, 0.88)
	fill.light_energy = 0.18
	fill.shadow_enabled = false
	parent.add_child(fill)


static func _build_terrain_and_waters(parent: Node3D) -> Dictionary:
	# Restrained early-spring Qingshan palette + world triplanar UV so masonry/earth never stretches.
	var mat_grass := pbr(TEX_FOREST, null, Color(0.58, 0.64, 0.51), 0.97, Vector3(0.28, 0.28, 0.28), true)
	var mat_earth := pbr(TEX_EARTH, null, Color(0.78, 0.73, 0.64), 0.96, Vector3(0.32, 0.32, 0.32), true)
	var mat_stone := pbr(TEX_STONE, NRM_STONE, Color(0.80, 0.79, 0.74), 0.90, Vector3(0.45, 0.45, 0.45), true)
	var mat_paving := pbr(TEX_PAVING, NRM_FOOTPATH, Color(0.84, 0.81, 0.74), 0.90, Vector3(0.55, 0.55, 0.55), true)

	# Main north bank embankment (flat walkable shore terrace z in [-6.5, +1.8])
	var bank := Node3D.new()
	bank.name = "ShoreBank"
	parent.add_child(bank)

	# West & middle bank terrace (extends far west to enclose the bay smoothly)
	add_box(bank, Vector3(-13.5, -0.55, -2.5), Vector3(38.2, 1.10, 8.8), mat_grass)
	# East bank terrace beyond creek
	add_box(bank, Vector3(22.0, -0.55, -2.6), Vector3(28.2, 1.10, 8.6), mat_grass)
	# Gentle rising north bamboo slope behind bank
	add_box(bank, Vector3(-14.0, 1.45, -11.4), Vector3(40.0, 3.4, 11.2), mat_grass, Vector3(16.0, 0.0, 0.0))
	add_box(bank, Vector3(22.2, 1.45, -11.4), Vector3(28.8, 3.4, 11.2), mat_grass, Vector3(16.0, 0.0, 0.0))

	# Stone revetment wall along reservoir waterline (world triplanar keeps stonework crisp!)
	add_box(bank, Vector3(-6.8, -0.35, 1.92), Vector3(24.4, 0.78, 0.48), mat_stone)
	add_box(bank, Vector3(16.6, -0.35, 1.72), Vector3(17.6, 0.78, 0.48), mat_stone)

	# Underwater muddy reservoir bed (gives visual depth beneath translucent water)
	add_box(bank, Vector3(4.0, -1.65, 28.0), Vector3(155.0, 0.5, 92.0), mat_earth)

	# Cobblestone footpath connecting tea pavilion east steps to north creek inlet LW-N1
	for i in 13:
		var t := float(i) / 12.0
		var px := lerpf(-0.4, 5.15, t)
		var pz := lerpf(0.25, 0.88, t) + sin(t * PI) * 0.18
		var slab := add_box(bank, Vector3(px, 0.015, pz), Vector3(0.54, 0.04, 1.38), mat_paving)
		slab.rotation_degrees.y = -4.0 + sin(float(i) * 1.3) * 3.5

	# Wide Longwu Reservoir water sheet using project water.gdshader (matched to old_qingshan tone!)
	var water_mat := ShaderMaterial.new()
	water_mat.shader = SHADER_WATER
	water_mat.set_shader_parameter("ripples", TEX_WATER_RIPPLES)
	water_mat.set_shader_parameter("deep_color", Color("#344b45"))
	water_mat.set_shader_parameter("sky_color", Color("#6b817c"))
	water_mat.set_shader_parameter("pollution", 0.80)
	water_mat.set_shader_parameter("grazing_reflection", 0.46)
	water_mat.set_shader_parameter("brightness_boost", 0.02)

	var reservoir_plane := PlaneMesh.new()
	reservoir_plane.size = Vector2(180.0, 108.0)
	reservoir_plane.subdivide_width = 18
	reservoir_plane.subdivide_depth = 18
	var reservoir_water := MeshInstance3D.new()
	reservoir_water.name = "LongwuReservoirWater"
	reservoir_water.mesh = reservoir_plane
	reservoir_water.material_override = water_mat
	reservoir_water.position = Vector3(6.0, WATER_Y, 52.0)
	parent.add_child(reservoir_water)

	# North creek channel flowing south (+Z) from bamboo hills into reservoir at x = 6.75!
	var creek_mat_upper := ShaderMaterial.new()
	creek_mat_upper.shader = SHADER_CREEK
	creek_mat_upper.set_shader_parameter("pollution", 0.80)
	creek_mat_upper.set_shader_parameter("flow_speed", 0.52)
	creek_mat_upper.set_shader_parameter("fade_mouth", false)

	var creek_mat_mouth := ShaderMaterial.new()
	creek_mat_mouth.shader = SHADER_CREEK
	creek_mat_mouth.set_shader_parameter("pollution", 0.80)
	creek_mat_mouth.set_shader_parameter("flow_speed", 0.52)
	creek_mat_mouth.set_shader_parameter("fade_mouth", true)

	# Creek bed & flowing water ribbon (tilted down from north bamboo slope to reservoir)
	var creek_group := Node3D.new()
	creek_group.name = "NorthCreek"
	parent.add_child(creek_group)

	# Upper sloped creek segment (z from -14.5 to -2.2)
	var upper_mesh := PlaneMesh.new()
	upper_mesh.size = Vector2(2.35, 12.6)
	var upper_creek := MeshInstance3D.new()
	upper_creek.mesh = upper_mesh
	upper_creek.material_override = creek_mat_upper
	upper_creek.position = Vector3(6.75, 0.72, -8.3)
	upper_creek.rotation_degrees.x = 9.5
	creek_group.add_child(upper_creek)
	add_box(creek_group, Vector3(6.75, 0.56, -8.3), Vector3(2.85, 0.25, 12.8), mat_earth, Vector3(9.5, 0.0, 0.0))

	# Lower mouth segment smoothly feathers into the reservoir water with zero hard seam!
	var lower_mesh := PlaneMesh.new()
	lower_mesh.size = Vector2(2.65, 5.8)
	var lower_creek := MeshInstance3D.new()
	lower_creek.mesh = lower_mesh
	lower_creek.material_override = creek_mat_mouth
	lower_creek.position = Vector3(6.75, WATER_Y + 0.018, 0.45)
	lower_creek.rotation_degrees.x = 0.8
	creek_group.add_child(lower_creek)
	add_box(creek_group, Vector3(6.75, WATER_Y - 0.16, 0.25), Vector3(3.0, 0.25, 5.6), mat_earth)

	# Creek bank boulders & stone culvert footbridge at z = -1.6
	var rng := RandomNumberGenerator.new()
	rng.seed = 201504
	for side: float in [-1.0, 1.0]:
		for i in 16:
			var bz: float = lerpf(-13.2, 2.2, float(i) / 15.0)
			var bx: float = 6.75 + side * (1.36 + rng.randf_range(0.0, 0.45))
			var by: float = WATER_Y + 0.14 if bz > -2.2 else maxf(0.0, (-2.2 - bz) * 0.165)
			var rock := add_sphere(creek_group, Vector3(bx, by, bz), Vector3(rng.randf_range(0.32, 0.65), rng.randf_range(0.22, 0.44), rng.randf_range(0.34, 0.68)), mat_stone)
			rock.rotation_degrees.y = rng.randf_range(0.0, 180.0)

	# Small stone culvert bridge across creek at z = -1.55 (clear landmark matching sketch!)
	add_box(creek_group, Vector3(6.75, 0.08, -1.55), Vector3(3.35, 0.18, 1.32), mat_stone)
	add_box(creek_group, Vector3(5.32, -0.22, -1.55), Vector3(0.42, 0.62, 1.38), mat_stone)
	add_box(creek_group, Vector3(8.18, -0.22, -1.55), Vector3(0.42, 0.62, 1.38), mat_stone)
	for side: float in [-1.0, 1.0]:
		add_box(creek_group, Vector3(6.75, 0.24, -1.55 + side * 0.58), Vector3(3.25, 0.14, 0.12), mat_stone)

	return {
		"reservoir_water_mat": water_mat,
		"creek_flow_mats": [creek_mat_upper, creek_mat_mouth],
	}


static func _build_ridge_band(parent: Node3D, mat: Material, radius: float, y_base: float, amp: float, phase: float, arc_start: float, arc_end: float) -> void:
	## Continuous undulating ink-wash mountain ridge mesh (replaces smooth sphere blobs!).
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 48
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var a0 := lerpf(arc_start, arc_end, t0)
		var a1 := lerpf(arc_start, arc_end, t1)
		var h0 := amp * (0.45 + 0.35 * sin(a0 * 4.2 + phase) + 0.20 * cos(a0 * 9.5 - phase * 1.4))
		var h1 := amp * (0.45 + 0.35 * sin(a1 * 4.2 + phase) + 0.20 * cos(a1 * 9.5 - phase * 1.4))
		var b0 := Vector3(sin(a0) * radius, y_base, cos(a0) * radius)
		var b1 := Vector3(sin(a1) * radius, y_base, cos(a1) * radius)
		var p0 := Vector3(sin(a0) * (radius + 6.0), y_base + maxf(2.0, h0), cos(a0) * (radius + 6.0))
		var p1 := Vector3(sin(a1) * (radius + 6.0), y_base + maxf(2.0, h1), cos(a1) * (radius + 6.0))
		for pt in [b0, p0, p1, b0, p1, b1]:
			tool.add_vertex(pt)
	tool.generate_normals()
	var inst := MeshInstance3D.new()
	inst.mesh = tool.commit()
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


static func _build_far_hills_and_bamboo(parent: Node3D) -> void:
	var ridge_near := ShaderMaterial.new()
	ridge_near.shader = SHADER_RIDGE
	ridge_near.set_shader_parameter("pine", Color(0.32, 0.40, 0.33))
	ridge_near.set_shader_parameter("haze", Color(0.65, 0.72, 0.69))

	var ridge_far := ShaderMaterial.new()
	ridge_far.shader = SHADER_RIDGE
	ridge_far.set_shader_parameter("pine", Color(0.38, 0.46, 0.42))
	ridge_far.set_shader_parameter("haze", Color(0.72, 0.78, 0.76))

	var bamboo_stalk := pbr(TEX_BARK, null, Color(0.46, 0.54, 0.37), 0.86)
	var bamboo_leaf := solid(Color(0.35, 0.45, 0.31), 0.94)
	var reed_mat := solid(Color(0.45, 0.50, 0.34), 0.94)

	var env_grp := Node3D.new()
	env_grp.name = "LandscapeBackdrop"
	parent.add_child(env_grp)

	# Layered Qingshan ink-wash mountain silhouettes enclosing the reservoir bay on all sides
	_build_ridge_band(env_grp, ridge_near, 42.0, WATER_Y - 1.0, 11.5, 0.7, -PI * 0.68, PI * 0.68)
	_build_ridge_band(env_grp, ridge_far, 78.0, WATER_Y - 1.5, 22.0, 2.3, -PI, PI)
	_build_ridge_band(env_grp, ridge_near, 36.0, -0.5, 13.0, 1.5, PI * 0.58, PI * 1.42)

	# North-west and north-east bamboo hills flanking the creek
	var rng := RandomNumberGenerator.new()
	rng.seed = 8081
	var groves := [
		Rect2(-18.5, -14.0, 17.5, 8.0),
		Rect2(-14.5, -5.5, 7.2, 6.2),
		Rect2(9.2, -13.5, 13.0, 10.5),
		Rect2(1.0, -12.5, 3.8, 5.8),
	]
	for rect: Rect2 in groves:
		for _i in 24:
			var bx: float = rng.randf_range(rect.position.x, rect.end.x)
			var bz: float = rng.randf_range(rect.position.y, rect.end.y)
			var by: float = maxf(0.0, (-5.5 - bz) * 0.24)
			var bh: float = rng.randf_range(5.4, 8.8)
			var lean := Vector3(rng.randf_range(-4.0, 4.0), rng.randf_range(0.0, 360.0), rng.randf_range(-4.0, 4.0))
			add_cyl(env_grp, Vector3(bx, by + bh * 0.5, bz), 0.044, 0.064, bh, bamboo_stalk, 8, lean)
			for c in 4:
				var cy: float = by + bh * (0.48 + float(c) * 0.14)
				var ang: float = rng.randf_range(0.0, 180.0)
				add_box(env_grp, Vector3(bx, cy, bz), Vector3(1.55, 0.04, 0.34), bamboo_leaf, Vector3(rng.randf_range(-16.0, 16.0), ang, rng.randf_range(-18.0, 18.0)))
				add_box(env_grp, Vector3(bx, cy + 0.12, bz), Vector3(1.35, 0.04, 0.30), bamboo_leaf, Vector3(rng.randf_range(-16.0, 16.0), ang + 62.0, rng.randf_range(-18.0, 18.0)))

	# Shoreline reed tufts near pavilion & inlet
	var reed_clusters := [
		Vector3(-6.2, WATER_Y + 0.1, 2.3), Vector3(-0.6, WATER_Y + 0.1, 2.25),
		Vector3(1.8, WATER_Y + 0.1, 2.25), Vector3(4.1, WATER_Y + 0.1, 2.2),
		Vector3(8.5, WATER_Y + 0.1, 2.05), Vector3(10.6, WATER_Y + 0.1, 2.0),
	]
	for center: Vector3 in reed_clusters:
		for j in 11:
			var rx: float = center.x + rng.randf_range(-0.65, 0.65)
			var rz: float = center.z + rng.randf_range(-0.32, 0.38)
			var rh: float = rng.randf_range(0.65, 1.25)
			add_cyl(env_grp, Vector3(rx, center.y + rh * 0.45, rz), 0.008, 0.022, rh, reed_mat, 5, Vector3(rng.randf_range(-14.0, 14.0), 0.0, rng.randf_range(-14.0, 14.0)))


static func _build_tea_pavilion(parent: Node3D, font: Font) -> Dictionary:
	var pav := Node3D.new()
	pav.name = "OldTeaPavilion"
	parent.add_child(pav)

	var mat_stone := pbr(TEX_STONE, NRM_STONE, Color(0.80, 0.78, 0.72), 0.90, Vector3(0.55, 0.55, 0.55), true)
	var mat_floor := pbr(TEX_PAVING, NRM_FOOTPATH, Color(0.82, 0.79, 0.72), 0.90, Vector3(0.55, 0.55, 0.55), true)
	var mat_timber := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.50, 0.43, 0.35), 0.84, Vector3(0.75, 0.75, 0.75), true)
	var mat_dark_wood := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.38, 0.32, 0.25), 0.84, Vector3(0.75, 0.75, 0.75), true)
	var mat_roof := pbr(TEX_ROOF, NRM_ROOF, Color(0.68, 0.70, 0.71), 0.86, Vector3(4.0, 2.5, 1.0))
	var mat_thatch := pbr(TEX_THATCH, null, Color(0.72, 0.66, 0.52), 0.94, Vector3(3.0, 2.0, 1.0))
	var mat_bamboo := pbr(TEX_BARK, null, Color(0.62, 0.58, 0.42), 0.84)

	# Raised stone pavilion plinth (center x=-3.8, z=-0.5, top y=PAVILION_Y=0.36)
	add_box(pav, Vector3(-3.8, PAVILION_Y * 0.5 - 0.02, -0.5), Vector3(5.45, PAVILION_Y + 0.04, 4.10), mat_stone)
	add_box(pav, Vector3(-3.8, PAVILION_Y - 0.015, -0.5), Vector3(5.28, 0.04, 3.92), mat_floor)

	# Two stone entrance steps on east side (x from -1.08 to -0.30)
	add_box(pav, Vector3(-0.88, 0.14, 0.08), Vector3(0.42, 0.28, 1.95), mat_stone)
	add_box(pav, Vector3(-0.48, 0.07, 0.08), Vector3(0.42, 0.14, 1.95), mat_stone)

	# Four weathered cedar posts
	var post_xs: Array[float] = [-6.12, -1.48]
	var post_zs: Array[float] = [-2.18, 1.18]
	for px: float in post_xs:
		for pz: float in post_zs:
			add_cyl(pav, Vector3(px, PAVILION_Y + 0.11, pz), 0.16, 0.19, 0.22, mat_stone, 12)
			add_cyl(pav, Vector3(px, PAVILION_Y + 1.56, pz), 0.095, 0.105, 2.95, mat_timber, 14)

	# Tie beams & eaves rafters
	add_box(pav, Vector3(-3.8, PAVILION_Y + 2.92, -2.18), Vector3(5.2, 0.16, 0.16), mat_dark_wood)
	add_box(pav, Vector3(-3.8, PAVILION_Y + 2.92, 1.18), Vector3(5.2, 0.16, 0.16), mat_dark_wood)
	add_box(pav, Vector3(-6.12, PAVILION_Y + 2.92, -0.5), Vector3(0.16, 0.16, 3.85), mat_dark_wood)
	add_box(pav, Vector3(-1.48, PAVILION_Y + 2.92, -0.5), Vector3(0.16, 0.16, 3.85), mat_dark_wood)

	# Pitched traditional Chinese tile & woven reed eaves roof
	add_box(pav, Vector3(-3.8, PAVILION_Y + 3.48, -1.55), Vector3(6.45, 0.16, 2.85), mat_roof, Vector3(-24.0, 0.0, 0.0))
	add_box(pav, Vector3(-3.8, PAVILION_Y + 3.48, 0.55), Vector3(6.45, 0.16, 2.85), mat_roof, Vector3(24.0, 0.0, 0.0))
	add_box(pav, Vector3(-3.8, PAVILION_Y + 4.08, -0.5), Vector3(6.55, 0.22, 0.26), mat_dark_wood)
	add_box(pav, Vector3(-3.8, PAVILION_Y + 3.38, -1.55), Vector3(6.15, 0.05, 2.65), mat_thatch, Vector3(-24.0, 0.0, 0.0))
	add_box(pav, Vector3(-3.8, PAVILION_Y + 3.38, 0.55), Vector3(6.15, 0.05, 2.65), mat_thatch, Vector3(24.0, 0.0, 0.0))

	# Bamboo half-railings on west & north sides (south side open to reservoir view!)
	for rx in [-6.12]:
		add_cyl(pav, Vector3(rx, PAVILION_Y + 0.82, -0.5), 0.032, 0.032, 3.35, mat_bamboo, 8, Vector3(90.0, 0.0, 0.0))
		add_cyl(pav, Vector3(rx, PAVILION_Y + 0.44, -0.5), 0.025, 0.025, 3.35, mat_bamboo, 8, Vector3(90.0, 0.0, 0.0))
	add_cyl(pav, Vector3(-3.8, PAVILION_Y + 0.82, -2.18), 0.032, 0.032, 4.65, mat_bamboo, 8, Vector3(0.0, 0.0, 90.0))
	add_cyl(pav, Vector3(-3.8, PAVILION_Y + 0.44, -2.18), 0.025, 0.025, 4.65, mat_bamboo, 8, Vector3(0.0, 0.0, 90.0))

	# Wooden hanging plaque ("龙坞茶棚") on east entrance beam facing outward (+X)
	var plaque_mat := paper_mat(TEX_PLAQUE)
	add_box(pav, Vector3(-1.44, PAVILION_Y + 2.52, -0.5), Vector3(0.07, 0.46, 1.38), mat_dark_wood)
	var plaque_face := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.30, 0.42)
	plaque_face.mesh = pm
	plaque_face.material_override = plaque_mat
	plaque_face.position = Vector3(-1.395, PAVILION_Y + 2.52, -0.5)
	plaque_face.rotation_degrees = Vector3(90.0, 90.0, 0.0)
	pav.add_child(plaque_face)

	# Low tea table, bamboo stools, ceramic teapot & featured tasting_cup!
	var tea_refs := _build_tea_corner(pav, mat_dark_wood, mat_bamboo)

	# Articulated 3D Old Tea Farmer holding a small porcelain cup
	var farmer_refs := _build_tea_farmer(pav)

	# Main lakeside sampling desk (desk_reservoir) on south side of pavilion overlooking reservoir!
	var desk_refs := _build_sampling_desk(pav, mat_timber, mat_dark_wood, font)

	var out := {}
	out.merge(tea_refs)
	out.merge(farmer_refs)
	out.merge(desk_refs)
	return out


static func _build_tea_corner(pav: Node3D, mat_wood: Material, mat_bamboo: Material) -> Dictionary:
	var corner := Node3D.new()
	corner.name = "TeaCorner"
	corner.position = Vector3(-4.45, PAVILION_Y, -0.65)
	pav.add_child(corner)

	# Low square tea table (top at local y = 0.62 -> world y = 0.98)
	add_box(corner, Vector3(0.0, 0.59, 0.0), Vector3(0.92, 0.06, 0.92), mat_wood)
	for sx in [-0.38, 0.38]:
		for sz in [-0.38, 0.38]:
			add_box(corner, Vector3(sx, 0.29, sz), Vector3(0.07, 0.58, 0.07), mat_wood)
	# Two low bamboo stools
	for s_pos in [Vector3(0.0, 0.0, 0.72), Vector3(-0.74, 0.0, 0.02)]:
		add_cyl(corner, s_pos + Vector3(0.0, 0.38, 0.0), 0.20, 0.19, 0.05, mat_bamboo, 14)
		for lx in [-0.12, 0.12]:
			for lz in [-0.12, 0.12]:
				add_cyl(corner, s_pos + Vector3(lx, 0.19, lz), 0.02, 0.022, 0.38, mat_bamboo, 8)

	# Ceramic teapot
	var pot_mat := solid(Color(0.38, 0.26, 0.20), 0.42)
	add_sphere(corner, Vector3(-0.16, 0.71, -0.10), Vector3(0.11, 0.095, 0.11), pot_mat)
	add_cyl(corner, Vector3(-0.16, 0.80, -0.10), 0.05, 0.055, 0.03, pot_mat, 14)
	add_sphere(corner, Vector3(-0.16, 0.825, -0.10), Vector3(0.018, 0.018, 0.018), pot_mat)
	add_cyl(corner, Vector3(-0.04, 0.73, -0.10), 0.014, 0.022, 0.12, pot_mat, 8, Vector3(0.0, 0.0, -55.0))

	# Featured white porcelain tasting_cup with slightly turbid amber-green tea!
	var cup_root := _build_porcelain_cup(corner, Vector3(0.16, 0.62, 0.08), 1.15)
	cup_root.name = "TastingCup"

	# Subtle warm tea steam particles
	var steam := CPUParticles3D.new()
	steam.name = "TeaSteam"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_color = Color(0.95, 0.94, 0.88, 0.24)
	quad.material = smat
	steam.mesh = quad
	steam.position = Vector3(0.16, 0.74, 0.08)
	steam.amount = 10
	steam.lifetime = 1.6
	steam.gravity = Vector3(0.0, 0.16, 0.0)
	steam.initial_velocity_min = 0.05
	steam.initial_velocity_max = 0.10
	steam.direction = Vector3(0.0, 1.0, 0.0)
	steam.spread = 18.0
	corner.add_child(steam)

	return {"tasting_cup": cup_root, "tea_steam": steam}


static func _build_porcelain_cup(parent: Node3D, pos: Vector3, scale_factor := 1.0) -> Node3D:
	var cup := Node3D.new()
	cup.position = pos
	cup.scale = Vector3.ONE * scale_factor
	parent.add_child(cup)

	var porcelain := solid(Color(0.94, 0.92, 0.86), 0.24)
	var saucer := solid(Color(0.60, 0.50, 0.36), 0.78)
	var tea := solid(Color(0.62, 0.50, 0.24), 0.16)
	# Small bamboo coaster
	add_cyl(cup, Vector3(0.0, 0.008, 0.0), 0.072, 0.074, 0.014, saucer, 18)
	# Cup body & foot
	add_cyl(cup, Vector3(0.0, 0.022, 0.0), 0.036, 0.030, 0.016, porcelain, 18)
	add_cyl(cup, Vector3(0.0, 0.062, 0.0), 0.054, 0.036, 0.068, porcelain, 20)
	# Amber-green turbid tea surface inside cup
	add_cyl(cup, Vector3(0.0, 0.088, 0.0), 0.047, 0.045, 0.010, tea, 18)
	return cup


static func _build_tea_farmer(pav: Node3D) -> Dictionary:
	var farmer: Node3D = SCENE_TEA_FARMER.instantiate()
	farmer.name = "TeaFarmer"
	farmer.position = Vector3(-4.65, PAVILION_Y, -1.08)
	farmer.rotation_degrees.y = 24.0
	pav.add_child(farmer)

	# Gentle upward-bounced warm pavilion fill so the elder's face under the bamboo hat stays softly lit
	var fill := OmniLight3D.new()
	fill.name = "PavilionWarmFill"
	fill.position = Vector3(-3.95, PAVILION_Y + 1.48, 0.12)
	fill.light_color = Color(1.0, 0.94, 0.85)
	fill.light_energy = 0.38
	fill.omni_range = 5.6
	fill.omni_attenuation = 1.35
	fill.shadow_enabled = false
	pav.add_child(fill)

	var anim: AnimationPlayer = farmer.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		for clip_name in [&"idle_tea", &"talk_tea", &"nod_tea"]:
			if anim.has_animation(clip_name):
				anim.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR

	return {
		"tea_farmer": farmer,
		"farmer_anim": anim,
	}


static func _build_sampling_desk(pav: Node3D, mat_timber: Material, mat_dark: Material, font: Font) -> Dictionary:
	# Positioned on south lakeside edge of pavilion (x = -2.75, z = 0.85, top y = DESK_Y = 1.16)
	var desk := Node3D.new()
	desk.name = "SamplingDesk"
	desk.position = Vector3(-2.75, PAVILION_Y, 0.85)
	pav.add_child(desk)

	var top_h := DESK_Y - PAVILION_Y # 0.80m table height
	# Thick weathered timber plank tabletop (1.92m x 0.96m)
	add_box(desk, Vector3(0.0, top_h - 0.035, 0.0), Vector3(1.92, 0.07, 0.96), mat_timber)
	for side in [-0.94, 0.94]:
		add_box(desk, Vector3(side, top_h - 0.032, 0.0), Vector3(0.06, 0.075, 0.98), mat_dark)
	# Legs & cross-stretchers
	for lx in [-0.82, 0.82]:
		for lz in [-0.38, 0.38]:
			add_box(desk, Vector3(lx, (top_h - 0.07) * 0.5, lz), Vector3(0.085, top_h - 0.07, 0.085), mat_dark)
	add_box(desk, Vector3(0.0, 0.22, -0.38), Vector3(1.62, 0.055, 0.055), mat_dark)
	add_box(desk, Vector3(0.0, 0.22, 0.38), Vector3(1.62, 0.055, 0.055), mat_dark)

	# DeskSurface rotated 180 deg around Y so when camera sits north (-Z) looking south (+Z)
	# toward the reservoir, local +X = screen right, -X = screen left, -Z = screen top/reservoir.
	var surf := Node3D.new()
	surf.name = "DeskSurface"
	surf.position = Vector3(0.0, top_h, 0.0)
	surf.rotation_degrees.y = 180.0
	desk.add_child(surf)

	# 1. Left: Folded creek sketch (creek_sketch.webp, 0.72m x 0.54m, crisp & readable!)
	var sketch_mesh := PlaneMesh.new()
	sketch_mesh.size = Vector2(0.72, 0.54)
	var sketch := MeshInstance3D.new()
	sketch.name = "CreekSketch"
	sketch.mesh = sketch_mesh
	sketch.material_override = paper_mat(TEX_SKETCH)
	sketch.position = Vector3(-0.46, 0.004, -0.04)
	sketch.rotation_degrees.y = 1.4
	surf.add_child(sketch)
	# Bamboo paperweight neatly on far top-left wood margin (does not cover sketch title!)
	add_box(surf, Vector3(-0.79, 0.012, -0.34), Vector3(0.16, 0.016, 0.028), solid(Color(0.42, 0.52, 0.36), 0.76), Vector3(0.0, 3.0, 0.0))

	# Delicate vermilion verification ring on sketch LW-N1 marker (never heavy or overlapping)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.74, 0.22, 0.16, 0.78)
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sketch_ring := add_ring(sketch, 0.036, 0.042, ring_mat, Vector3(0.082, 0.004, 0.046))
	sketch_ring.visible = false

	# 2. Right: Monitoring sheet (blank vs filed texture, 0.48m x 0.60m)
	var sheet_mesh := PlaneMesh.new()
	sheet_mesh.size = Vector2(0.48, 0.60)
	var sheet := MeshInstance3D.new()
	sheet.name = "MonitoringSheet"
	sheet.mesh = sheet_mesh
	sheet.material_override = paper_mat(TEX_SHEET_BLANK)
	sheet.position = Vector3(0.48, 0.004, -0.05)
	sheet.rotation_degrees.y = -1.2
	surf.add_child(sheet)

	# Dynamic live clarity readout printed cleanly inside the blank clarity box of the monitoring sheet!
	var sheet_reading := Label3D.new()
	sheet_reading.name = "SheetClarityReading"
	sheet_reading.font = font
	sheet_reading.font_size = 30
	sheet_reading.pixel_size = 0.00076
	sheet_reading.modulate = Color(0.14, 0.20, 0.16, 1.0)
	sheet_reading.outline_size = 0
	sheet_reading.shaded = false
	sheet_reading.rotation_degrees.x = -90.0
	sheet_reading.position = Vector3(0.0, 0.004, -0.022)
	sheet.add_child(sheet_reading)

	# Subtle vermilion underline beneath live clarity readout once sheet is verified (cleanly leaves seal crisp!)
	var sheet_ring := add_box(sheet, Vector3(0.0, 0.003, -0.004), Vector3(0.32, 0.001, 0.004), ring_mat)
	sheet_ring.visible = false

	# Ink brush & cinnabar stamp dish on far right edge of desk
	add_cyl(surf, Vector3(0.81, 0.012, 0.02), 0.007, 0.009, 0.24, solid(Color(0.55, 0.46, 0.30), 0.72), 8, Vector3(90.0, 12.0, 0.0))
	add_cyl(surf, Vector3(0.81, 0.016, 0.18), 0.048, 0.046, 0.028, solid(Color(0.24, 0.22, 0.20), 0.42), 18)
	add_cyl(surf, Vector3(0.81, 0.028, 0.18), 0.036, 0.036, 0.008, solid(Color(0.72, 0.18, 0.14), 0.72), 18)

	# 3. Center: Featured two-state Glass Sampling Bottle + comparison white porcelain cup!
	var desk_bottle := build_sampling_bottle(surf, Vector3(0.04, 0.0, -0.02), font, 1.24)
	desk_bottle.root.name = "DeskSamplingBottle"
	# Comparison white porcelain tasting cup clearly visible beside the bottle (above bottom dock!)
	var desk_cup := _build_porcelain_cup(surf, Vector3(-0.075, 0.0, 0.16), 0.94)
	desk_cup.name = "DeskTastingCup"

	return {
		"desk": desk,
		"desk_surface": surf,
		"creek_sketch": sketch,
		"sketch_ring": sketch_ring,
		"monitoring_sheet": sheet,
		"sheet_reading": sheet_reading,
		"sheet_ring": sheet_ring,
		"desk_bottle": desk_bottle,
		"desk_cup": desk_cup,
		"sheet_mat_blank": paper_mat(TEX_SHEET_BLANK),
		"sheet_mat_filed": paper_mat(TEX_SHEET_FILED),
	}


static func build_sampling_bottle(parent: Node3D, pos: Vector3, font: Font, scale_v := 1.0) -> Dictionary:
	## Builds a highly readable clear glass sampling bottle that visibly switches
	## between EMPTY (transparent glass, loose cork & blank slip beside it),
	## FILLED_UNLABELED (turbid water inside + seated cork, blank slip beside it),
	## and LABELED (water inside + seated cork + crisp curved LW-N1 paper label on front).
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_v
	parent.add_child(root)

	# Subtle shadow disc beneath bottle
	var sh_mat := StandardMaterial3D.new()
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.albedo_color = Color(0.14, 0.12, 0.09, 0.30)
	add_cyl(root, Vector3(0.0, 0.001, 0.0), 0.062, 0.062, 0.001, sh_mat, 20)

	# Translucent glass wall material
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.88, 0.94, 0.95, 0.28)
	glass.roughness = 0.08
	glass.metallic = 0.08
	glass.metallic_specular = 0.92
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	var glass_thick := StandardMaterial3D.new()
	glass_thick.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_thick.albedo_color = Color(0.84, 0.92, 0.93, 0.48)
	glass_thick.roughness = 0.10
	glass_thick.metallic_specular = 0.95

	# Bottle geometry: flat heavy glass base, cylindrical body, shoulder, narrow neck, rolled rim
	add_cyl(root, Vector3(0.0, 0.009, 0.0), 0.052, 0.052, 0.018, glass_thick, 24)
	add_cyl(root, Vector3(0.0, 0.105, 0.0), 0.052, 0.052, 0.175, glass, 24)
	add_cyl(root, Vector3(0.0, 0.206, 0.0), 0.025, 0.052, 0.028, glass, 24)
	add_cyl(root, Vector3(0.0, 0.236, 0.0), 0.025, 0.025, 0.034, glass, 20)
	add_cyl(root, Vector3(0.0, 0.254, 0.0), 0.029, 0.028, 0.010, glass_thick, 20)

	# Inner water column (hidden when empty, visible & tinted by clarity when sampled!)
	var water_mat := StandardMaterial3D.new()
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.albedo_color = Color(0.38, 0.46, 0.22, 0.86)
	water_mat.roughness = 0.14
	water_mat.metallic_specular = 0.55

	var water_body := Node3D.new()
	water_body.name = "WaterSample"
	root.add_child(water_body)
	var water_cyl := add_cyl(water_body, Vector3(0.0, 0.088, 0.0), 0.0475, 0.0475, 0.142, water_mat, 24)
	# Crisp meniscus ring on top of water column so water level reads at a glance!
	var meniscus_mat := StandardMaterial3D.new()
	meniscus_mat.albedo_color = Color(0.68, 0.74, 0.52, 0.95)
	meniscus_mat.roughness = 0.10
	var meniscus := add_cyl(water_body, Vector3(0.0, 0.160, 0.0), 0.048, 0.0475, 0.005, meniscus_mat, 24)
	# Subtle bottom sediment disc for turbid water
	var sediment_mat := StandardMaterial3D.new()
	sediment_mat.albedo_color = Color(0.32, 0.34, 0.18, 0.90)
	sediment_mat.roughness = 0.85
	var sediment := add_cyl(water_body, Vector3(0.0, 0.021, 0.0), 0.045, 0.045, 0.008, sediment_mat, 20)
	water_body.visible = false

	# Cork stopper: seated version in bottle mouth vs loose version lying beside empty bottle
	var cork_mat := solid(Color(0.66, 0.50, 0.32), 0.92)
	var cork_seated := add_cyl(root, Vector3(0.0, 0.264, 0.0), 0.023, 0.019, 0.036, cork_mat, 16)
	cork_seated.name = "CorkSeated"
	cork_seated.visible = false

	var cork_loose := add_cyl(root, Vector3(0.092, 0.021, 0.055), 0.023, 0.019, 0.036, cork_mat, 16, Vector3(90.0, 26.0, 0.0))
	cork_loose.name = "CorkLoose"

	# Blank paper slip & hemp string lying beside empty/unlabeled bottle
	var blank_slip := add_box(root, Vector3(0.068, 0.003, 0.135), Vector3(0.115, 0.004, 0.062), solid(Color(0.95, 0.92, 0.83), 0.95), Vector3(0.0, -14.0, 0.0))
	blank_slip.name = "BlankSlip"
	var blank_hint := Label3D.new()
	blank_hint.text = "空白瓶签"
	blank_hint.font = font
	blank_hint.font_size = 22
	blank_hint.pixel_size = 0.00078
	blank_hint.modulate = Color(0.28, 0.23, 0.18, 0.90)
	blank_hint.outline_size = 0
	blank_hint.shaded = false
	blank_hint.rotation_degrees.x = -90.0
	blank_hint.position = Vector3(0.0, 0.004, 0.0)
	blank_slip.add_child(blank_hint)

	# Curved front label wrapped tightly around front of bottle (+Z faces camera on DeskSurface!)
	var label_mesh := _build_curved_label_mesh(0.056, 0.086, deg_to_rad(138.0))
	var label_node := MeshInstance3D.new()
	label_node.name = "BottleLabel"
	label_node.mesh = label_mesh
	label_node.material_override = paper_mat(TEX_BOTTLE_LABEL)
	label_node.position = Vector3(0.0, 0.106, 0.0)
	label_node.visible = false
	root.add_child(label_node)

	# Small crisp floating status tag right in front of bottle base for unmistakable visual reading
	var status_tag := Label3D.new()
	status_tag.name = "BottleStatusTag"
	status_tag.font = font
	status_tag.font_size = 26
	status_tag.pixel_size = 0.00105
	status_tag.modulate = Color(0.97, 0.94, 0.85, 0.96)
	status_tag.outline_size = 6
	status_tag.outline_modulate = Color(0.12, 0.18, 0.15, 0.88)
	status_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_tag.shaded = false
	status_tag.position = Vector3(0.0, 0.325, 0.0)
	root.add_child(status_tag)

	return {
		"root": root,
		"water_body": water_body,
		"water_cyl": water_cyl,
		"water_mat": water_mat,
		"meniscus_mat": meniscus_mat,
		"sediment": sediment,
		"cork_seated": cork_seated,
		"cork_loose": cork_loose,
		"blank_slip": blank_slip,
		"label_node": label_node,
		"status_tag": status_tag,
	}


static func _build_curved_label_mesh(radius: float, height: float, arc_rad: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	var half_h := height * 0.5
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		# Center arc around +Z (angle 0 -> (0, y, +r)) so label faces camera!
		var a0 := (u0 - 0.5) * arc_rad
		var a1 := (u1 - 0.5) * arc_rad
		var n0 := Vector3(sin(a0), 0.0, cos(a0))
		var n1 := Vector3(sin(a1), 0.0, cos(a1))
		var bl := Vector3(n0.x * radius, -half_h, n0.z * radius)
		var br := Vector3(n1.x * radius, -half_h, n1.z * radius)
		var tr := Vector3(n1.x * radius, half_h, n1.z * radius)
		var tl := Vector3(n0.x * radius, half_h, n0.z * radius)
		# Clockwise front winding for Godot outward +Z facing curved label
		tool.set_normal(n0)
		tool.set_uv(Vector2(u0, 1.0))
		tool.add_vertex(bl)
		tool.set_normal(n1)
		tool.set_uv(Vector2(u1, 0.0))
		tool.add_vertex(tr)
		tool.set_normal(n1)
		tool.set_uv(Vector2(u1, 1.0))
		tool.add_vertex(br)

		tool.set_normal(n0)
		tool.set_uv(Vector2(u0, 1.0))
		tool.add_vertex(bl)
		tool.set_normal(n0)
		tool.set_uv(Vector2(u0, 0.0))
		tool.add_vertex(tl)
		tool.set_normal(n1)
		tool.set_uv(Vector2(u1, 0.0))
		tool.add_vertex(tr)
	return tool.commit()


static func _build_north_inlet(parent: Node3D, font: Font) -> Dictionary:
	var inlet := Node3D.new()
	inlet.name = "NorthInletLW_N1"
	parent.add_child(inlet)

	var mat_stone := pbr(TEX_STONE, NRM_STONE, Color(0.80, 0.80, 0.76), 0.86, Vector3(1.5, 1.0, 1.0))
	var mat_wet_stone := pbr(TEX_STONE, NRM_STONE, Color(0.62, 0.64, 0.58), 0.54, Vector3(1.5, 1.0, 1.0))
	var mat_timber := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.58, 0.48, 0.36), 0.84)

	# Four wet stone water-fetching steps descending from bank (x=5.35, z=1.15) into the north inlet!
	for i in 4:
		var y_top := -0.02 - float(i) * 0.11
		var step_z := 1.05 + float(i) * 0.42
		add_box(inlet, Vector3(5.45, y_top - 0.18, step_z), Vector3(1.95 - float(i) * 0.08, 0.36, 0.44), mat_wet_stone if i >= 2 else mat_stone)

	# Red-and-white historical reservoir water-level gauge pole (east edge of inlet!)
	var gauge_pos := Vector3(7.92, WATER_Y, 2.02)
	add_box(inlet, gauge_pos + Vector3(0.0, 0.52, 0.0), Vector3(0.14, 1.85, 0.12), mat_timber)
	for i in 9:
		var stripe_col := Color(0.66, 0.24, 0.18) if i % 2 == 0 else Color(0.92, 0.89, 0.79)
		add_box(inlet, gauge_pos + Vector3(-0.072, -0.20 + float(i) * 0.16, 0.0), Vector3(0.018, 0.15, 0.10), solid(stripe_col, 0.80))
		add_box(inlet, gauge_pos + Vector3(0.0, -0.20 + float(i) * 0.16, -0.068), Vector3(0.10, 0.15, 0.018), solid(stripe_col, 0.80))

	# Permanent bamboo-and-timber sampling marker post at east bank of inlet (LW-N1!)
	var post_root := Node3D.new()
	post_root.name = "SpotMarkerPost"
	post_root.position = Vector3(7.72, 0.0, 0.78)
	post_root.rotation_degrees.y = -32.0
	inlet.add_child(post_root)

	add_cyl(post_root, Vector3(0.0, 0.68, 0.0), 0.055, 0.065, 1.48, mat_timber, 10)
	add_box(post_root, Vector3(0.0, 1.38, 0.0), Vector3(0.24, 0.08, 0.24), mat_timber)

	# Signboard + vermilion identification ribbon (hidden before sampling, permanently mounted once sampled!)
	var sign_group := Node3D.new()
	sign_group.name = "SpotSignMounted"
	sign_group.position = Vector3(0.0, 0.88, 0.0)
	post_root.add_child(sign_group)

	add_box(sign_group, Vector3(0.0, 0.0, 0.06), Vector3(0.76, 0.40, 0.045), mat_timber)
	var sign_plane := PlaneMesh.new()
	sign_plane.size = Vector2(0.72, 0.36)
	# Front & back readable faces so player recognizes LW-N1 from pavilion AND from inlet steps!
	var sf_front := MeshInstance3D.new()
	sf_front.mesh = sign_plane
	sf_front.material_override = paper_mat(TEX_SPOT_SIGN)
	sf_front.position = Vector3(0.0, 0.0, 0.086)
	sf_front.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	sign_group.add_child(sf_front)

	var sf_back := MeshInstance3D.new()
	sf_back.mesh = sign_plane
	sf_back.material_override = paper_mat(TEX_SPOT_SIGN)
	sf_back.position = Vector3(0.0, 0.0, 0.034)
	sf_back.rotation_degrees = Vector3(90.0, 180.0, 0.0)
	sign_group.add_child(sf_back)

	# Vermilion survey cloth ribbon tied below sign (unmistakable landmark on revisit!)
	var ribbon_mat := solid(Color(0.76, 0.21, 0.15), 0.85)
	add_cyl(sign_group, Vector3(0.0, -0.32, 0.0), 0.068, 0.068, 0.09, ribbon_mat, 12)
	add_box(sign_group, Vector3(-0.08, -0.46, 0.04), Vector3(0.055, 0.28, 0.015), ribbon_mat, Vector3(8.0, 0.0, 14.0))
	add_box(sign_group, Vector3(0.06, -0.44, 0.05), Vector3(0.05, 0.24, 0.015), ribbon_mat, Vector3(-6.0, 0.0, -12.0))
	sign_group.visible = false

	# Subtle glowing ground beacon at the sampling water step before sampling
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.albedo_color = Color(0.84, 0.30, 0.20, 0.78)
	beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inlet_beacon := add_ring(inlet, 0.42, 0.50, beacon_mat, Vector3(5.65, -0.18, 1.92))

	# Flat wet granite sampling stone beside the steps so the bottle sits grounded at water's edge
	add_box(inlet, Vector3(6.22, -0.14, 1.56), Vector3(0.56, 0.46, 0.50), mat_wet_stone, Vector3(0.0, 10.0, 0.0))

	# Close-up sampling bottle resting firmly on the sampling stone during hands-on scooping!
	var inlet_bottle := build_sampling_bottle(inlet, Vector3(6.22, 0.09, 1.56), font, 1.38)
	inlet_bottle.root.name = "InletSamplingBottle"
	# Face local +Z toward the inlet close-up camera at (4.55, 1.38, 0.22)
	inlet_bottle.root.rotation_degrees.y = -128.0
	inlet_bottle.root.visible = false

	return {
		"spot_sign_mounted": sign_group,
		"inlet_beacon": inlet_beacon,
		"inlet_bottle": inlet_bottle,
	}


static func _build_moored_boat(parent: Node3D) -> Node3D:
	# Weathered wooden punt moored near east shore — echoes old_qingshan/lake.scn
	var boat := Node3D.new()
	boat.name = "MooredBoat"
	boat.position = Vector3(11.4, WATER_Y + 0.06, 4.1)
	boat.rotation_degrees.y = -24.0
	parent.add_child(boat)
	var wood := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.60, 0.49, 0.36), 0.86)
	var dark := pbr(TEX_TIMBER, NRM_TIMBER, Color(0.42, 0.34, 0.25), 0.88)
	add_box(boat, Vector3(0.0, 0.0, 0.0), Vector3(1.18, 0.14, 3.85), dark)
	for sx in [-0.56, 0.56]:
		add_box(boat, Vector3(sx, 0.18, 0.0), Vector3(0.08, 0.34, 3.65), wood)
	add_box(boat, Vector3(0.0, 0.22, -1.88), Vector3(0.86, 0.34, 0.12), wood, Vector3(-22.0, 0.0, 0.0))
	add_box(boat, Vector3(0.0, 0.22, 1.88), Vector3(0.86, 0.34, 0.12), wood, Vector3(22.0, 0.0, 0.0))
	for tz in [-0.95, 0.0, 0.95]:
		add_box(boat, Vector3(0.0, 0.24, tz), Vector3(1.10, 0.06, 0.26), wood)
	return boat


static func apply_water_clarity(refs: Dictionary, clarity: int) -> void:
	# Maps clarity [0..100] -> pollution [1.0..0.0] matching valley/reservoir visuals.
	var pollution := clampf(1.0 - float(clarity) / 100.0, 0.0, 1.0)
	if refs.has("reservoir_water_mat"):
		(refs.reservoir_water_mat as ShaderMaterial).set_shader_parameter("pollution", pollution)
	for cm: ShaderMaterial in refs.get("creek_flow_mats", []):
		cm.set_shader_parameter("pollution", pollution)

	# Tint bottled sample water & meniscus to match live reservoir clarity (clearly distinct from empty glass!)
	var clear_sample := Color(0.18, 0.52, 0.56, 0.78)
	var turbid_sample := Color(0.30, 0.37, 0.19, 0.90)
	var sample_col := clear_sample.lerp(turbid_sample, pollution)
	var men_col := Color(0.56, 0.78, 0.78, 0.94).lerp(Color(0.54, 0.60, 0.36, 0.96), pollution)
	for key in ["desk_bottle", "inlet_bottle"]:
		if refs.has(key):
			var b: Dictionary = refs[key]
			(b.water_mat as StandardMaterial3D).albedo_color = sample_col
			(b.meniscus_mat as StandardMaterial3D).albedo_color = men_col
			(b.sediment as Node3D).visible = pollution >= 0.45


static func set_bottle_visual(bottle: Dictionary, state: String, status_text: String) -> void:
	## state in ["empty", "filled_unlabeled", "labeled"]
	var filled := state in ["filled_unlabeled", "labeled"]
	var labeled := state == "labeled"
	(bottle.water_body as Node3D).visible = filled
	(bottle.cork_seated as Node3D).visible = filled
	(bottle.cork_loose as Node3D).visible = not filled
	(bottle.blank_slip as Node3D).visible = not labeled
	(bottle.label_node as Node3D).visible = labeled
	var tag: Label3D = bottle.status_tag
	tag.text = status_text
	tag.visible = not status_text.is_empty()
