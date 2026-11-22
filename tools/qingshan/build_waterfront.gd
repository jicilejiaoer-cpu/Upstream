extends SceneTree
## Bake the Longwu waterfront, its local edits to the survey mesh and walking surfaces.
const Draft = preload("waterfront_mesh.gd")
const DEM = preload("res://assets/models/qingshan/heightmap.res")
const TEX := "res://assets/textures/qingshan/"
const OUTPUT := "res://assets/models/qingshan/longwu_waterfront.scn"
const LEVEL := 128.82
const ORIGIN := Vector2(1324, -390)
const EAST := Vector2(-0.860154, -0.510035)
const FRONT := Vector2(0.510035, -0.860154)
const REGION := Rect2(1160, -714, 510, 475)
const SURVEY_START := Vector2(-2160, -1760)

var source_heights: PackedFloat32Array = DEM.map_data
var graded_heights := PackedFloat32Array()
var original_lake := PackedVector2Array()
var water_outline := PackedVector2Array()
var pads: Array = []
var walls: Array = []
var rng := RandomNumberGenerator.new()
var palette := {}
var model := Node3D.new()
var bank := Node3D.new()
var geo: RefCounted

func _initialize() -> void:
	rng.seed = 20261122
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/qingshan_walk.json"))
	for p: Array in data.lakes.back():
		original_lake.append(Vector2(p[0], p[1]))
	for i in 144:
		water_outline.append(_world(_edge(TAU*i/144.0, 0.0)))
	model.name = "LongwuWaterfront"
	bank.name = "WestBank"
	bank.position = Vector3(ORIGIN.x,LEVEL,ORIGIN.y)
	bank.rotation.y = atan2(FRONT.x,FRONT.y)
	model.add_child(bank)
	bank.owner = model
	_make_palette()
	geo = Draft.new(palette)
	var rows := _grade_grid()
	_bake_water_depth()
	_basin_surface()
	_shore()
	_court()
	_hall()
	_planting()
	_site_furniture()
	_patch_survey()
	var scene := PackedScene.new()
	var result := scene.pack(model)
	if result == OK:
		result = ResourceSaver.save(scene,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		push_error(error_string(result))
		model.free()
		quit(1)
		return
	var nav := FileAccess.open("res://data/longwu_waterfront.json", FileAccess.WRITE)
	if not nav:
		push_error(error_string(FileAccess.get_open_error()))
		model.free()
		quit(1)
		return
	nav.store_string(JSON.stringify({"water":_pairs(water_outline),"gradedBank":_near_bank(),"walls":walls,"pads":pads,"heightRows":rows,
		"oldWalls":_replaced(data.walls,false),"oldPads":_replaced(data.pads,true)})+"\n")
	model.free()
	print("Baked Longwu waterfront, terrain, vegetation and navigation.")
	quit()

func _world(p: Vector2) -> Vector2:
	return ORIGIN + EAST*p.x + FRONT*p.y

func _local(p: Vector2) -> Vector2:
	return Vector2((p-ORIGIN).dot(EAST),(p-ORIGIN).dot(FRONT))

func _pairs(poly: PackedVector2Array) -> Array:
	var result := []
	for p in poly:
		result.append([snappedf(p.x,.01),snappedf(p.y,.01)])
	return result

func _rect(u: float,v: float,w: float,d: float) -> Array:
	return _pairs(PackedVector2Array([_world(Vector2(u-w*.5,v-d*.5)),_world(Vector2(u+w*.5,v-d*.5)),_world(Vector2(u+w*.5,v+d*.5)),_world(Vector2(u-w*.5,v+d*.5))]))

func _standard(key: String, color: String, rough: float, metal := 0.0, texture := "") -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = Color(color)
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not texture.is_empty():
		m.albedo_texture = load(TEX + texture + ".webp")
	if texture in ["plaster","stoneBlock","timber"]:
		m.normal_enabled = true
		m.normal_scale = .32 if texture == "plaster" else .48
		m.normal_texture = load(TEX+"normal-"+texture+".webp")
	palette[key] = m

func _make_palette() -> void:
	_standard("Limestone","c6c1ae",.78,.0,"plaster")
	_standard("Coping","b8b7aa",.67,.0,"concrete")
	_standard("Granite","a5a69d",.82,.0,"stoneBlock")
	_standard("WetStone","646c62",.52,.0,"stoneBlock")
	_standard("Soil","83816a",.92,.0,"earth")
	for key: String in ["Lawn","Meadow"]:
		var turf := ShaderMaterial.new()
		turf.shader = preload("res://src/world/qingshan/waterfront_turf.gdshader")
		turf.set_shader_parameter("soil",load(TEX+"earth.webp"))
		turf.set_shader_parameter("meadow",key=="Meadow")
		palette[key] = turf
	_standard("Timber","ac8056",.64,.0,"timber")
	_standard("Bronze","b38861",.40,.42)
	_standard("DarkMetal","35434a",.38,.48)
	var roof := ShaderMaterial.new()
	roof.shader = preload("res://src/world/qingshan/waterfront_roof.gdshader")
	roof.set_shader_parameter("grain",load(TEX+"concrete.webp"))
	palette.Roof = roof
	_standard("Seam","637078",.45,.47)
	_standard("Steel","b5c3c5",.24,.78)
	_standard("Room","343a38",.88)
	_standard("Bark","8c8068",.90,.0,"bark")
	_standard("People","ffffff",.86)
	_standard("Petals","ffffff",.82)
	_standard("Foliage","e2e9db",.93,.0,"boughs")
	_standard("Crowns","e7efe1",.92,.0,"foliage")
	var crowns: StandardMaterial3D = palette.Crowns
	crowns.cull_mode = BaseMaterial3D.CULL_DISABLED
	crowns.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	crowns.alpha_scissor_threshold = .40
	var foliage: StandardMaterial3D = palette.Foliage
	foliage.cull_mode = BaseMaterial3D.CULL_DISABLED
	foliage.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	foliage.alpha_scissor_threshold = .37
	var glass := ShaderMaterial.new()
	glass.shader=preload("res://src/world/qingshan/waterfront_glass.gdshader")
	glass.set_shader_parameter("sky_photo",load(TEX+"sky.webp"))
	glass.set_shader_parameter("shore_photo",load(TEX+"lake-shore.webp"))
	palette.Glass=glass
	var paving := ShaderMaterial.new()
	paving.shader=preload("res://src/world/qingshan/waterfront_paving.gdshader")
	paving.set_shader_parameter("grain",load(TEX+"concrete.webp"))
	palette.Paving=paving

func _radius(a: float) -> float:
	# The near bank folds into a wooded headland between two sheltered inlets.
	var headland := 29.0 * exp(-pow(wrapf(a-2.24,-PI,PI)/.34, 2.0))
	return 100.0*(1.0+.065*sin(3.0*a)+.033*sin(2.0*a))-headland

func _edge(a: float, offset: float) -> Vector2:
	return Vector2(0,127) + Vector2(sin(a),-cos(a))*(_radius(a)+offset)

func _rim_distance(p: Vector2) -> float:
	var d := p-Vector2(0,127)
	return d.length()-_radius(atan2(d.x,-d.y))

func _court_distance(p: Vector2) -> float:
	return maxf(absf(p.x)-53.0,absf(p.y+5.0)-29.0)

func _joins_old_lake(a: float) -> bool:
	return absf(wrapf(a,-PI,PI)) > 1.18 and not (a > 1.63 and a < 2.61) and Geometry2D.is_point_in_polygon(_world(_edge(a,14)),original_lake)

func _near_bank() -> Array:
	var polygon := PackedVector2Array()
	for i in 41:
		polygon.append(_world(_edge(lerpf(1.58,2.68,i/40.),.25)))
	for i in 41:
		polygon.append(_world(_edge(lerpf(2.68,1.58,i/40.),36.)))
	return _pairs(polygon)

func _grade(p: Vector2, base: float) -> float:
	var d := _rim_distance(p)
	var a := atan2(p.x,127.-p.y)
	var y := base
	if d < 21.0:
		if _joins_old_lake(a):
			y=lerpf(minf(base,LEVEL-4.),base,smoothstep(-5.,10.,d))
		else:
			var bed := LEVEL + lerpf(-4.8,1.05,smoothstep(-7.,1.,d))
			y=lerpf(bed,base,smoothstep(4.,21.,d))
	if a > 1.50 and a < 2.74 and d >= 0.0:
		var tongue := smoothstep(1.50,1.87,a)*(1.-smoothstep(2.50,2.74,a))
		var crest := LEVEL+1.22+minf(d,16.)*.14
		y = lerpf(y, crest, tongue*smoothstep(0.,4.,d)*(1.-smoothstep(16.,36.,d)))
	var courtyard := _court_distance(p)
	if courtyard < 23.0:
		y=lerpf(LEVEL+2.4,y,smoothstep(0.,23.,courtyard))
	return y

func _grade_grid() -> Array:
	graded_heights = source_heights.duplicate()
	var rows := []
	for z in DEM.map_depth:
		var start := -1
		var values := []
		for x in DEM.map_width:
			var p := SURVEY_START + Vector2(x,z)*8.
			if not REGION.has_point(p):
				continue
			var idx: int = z*DEM.map_width+x
			var y := snappedf(_grade(_local(p), source_heights[idx]), .01)
			graded_heights[idx] = y
			if start < 0:
				start=idx
			values.append(roundi(y*100.))
		if start >= 0:
			rows.append([start,values])
	return rows

func _height_at(world: Vector2, grid: PackedFloat32Array) -> float:
	var at := (world-SURVEY_START)/8.
	var x := clampi(floori(at.x),0,DEM.map_width-2)
	var z := clampi(floori(at.y),0,DEM.map_depth-2)
	var i: int = z*DEM.map_width+x
	return lerpf(lerpf(grid[i],grid[i+1],at.x-x),lerpf(grid[i+DEM.map_width],grid[i+DEM.map_width+1],at.x-x),at.y-z)

func _ground(p: Vector2) -> float:
	return _height_at(_world(p),graded_heights)-LEVEL

func _v(p: Vector2,y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func _bake_water_depth() -> void:
	# Sample the same graded survey bed used by the terrain and walking system.
	var image := Image.create_empty(256,240,false,Image.FORMAT_L8)
	var size := Vector2(image.get_size())
	for z in image.get_height():
		for x in image.get_width():
			var world := REGION.position+(Vector2(x,z)+Vector2(.5,.5))/size*REGION.size
			var ground := _height_at(world,graded_heights)
			var local := _local(world)
			for island: Vector4 in [Vector4(-36,151,11.3,7.3),Vector4(61,116,6.1,3.8)]:
				var delta := (local-Vector2(island.x,island.y))/Vector2(island.z,island.w)
				var toe := maxf(0.,delta.length()-1.)
				ground = maxf(ground,LEVEL - toe*3.9)
			image.set_pixel(x,z,Color.from_hsv(0.,0.,clampf((LEVEL-ground)/6.,0.,1.)))
	model.set_meta("depth_field",image)
	model.set_meta("depth_rect",Vector4(REGION.position.x,REGION.position.y,REGION.size.x,REGION.size.y))

func _basin_surface() -> void:
	var merged := Geometry2D.merge_polygons(original_lake,water_outline)
	assert(merged.size()==1,"New water bay must meet the surveyed reservoir")
	var poly: PackedVector2Array = merged[0]
	var triangles := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(preload("res://scenes/world/longwu_water.tres"))
	for idx in triangles:
		st.set_normal(Vector3.UP)
		st.set_uv(poly[idx]*.05)
		st.add_vertex(_v(poly[idx],LEVEL))
	st.index()
	model.set_meta("water_mesh",st.commit())

func _clear_growth(p: Vector2) -> bool:
	return _rim_distance(p) < 12.0 or _court_distance(p) < 12.0

func _replaced(records: Array, is_pad: bool) -> Array:
	var indices := []
	for i in records.size():
		var shape: Array = records[i][0] if is_pad else records[i]
		var point: Array = shape[0] if shape[0] is Array else shape
		if _clear_growth(_local(Vector2(point[0],point[1]))):
			indices.append(i)
	return indices

func _patch_survey() -> void:
	var ground := load("res://assets/models/qingshan/landscape.scn").instantiate() as Node3D
	var tile_meshes := {}
	for tile: MeshInstance3D in ground.get_node("Terrain").get_children():
		var b := tile.mesh.get_aabb()
		if not Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z)).intersects(REGION):
			continue
		var arr := tile.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var changed := false
		for i in points.size():
			var q := Vector2(points[i].x,points[i].z)
			if not REGION.has_point(q):
				continue
			var delta := _height_at(q,graded_heights)-_height_at(q,source_heights)
			if absf(delta)<.025:
				continue
			points[i].y += delta
			normals[i]=Vector3(_height_at(q-Vector2(3,0),graded_heights)-_height_at(q+Vector2(3,0),graded_heights),6.,_height_at(q-Vector2(0,3),graded_heights)-_height_at(q+Vector2(0,3),graded_heights)).normalized()
			changed=true
		if changed:
			arr[Mesh.ARRAY_VERTEX]=points
			arr[Mesh.ARRAY_NORMAL]=normals
			var replacement := ArrayMesh.new()
			replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			tile_meshes[String(tile.name)]=replacement
	model.set_meta("terrain_tiles",tile_meshes)
	var buffers := {}
	for group in ["Groves","Understory","Furnishings"]:
		for batch: MultiMeshInstance3D in ground.get_node(group).get_children():
			var mm := batch.multimesh
			var b := mm.custom_aabb
			if not Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z)).intersects(REGION):
				continue
			var rows := mm.buffer
			var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
			var keep := PackedFloat32Array()
			for i in range(0,rows.size(),stride):
				var q := Vector2(rows[i+3],rows[i+11])
				if not _clear_growth(_local(q)):
					keep.append_array(rows.slice(i,i+stride))
			if keep.size()!=rows.size():
				buffers[group+"/"+String(batch.name)] = keep
	model.set_meta("vegetation_batches",buffers)
	ground.free()

