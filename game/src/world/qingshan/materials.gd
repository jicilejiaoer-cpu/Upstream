@tool
extends RefCounted
## Shared material translation for the glTF importer and offline native scene baker.

const TEXTURES := "res://assets/textures/qingshan/"
const TERRAIN_MAPS := {"ridges":"ranges", "wide_map":"view-above", "valley":"valley", "ortho":"ortho", "cover":"cover4",
	"ground_ao":"groundAO", "forest":"forestFloor", "rice":"paddy", "meadow":"garden",
	"soil":"footpath", "paving":"paving"}
var _cache: Dictionary[String, Material] = {}


func get_material(key: String) -> Material:
	if not _cache.has(key):
		var material := _make(key)
		material.resource_name = key
		_cache[key] = material
	return _cache[key]


func _make(key: String) -> Material:
	var shader_mat := ShaderMaterial.new()
	match key:
		"terrain":
			shader_mat.shader = preload("res://src/world/qingshan/terrain.gdshader")
			for param in TERRAIN_MAPS:
				shader_mat.set_shader_parameter(param, load(TEXTURES + TERRAIN_MAPS[param] + ".webp"))
			return shader_mat
		"lake":
			return load("res://scenes/world/longwu_water.tres")
		"roof", "clay":
			shader_mat.shader = preload("res://src/world/qingshan/tiles.gdshader")
			shader_mat.set_shader_parameter("tiles", load(TEXTURES + key + ".webp"))
			shader_mat.set_shader_parameter("relief", load(TEXTURES + "normal-roof.webp"))
			if key == "clay":
				shader_mat.set_shader_parameter("shade", Color("#885f50"))
				shader_mat.set_shader_parameter("weathered", Color("#b7896c"))
			return shader_mat
		"stream":
			shader_mat.shader = preload("res://src/world/qingshan/water.gdshader")
			shader_mat.set_shader_parameter("ripples", load(TEXTURES + "water.png"))
			shader_mat.set_shader_parameter("deep_color", Color("#344f49"))
			shader_mat.set_shader_parameter("sky_color", Color("#698079"))
			return shader_mat
		"asphalt":
			shader_mat.shader = preload("res://src/world/qingshan/asphalt.gdshader")
			shader_mat.set_shader_parameter("aggregate", load(TEXTURES + "asphalt.webp"))
			shader_mat.set_shader_parameter("relief", load(TEXTURES + "normal-asphalt.webp"))
			return shader_mat
		"boughs":
			shader_mat.shader = preload("res://src/world/qingshan/branches.gdshader")
			shader_mat.set_shader_parameter("boughs", load(TEXTURES + "boughs.webp"))
			return shader_mat
		"canopy_billboard":
			shader_mat.shader = preload("res://src/world/qingshan/canopy.gdshader")
			shader_mat.set_shader_parameter("foliage", load(TEXTURES + "foliage.webp"))
			return shader_mat

	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .88
	mat.metallic_specular = .22
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var texture_key: String = {"canopy":"plaster", "concretePole":"concrete"}.get(key, key)
	var path := TEXTURES + texture_key + ".webp"
	if ResourceLoader.exists(path):
		mat.albedo_texture = load(path)
	var normal := TEXTURES + "normal-" + texture_key + ".webp"
	if ResourceLoader.exists(normal):
		mat.normal_enabled = true
		mat.normal_texture = load(normal)
		mat.normal_scale = .35 if key == "plaster" else .58
	match key:
		"plaster": mat.albedo_color = Color("#d4d2c8")
		"earth", "brick": mat.albedo_color = Color("#d1cebf")
		"timber":
			mat.albedo_color = Color("#d2cdc0")
			mat.normal_scale = .24
			mat.roughness = .79
		"tileEdge":
			mat.roughness = .78
			mat.metallic_specular = .28
		"libLeft", "libMiddle", "libRight", "visitorFront":
			mat.albedo_color = Color("#cecdca")
		"blades":
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			mat.albedo_color = Color("#aeba98")
		"metal", "detailMetal":
			mat.metallic = .42
			mat.roughness = .47
		"glass", "showcaseGlass":
			mat.albedo_color = Color("#99b6b4")
			mat.roughness = .17
			mat.metallic = .35
			if key == "showcaseGlass":
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = .17
		"lampGlow", "detailLamp":
			mat.emission_enabled = true
			mat.emission = Color("#ffdfac")
			mat.emission_energy_multiplier = .55
		"opalLamp":
			mat.albedo_color = Color("#aba795")
			mat.roughness = .55
			mat.emission_enabled = true
			mat.emission = Color("#f7d69d")
			mat.emission_energy_multiplier = .10
		"lampBronze":
			mat.albedo_color = Color("#625e50")
			mat.metallic = .59
			mat.roughness = .46
		"redSign": mat.albedo_color = Color("#af4934")
		"warmInterior": mat.albedo_color = Color("#725640")
		"wire": mat.albedo_color = Color("#5d6058")
	return mat
