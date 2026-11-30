extends Node3D

const OLD_SCHOOL := preload("res://tasks/nature_school_bell/assets/school_before.glb")
const NEW_SCHOOL := preload("res://tasks/nature_school_bell/assets/school_after.glb")
const OLD_FIELD := preload("res://tasks/nature_school_bell/assets/field_before.glb")
const NEW_FIELD := preload("res://tasks/nature_school_bell/assets/field_after.glb")
const PLANTING := preload("res://tasks/nature_school_bell/assets/filter_planting.glb")
const PRINCIPAL := preload("res://tasks/nature_school_bell/assets/principal.glb")
const ARCHITECT := preload("res://tasks/nature_school_bell/assets/architect.glb")
const GUIDE := preload("res://tasks/nature_school_bell/assets/guide.glb")
const PUPIL := preload("res://tasks/nature_school_bell/assets/pupil.glb")
const CLASSMATE := preload("res://tasks/nature_school_bell/assets/classmate.glb")
const BOARD := preload("res://tasks/nature_school_bell/assets/water_record.webp")
const BOARD_PREP := preload("res://tasks/nature_school_bell/assets/water_record_prep.webp")
const CHALK := preload("res://tasks/nature_school_bell/assets/old_blackboard.webp")
const GRASS := preload("res://tasks/nature_school_bell/assets/courtyard_grass.webp")
const FLOW := preload("res://tasks/nature_school_bell/flow.gdshader")
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const FONT := preload("res://assets/fonts/village_print.otf")
const STANDS := {"model":Vector3(-4,0,2.5), "wetland":Vector3(10.45,0,1.9),
	"board":Vector3(1.55,0,0.89), "bell":Vector3(-0.8,0,-0.18)}
const POOL_X := [8.94,10.45,11.96]
const TAIL_COLOR := [Color("#98814f"),Color("#84936c"),Color("#73a49a")]

var opened := false
var settled_cells := 0
var flowing := false
var board_mask := 0
var _record := {}
var _mat := {}
var _school: Array[Node3D] = []
var _field: Array[Node3D] = []
var _finish_map := {}
var _schemes: Array[Node3D] = []
var _beds: Array[Node3D] = []
var _flags: Array[MeshInstance3D] = []
var _surfaces: Array[MeshInstance3D] = []
var _bottles: Array[Node3D] = []
var _rigs: Array[FieldNpcRig] = []
var _gate := Node3D.new()
var _bell := Node3D.new()
var _drawing := Node3D.new()
var _class := Node3D.new()
var _board_face_mat: StandardMaterial3D
var _today_label: Label3D
var _pull := 0.0
var _swing: Tween
var _rejection: Tween
var _water_tween: Tween
var _preview := ""
var _ready_to_show := false


func approach(id: String) -> Vector3:
	return STANDS[id]


func anchor(id: String) -> Vector3:
	match id:
		"wetland": return Vector3(10.45,0.72,-0.10)
		"bell": return Vector3(-0.80,1.35,-1.56)
		"board": return Vector3(1.55,1.20,-0.74)
	return Vector3(-4.0,1.0,0.80)


func focus_eye(id: String) -> Vector3:
	match id:
		"wetland": return comparison_eye()
		"bell": return Vector3(1.75,2.13,5.05)
		"board": return Vector3(1.24,1.62,2.05)
	return Vector3(-3.88,2.03,3.04)


func focus_look(id: String) -> Vector3:
	match id:
		"wetland": return comparison_look()
		"bell": return Vector3(-0.22,1.10,-2.11)
		"board": return Vector3(1.46,1.08,-0.84)
	return Vector3(-4.05,1.02,0.45)


func comparison_eye() -> Vector3:
	return Vector3(10.30,3.20,5.60)


func comparison_look() -> Vector3:
	return Vector3(11.31,0.25,-0.50)


func ground_height(_x: float, _z: float) -> float:
	return 0.0


func walkable(x: float, z: float) -> bool:
	if x < -8.0 or x > 13.2 or z < -2.78 or z > 6.0:
		return false
	if x > 7.19 and x < 13.80 and z < 0.73:
		return false
	if x > -5.27 and x < -2.79 and z > -0.40 and z < 1.46:
		return false
	if x > 0.58 and x < 2.64 and z < -0.20:
		return false
	if x > -2.03 and x < 0.02 and z < -1.64:
		return false
	return true


