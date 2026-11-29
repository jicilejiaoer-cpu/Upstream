extends Node3D

const MARKET_BEFORE := preload("res://tasks/craft_and_stay/assets/market_before.glb")
const MARKET_AFTER := preload("res://tasks/craft_and_stay/assets/market_after.glb")
const COURTYARD := preload("res://tasks/craft_and_stay/assets/courtyard_props.glb")
const BASKET := preload("res://tasks/craft_and_stay/assets/basket.glb")
const LIPING := preload("res://tasks/craft_and_stay/assets/liping.glb")
const AFEN := preload("res://tasks/craft_and_stay/assets/afen.glb")
const ZHOU := preload("res://tasks/craft_and_stay/assets/zhou.glb")
const DESIGNER := preload("res://tasks/craft_and_stay/assets/designer.glb")
const CREEK := preload("res://tasks/craft_and_stay/creek.gdshader")
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const FONT := preload("res://assets/fonts/village_print.otf")
const STANDS := {"basket":Vector3(-10,0,3.35),"homestay":Vector3(-2.2,0,5.30),"market":Vector3(9.60,0,-5.8)}
const HOLES := [Vector3(-0.315,0.270,0.182),Vector3(0,0.269,0.359),Vector3(0.315,0.270,0.182)]
const TANK_X := [-3.75,-2.75,-1.75]
const STALL_X := [7.98,9.57,11.10]

var wire_count := 0
var filter_count := 0
var homestay_eco := false
var opened := false
var _ready_for_record := false
var _record := {}
var _mat := {}
var _finish := {}
var _periods: Array[Node3D] = []
var _work_basket: Node3D
var _goods := Node3D.new()
var _stalls := Node3D.new()
var _filters: Array[Node3D] = []
var _covers: Array[Node3D] = []
var _pipes: Array[Node3D] = []
var _holes: Array[Node3D] = []
var _wires: Array[Node3D] = []
var _people: Array[Node3D] = []
var _rigs: Array[FieldNpcRig] = []
var _prices: Array[Label3D] = []
var _plaque := Node3D.new()
var _tank_status: Label3D
var _lamp := Node3D.new()
var _glow: Array[OmniLight3D] = []
var _lanterns: Array[MeshInstance3D] = []
var _cord := Node3D.new()
var _stream := ShaderMaterial.new()
var _lighting: Tween
var _dusk: Environment
var _sun: DirectionalLight3D
var _sky_material: ShaderMaterial
var _share_numbers := Vector3i.ZERO


func approach(id: String) -> Vector3:
	return STANDS[id]


func anchor(id: String) -> Vector3:
	match id:
		"basket": return Vector3(-10.14,1.18,1.62)
		"homestay": return Vector3(-2.65,0.76,3.74)
	return Vector3(9.60,1.17,-7.43)


func focus_eye(id: String) -> Vector3:
	match id:
		"basket": return Vector3(-8.85,1.82,5.18)
		"homestay": return Vector3(-2.04,2.35,7.15)
		"market_open": return Vector3(10.24,3.14,-4.18)
	return Vector3(10.10,1.68,-3.34)


func focus_look(id: String) -> Vector3:
	match id:
		"basket": return Vector3(-9.61,1.18,1.56)
		"homestay": return Vector3(-2.03,0.82,3.49)
		"market_open": return Vector3(9.96,1.07,-8.28)
	return Vector3(10.10,1.24,-7.56)


func ground_height(_x: float, _z: float) -> float:
	return 0.0


func walkable(x: float,z: float) -> bool:
	if x < -13.5 or x > 18 or z < -11 or z > 7.50:
		return false
	if x <= -7.7 and z < 2.65:
		return false
	if x > -6.26 and x < 0.75 and z < 3.11:
		return false
	if z > 3.03 and z < 4.46 and x > -4.36 and x < -0.75:
		return false
	if z >= 0.1 and z <= 1.42 and x > 0.75 and x < 17.6:
		return x > 11.62 and x < 14.56
	if z < -0.2:
		return x > 3.9 and x < 16.8 and not (x > 7 and x < 12.24 and z < -6.83 and z > -8.76)
	return true


func wire_center(index: int) -> Vector3:
	return _work_basket.to_global(HOLES[index])


