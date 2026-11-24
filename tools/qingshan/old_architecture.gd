extends RefCounted
## Shared metre-scale joinery and tiled roofs for the pre-renovation village.
## All vertices are authored offline and batched using the Longwu waterfront drafter.
const MeshDraft = preload("waterfront_mesh.gd")
const TEXTURES := "res://assets/textures/qingshan/"
const SIGNS := "res://assets/textures/old_qingshan/"

var geo: RefCounted
var rng := RandomNumberGenerator.new()
var palette := {}
var root: Node3D

func _init() -> void:
	rng.seed = 197311
	_surface("Wood", "b9a18b", "timber")
	_surface("DarkWood", "776b61", "timber")
	_surface("Stone", "bdb7a3", "stoneBlock")
	_surface("Brick", "d6b69e", "brick")
	_surface("Concrete", "c6c1b2", "concrete")
	_surface("Soil", "b7a686", "earth")
	_surface("Roof", "9c9a91", "roof")
	_surface("Metal", "93897b", "concrete")
	_surface("Thatch", "cfbc86", "thatch")
	_surface("Canvas", "c0b6a2")
	palette.Canvas.albedo_texture = preload("res://assets/textures/qingshan/field-twill.png")
	_surface("Bamboo", "9c9170")
	_surface("Glass", "484b43")
	_surface("Pigment", "ffffff")
	_masonry("Lime", "bfb199", "897962", .38, .03)
	_masonry("Earth", "b99a70", "997d57", .56, .18)
	_masonry("Pebble", "a39f91", "8d877b", .47, .0)
	for site in ["library", "school", "nature", "hall"]:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(SIGNS + site + ".png")
		mat.roughness = .98
		palette[site] = mat
	geo = MeshDraft.new(palette)

func _surface(key: String, color: String, texture := "") -> void:
	var mat := StandardMaterial3D.new()
	mat.resource_name = key
	mat.albedo_color = Color(color)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .90
	mat.metallic_specular = .22
	if texture != "":
		mat.albedo_texture = load(TEXTURES + texture + ".webp")
		var normal := TEXTURES + "normal-" + texture + ".webp"
		if ResourceLoader.exists(normal):
			mat.normal_enabled = true
			mat.normal_scale = .32
			mat.normal_texture = load(normal)
	palette[key] = mat

func _masonry(key: String, lime: String, earth: String, wear: float, courses: float) -> void:
	var mat := ShaderMaterial.new()
	mat.resource_name = key
	mat.shader = preload("res://src/world/qingshan/old_masonry.gdshader")
	mat.set_shader_parameter("grain", load(TEXTURES + "plaster.webp"))
	mat.set_shader_parameter("lime", Color(lime))
	mat.set_shader_parameter("earth", Color(earth))
	mat.set_shader_parameter("damp", Color("79785c"))
	mat.set_shader_parameter("wear", wear)
	mat.set_shader_parameter("courses", courses)
	palette[key] = mat

func start(id: String) -> void:
	root = Node3D.new()
	root.name = id.to_pascal_case()
	rng.seed = 197311 + id.hash()

func part(name: String) -> void:
	# The drafter assigns the enclosing scene's owner for nested construction.
	geo.build(root, name, false)
	root.get_child(-1).owner = root

func box(mat: String, x: float, y: float, z: float, w: float, h: float, d: float, tint := Color.WHITE) -> void:
	geo.box(mat, Vector3(x,y,z), Vector3(w,h,d), tint)

func beam(mat: String, a: Vector3, b: Vector3, radius: float, end_radius := -1.0, tint := Color.WHITE) -> void:
	geo.rod(mat, a, b, radius, end_radius if end_radius >= 0 else radius, tint, 8)

func tint(lo: float, hi: float) -> Color:
	var v := rng.randf_range(lo,hi)
	return Color(v,v,v)

func plate(id: String, x: float, y: float, z: float, w: float, h: float) -> void:
	var a := Vector3(x-w*.5,y-h*.5,z)
	geo.quad(id, a, a+Vector3.RIGHT*w, a+Vector3(w,h,0), a+Vector3.UP*h, Color.WHITE, 1.0, Rect2(0,0,1,1))

func window(x: float, y: float, z: float, w: float, h: float, boarded := false) -> void:
	box("Glass", x,y,z, w,h,.07)
	for sx in [-1,1]:
		box("Wood", x+sx*w*.5,y,z+.08, .105,h+.12,.14)
	for sy in [-1,1]:
		box("Wood", x,y+sy*h*.5,z+.08, w+.12,.12,.16)
	var panes := maxi(2,roundi(w/.49))
	for i in range(1,panes):
		box("DarkWood", x-w*.5+w*i/panes,y,z+.08, .055,h,.09)
	box("Wood", x,y+.11,z+.10, w,.055,.10)
	if boarded:
		beam("Wood",Vector3(x-w*.52,y-h*.24,z+.20),Vector3(x+w*.51,y+h*.20,z+.20),.085)

