extends RefCounted
## Offline mesh drafting in metres. Each architectural part is batched by material.

const SHORE_LAYERS := 1 | (1 << 7)

var surfaces := {}
var materials: Dictionary

func _init(palette: Dictionary) -> void:
	materials = palette

func _surface(key: String) -> SurfaceTool:
	if not surfaces.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(materials[key])
		surfaces[key] = tool
	return surfaces[key]

func _vertex(tool: SurfaceTool, p: Vector3, normal: Vector3, uv: Vector2, tint: Color) -> void:
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.set_color(tint)
	tool.add_vertex(p)

func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint := Color.WHITE, tile := 3.0, region := Rect2()) -> void:
	var normal := (b-a).cross(d-a).normalized()
	var uv0 := Vector2.ZERO
	var uv1 := Vector2(a.distance_to(b), a.distance_to(d)) / tile
	if region.has_area():
		uv0 = region.position
		uv1 = region.end
	var st := _surface(key)
	_vertex(st,a,normal,Vector2(uv0.x,uv1.y),tint)
	_vertex(st,c,normal,Vector2(uv1.x,uv0.y),tint)
	_vertex(st,b,normal,uv1,tint)
	_vertex(st,a,normal,Vector2(uv0.x,uv1.y),tint)
	_vertex(st,d,normal,uv0,tint)
	_vertex(st,c,normal,Vector2(uv1.x,uv0.y),tint)

func box(key: String, center: Vector3, size: Vector3, tint := Color.WHITE) -> void:
	var p := center-size*.5
	var x := Vector3.RIGHT*size.x
	var y := Vector3.UP*size.y
	var z := Vector3.BACK*size.z
	quad(key,p+y+z,p+x+y+z,p+x+y,p+y,tint)
	quad(key,p+z,p+x+z,p+x+y+z,p+y+z,tint)
	quad(key,p+x,p,p+y,p+x+y,tint)
	quad(key,p+x+z,p+x,p+x+y,p+x+y+z,tint)
	quad(key,p,p+z,p+y+z,p+y,tint)
	quad(key,p,p+x,p+x+z,p+z,tint)

func rod(key: String, a: Vector3, b: Vector3, base: float, top: float, tint := Color.WHITE, sides := 8) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.FORWARD if absf(axis.z) < .85 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in sides:
		var theta := TAU*i/sides
		var next := TAU*(i+1)/sides
		var r := u*cos(theta)+v*sin(theta)
		var s := u*cos(next)+v*sin(next)
		quad(key,a+base*r,a+base*s,b+top*s,b+top*r,tint,1.8)

func ribbon(key: String, inner: PackedVector3Array, outer: PackedVector3Array, tint := Color.WHITE) -> void:
	for i in range(1,inner.size()):
		var a := inner[i-1]
		var b := inner[i]
		var c := outer[i]
		var d := outer[i-1]
		if (b-a).cross(d-a).y >= 0.0:
			quad(key,a,b,c,d,tint)
		else:
			quad(key,d,c,b,a,tint)

func build(parent: Node3D, part_name: String, reflected := true) -> void:
	if surfaces.is_empty(): return
	var mesh := ArrayMesh.new()
	for key: String in surfaces:
		var st: SurfaceTool = surfaces[key]
		var material: Material = materials[key]
		if material is StandardMaterial3D and material.normal_enabled:
			st.generate_tangents()
		st.index()
		st.commit(mesh)
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.layers = SHORE_LAYERS if reflected else 1
	parent.add_child(part)
	part.owner = parent.owner
	surfaces.clear()