func _shore_strip(a0: float,a1: float,segments: int,off0: float,h0: float,off1: float,h1: float,key: String,skip_inlets := false) -> void:
	for i in segments:
		var a := lerpf(a0,a1,float(i)/segments)
		var b := lerpf(a0,a1,float(i+1)/segments)
		if skip_inlets and _joins_old_lake((a+b)*.5):
			continue
		var first := PackedVector3Array([_v(_edge(a,off0),h0),_v(_edge(b,off0),h0)])
		var second := PackedVector3Array([_v(_edge(a,off1),h1),_v(_edge(b,off1),h1)])
		geo.ribbon(key,first,second)
		if key in ["Paving","Coping","Lawn","Meadow"] and absf(off1-off0) > .25:
			var path := PackedVector2Array([_world(_edge(a,off0)),_world(_edge(b,off0)),_world(_edge(b,off1)),_world(_edge(a,off1))])
			pads.append([_pairs(path),LEVEL+maxf(h0,h1),.12])

func _shore() -> void:
	# A damp toe, riprap, grass crest and walk give the bank a section down to the water.
	_shore_strip(-PI,PI,180,-4.0,-.75,.9,.54,"WetStone",true)
	_shore_strip(-PI,PI,180,.85,.53,3.8,1.24,"Granite",true)
	_shore_strip(-PI,PI,180,3.8,1.24,6.8,1.29,"Meadow",true)
	_shore_strip(-1.30,1.10,90,6.8,1.29,9.9,1.32,"Paving")
	_shore_strip(-1.30,1.0,90,6.68,1.32,6.84,1.34,"Coping")
	_shore_strip(-1.30,1.0,90,9.88,1.34,10.06,1.34,"Coping")
	geo.build(bank,"RiprapAndCrest",false)
	# Curved grass terraces follow the western bend; each seat has a front, tread and stone lip.
	for i in 5:
		var off := -1.55 + 1.67*i
		var h := .48+.23*i
		_shore_strip(-1.24,-.43,36,off,h-.27,off+.04,h,"Granite")
		_shore_strip(-1.24,-.43,36,off+.04,h,off+.38,h+.015,"Coping")
		_shore_strip(-1.24,-.43,36,off+.38,h+.015,off+1.68,h+.03,"Lawn")
	geo.build(bank,"CrescentGrandSteps")
	# Timber fishing overlook on the right arm, with piles and an open-sided rail.
	var c := _edge(.90,-3.)
	geo.box("DarkMetal",_v(c,1.16),Vector3(13,.34,4.4))
	for i in 49:
		geo.box("Timber",_v(c+Vector2(-6.3+i*.263,0),1.38),Vector3(.25,.15,4.4))
	for x in [-6.,-2.,2.,6.]:
		for z in [-1.9,1.9]:
			geo.rod("DarkMetal",_v(c+Vector2(x,z),-.8),_v(c+Vector2(x,z),2.45),.10,.075)
	for z in [-1.9,1.9]:
		geo.rod("Timber",_v(c+Vector2(-6,z),2.46),_v(c+Vector2(6,z),2.46),.085,.085)
	geo.box("Timber",_v(c+Vector2(9.,0),1.39),Vector3(6,.16,2.1))
	pads.append([_rect(c.x,c.y,13,4.4),LEVEL+1.455,.25])
	pads.append([_rect(c.x+9.,c.y,6.,2.1),LEVEL+1.47,.4])
	# An L-shaped low boardwalk follows the toe of the near wooded headland.
	var p := _edge(2.21,-1.8)
	geo.box("DarkMetal",_v(p,1.02),Vector3(14.7,.24,3.1))
	for i in 55:
		geo.box("Timber",_v(p+Vector2(-7.19+i*.267,0),1.19),Vector3(.253,.14,3.1))
	geo.box("DarkMetal",_v(p+Vector2(5.92,4.0),1.02),Vector3(2.86,.24,5.1))
	for i in 20:
		geo.box("Timber",_v(p+Vector2(5.92,1.58+i*.259),1.19),Vector3(2.86,.14,.247))
	for off in [-6.5,-2.,2.,6.5]:
		for z in [-1.13,1.13]:
			geo.rod("Timber",_v(p+Vector2(off,z),-.85),_v(p+Vector2(off,z),1.04),.15,.13)
	pads.append([_rect(p.x,p.y,14.7,3.1),LEVEL+1.26,.22])
	pads.append([_rect(p.x+5.92,p.y+4.0,2.86,5.1),LEVEL+1.26,.24])
	geo.build(bank,"TimberOverlook")
	_island(Vector2(-36,151),Vector2(11.3,7.3),.65)
	_island(Vector2(61,116),Vector2(6.1,3.8),.21)
	geo.build(bank,"WetlandIslands")