func tank_center(index: int) -> Vector3:
	return Vector3(TANK_X[index],0.36,3.75)


func lamp_center() -> Vector3:
	return _cord.to_global(Vector3(0,-0.45,0))


func plaque_center() -> Vector3:
	return _plaque.global_position


func _ready() -> void:
	var env := DAY.instantiate()
	add_child(env)
	var sky_node := env.get_node("WorldEnvironment") as WorldEnvironment
	_dusk = sky_node.environment.duplicate() as Environment
	sky_node.environment = _dusk
	_sun = env.get_node("Sunlight") as DirectionalLight3D
	_dusk.sky = _dusk.sky.duplicate() as Sky
	_sky_material = _dusk.sky.sky_material.duplicate() as ShaderMaterial
	_dusk.sky.sky_material = _sky_material
	_materials()
	_periods = [_market(MARKET_BEFORE,"OldMarket"),_market(MARKET_AFTER,"BambooMarket")]
	var props := COURTYARD.instantiate() as Node3D
	add_child(props)
	_apply_finishes(props)
	_ground()
	_workshop()
	_ecology()
	_market_stalls(props)
	_characters()
	_ready_for_record = true
	set_progress(_record)


func _materials() -> void:
	_mat = {
		"wood":FieldPropKit.qingshan_pbr("timber",Color("#b69a77"),0.91,Vector3.ONE*1.2),
		"bark":FieldPropKit.qingshan_pbr("timber",Color("#867761"),0.91,Vector3.ONE*1.05),
		"roof":FieldPropKit.qingshan_pbr("roof",Color("#8b9089"),0.94,Vector3.ONE*1.68),
		"lime":FieldPropKit.qingshan_pbr("plaster",Color("#d8d1b2"),0.96,Vector3.ONE*0.59),
		"stone":FieldPropKit.qingshan_pbr("stone",Color("#b4ae93"),0.92,Vector3.ONE*0.67),
		"pave":FieldPropKit.qingshan_pbr("paving",Color("#aaa390"),0.94,Vector3.ONE*0.32),
		"earth":FieldPropKit.qingshan_pbr("earth",Color("#a0916c"),0.94,Vector3.ONE*0.65),
		"thatch":FieldPropKit.qingshan_pbr("thatch",Color("#afa27d"),0.93,Vector3.ONE*1.0),
		"paper":_color("#e3d3ad"),"cloth":_color("#ad9b78"),"pipe":_color("#607673"),
		"brass":_color("#ac915e",0.55,0.4),"copper":_color("#af6845",0.48,0.42),
		"dark":_color("#454d43"),"red":_color("#b76149"),"green":_color("#818b57"),
		"ink":_color("#404c46"),"smoke":_color("#849184"),"light":_color("#ffc679"),
		"pebbles":_color("#a49e82"),"rope":_color("#b59b6f"),"water":_color("#8faaa0",0.36),
		"dull_water":_color("#aaa082",0.46),"leaf":_color("#849969"),"mulch":_color("#a77d4c"),
	}
	_mat.roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.light.emission_enabled = true
	_mat.light.emission = Color("#ffc182")
	_mat.light.emission_energy_multiplier = 1.25
	_finish = {"Courtyard_Timber":"wood","Courtyard_Bark":"bark","Courtyard_Roof":"roof",
		"Courtyard_Lime":"lime","Courtyard_Stone":"stone","Old_wood":"wood","Old_darkwood":"bark",
		"Old_canvas":"cloth","Old_thatch":"thatch","Old_stone":"stone",
		"台地｜浅灰磨石":"pave","天井｜洗石子":"pave"}


func _apply_finishes(root: Node3D) -> void:
	for child in root.find_children("*","MeshInstance3D",true,false):
		var item := child as MeshInstance3D
		if _finish.has(item.name):
			item.material_override = _mat[_finish[item.name]]
			continue
		for i in item.mesh.get_surface_count():
			var material := item.mesh.surface_get_material(i)
			if material and _finish.has(material.resource_name):
				item.set_surface_override_material(i,_mat[_finish[material.resource_name]])
			elif material and material.resource_name.begins_with("台基"):
				item.set_surface_override_material(i,_mat["stone"])