func unit_center(index: int) -> Vector3:
	return Vector3(POOL_X[index],0.38,-0.42)


func gate_center() -> Vector3:
	return Vector3(7.76,0.75,-0.40)


func bell_center() -> Vector3:
	return _bell.to_global(Vector3(0,-0.82,0))


func bottle_center(index: int) -> Vector3:
	return _bottles[index].global_position + Vector3.UP * 0.16


func _ready() -> void:
	add_child(DAY.instantiate())
	_materials()
	_school = [_landmark("SchoolBefore", OLD_SCHOOL,Vector3(-3,-0.12,-7.7),1.0),
		_landmark("SchoolAfter",NEW_SCHOOL,Vector3(-3,-0.13,-7.7),1.0)]
	_field = [_landmark("WetlandBefore",OLD_FIELD,Vector3(21.30,-0.12,-4.9),0.67),
		_landmark("WetlandAfter",NEW_FIELD,Vector3(21.30,-0.12,-4.9),0.67)]
	_yard()
	_models()
	_filter()
	_lecture()
	_copper_bell()
	_people()
	_ready_to_show = true
	set_progress(_record)
	preview_plan(_preview)


func _materials() -> void:
	_mat = {
		"soil":FieldPropKit.qingshan_pbr("earth",Color("#a18d69"),0.93,Vector3.ONE*0.8),
		"lawn":FieldPropKit.pbr(GRASS,null,Color("#c0c5a3"),0.96,Vector3.ONE*0.61,true),
		"wood":FieldPropKit.qingshan_pbr("timber",Color("#aa8b68"),0.92,Vector3.ONE*1.22),
		"roof":FieldPropKit.qingshan_pbr("roof",Color("#999c94"),0.91,Vector3.ONE*1.5),
		"stone":FieldPropKit.qingshan_pbr("stone",Color("#b0ab92"),0.93,Vector3.ONE*0.63),
		"pave":FieldPropKit.qingshan_pbr("paving",Color("#b0a493"),0.96,Vector3.ONE*0.6),
		"brick":FieldPropKit.qingshan_pbr("brick",Color("#ab8d74"),0.95,Vector3.ONE*0.62),
		"lime":FieldPropKit.qingshan_pbr("plaster",Color("#c9b98e"),0.95,Vector3.ONE*0.7),
		"clay":FieldPropKit.qingshan_pbr("earth",Color("#cfac79"),0.97,Vector3.ONE*0.66),
		"metal":_color("#48544f"),"copper":_color("#a78352",0.37,0.52),
		"paper":_color("#e1d6b4"),"lid":_color("#586c60"),"ink":_color("#394b44"),
		"rope":_color("#b9a083"),"verdigris":_color("#527569",0.56,0.25),
		"green":_color("#687d4f"),"red":_color("#ba6143"),"housing":_color("#cdc2a8")
	}
	_mat.roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_map = {"soil":"soil","earth":"clay","lawn":"lawn","tile":"roof","roof":"roof","wood":"wood",
		"darkwood":"wood","pave":"pave","stone":"stone","brick":"brick","lime":"lime","concrete":"lime"}


func _landmark(id: String, packed: PackedScene, pos: Vector3, factor: float) -> Node3D:
	var source := packed.instantiate() as Node3D
	source.name = id
	source.position = pos
	source.scale = Vector3.ONE * factor
	add_child(source)
	for raw in source.find_children("*","MeshInstance3D",true,false):
		var part := raw as MeshInstance3D
		for i in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i)
			if not material: continue
			var key: String = _finish_map.get(material.resource_name.trim_prefix("Landmark_").to_lower(),"")
			if not key.is_empty():
				part.set_surface_override_material(i,_mat[key])
	return source