func _island(c: Vector2,extent: Vector2,phase: float) -> void:
	var contour := PackedVector2Array()
	for i in 44:
		var a := TAU*i/44.
		var r := 1.+.075*sin(3.*a+phase)+.052*cos(5.*a-phase)
		contour.append(c+Vector2(cos(a),sin(a))*extent*r)
	for band in 4:
		var scales := [1.10,1.,.88,.66,.01]
		var heights := [-.48,.16,.68,1.18,1.47]
		var keys := ["WetStone","Soil","Meadow","Lawn"]
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for i in range(contour.size()+1):
			var r := contour[i%contour.size()]-c
			inner.append(_v(c+r*float(scales[band]),float(heights[band])))
			outer.append(_v(c+r*float(scales[band+1]),float(heights[band+1])))
		geo.ribbon(keys[band],inner,outer)
	# Graduated rings follow the island grade down into the reeds.
	for level in [[1.,.16],[.94,.43],[.88,.70],[.77,.96],[.66,1.18],[.34,1.34]]:
		var nav := PackedVector2Array()
		for p in contour:
			nav.append(_world(c+(p-c)*float(level[0])))
		pads.append([_pairs(nav),LEVEL+float(level[1]),.50])


func _ellipse(c: Vector2,extent: Vector2,y: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 49:
		var a := TAU*i/48.
		points.append(_v(c+extent*Vector2(cos(a),sin(a)),y))
	return points

func _court() -> void:
	geo.box("Granite",Vector3(0,1.90,3.2),Vector3(107,.95,50))
	geo.box("Paving",Vector3(0,2.405,3.2),Vector3(107,.13,50))
	pads.append([_rect(0,3.2,107,50.),LEVEL+2.47,.2])
	# Broad axial steps descending to a waterside landing, including the survey's walking stop.
	for i in 7:
		var y := 2.45-.17*i
		var z := 28.1+.98*i
		geo.box("Granite",Vector3(0,y-.24,z),Vector3(55,.47,1.02))
		geo.box("Coping",Vector3(0,y,z+.17),Vector3(55,.10,.72))
		pads.append([_rect(0,z,55,.99),LEVEL+y+.05,.01])
	geo.box("Granite",Vector3(0,.32,36.0),Vector3(54,2.02,3.8))
	geo.box("Paving",Vector3(0,1.35,36.0),Vector3(54,.10,3.8))
	pads.append([_rect(0,36.,54,3.8),LEVEL+1.4,.16])
	for side: float in [-1.,1.]:
		geo.box("Lawn",Vector3(side*38.6,2.54,18.3),Vector3(24,.16,9.5))
		geo.box("Coping",Vector3(side*38.6,2.56,23.2),Vector3(25,.24,.34))
		# Soft earth grades from the rectilinear plaza wings down to the curved foreshore.
		var top := PackedVector3Array()
		var toe := PackedVector3Array()
		for i in 29:
			var t := i/28.
			var x := side*(27.4+25.6*t)
			var z := 27.+1.5*sin(PI*t)
			top.append(Vector3(x,2.46,z))
			toe.append(Vector3(x,.06,lerpf(37.,23.4,t)+3.1*sin(PI*t)))
		geo.ribbon("Lawn",top,toe)
		for i in 24:
			var t := rng.randf()
			var pos := Vector2(side*(29.+21.*t),lerpf(30.9,25.6,t))
			_grass(pos,1.48,.83)
	geo.build(bank,"GraniteArrivalCourt")
	# A pair of folded stainless-steel ribbons rise from a planted rain garden.
	var c := Vector2(0,16)
	var planted_border := PackedVector2Array()
	for point in _ellipse(c,Vector2(8.4,4.1),0.):
		planted_border.append(_world(Vector2(point.x,point.z)))
	walls.append(_pairs(planted_border.slice(0,-1)))
	geo.ribbon("Coping",_ellipse(c,Vector2(8.5,4.2),2.56),_ellipse(c,Vector2(8.45,4.15),2.89))
	geo.ribbon("Petals",_ellipse(c,Vector2(8.45,4.15),2.89),_ellipse(c,Vector2(.03,.03),3.),Color("965950"))
	for side: float in [-1.,1.]:
		var l := PackedVector3Array()
		var r := PackedVector3Array()
		var back := PackedVector3Array()
		for i in 29:
			var t := i/28.
			var w := .12+1.0*sin(PI*t)
			var p := Vector3(side*(4.4*(1.-t)-1.4*sin(TAU*t)),3.+t*4.6+.67*sin(PI*t),16.+.85*sin(TAU*t)+side*.45)
			l.append(p+Vector3(-w*.49,0,-w*.32))
			r.append(p+Vector3(w*.49,.24*w,w*.32))
			back.append(p+Vector3(0,-w*.28,w*.63))
		for i in range(1,l.size()):
			geo.quad("Steel",l[i-1],r[i-1],r[i],l[i])
			geo.quad("Seam",r[i-1],back[i-1],back[i],r[i])
			geo.quad("Steel",back[i-1],l[i-1],l[i],back[i])
	geo.build(bank,"WaterRibbons")

func _windows(x0: float,x1: float,y0: float,y1: float,z: float,bays: int) -> void:
	var pitch := (x1-x0)/bays
	geo.box("Room",Vector3((x0+x1)*.5,(y0+y1)*.5,z-.48),Vector3(x1-x0,y1-y0,.3))
	for i in bays:
		var x := x0+pitch*i
		var tint := Color.from_hsv(.56,.05,rng.randf_range(.24,.82))
		geo.quad("Glass",Vector3(x,y0,z),Vector3(x+pitch,y0,z),Vector3(x+pitch,y1,z),Vector3(x,y1,z),tint)
		geo.box("DarkMetal",Vector3(x,(y0+y1)*.5,z+.045),Vector3(.105,y1-y0,.14))
	geo.box("DarkMetal",Vector3(x1,(y0+y1)*.5,z+.045),Vector3(.12,y1-y0,.14))
	geo.box("Seam",Vector3((x0+x1)*.5,y0+.34*(y1-y0),z+.025),Vector3(x1-x0,.085,.11))

func _roof(cx: float,cz: float,half: float,depth: float,y: float,lift: float) -> void:
	var steps := ceili(half*1.8)
	for i in steps:
		var x0 := -1.+2.*i/steps
		var x1 := -1.+2.*(i+1)/steps
		var h0 := y+lift*x0*x0
		var h1 := y+lift*x1*x1
		var a := Vector3(cx+x0*half,h0,cz+depth*.5)
		var b := Vector3(cx+x1*half,h1,cz+depth*.5)
		var c := b+Vector3(0,.58,-depth)
		var d := a+Vector3(0,.58,-depth)
		geo.quad("Roof",a,b,c,d)
		geo.quad("Timber",d-Vector3.UP*.42,c-Vector3.UP*.42,b-Vector3.UP*.42,a-Vector3.UP*.42)
		geo.quad("Seam",a-Vector3.UP*.42,b-Vector3.UP*.42,b,a)
		geo.quad("DarkMetal",d,c,c-Vector3.UP*.42,d-Vector3.UP*.42)
		geo.rod("Seam",a+Vector3.UP*.04,d+Vector3.UP*.04,.035,.035,Color.WHITE,4)
		if i==0:
			geo.quad("DarkMetal",d-Vector3.UP*.42,a-Vector3.UP*.42,a,d)
		if i==steps-1:
			geo.quad("DarkMetal",b-Vector3.UP*.42,c-Vector3.UP*.42,c,b)

func _hall() -> void:
	# Two colonnaded wings flank the deep central portal. All dimensions are at pedestrian scale.
	for side: float in [-1.,1.]:
		var cx := side*29.6
		geo.box("Limestone",Vector3(cx,3.,-8.5),Vector3(38.,1.15,24.))
		geo.box("Room",Vector3(cx,8.6,-12.),Vector3(36.6,10.15,16.))
		_windows(cx-18.2,cx+18.2,3.57,7.37,-1.3,17)
		_windows(cx-18.3,cx+18.3,7.94,13.72,-.75,20)
		for i in 10:
			var x := cx-18.+i*4.
			geo.box("Limestone",Vector3(x,5.49,2.48),Vector3(.48,4.05,.58))
		geo.box("Coping",Vector3(cx,7.60,.05),Vector3(38.8,.57,6.15))
		# Two ranks of bronze brise-soleil with a shadow gap in front of the glazing.
		for i in 57:
			var x := cx-18.25+i*.65
			geo.box("Bronze",Vector3(x,10.84,.49),Vector3(.17,5.62,.70))
		geo.box("Bronze",Vector3(cx,8.08,.42),Vector3(37.35,.19,.82))
		geo.box("Limestone",Vector3(cx-side*18.56,10.7,-8.),Vector3(.55,6.4,18.0))
		geo.box("Limestone",Vector3(cx+side*18.56,8.55,-8.),Vector3(.55,10.4,18.0))
		_roof(cx,-8.5,21.35,26.,14.10,.95)
		walls.append(_rect(cx,-10.,37.1,20.1))
	geo.build(bank,"BronzeScreenGalleries")
	geo.box("Room",Vector3(0,9.45,-11.),Vector3(20,13.55,15.8))
	_windows(-7.1,7.1,3.53,14.30,-1.12,10)
	for x in [-8.82,8.82]:
		geo.box("Limestone",Vector3(x,9.66,1.06),Vector3(1.45,13.0,4.3))
		geo.box("DarkMetal",Vector3(x-signf(x)*1.01,9.14,1.64),Vector3(.62,11.6,2.9))
	geo.box("Limestone",Vector3(0,15.67,1.06),Vector3(19.1,1.50,4.3))
	geo.box("DarkMetal",Vector3(0,14.72,1.1),Vector3(15.6,.40,3.05))
	geo.box("Bronze",Vector3(0,6.13,.13),Vector3(14.3,.30,3.35))
	for side: float in [-1.,1.]:
		for i in 3:
			var x := side*(.08+1.30*i)
			geo.box("Seam",Vector3(x,4.52,-.94),Vector3(.069,2.18,.10))
			geo.box("Steel",Vector3(x+side*.18,4.44,-.80),Vector3(.043,.54,.07))
		geo.box("Bronze",Vector3(side*3.85,4.62,-.93),Vector3(.16,2.45,.13))
	geo.box("Seam",Vector3(0,5.70,-.95),Vector3(7.7,.09,.12))
	_roof(0,-8.4,11.65,24.1,16.47,.38)
	walls.append(_rect(0,-9.7,19.0,17.4))
	geo.build(bank,"StonePortal")
	# Recessed rear volume: alternating spandrels, light catchers and deep overhanging eaves.
	geo.box("Room",Vector3(0,13.8,-28.8),Vector3(44.,22.6,13.4))
	for floor_index in 4:
		var base := 10.65+floor_index*3.39
		_windows(-21.5,21.5,base+.4,base+3.30,-21.55,28)
		geo.box("DarkMetal",Vector3(0,base+.22,-27.7),Vector3(44.,.48,13.8))
		geo.box("Seam",Vector3(0,base+2.9,-21.30),Vector3(44.1,.10,.85))
	for x in [-22.,22.]:
		geo.box("Glass",Vector3(x,16.,-28.5),Vector3(.18,16.,13.45),Color("686868"))
		for i in 9:
			geo.box("Seam",Vector3(x,16.,-34.7+i*1.55),Vector3(.27,16.1,.10))
	_roof(0,-28.4,24.7,18.2,24.51,.88)
	geo.box("Glass",Vector3(0,25.91,-29.),Vector3(37.,1.35,10.0),Color("646464"))
	_roof(0,-29.3,21.,13.7,26.52,.65)
	walls.append(_rect(0,-28.7,44.2,13.6))
	geo.build(bank,"ClerestoryAndUpperEaves")
	var sites: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/qingshan_sites.json"))
	var letters := Label3D.new()
	letters.name="ReservoirInscription"
	letters.text=sites.sites.back().name
	var font := SystemFont.new()
	font.font_names=PackedStringArray(["Songti SC","Noto Serif CJK SC","SimSun"])
	letters.font=font
	letters.font_size=80
	letters.pixel_size=.010
	letters.outline_size=0
	letters.position=Vector3(0,15.69,3.225)
	letters.modulate=Color("504132")
	letters.layers=Draft.SHORE_LAYERS
	bank.add_child(letters)
	letters.owner=model

func _bough(center: Vector3, width: float, height: float, angle: float, tilt: float, tint: Color, cell: int) -> void:
	var right := Vector3(cos(angle),0,sin(angle))*width*.5
	var up := (Vector3.UP*cos(tilt)+Vector3(-sin(angle),0,cos(angle))*sin(tilt))*height*.5
	var uv := Rect2(Vector2((cell%2)*.5+.007,floori(cell/2.)*.5+.007),Vector2(.486,.486))
	geo.quad("Foliage",center-right-up,center+right-up,center+right+up,center-right+up,tint,1.,uv)

func _tree(p: Vector2, y: float,h: float,flowering := false) -> void:
	var root_pos := _v(p,y)
	var stem := root_pos+Vector3(rng.randf_range(-.24,.24),h*.48,rng.randf_range(-.2,.2))
	geo.rod("Bark",root_pos,stem,h*.035,h*.018,Color.WHITE,8)
	var phase := rng.randf_range(0.,TAU)
	for i in 15:
		var a := phase+i*2.40
		var layer := i/14.0
		var reach := h*lerpf(.36,.10,layer)*rng.randf_range(.84,1.17)
		var dir := Vector3(sin(a),0,cos(a))
		var tip := root_pos+dir*reach+Vector3.UP*h*lerpf(.49,.93,layer)
		var fork := stem+dir*reach*.36+Vector3.UP*h*(layer*.26-.095)
		geo.rod("Bark",stem-Vector3.UP*h*.12,fork,h*.015,h*.009,Color.WHITE,6)
		geo.rod("Bark",fork,tip,h*.009,h*.003,Color.WHITE,5)
		var hue := rng.randf_range(.22,.29)
		var tint := Color.from_hsv(hue,rng.randf_range(.12,.27),rng.randf_range(.60,.82))
		for j in 6:
			var b := a+j*2.4
			var offset := Vector3(sin(b),rng.randf_range(-.3,.65),cos(b))*h*.061
			_bough(tip+offset,h*.40,h*.34,b,rng.randf_range(-.8,.8),tint,0 if j%3 else 2)
		if flowering and i%2==0:
			_flowers(Vector2(tip.x,tip.z),Vector2(h*.09,h*.08),tip.y,11,true)

	# Photographic inner crowns soften the silhouette gaps between the modelled boughs.
	var species := 2 if fposmod(p.x+p.y,7.)>3.8 else 0
	var atlas := Rect2(Vector2((species%2)*.5+.005,floori(species/2.)*.5+.005),Vector2(.49,.49))
	for i in 3:
		var a := phase+i*PI/3.
		var across := Vector3(cos(a),0,sin(a))*h*.42
		var bottom := root_pos+Vector3.UP*h*.035
		var top := bottom+Vector3.UP*h*1.01
		geo.quad("Crowns",bottom-across,bottom+across,top+across,top-across,Color("b0c4aa"),1.,atlas)
	if flowering:
		for i in 12:
			var a := float(i)*2.4+phase
			var c := root_pos+Vector3(cos(a)*.23,.63+.22*sin(i*.7),sin(a)*.23)*h
			for j in 3:
				_bough(c,h*.28,h*.24,a+j*1.04,j*.30,Color("e7a7ba"),0)


func _flowers(c: Vector2,extent: Vector2,y: float,count: int,blossom := false) -> void:
	for i in count:
		var a := rng.randf_range(0.,TAU)
		var r := sqrt(rng.randf())
		var p := _v(c+Vector2(cos(a),sin(a))*extent*r,y+rng.randf_range(.0,.16))
		var s := rng.randf_range(.065,.14) if not blossom else rng.randf_range(.10,.21)
		var color := Color.from_hsv(rng.randf_range(.015,.085),.68,rng.randf_range(.64,.94)) if not blossom else Color.from_hsv(rng.randf_range(.91,.98),.23,rng.randf_range(.78,.98))
		geo.quad("Petals",p+Vector3(-s,0,s*.4),p+Vector3(s*.55,0,s*.7),p+Vector3(s,s*.7,-s*.4),p+Vector3(-s*.5,s*.5,-s),color)

func _grass(c: Vector2,base: float,spread: float) -> void:
	for i in 10:
		var a := rng.randf()*TAU
		var p := _v(c+Vector2(sin(a),cos(a))*rng.randf()*spread,base+.25)
		_bough(p,rng.randf_range(.6,1.3),rng.randf_range(.5,1.2),a,.12,Color("c3c691"),3)

func _planting() -> void:
	for s in [[-40,151,8.2],[-32,149,9.6],[-35,154,5.5],[-43,150,4.4],[-29,150,4.8],[-37,147,5.4],[60,117,5.2],[63,115,4.4]]:
		_tree(Vector2(s[0],s[1]),1.14,float(s[2]),s[0]==-40)
	for i in 88:
		var a := rng.randf()*TAU
		var c := Vector2(-36,151) if i<61 else Vector2(61,116)
		var ext := Vector2(11.3,7.3) if i<61 else Vector2(6.1,3.8)
		var edge := c+Vector2(cos(a),sin(a))*ext*rng.randf_range(.77,.99)
		_grass(edge,.39,.65)
		if i%3==0:
			var radius := rng.randf_range(.18,.69)
			geo.rod("WetStone",_v(edge,-.21),_v(edge+Vector2(.16,-.11),radius*.72),radius,radius*.60,Color("a0a89a"),7)
	geo.build(bank,"IslandCamphorsAndReeds")
	# Trees, reeds and bank-side lawns frame the wide view on the camera side.
	for i in 33:
		var a := rng.randf_range(1.77,2.59)
		var p := _edge(a,rng.randf_range(7.2,24.))
		_tree(p,_ground(p)-.12,rng.randf_range(4.8,10.7),i%11==4)
	for i in 56:
		var a := lerpf(-1.70,2.30,float(i)/55.)+rng.randf_range(-.015,.015)
		if _joins_old_lake(a):
			continue
		var p := _edge(a,rng.randf_range(12.,19.))
		if absf(p.x)<49. and p.y<42.:
			continue
		_tree(p,_ground(p)-.12,rng.randf_range(4.7,8.4),i%9==3)
		if i%3==0:
			var q := p+Vector2(3.1,rng.randf_range(-3.,3.))
			_tree(q,_ground(q)-.12,rng.randf_range(3.3,5.9))
	for side: float in [-1.,1.]:
		for i in 4:
			var p := Vector2(side*(36.+i%2*7.5),15.4+floori(i/2.)*5.2)
			_tree(p,2.62,4.0+rng.randf_range(0.,1.3),i==2)
		# Shrub skirts and slender understory trees keep the gallery ends planted at eye level.
		for i in 12:
			var p := Vector2(side*(29.+i*1.67),10.+.8*sin(i*1.3))
			_tree(p,2.51,rng.randf_range(1.25,2.20),i%5==0)
		for i in 6:
			var p := Vector2(side*(53.+rng.randf_range(1.,5.)),-29.+i*9.)
			_tree(p,_ground(p),rng.randf_range(5.1,7.0),i==3)
	for i in 55:
		var a := lerpf(-2.2,2.4,rng.randf())
		if _joins_old_lake(a):
			continue
		var c := _edge(a,rng.randf_range(.1,2.1))
		_grass(c,.65,rng.randf_range(.8,1.5))
	_flowers(Vector2(0,16),Vector2(8.0,3.8),2.95,520)
	geo.build(bank,"PromenadePlanting")

func _walker(p: Vector2,y: float,angle: float,tint: Color) -> void:
	var foot := _v(p,y)
	var forward := Vector3(sin(angle),0,cos(angle))
	var right := Vector3(forward.z,0,-forward.x)
	var pants := Color("454a4c")
	var skin := Color("c69878")
	for side: float in [-1.,1.]:
		var hip := foot+Vector3.UP*.91+right*side*.095
		var shoe := foot+right*side*.11+forward*side*.145+Vector3.UP*.07
		var knee := (hip+shoe)*.5+forward*.065
		geo.rod("People",shoe,knee,.065,.077,pants,6)
		geo.rod("People",knee,hip,.078,.105,pants,6)
		geo.rod("People",shoe-forward*.06,shoe+forward*.135,.065,.065,Color("333737"),6)
		var shoulder := foot+Vector3.UP*1.39+right*side*.18
		var elbow := shoulder-Vector3.UP*.25-forward*side*.105
		geo.rod("People",shoulder,elbow,.073,.06,tint,6)
		geo.rod("People",elbow,elbow-Vector3.UP*.19+forward*.058,.053,.041,skin,6)
	geo.rod("People",foot+Vector3.UP*.88,foot+Vector3.UP*1.40,.15,.20,tint,9)
	geo.rod("People",foot+Vector3.UP*1.43,foot+Vector3.UP*1.63,.09,.109,skin)
	geo.rod("People",foot+Vector3.UP*1.62,foot+Vector3.UP*1.72,.113,.065,Color("383531"))

func _site_furniture() -> void:
	for side: float in [-1.,1.]:
		for i in 7:
			var a: float = side*(.30+.14*i)
			var p := _edge(a,8.9)
			var h := 1.32
			geo.rod("DarkMetal",_v(p,h),_v(p,h+3.65),.072,.047)
			geo.box("DarkMetal",_v(p+Vector2(.22,0),h+3.69),Vector3(.62,.12,.24))
			geo.box("Coping",_v(p+Vector2(.23,0),h+3.62),Vector3(.44,.03,.16))
		for i in 4:
			var p := Vector2(side*(15.+i*8.4),23.8)
			for x in [-.84,.84]:
				geo.box("DarkMetal",_v(p+Vector2(x,0),2.70),Vector3(.12,.47,.48))
			for j in 4:
				geo.box("Timber",_v(p+Vector2(0,-.21+j*.14),2.96),Vector3(2.15,.10,.125))
		for i in 35:
			var a: float=side*(.49+i*.021)
			var p := _edge(a,rng.randf_range(-1.6,.3))
			var sz := rng.randf_range(.23,.70)
			geo.rod("WetStone",_v(p,-.19),_v(p+Vector2(.14,.07),sz*.63),sz,sz*.54,Color.from_hsv(.10,.09,rng.randf_range(.64,1.0)),6)
	var clothes := [Color("66776e"),Color("ac7357"),Color("c4b9a0"),Color("547382"),Color("845c65")]
	for i in 16:
		var x := rng.randf_range(-32.,32.)
		var z := rng.randf_range(7.5,26.)
		if absf(x)<9. and absf(z-16.)<5.:
			z=23.
		_walker(Vector2(x,z),2.49,rng.randf()*TAU,clothes[i%clothes.size()])
	geo.build(bank,"WatersideSeatsLightsAndVisitors")