func _market(scene: PackedScene,id: String) -> Node3D:
	var market := scene.instantiate() as Node3D
	market.name = id
	market.position = Vector3(7,-0.048,-8)
	market.scale = Vector3.ONE * 0.86
	add_child(market)
	_apply_finishes(market)
	return market


func _ground() -> void:
	_box(self,Vector3(0,-0.165,0),Vector3(116,0.28,116),_mat.earth)
	for i in 34:
		var x := -14+i*0.83
		var z := 4.9+0.48*sin(x*0.29)
		var stone := _box(self,Vector3(x,-0.002,z),Vector3(0.79,0.045,1.18),_mat.pave)
		stone.rotation.y = 0.05*sin(i*0.48)
	var water := PlaneMesh.new()
	water.size = Vector2(116,3.1)
	_stream.shader = CREEK
	_stream.set_shader_parameter("motion",0.0 if EntryPreferences.reduced_motion else 1.0)
	_mesh(self,water,Vector3(0,0.029,9.12),_stream)
	for i in 41:
		var bank := _box(self,Vector3(-25+i*1.21,0.037,7.60+0.07*cos(i)),Vector3(1.18,0.17,0.25),_mat.stone)
		bank.rotation.y = 0.06*sin(i*1.17)


func _workshop() -> void:
	_work_basket = BASKET.instantiate() as Node3D
	_work_basket.name = "WeavingBasket"
	_work_basket.position = Vector3(-10.23,0.819,1.68)
	_work_basket.scale = Vector3.ONE*1.40
	add_child(_work_basket)
	for i in 3:
		var coil := _work_basket.find_child("Copper%02d" % (i+1),true,false) as Node3D
		_wires.append(coil)
		var marker := Node3D.new()
		_work_basket.add_child(marker)
		marker.position = HOLES[i]
		_holes.append(marker)
		# Thread tags sit below the active lip and identify the three anchors in order.
		_box(marker,Vector3(0,-0.038,0.018),Vector3(0.066,0.061,0.009),_mat.paper)
		_label(marker,str(i+1),Vector3(0,-0.037,0.025),0.00094,Color("#4b503e"))
	_box(self,Vector3(-9.14,1.15,1.52),Vector3(0.65,0.60,0.045),_mat.wood)
	_box(self,Vector3(-9.14,1.15,1.548),Vector3(0.61,0.56,0.012),_mat.paper)
	_label(self,"竹篮分账",Vector3(-9.14,1.344,1.563),0.00175,Color("#65563c"))
	for i in 3:
		_prices.append(_label(self,"",Vector3(-9.14,1.222-i*0.115,1.563),0.00168,Color("#293329")))


func set_shares(maker: int,workshop: int,forest: int) -> void:
	_share_numbers = Vector3i(maker,workshop,forest)
	for i in _prices.size():
		_prices[i].text = "%s  %d 份" % [["手艺","工坊","护林"][i],_share_numbers[i]]


