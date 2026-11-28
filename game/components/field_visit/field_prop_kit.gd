class_name FieldPropKit
extends RefCounted
## Shared Qingshan PBR material factory, matte paper material, and 3D indicator meshes.
## Prevents tasks from duplicating shared architecture textures or creating glossy paper.

const QINGSHAN_TEXTURES := {
	"plaster": ["res://assets/textures/qingshan/plaster.webp", "res://assets/textures/qingshan/normal-plaster.webp"],
	"roof": ["res://assets/textures/qingshan/roof.webp", "res://assets/textures/qingshan/normal-roof.webp"],
	"brick": ["res://assets/textures/qingshan/brick.webp", "res://assets/textures/qingshan/normal-brick.webp"],
	"stone": ["res://assets/textures/qingshan/stoneBlock.webp", "res://assets/textures/qingshan/normal-stoneBlock.webp"],
	"timber": ["res://assets/textures/qingshan/timber.webp", "res://assets/textures/qingshan/normal-timber.webp"],
	"footpath": ["res://assets/textures/qingshan/footpath.webp", "res://assets/textures/qingshan/normal-footpath.webp"],
	"paving": ["res://assets/textures/qingshan/paving.webp", ""],
	"forest": ["res://assets/textures/qingshan/forestFloor.webp", ""],
	"earth": ["res://assets/textures/qingshan/earth.webp", ""],
	"bark": ["res://assets/textures/qingshan/bark.webp", ""],
	"thatch": ["res://assets/textures/qingshan/thatch.webp", ""],
}


static func pbr(tex: Texture2D, nrm: Texture2D = null, tint := Color.WHITE, rough := 0.90, uv_scale := Vector3.ONE, triplanar := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.0
	m.uv1_scale = uv_scale
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.65
	return m


static func qingshan_pbr(kind: String, tint := Color.WHITE, rough := 0.90, uv_scale := Vector3.ONE, triplanar := true) -> StandardMaterial3D:
	var entry: Array = QINGSHAN_TEXTURES.get(kind, [])
	if entry.is_empty():
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = tint
		fallback.roughness = rough
		return fallback
	var albedo := load(String(entry[0])) as Texture2D
	var nrm: Texture2D = load(String(entry[1])) as Texture2D if not String(entry[1]).is_empty() else null
	return pbr(albedo, nrm, tint, rough, uv_scale, triplanar)


static func paper_mat(tex: Texture2D, alpha := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(0.93, 0.91, 0.87, 1.0)
	m.roughness = 0.98
	m.metallic = 0.0
	m.metallic_specular = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func ring_mesh(inner: float, outer: float, mat: Material, segments := 36) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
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
	return inst


static func update_progress_ring(mesh_inst: MeshInstance3D, fraction: float, inner := 0.205, outer := 0.242) -> void:
	if mesh_inst == null:
		return
	if fraction <= 0.01:
		mesh_inst.visible = false
		return
	mesh_inst.visible = true
	var steps := maxi(3, int(round(48.0 * clampf(fraction, 0.0, 1.0))))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		var a0 := -PI * 0.5 + (float(i) / 48.0) * TAU
		var a1 := -PI * 0.5 + (float(i + 1) / 48.0) * TAU
		var p0 := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p2 := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		var p3 := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		for pt in [p0, p1, p2, p0, p2, p3]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(pt)
	mesh_inst.mesh = tool.commit()