func door(x: float, z: float, w: float, h: float) -> void:
	box("DarkWood",x,h*.5+.12,z,w+.20,h+.22,.19)
	var count := ceili(w/.23)
	for i in count:
		box("Wood",x-w*.5+w*(i+.5)/count,h*.5+.14,z+.12,w/count-.019,h,.08,tint(.59,.85))
	box("DarkWood",x,h*.48,z+.18,.065,h*.92,.07)
	box("Metal",x,h*.46,z+.23,.42,.068,.07)

func roof_point(x: float, z: float, span: float, eave: float, rise: float) -> Vector3:
	var t := absf(z) / span
	return Vector3(x, eave+rise*(1.0-t)-.17*sin(PI*t), z)

## X follows the ridge. A stepped, non-rectangular loss exposes actual rafters.
func roof(center: Vector3, length: float, span: float, eave: float, rise: float, broken := false, crosswise := false) -> void:
	var transform := Transform3D(Basis(Vector3.UP, PI*.5 if crosswise else 0.0), center)
	var cols := ceili(length/.39)
	var rows := ceili(span/.55)
	var pitch := length/cols
	# The entrance screen stands proud of the Dongwu roof; stop the tiles behind it.
	if crosswise:
		transform.origin.z -= .71
	for side in [-1,1]:
		for i in cols:
			var x := -length*.5 + i*pitch
			for j in rows:
				var u := (i+.5)/cols
				var v := (j+.5)/rows
				var edge := .105*sin(float(j)*1.8)+.035*sin(float(i))
				if broken and side == 1 and u > .14+edge and u < .55+edge*.6 and v > .19+edge:
					continue
				if broken and side == -1 and u > .57 and u < .69 and v > .48+edge and v < .73:
					continue
				var z0: float = side * span * j / rows
				var z1: float = side * span * (j+1) / rows
				var shade := tint(.73,1.0)
				# Each run has a rounded crown and a shadow at the overlapping lip.
				for k in 3:
					var a := roof_point(x+pitch*k/3.0,z0,span,eave,rise)
					var b := roof_point(x+pitch*(k+1)/3.0,z0,span,eave,rise)
					var c := roof_point(b.x,z1,span,eave,rise)
					var d := roof_point(a.x,z1,span,eave,rise)
					var lift_a := .068*sin(PI*k/3.0)
					var lift_b := .068*sin(PI*(k+1)/3.0)
					a.y += lift_a
					b.y += lift_b
					c.y += lift_b+.023
					d.y += lift_a+.023
					if side > 0:
						geo.quad("Roof",transform*d,transform*c,transform*b,transform*a,shade)
					else:
						geo.quad("Roof",transform*a,transform*b,transform*c,transform*d,shade)
	var truss_span := length - (1.7 if crosswise else .7)
	var rafter_count := ceili(truss_span/1.15)
	for i in range(rafter_count+1):
		var x := truss_span*(float(i)/rafter_count-.5)
		for side in [-1,1]:
			beam("Wood",transform*roof_point(x,0,span,eave-.35,rise),transform*roof_point(x,side*span,span,eave-.32,rise),.080,.066)
	for j in range(-2,3):
		var z := span*j/2.3
		beam("DarkWood",transform*roof_point(-truss_span*.5,z,span,eave-.39,rise),transform*roof_point(truss_span*.5,z,span,eave-.39,rise),.13)
	beam("Roof",transform*Vector3(-length*.5,eave+rise+.06,0),transform*Vector3(length*.5,eave+rise+.06,0),.135)

func gable(x: float, z: float, depth: float, y: float, rise: float, mat: String) -> void:
	# Inset horizontal lifts keep the infill just behind the sloping verge.
	for i in 12:
		var h := rise/12.0
		box(mat,x,y+h*(i+.5),z,.26,h+.002,depth*(1-(i+.5)/12.))

func building(center: Vector3, w: float, d: float, h: float, rise: float, material: String, windows: int) -> void:
	var x := center.x
	var z := center.z
	box("Stone",x,.03,z,w+.18,.58,d+.16)
	box(material,x,h*.5+.1,z,w,h,d)
	for side in [-1,1]:
		gable(x+side*(w*.5-.16),z,d,h+.10,rise,material)
	roof(center,w+1.0,d*.5+.60,h+.1,rise)
	for i in windows:
		var wx := x - w*.5 + w*(i+.5)/windows
		window(wx,h*.56,z+d*.5+.05,w/windows*.55,minf(1.35,h*.40),i%4 == 1)