func _ecology() -> void:
	for i in 3:
		var x: float = TANK_X[i]
		var tank := Node3D.new()
		add_child(tank)
		tank.position = Vector3(x,0,3.73)
		_filters.append(tank)
		for side in [-1.0,1.0]:
			_box(self,Vector3(x,0.166,3.73+side*0.41),Vector3(0.94,0.33,0.075),_mat.stone)
			_box(self,Vector3(x+side*0.443,0.166,3.73),Vector3(0.066,0.33,0.88),_mat.stone)
		_box(self,Vector3(x,0.055,3.73),Vector3(0.83,0.10,0.77),_mat.dull_water)
		_box(self,Vector3(x,0.205,4.19),Vector3(0.62,0.18,0.022),_mat.paper)
		_label(self,["一  隔油","二  沉淀","三  净化"][i],Vector3(x,0.20,4.207),0.00185,Color("#535b46"))
		_box(tank,Vector3(0,0.15,0),Vector3(0.81,0.045,0.72),_mat.water)
		if i == 0:
			for j in 8:
				_box(tank,Vector3(-0.33+j*0.093,0.23,0),Vector3(0.023,0.08,0.70),_mat.pipe)
		elif i == 1:
			for j in 3:
				_box(tank,Vector3(-0.22+j*0.22,0.24,0.06*(j%2)),Vector3(0.058,0.17,0.48),_mat.pebbles)
		else:
			for j in 15:
				var p := Vector3(-0.34+(j%5)*0.15,0.17,-0.24+(j/5)*0.19)
				for k in 3:
					var stem := _box(tank,p+Vector3.UP*0.15,Vector3(0.033,0.30+0.09*sin(j),0.01),_mat.leaf)
					stem.rotation.z = (k-1)*0.42+0.12*cos(j)
		var lid := _box(self,Vector3(x,0.36,3.73),Vector3(0.91,0.06,0.85),_mat.rope)
		_covers.append(lid)
		var pipe := _rod(self,Vector3(x-0.65,0.27,3.68),Vector3(x-0.36,0.27,3.68),0.052,_mat.pipe)
		_pipes.append(pipe)
	_box(self,Vector3(-0.99,0.43,3.55),Vector3(0.77,0.08,0.48),_mat.wood)
	for x in [-1.24,-0.75]:
		_box(self,Vector3(x,0.20,3.55),Vector3(0.08,0.42,0.36),_mat.wood)
	add_child(_plaque)
	_plaque.name = "CedarPlaque"
	_box(_plaque,Vector3.ZERO,Vector3(0.64,0.255,0.042),_mat.wood)
	for x in [-0.25,0.25]:
		_cylinder(_plaque,Vector3(x,0.085,0.023),0.011,0.011,0.023,_mat.brass)
	_tank_status = _label(self,"",Vector3(-2.72,0.83,3.45),0.0021,Color("#f3e1ad"))


func _market_stalls(props: Node3D) -> void:
	_stalls.name = "CourtyardMarket"
	add_child(_stalls)
	_goods.name = "MarketGoods"
	_stalls.add_child(_goods)
	_box(_stalls,Vector3(9.57,0.833,-7.42),Vector3(4.63,0.090,1.07),_mat.wood)
	for x in [7.45,9.57,11.69]:
		for z in [-7.84,-7.0]:
			_box(_stalls,Vector3(x,0.41,z),Vector3(0.11,0.82,0.105),_mat.bark)
	for i in 3:
		var x: float = STALL_X[i]
		# Keep the last stall card beside its honey jars and clear of the receipt choices.
		var sign_x := x - 0.38 if i == 2 else x
		_box(_goods,Vector3(x,0.885,-7.41),Vector3(1.35,0.014,0.92),_mat.cloth)
		_box(_goods,Vector3(sign_x,0.812,-6.873),Vector3(0.91,0.192,0.030),_mat.paper)
		_label(_goods,["丽萍 · 紫铜竹篮","阿芬 · 青团茶席","周嫂 · 笋干蜂蜜"][i],Vector3(sign_x,0.812,-6.851),0.00192,Color("#49503d"))
	var basket := BASKET.instantiate() as Node3D
	basket.position = Vector3(STALL_X[0],0.899,-7.47)
	basket.scale = Vector3.ONE * 1.19
	_goods.add_child(basket)
	var tea := props.find_child("TeaSet",true,false) as Node3D
	var produce := props.find_child("Produce",true,false) as Node3D
	for g in [tea,produce]:
		g.reparent(_goods,false)
		g.scale = Vector3.ONE * 1.37
	tea.position = Vector3(STALL_X[1]-0.12,0.89,-7.46)
	produce.position = Vector3(STALL_X[2]-0.25,0.89,-7.48)
	# A cord hangs cleanly beside Zhou's stall clear of the bamboo-shoots platter.
	_stalls.add_child(_cord)
	_cord.name = "LampCord"
	_cord.position = Vector3(11.74,1.84,-7.02)
	_rod(_cord,Vector3.ZERO,Vector3(0,-0.45,0),0.010,_mat.rope)
	_cylinder(_cord,Vector3(0,-0.48,0),0.033,0.030,0.12,_mat.wood)
	_rod(_stalls,Vector3(11.74,1.84,-7.02),Vector3(11.74,2.75,-7.02),0.009,_mat.rope)
	# A light bamboo crosspiece tied into the edge of the circular roof, with secondary paper globes.
	_rod(_stalls,Vector3(5.66,2.91,-7.13),Vector3(13.44,2.78,-7.13),0.038,_mat.rope)
	_stalls.add_child(_lamp)
	_lamp.position = Vector3(10.64,2.45,-7.12)
	_build_lantern(_lamp,Vector3.ZERO,0.29)
	for i in 6:
		var angle := PI*0.07 + PI*0.84*i/5.0
		var pos := Vector3(9.59 + 3.45*cos(angle),2.52+0.12*sin(angle),-7.49-3.12*sin(angle))
		_build_lantern(_stalls,pos,0.19)
	for point: Vector3 in [Vector3(8.04,2.57,-7.43),Vector3(10.69,2.49,-7.33),Vector3(11.52,2.87,-9.14)]:
		var fill := OmniLight3D.new()
		fill.position = point
		fill.light_color = Color("#ffd6a7")
		fill.omni_range = 5.3
		fill.omni_attenuation = 1.05
		fill.light_energy = 0
		_stalls.add_child(fill)
		_glow.append(fill)