func _yard() -> void:
	_box(self,Vector3(2,-0.14,0),Vector3(112,0.20,92),_mat.lawn)
	# A single stone path links the former classroom and the intake above the creek.
	for i in 29:
		var x := -8.2 + i * 0.76
		var z := 1.77 + 0.34*sin(x*0.35)
		var flag := _box(self,Vector3(x,-0.012,z),Vector3(0.70,0.050,1.02),_mat.pave)
		flag.rotation.y = 0.05*sin(i*0.58)
	for x in [-1.17,-0.31]:
		_box(self,Vector3(x,2.40,-3.36),Vector3(0.077,0.086,2.98),_mat.wood)
	var old := _school[0]
	# The original school wall is behind this portable blackboard, visible through the gallery.
	_sign(old,CHALK,Vector3(-1.46,1.52,3.55),Vector2(2.2,1.04))
	_box(old,Vector3(-1.46,0.97,3.57),Vector3(2.32,0.07,0.15),_mat.wood)
	for x in [-1.17,-0.31]:
		_box(self,Vector3(x,1.26,-1.94),Vector3(0.095,2.52,0.095),_mat.wood)
	_box(self,Vector3(-0.74,2.48,-1.94),Vector3(1.15,0.14,0.15),_mat.wood)


func _models() -> void:
	_table(self,Vector3(-4.0,0,0.62),Vector3(2.13,0.80,1.08))
	for i in 2:
		var display := Node3D.new()
		display.position = Vector3(-4.47+i*0.99,0.815,0.61)
		add_child(display)
		_schemes.append(display)
		_box(display,Vector3.ZERO,Vector3(0.96,0.04,0.67),_mat.rope)
		if i == 0:
			var miniature := NEW_SCHOOL.instantiate() as Node3D
			miniature.scale = Vector3.ONE * 0.026
			miniature.position.y = 0.028
			display.add_child(miniature)
		else:
			for wing in range(2):
				_box(display,Vector3(-0.22+wing*0.42,0.18,-0.035),Vector3(0.32,0.32,0.42),_mat.housing)
				for floor_id in 3:
					for column in 3:
						_box(display,Vector3(-0.32+wing*0.42+column*0.098,0.10+floor_id*0.093,0.18),
							Vector3(0.061,0.05,0.011),_mat.metal)
		_box(display,Vector3(0,0.025,0.345),Vector3(0.67,0.111,0.023),_mat.paper)
		_label(display,["无墙课堂","封闭宾馆"][i],Vector3(0,0.025,0.36),0.00175,Color("#46513b"))


func _filter() -> void:
	var plants := PLANTING.instantiate() as Node3D
	add_child(plants)
	for i in 3:
		var center := Vector3(POOL_X[i],0,-0.45)
		var group := plants.find_child(["Gravel","Roots","Clear"][i],true,false) as Node3D
		group.position = center + Vector3.UP * (0.075 if i == 0 else (0.075 if i == 2 else 0.0))
		_beds.append(group)
		_box(self,center+Vector3(0,0.025,0),Vector3(1.43,0.09,1.23),_mat.soil)
		for z in [-0.67,0.67]:
			_box(self,center+Vector3(0,0.135,z),Vector3(1.54,0.28,0.13),_mat.stone)
		_box(self,center+Vector3(0,0.069,0.83),Vector3(0.90,0.19,0.030),_mat.paper)
		_label(self,["一  沉砂","二  根系","三  清池"][i],center+Vector3(0,0.07,0.851),0.0023,Color("#535a42"))
		var flag := _box(self,center+Vector3(0,0.20,0.685),Vector3(0.82,0.038,0.073),_mat.green)
		_flags.append(flag)
		_water(center+Vector3(0,0.149+i*-0.008,0),Vector2(1.49,1.22))
	# Water from the rice ditch enters the sediment trap at the timber sluice.
	for x in [7.67,13.53]:
		_water(Vector3(x,0.103,-0.45),Vector2(1.38,0.45))
		for z in [-0.755,-0.145]:
			_box(self,Vector3(x,0.11,z),Vector3(1.43,0.23,0.13),_mat.clay)
	for z in [-0.80,-0.10]:
		_box(self,Vector3(7.76,0.51,z),Vector3(0.11,1.06,0.10),_mat.wood)
	_box(self,Vector3(7.76,1.01,-0.45),Vector3(0.14,0.09,0.91),_mat.wood)
	_gate.position = Vector3(7.76,0.25,-0.45)
	add_child(_gate)
	_box(_gate,Vector3.ZERO,Vector3(0.073,0.44,0.65),_mat.wood)
	_box(_gate,Vector3(0,0.35,0),Vector3(0.036,0.65,0.035),_mat.metal)
	_box(_gate,Vector3(0,0.66,0),Vector3(0.28,0.041,0.039),_mat.copper)