func _build_lantern(parent: Node3D,pos: Vector3,radius: float) -> void:
	var globe := SphereMesh.new()
	globe.radius = radius
	globe.height = radius*1.88
	globe.radial_segments = 24
	globe.rings = 10
	_lanterns.append(_mesh(parent,globe,pos,_mat.paper))
	for sign_y in [-1.0,1.0]:
		_cylinder(parent,pos+Vector3.UP*sign_y*radius*0.86,radius*.49,radius*.49,.038,_mat.bark)
	_rod(parent,pos+Vector3.UP*radius*.85,pos+Vector3.UP*(radius+0.22),0.010,_mat.rope)
	_rod(parent,pos-Vector3.UP*radius*.88,pos-Vector3.UP*(radius+0.17),0.012,_mat.red)
	for i in 8:
		var angle := TAU*i/8.0
		var dir := Vector3(cos(angle),0,sin(angle))
		for j in 6:
			var a := lerpf(-1.10,1.10,float(j)/6)
			var b := lerpf(-1.10,1.10,float(j+1)/6)
			_rod(parent,pos+dir*cos(a)*(radius+.003)+Vector3.UP*sin(a)*radius*.94,
				pos+dir*cos(b)*(radius+.003)+Vector3.UP*sin(b)*radius*.94,0.005,_mat.rope)


func _characters() -> void:
	_people.append(_actor(LIPING,"Liping",Vector3(-11.09,0,0.93),15))
	_people.append(_actor(AFEN,"Afen",Vector3(-4.55,0,3.02),17))
	_people.append(_actor(ZHOU,"ZhouSao",Vector3(11.13,0,-8.40),-9))
	_actor(DESIGNER,"Designer",Vector3(-8.45,0,0.72),-16)
	# The tea host's linen apron and Zhou's blue shop apron make their roles readable at market distance.
	for i in [1,2]:
		var cloth := _color("#c2b394" if i==1 else "#3c5468",0.96)
		var body: Node3D = _people[i]
		_box(body,Vector3(0,0.82,0.154),Vector3(0.28,0.40,0.014),cloth)
		_box(body,Vector3(0,1.14,0.144),Vector3(0.21,0.22,0.014),cloth)
		_box(body,Vector3(0,1.01,0.156),Vector3(0.30,0.028,0.016),cloth)
		for s in [-1.0,1.0]:
			_rod(body,Vector3(s*0.075,1.25,0.144),Vector3(s*0.068,1.39,0.095),0.008,cloth)


func _actor(packed: PackedScene,id: String,pos: Vector3,yaw: float) -> Node3D:
	var actor := packed.instantiate() as Node3D
	actor.name = id
	actor.position = pos
	actor.rotation_degrees.y = yaw
	add_child(actor)
	_rigs.append(FieldNpcRig.new(actor,&"idle",_rigs.size()*0.18))
	return actor


func set_progress(record: Dictionary,animate := false) -> void:
	_record = record.duplicate()
	if not _ready_for_record:
		return
	var was_open := opened
	wire_count = clampi(int(record.get("wire_count",0)),0,3)
	filter_count = clampi(int(record.get("filter_count",0)),0,3)
	homestay_eco = record.get("homestay_eco",false)
	opened = record.get("done",false)
	var eco_selected: bool = record.get("eco_selected",false)
	var warning: bool = record.get("concrete_reviewed",false) and not eco_selected
	for i in 3:
		if _wires[i]:
			_wires[i].visible = i < wire_count
		_holes[i].visible = wire_count < 3
		_filters[i].visible = i < filter_count
		_pipes[i].visible = i < filter_count
		_covers[i].visible = not eco_selected
	_plaque.visible = eco_selected
	_plaque.position = Vector3(-1.64,1.54,2.40) if homestay_eco else Vector3(-0.99,0.64,3.55)
	_plaque.rotation.z = 0.0 if homestay_eco else -0.05
	_tank_status.text = "溪口有油花" if warning else ""
	_stream.set_shader_parameter("oily",warning)
	_periods[0].visible = not homestay_eco
	_periods[1].visible = homestay_eco
	_stalls.visible = homestay_eco
	_goods.visible = opened
	if opened:
		var poses := [&"nod", &"talk", &"nod"]
		for i in 3:
			_people[i].position = Vector3(STALL_X[i]+[-0.52,0.16,0.30][i],0,-8.47)
			_people[i].rotation_degrees.y = [10,0,-8][i]
			if i < _rigs.size() and _rigs[i].has_pose(poses[i]):
				_rigs[i].set_pose(poses[i], EntryPreferences.reduced_motion)
	else:
		_people[0].position = Vector3(-11.09,0,0.93)
		_people[0].rotation_degrees.y = 15
		_people[1].position = Vector3(-4.55,0,3.02)
		_people[1].rotation_degrees.y = 17
		_people[2].position = Vector3(11.13,0,-8.4)
		for i in mini(3, _rigs.size()):
			_rigs[i].set_pose(&"idle", EntryPreferences.reduced_motion)
	_dusk.ambient_light_color = Color("#bdb6b0") if opened else Color("#d6dbd1")
	_dusk.ambient_light_energy = 0.36 if opened else 0.46
	_dusk.background_energy_multiplier = 0.56 if opened else 1.0
	_sky_material.set_shader_parameter("dusk",0.72 if opened else 0.0)
	_sun.light_energy = 0.27 if opened else 0.64
	_sun.light_color = Color("#e2c6aa") if opened else Color("#ffebcc")
	set_shares(int(record.get("maker_share",0)),int(record.get("workshop_share",0)),int(record.get("forest_share",0)))
	var fade := animate and opened and not was_open and not EntryPreferences.reduced_motion
	if fade:
		if _lighting: _lighting.kill()
		_lighting = create_tween()
		_lighting.tween_method(_brightness,0.22,1.0,0.65)
	else:
		set_lamp_pull(0.0)


func set_lamp_pull(progress: float) -> void:
	var amount := clampf(progress,0.0,1.0)
	_cord.position.y = 1.84 - (0.09 * amount)
	if not (_lighting and _lighting.is_running()):
		_brightness(1.0 if opened else amount*0.46)


func _brightness(ratio: float) -> void:
	for globe in _lanterns:
		globe.material_override = _mat.light if ratio > 0.14 else _mat.paper
	for light in _glow:
		light.light_energy = 0.76*ratio


func _mesh(parent:Node3D,shape:Mesh,pos:Vector3,material:Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = material
	item.position = pos
	parent.add_child(item)
	return item


func _box(parent:Node3D,pos:Vector3,size:Vector3,material:Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent,shape,pos,material)


func _cylinder(parent:Node3D,pos:Vector3,base:float,top:float,height:float,material:Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = base
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = 20
	shape.rings = 1
	return _mesh(parent,shape,pos,material)


func _rod(parent:Node3D,a:Vector3,b:Vector3,rad:float,material:Material) -> MeshInstance3D:
	var rod := _cylinder(parent,(a+b)*0.5,rad,rad,a.distance_to(b),material)
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return rod


func _color(hex:String,rough:=0.90,metallic:=0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metallic
	return m


func _label(parent:Node3D,words:String,pos:Vector3,size:float,ink:Color) -> Label3D:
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