func _water(pos: Vector3, size: Vector2) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position = pos
	var material := ShaderMaterial.new()
	material.shader = FLOW
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	_surfaces.append(surface)


func _lecture() -> void:
	_table(self,Vector3(1.57,0,-0.82),Vector3(1.79,0.76,0.70))
	_drawing.name = "ObservationBoard"
	_drawing.position = Vector3(1.55,0.79,-1.08)
	add_child(_drawing)
	_box(_drawing,Vector3(0,0.70,0),Vector3(1.61,0.91,0.066),_mat.wood)
	var board_mesh := _sign(_drawing,BOARD_PREP,Vector3(0,0.70,0.037),Vector2(1.54,0.85),Color(0.86,0.84,0.79,1.0))
	_board_face_mat = board_mesh.material_override as StandardMaterial3D
	var board_fill := OmniLight3D.new()
	board_fill.position = Vector3(0, 1.05, 0.72)
	board_fill.light_color = Color("#fff4dc")
	board_fill.light_energy = 0.25
	board_fill.omni_range = 2.8
	_drawing.add_child(board_fill)
	for x in [-0.60,0.60]:
		_box(_drawing,Vector3(x,0.17,0),Vector3(0.046,0.35,0.046),_mat.wood)
	var glass := _color("#9bbab3",0.21)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.36
	var rim := _color("#779791",0.3)
	for i in 2:
		var bottle := Node3D.new()
		add_child(bottle)
		_bottles.append(bottle)
		_cylinder(bottle,Vector3(0,0.143,0),0.088,0.088,0.27,glass)
		_cylinder(bottle,Vector3(0,0.284,0),0.088,0.050,0.034,glass)
		_cylinder(bottle,Vector3(0,0.306,0),0.053,0.053,0.021,_mat.lid)
		_cylinder(bottle,Vector3(0,0.016,0),0.090,0.090,0.013,rim)
		_cylinder(bottle,Vector3(0,0.275,0),0.088,0.088,0.007,rim)
		_cylinder(bottle,Vector3(0,0.105,0),0.083,0.083,0.18,_color("#8f784d" if i==0 else "#78aa9c",0.26))
		for tick in 4:
			_box(bottle,Vector3(-0.02,0.089+tick*0.042,0.088),Vector3(0.034,0.004,0.002),_mat.lid)
		_box(self,Vector3(1.22+i*0.68,0.75,-0.45),Vector3(0.49,0.13,0.018),_mat.paper)
		var tag := _label(self,["2015 留样","待取尾水"][i],Vector3(1.22+i*0.68,0.75,-0.433),0.00165,Color("#454a3e"))
		if i == 1:
			_today_label = tag


func _copper_bell() -> void:
	_bell.name = "BronzeBell"
	_bell.position = Vector3(-0.74,2.39,-1.92)
	add_child(_bell)
	# The bell is a hollow, flared turned profile, with an open mouth and a clapper.
	var profile := [Vector2(0.025,-0.035),Vector2(0.095,-0.060),Vector2(0.144,-0.135),
		Vector2(0.158,-0.271),Vector2(0.184,-0.325),Vector2(0.200,-0.346),
		Vector2(0.195,-0.36),Vector2(0.178,-0.358),Vector2(0.148,-0.303),Vector2(0.128,-0.14),Vector2(0.064,-0.085)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size()-1:
		for i in 40:
			var a := TAU*i/40.0
			var b := TAU*(i+1)/40.0
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j+1]
			var v0 := Vector3(p.x*cos(a),p.y,p.x*sin(a))
			var v1 := Vector3(p.x*cos(b),p.y,p.x*sin(b))
			var v2 := Vector3(q.x*cos(b),q.y,q.x*sin(b))
			var v3 := Vector3(q.x*cos(a),q.y,q.x*sin(a))
			for pt: Vector3 in [v0,v2,v1,v0,v3,v2]:
				st.add_vertex(pt)
	st.generate_normals()
	var bell := MeshInstance3D.new()
	bell.mesh = st.commit()
	_mat.copper.cull_mode = BaseMaterial3D.CULL_DISABLED
	bell.material_override = _mat.copper
	_bell.add_child(bell)
	_cylinder(_bell,Vector3(0,-0.029,0),0.038,0.036,0.059,_mat.metal)
	_cylinder(_bell,Vector3(0,-0.261,0),0.014,0.014,0.29,_mat.metal)
	_cylinder(_bell,Vector3(0,-0.377,0),0.055,0.040,0.064,_mat.metal)
	_cylinder(_bell,Vector3(0,-0.727,0),0.013,0.013,0.68,_mat.rope)
	_cylinder(_bell,Vector3(0,-1.093,0),0.031,0.023,0.09,_mat.wood)


func _people() -> void:
	_person(self,PRINCIPAL,"Principal",Vector3(-5.47,0,0.03),8,1.0,&"idle")
	_person(self,ARCHITECT,"Architect",Vector3(-2.68,0,-0.22),-28,1.0,&"idle")
	var guide := _person(self,GUIDE,"Guide",Vector3(0.53,0,-0.94),-6,0.85,&"idle")
	var badge := Node3D.new()
	guide.add_child(badge)
	badge.position = Vector3(0.12,1.24,0.129)
	# The girl's handmade creek-crab badge repeats the drawing on her tuition slip.
	_box(badge,Vector3.ZERO,Vector3(0.092,0.055,0.017),_mat.copper)
	for sign_x in [-1.0,1.0]:
		for i in 3:
			var leg := _box(badge,Vector3(sign_x*(0.057+i*0.006),0.010-i*0.018,0),Vector3(0.040,0.009,0.013),_mat.copper)
			leg.rotation.z = sign_x*(0.47-i*0.40)
	_class.name = "OutdoorClass"
	add_child(_class)
	_table(_class,Vector3(-3.11,0,-3.09),Vector3(2.8,0.64,0.81))
	for x in [-3.72,-2.55]:
		_table(_class,Vector3(x,0,-3.72),Vector3(0.58,0.34,0.38))
	_person(_class,PUPIL,"VillagePupil",Vector3(-3.72,0,-3.72),16,0.79,&"seated_idle")
	_person(_class,CLASSMATE,"VisitingPupil",Vector3(-2.55,0,-3.72),-14,0.82,&"seated_idle")


func _person(parent: Node3D, packed: PackedScene, id: String, pos: Vector3, yaw: float, height: float, clip: StringName) -> Node3D:
	var actor := packed.instantiate() as Node3D
	actor.name = id
	actor.position = pos
	actor.rotation_degrees.y = yaw
	actor.scale = Vector3.ONE * height
	parent.add_child(actor)
	_rigs.append(FieldNpcRig.new(actor,clip,_rigs.size()*0.16))
	return actor


func set_progress(record: Dictionary, animate := false) -> void:
	_record = record.duplicate()
	if not _ready_to_show:
		return
	var was_flowing := flowing
	var planned: bool = record.get("school_planned",false)
	var gate_open: bool = record.get("sluice_open",false)
	opened = record.get("done",false)
	flowing = record.get("wetland_built",false)
	settled_cells = clampi(int(record.get("wetland_cells",0)),0,3)
	board_mask = int(bool(record.get("baseline_mounted",false))) + 2 * int(bool(record.get("today_mounted",false)))
	_school[0].visible = not planned
	_school[1].visible = planned
	_field[0].visible = not flowing
	_field[1].visible = flowing
	_class.visible = opened
	_gate.position.y = 0.67 if gate_open else 0.25
	var cascade := animate and flowing and not was_flowing and not EntryPreferences.reduced_motion
	if _water_tween:
		_water_tween.kill()
	if cascade:
		_water_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	for i in 3:
		_beds[i].visible = i < settled_cells
		_flags[i].material_override = _mat.green if i < settled_cells else _mat.rope
		var material := _surfaces[i].material_override as ShaderMaterial
		if cascade:
			material.set_shader_parameter("tint", Color("#a28c65"))
			var goal: Color = TAIL_COLOR[i]
			_water_tween.tween_method(func(c: Color) -> void: material.set_shader_parameter("tint", c),
				Color("#a28c65"), goal, 0.42).set_delay(i * 0.30)
		else:
			material.set_shader_parameter("tint",TAIL_COLOR[i] if flowing else Color("#a28c65"))
		material.set_shader_parameter("flow_speed",1.75 if flowing and not EntryPreferences.reduced_motion else 0.0)
		_surfaces[i].visible = gate_open
	for i in [3,4]:
		var material := _surfaces[i].material_override as ShaderMaterial
		if cascade and i == 4:
			material.set_shader_parameter("tint", Color("#947a50"))
			_water_tween.tween_method(func(c: Color) -> void: material.set_shader_parameter("tint", c),
				Color("#947a50"), TAIL_COLOR[2], 0.42).set_delay(0.90)
		else:
			material.set_shader_parameter("tint",TAIL_COLOR[2] if flowing and i==4 else Color("#947a50"))
		material.set_shader_parameter("flow_speed",1.75 if not EntryPreferences.reduced_motion else 0.0)
	for i in 2:
		var mounted := bool(board_mask & (1 << i))
		var center := Vector3(1.22 + i * 0.68,1.0,-0.78)
		_bottles[i].position = Vector3(center.x,0.762,-0.80) if mounted else Vector3(center.x + (-0.28 if i==0 else 0.28),0.762,-0.60)
	_drawing.rotation.z = 0 if board_mask == 3 else -0.085
	if _board_face_mat:
		_board_face_mat.albedo_texture = BOARD if flowing else BOARD_PREP
	if _today_label:
		_today_label.text = "今日尾水" if flowing else "待取尾水"


func preview_plan(id: String) -> void:
	_preview = id
	if not _ready_to_show: return
	for i in _schemes.size():
		var highlighted: bool = id == ["rammed_earth_campus","hotel_style"][i]
		_schemes[i].scale = Vector3.ONE * (1.12 if highlighted else 1.0)
		_schemes[i].position.y = 0.866 if highlighted else 0.815


func reject_stage(index: int) -> void:
	if _rejection: _rejection.kill()
	for i in 3:
		_flags[i].material_override = _mat.green if i < settled_cells else _mat.rope
	if index < 0 or index >= 3: return
	_flags[index].material_override = _mat.red
	_rejection = create_tween()
	_rejection.tween_interval(0.8)
	_rejection.tween_callback(func() -> void:
		_flags[index].material_override = _mat.green if index < settled_cells else _mat.rope)


func set_bell_pull(fraction: float) -> void:
	_pull = clampf(fraction,0.0,1.0)
	if not (_swing and _swing.is_running()):
		_bell.rotation.z = -0.30 * _pull


func ring() -> void:
	if _swing: _swing.kill()
	_pull = 0
	if EntryPreferences.reduced_motion:
		_bell.rotation.z = 0
		return
	_bell.rotation.z = -0.33
	_swing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for angle: float in [0.42,-0.29,0.18,-0.10,0.04,0.0]:
		_swing.tween_property(_bell,"rotation:z",angle,0.19)


func _color(hex: String, rough := 0.92, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = rough
	material.metallic = metallic
	return material


func _table(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	_box(parent,pos+Vector3.UP*(size.y-0.038),Vector3(size.x,0.076,size.z),_mat.wood)
	for x in [-1,1]:
		for z in [-1,1]:
			_box(parent,pos+Vector3(x*(size.x*0.5-0.08),size.y*0.5,z*(size.z*0.5-0.08)),
					Vector3(0.078,size.y,0.078),_mat.wood)


func _box(parent: Node3D,pos: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,pos,material)


func _cylinder(parent: Node3D,pos: Vector3,base: float,top: float,height: float,material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = base
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	return _mesh(parent,mesh,pos,material)


func _mesh(parent: Node3D,mesh: Mesh,pos: Vector3,material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = pos
	parent.add_child(item)
	return item


func _sign(parent: Node3D,texture: Texture2D,pos: Vector3,size: Vector2,tint := Color(0.93,0.91,0.87,1.0)) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := FieldPropKit.paper_mat(texture)
	mat.albedo_color = tint
	return _mesh(parent,quad,pos,mat)


func _label(parent: Node3D,words: String,pos: Vector3,size: float,ink: Color) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 45
	label.pixel_size = size
	label.outline_size = 0
	label.modulate = ink
	label.position = pos
	parent.add_child(label)
	return label
