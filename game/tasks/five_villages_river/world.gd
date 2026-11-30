extends Node3D
## The hall, the proof brought by its residents, and a continuous spring journey back to the reservoir.

const PACK := "res://tasks/five_villages_river/assets/"
const FONT := preload("res://assets/fonts/village_print.otf")
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const BASIN := preload("res://tasks/five_villages_river/basin.tscn")
const VILLAGES := ["wangweishan","hushan","cibi","qingbo"]
const VILLAGE_NAMES := ["王位山","虎山","赐壁","清波"]
const DELEGATES := ["delegate_wang","delegate_hu","delegate_ci","delegate_qing"]
const NEIGHBORS := [["chen","wang","xiaolin"],["jiang","zhang","principal"],["afen","zhou","ajie"],["kangbo","liping","manager"]]
const ARTIFACTS := ["缺口柴刀","竹坡委托契","鲁班拓尺","十年双瓶","杉木牌匾","生态否决印","铜丝竹花篮","共居公约"]
const STANDS := {"wangweishan":Vector3(-3.49,0,1.54),"hushan":Vector3(-1.85,0,4.21),
	"cibi":Vector3(3.49,0,1.55),"qingbo":Vector3(1.89,0,4.21),"seal":Vector3(0,0,6.17)}
const TABLE := Vector3(0,0,1.85)
const DAIS := Vector3(0,0,4.53)
const TEA := Vector3(105,0,-.33)
const LEAF := Vector3(98.43,1.42,-.99)
const HOME := [Vector3(-3.30,0,-.58),Vector3(-1.19,0,-.58),Vector3(1.15,0,-.58),Vector3(3.31,0,-.58)]
const COURTYARD_FLOOR_Y := -0.015
const TRACK := [0.,.085,.17,.24,.31,.40,.47,.55,.63,.72,.78,.842,.864,.900,.94,1.0]
const CAMERA := [Vector3(-2.7,3.2,5.1),Vector3(1.1,6.5,7.3),Vector3(18.3,5.5,6.0),Vector3(31.2,3.6,3.9),
	Vector3(43.9,4.1,4.7),Vector3(57.7,5.1,5.7),Vector3(69.3,4.3,5.3),Vector3(83.7,4.1,5.3),
	Vector3(89.8,4.0,5.0),Vector3(95.1,2.4,2.8),Vector3(98.06,1.64,.30),Vector3(98.10,1.54,.07),
	Vector3(98.22,.82,.25),Vector3(98.51,.53,.78),Vector3(102.1,1.35,3.18),Vector3(104.79,1.21,1.71)]
const LOOK := [Vector3(-2,2,-5.0),Vector3(4.2,3.0,-5.8),Vector3(19,1.0,-8.3),Vector3(32,.8,-7.6),
	Vector3(45.8,1.22,-7.6),Vector3(59.5,2.0,-7.7),Vector3(70.8,1.35,-8.3),Vector3(84.1,1.34,-7.2),
	Vector3(93.8,1.28,-4.9),Vector3(98.19,1.41,-1.1),Vector3(98.39,1.42,-1.03),Vector3(98.29,1.29,-.98),
	Vector3(98.33,.38,-.96),Vector3(98.65,.05,-.98),Vector3(105,1.01,-.29),Vector3(105.1,1.03,-.34)]

var relic_mask := 0
var sealed := false
var epilogue_active := false
var epilogue_progress := 0.0
var relics: Array[Node3D] = []
var basin: Node3D
var public_seal: Node3D
var seal_mark: MeshInstance3D
var _people := Node3D.new()
var _stage := Node3D.new()
var _country := Node3D.new()
var _palette: Dictionary
var _actors: Dictionary
var _rigs: Dictionary
var _homes: Dictionary
var _foot_offsets: Dictionary = {}
var _platform_surfaces: Array[Dictionary] = []
var _labels: Array[Node3D] = []
var _seal_party := false
var _built := false
var _tea_rig: FieldNpcRig
var _hand: Skeleton3D
var _finger := -1
var _cup: Node3D
var _rain_drop: Node3D
var _ripple: Node3D
var _rain: MultiMeshInstance3D
var _sun: DirectionalLight3D
var _environment: Environment


func approach(id: String) -> Vector3: return STANDS[id]

func anchor(id: String) -> Vector3:
	if id == "seal": return seal_center()
	var i := VILLAGES.find(id)
	return TABLE + Vector3(-2.05 if i<2 else 2.05,1.26,-.56 if i%2==0 else 1.12)

func focus_eye(id: String) -> Vector3:
	match id:
		"wangweishan": return Vector3(-3.35,2.50,4.77)
		"hushan": return Vector3(-2.42,2.62,6.25)
		"cibi": return Vector3(3.27,2.48,4.78)
		"qingbo": return Vector3(2.49,2.62,6.25)
		"seal": return Vector3(.23,2.02,7.58)
		"ledger": return Vector3(-2.04,3.32,8.24)
	return Vector3(0.0,3.50,6.02)

func focus_look(id: String) -> Vector3:
	match id:
		"wangweishan": return Vector3(-1.87,1.00,1.19)
		"hushan": return Vector3(-1.63,.99,2.78)
		"cibi": return Vector3(2.26,1.00,1.15)
		"qingbo": return Vector3(1.85,.99,2.73)
		"seal": return Vector3(.19,1.00,4.45)
		"ledger": return Vector3(.64,1.35,1.54)
	return Vector3(0.0,1.08,1.20)

func walkable(x: float,z: float) -> bool:
	if x < -8.0 or x > 8.0 or z < -.92 or z > 9.64: return false
	if absf(x)<2.51 and z>.34 and z<3.33: return false
	if absf(x)<.80 and absf(z-DAIS.z)<.54: return false
	return true

func ground_height(x:float,z:float) -> float: return surface_height(x,z)

func surface_height(x:float,z:float) -> float:
	var h := COURTYARD_FLOOR_Y
	for surf: Dictionary in _platform_surfaces:
		if x >= float(surf.min_x) and x <= float(surf.max_x) and z >= float(surf.min_z) and z <= float(surf.max_z):
			h = maxf(h, float(surf.top_y))
	return h

func actor_ids() -> Array:
	return _actors.keys()

func actor_foot_y(id: String) -> float:
	if not _actors.has(id):
		return 0.0
	var actor: Node3D = _actors[id]
	return actor.position.y + float(_foot_offsets.get(id, 0.0))

func relic_center(village:String,index:int=0) -> Vector3:
	var i := VILLAGES.find(village)*2+clampi(index,0,1)
	return relics[i].global_position+Vector3.UP*.058

func seal_center() -> Vector3: return DAIS+Vector3(0,1.09,0)

func _ready() -> void:
	var day := DAY.instantiate()
	add_child(day)
	_sun = day.get_node("Sunlight")
	_sun.rotation_degrees = Vector3(-46,-28,0)
	_environment = day.get_node("WorldEnvironment").environment.duplicate()
	day.get_node("WorldEnvironment").environment = _environment
	_environment.ambient_light_energy = .54
	_palette = {"wood":FieldPropKit.qingshan_pbr("timber",Color("#a28768"),.93,Vector3.ONE*1.51),
		"dark":FieldPropKit.qingshan_pbr("timber",Color("#765b45"),.94,Vector3.ONE*1.16),
		"stone":FieldPropKit.qingshan_pbr("paving",Color("#a69f8d"),.96,Vector3.ONE*.81),
		"grass":FieldPropKit.qingshan_pbr("footpath",Color("#87906c"),.95,Vector3.ONE*.43),
		"paper":_tone("#e4d4ae"),"linen":_tone("#b89f78"),"red":_tone("#934c3c"),"ink":_tone("#423e32"),
		"bamboo":_tone("#a59168"),"leaf":_tone("#638148"),"vein":_tone("#a0a45b"),"water":_tone("#50847f",.31,.09),
		"pale":_tone("#a7cbc0",.28,.10),"jade":_tone("#acc1ad",.35),"tea":_tone("#94804b",.24),"gold":_tone("#c69c59",.43,.29)}
	var hall := _model(self,"hall","CultureHall",Vector3(0,-.12,-8.48))
	_box(self,Vector3(0,-.22,2.6),Vector3(29,.41,24),_palette.stone)
	_measure_platform_surfaces(hall)
	_stage.name = "RiverAssembly"
	_people.name = "MeetingPeople"
	_country.name = "SpringJourney"
	add_child(_stage)
	add_child(_people)
	add_child(_country)
	basin = BASIN.instantiate()
	basin.name = "RiverBasin"
	basin.position = TABLE
	_stage.add_child(basin)
	_make_seal()
	_make_relics()
	_make_people()
	_hills(self)
	_country.hide()
	_built = true
	set_progress({})

func _make_seal() -> void:
	_table(_stage,DAIS,1.13,.84,.70)
	_table(_stage,DAIS+Vector3(-1.02,0,.38),.52,.529,.46)
	var deed := _box(_stage,DAIS+Vector3(0,.849,0),Vector3(.90,.012,.59),_palette.paper)
	deed.name = "FiveVillageDeed"
	var title := _label(_stage,"黄湖五村  ·  山水联署",DAIS+Vector3(0,.858,-.208),.00088,Color("#4d4838"))
	title.rotation.x = -PI/2
	seal_mark = _face(_stage,"Ratified",DAIS+Vector3(0,.859,.04),Vector2(.407,.238),_printed("collective_imprint",true))
	seal_mark.rotation.x = -PI/2
	public_seal = _model(_stage,"council_seal","GreatCamphorSeal",DAIS+Vector3(0,.998,0))
	_box(_stage,Vector3(0.45,2.86,-1.12),Vector3(5.80,.51,.082),_palette.red)
	_label(_stage,"黄湖流域  ·  五村山水联席会",Vector3(0.45,2.87,-1.071),.00370,Color("#fae7bc"))
	for x in [-2.35,3.25]:
		_rod(_stage,Vector3(x,surface_height(x,-1.12),-1.12),Vector3(x,3.25,-1.12),.062,_palette.dark)
	for bx: float in [-4.65,-6.35,-7.47,4.65,5.77,6.89]:
		_table(_stage,Vector3(bx,surface_height(bx,-1.35),-1.35),.85,.45,.41)

func _make_relics() -> void:
	for i in 8:
		var at:Vector3=basin.relic_anchor(VILLAGES[i/2])+Vector3(-.185 if i%2==0 else .185,.007,0)
		var holder:=_group(_stage,"Proof%02d"%i,at)
		relics.append(holder)
		match i:
			0:
				var cleaver:=_model(holder,"cleaver","NotchedBillhook",Vector3(0,.013,0))
				cleaver.rotation.y = -.29
				cleaver.scale=Vector3.ONE*1.15
				cleaver.rotation.x=-.36
				cleaver.position.y=.034
			1: _folio(holder,"first_deed",Vector2(.246,.312),-.65)
			2:
				var ruler:=_group(holder,"RubbingOfCarpenterRule",Vector3.ZERO)
				ruler.rotation.y = -.47
				_box(ruler,Vector3(0,.017,0),Vector3(.37,.033,.105),_palette.bamboo)
				for tick in 22:
					_box(ruler,Vector3(-.167+tick*.0158,.035,.036),Vector3(.002,.002,.034 if tick%5==0 else .017),_palette.ink)
				var mark:=_label(ruler,"鲁班尺",Vector3(0,.035,-.014),.00030,Color("#4b4132"))
				mark.rotation.x=-PI/2
			3:
				_bottle(holder,Vector3(-.062,0,-.011),"#8f7655","2015")
				_bottle(holder,Vector3(.065,0,.012),"#78a29a","2025")
			4:
				var board:=_model(holder,"plaque","CedarPlaque",Vector3(0,.109,0),.55)
				board.rotation.x=-.38
			5: _model(holder,"veto_seal","FirstVetoSeal",Vector3.ZERO,.54)
			6: _model(holder,"basket","CopperBasket",Vector3.ZERO,.46)
			7: _folio(holder,"cohabit",Vector2(.225,.255),-.81)
		# Each museum tag is attached to the tray lip, keeping the embossed map labels readable.
		var tag:=_group(_stage,"Caption%02d"%i,at+Vector3(0,.018,.151))
		tag.rotation.x=-.88
		_box(tag,Vector3.ZERO,Vector3(.329,.072,.012),_palette.paper)
		_label(tag,ARTIFACTS[i],Vector3(0,.001,.008),.00029,Color("#413b2f"))
		_labels.append(tag)

func _bottle(parent:Node3D,at:Vector3,tint:String,year:String) -> void:
	var body:=_tone(tint,.32,.07)
	_rod(parent,at+Vector3.UP*.018,at+Vector3.UP*.171,.040,body,.040,16)
	_rod(parent,at+Vector3.UP*.171,at+Vector3.UP*.19,.040,body,.023,16)
	_rod(parent,at+Vector3.UP*.19,at+Vector3.UP*.217,.024,_palette.dark,.024,16)
	_box(parent,at+Vector3(0,.095,.040),Vector3(.06,.065,.006),_palette.paper)
	_label(parent,year,at+Vector3(0,.09,.045),.00035,Color("#383d34"))
	_label(parent,"LW-N1",at+Vector3(0,.113,.045),.00019,Color("#484737"))

func _folio(parent:Node3D,art:String,size:Vector2,tilt:float) -> void:
	var support:=_group(parent,"Document",Vector3(0,cos(tilt)*size.y*.5+.009,0))
	support.rotation.x=tilt
	_box(support,Vector3.ZERO,Vector3(size.x+.011,size.y+.011,.014),_palette.dark)
	_face(support,"Page",Vector3(0,0,.009),size,_printed(art))

func _measure_platform_surfaces(hall: Node3D) -> void:
	_platform_surfaces.clear()
	for raw in hall.find_children("*", "MeshInstance3D", true, false):
		var mi := raw as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := _relative_transform(hall, mi)
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			var mname := mat.resource_name if mat else ""
			var walkable_terrace := (mi.name.begins_with("前庭") and mname == "soil") or (mi.name.begins_with("村民礼堂") and mname == "pave")
			if not walkable_terrace:
				continue
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var mn := Vector3(1e9, 1e9, 1e9)
			var mx := Vector3(-1e9, -1e9, -1e9)
			for v: Vector3 in verts:
				var w := xf * v
				mn = mn.min(w)
				mx = mx.max(w)
			_platform_surfaces.append({
				"name": "%s/%s" % [mi.name, mname],
				"min_x": mn.x, "max_x": mx.x,
				"min_z": mn.z, "max_z": mx.z,
				"top_y": mx.y,
			})


func _relative_transform(ancestor: Node3D, node: Node3D) -> Transform3D:
	var xf := node.transform
	var cur := node.get_parent()
	while cur != null and cur != ancestor and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return ancestor.transform * xf


func _measure_foot_offset(actor: Node3D) -> float:
	var min_y := 1e9
	for raw in actor.find_children("*", "MeshInstance3D", true, false):
		var mi := raw as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != actor and cur is Node3D:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		for s in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				min_y = minf(min_y, (xf * v).y)
	return min_y if min_y < 1e8 else 0.0


func _place_actor(id: String, xz: Vector2, look_xz: Vector2) -> void:
	var actor: Node3D = _actors[id]
	var y := surface_height(xz.x, xz.y) - float(_foot_offsets.get(id, 0.0))
	actor.position = Vector3(xz.x, y, xz.y)
	var look_target := Vector3(look_xz.x, y, look_xz.y)
	if actor.position.distance_squared_to(look_target) > 0.0001:
		actor.look_at(look_target, Vector3.UP, true)


func _make_people() -> void:
	var neighbor_rows := [
		[Vector2(-4.25, -1.72), Vector2(-4.85, -1.72), Vector2(-5.42, -1.72)],
		[Vector2(-6.83, -0.78), Vector2(-7.55, -0.78), Vector2(-8.27, -0.78)],
		[Vector2(4.48, -1.72), Vector2(5.18, -1.72), Vector2(5.88, -1.72)],
		[Vector2(6.83, -0.78), Vector2(7.55, -0.78), Vector2(8.27, -0.78)],
	]
	for i in 4:
		_new_actor(DELEGATES[i],HOME[i],1.0,i*.19)
		for j in 3:
			var pt: Vector2 = neighbor_rows[i][j]
			_new_actor(NEIGHBORS[i][j],Vector3(pt.x,0,pt.y),1.0,j*.26+i*.13)
	_reset_people()

func _new_actor(id:String,at:Vector3,factor:float,phase:float) -> void:
	var person:=_model(_people,id,id,at,factor)
	var rig:=FieldNpcRig.new(person,&"",phase)
	_actors[id]=person
	_rigs[id]=rig
	_foot_offsets[id]=_measure_foot_offset(person)*factor
	_homes[id]=Vector2(at.x,at.z)

func _home_pose(id:String) -> void:
	var rig:FieldNpcRig=_rigs[id]
	var clip:=&"idle" if rig.has_pose(&"idle") else &"idle_walker"
	rig.set_pose(clip,true)

func _reset_people() -> void:
	for id:String in _actors:
		var home_xz: Vector2 = _homes[id]
		_place_actor(id, home_xz, Vector2(home_xz.x * 0.55, 6.88))
		_home_pose(id)

func present_village(village:String) -> void:
	_seal_party = false
	_reset_people()
	var i:=VILLAGES.find(village)
	if i<0: return
	var left:float=-1 if i<2 else 1
	var start:=Vector2(left*3.26, .92 if i%2==0 else 2.52)
	var row_dz: float = -0.78 if i%2==0 else -1.08
	var members:Array=[DELEGATES[i]]
	members.append_array(NEIGHBORS[i])
	var eye := focus_eye(village)
	for j in members.size():
		var member_id := String(members[j])
		var target_xz := start + Vector2(left*(.84*(j%2)), row_dz*(j/2))
		_place_actor(member_id, target_xz, Vector2(eye.x, eye.z))
		if j==0 and _rigs[member_id].has_pose(&"talk"): _rigs[member_id].set_pose(&"talk",true)

func show_seal_ceremony(active:bool) -> void:
	_seal_party=active
	_reset_people()
	if not active: return
	var group:=["delegate_wang","delegate_hu","wang","delegate_ci","delegate_qing"]
	for i in 5:
		var angle:=deg_to_rad(-78.+39.*i)
		var pos_xz := Vector2(DAIS.x + sin(angle)*.82, DAIS.z - cos(angle)*.72)
		_place_actor(group[i], pos_xz, Vector2(DAIS.x, DAIS.z))
	set_seal_press(0.)

func set_seal_press(amount:float) -> void:
	if not public_seal: return
	var t:=clampf(amount,0,1)
	if sealed:
		public_seal.position=DAIS+Vector3(-.98,.53,.38)
	else:
		public_seal.position=DAIS+Vector3(0,lerpf(.978,.859,t),0)
	if _seal_party:
		for id:String in ["delegate_wang","delegate_hu","wang","delegate_ci","delegate_qing"]:
			_seek_pose(_rigs[id],&"share_seal",t)

func _seek_pose(rig:FieldNpcRig,clip:StringName,t:float) -> void:
	if not rig or not rig.has_pose(clip): return
	var anim:=rig.player()
	if anim.current_animation!=clip or rig.pose!=clip: rig.set_pose(clip,true)
	anim.speed_scale=0.
	anim.seek(anim.get_animation(clip).length*clampf(t,0,.9999),true)

func set_progress(record:Dictionary,animate:=false) -> void:
	if not _built: return
	relic_mask=int(record.get("relic_mask",0))
	sealed=bool(record.get("done",false))
	var answered:=0
	for i in 8:
		var placed:=bool(relic_mask & (1<<i))
		relics[i].visible=placed
		_labels[i].visible=placed
	for i in 4:
		if (relic_mask & (3<<(i*2)))==(3<<(i*2)): answered+=1
	basin.set_progress(answered,sealed,animate)
	seal_mark.visible=sealed
	set_seal_press(0.)

func _make_epilogue() -> void:
	var landscape:=_group(_country,"VillageLandmarks",Vector3.ZERO)
	_box(landscape,Vector3(48,-.31,-9),Vector3(112,.46,38),_palette.grass)
	_box(landscape,Vector3(49,-.085,.38),Vector3(112,.074,2.85),_palette.stone)
	var landmarks := [["market","塔边市场",19.,-8.3],["academy","青山学堂",32.,-6.3],
		["youth_home","龙坞里青年社",45.6,-7.1],["library","融设计图书馆",59.2,-8.7],
		["school","青山自然学校",71.2,-7.4],["visitor","访客中心",84.,-7.1]]
	for site:Array in landmarks:
		var building:=_model(landscape,site[0],String(site[0]).capitalize(),Vector3(site[2],-.071,site[3]))
		if site[0]=="library":
			building.scale=Vector3.ONE*.68
			building.rotation.y=-.83
		var sign_at:=Vector3(site[2],.80,-2.08)
		_box(landscape,sign_at,Vector3(2.51,.49,.12),_palette.dark)
		_label(landscape,site[1],sign_at+Vector3(0,.012,.069),.0035,Color("#f5e3bd"))
		for x in [-.97,.97]:
			_rod(landscape,sign_at+Vector3(x,-1.18,0),sign_at+Vector3(x,.28,0),.045,_palette.wood)
	for i in 10:
		var at:=Vector3(9.0+i*8.7,-.09,-12.4-2.6*cos(i*.98))
		var tree:=_model(landscape,"old_camphor","VillageCamphor%d"%i,at,.48+.11*sin(i*.51))
		tree.rotation.y=1.76*i
	for i in 7:
		var tree:=_model(landscape,"old_camphor","Hedgerow%d"%i,Vector3(10.2+i*12.0,-.06,-2.70),.32)
		tree.rotation.y=i*1.83
	_model(_country,"dam","QingshanReservoirDam",Vector3(107,-2.38,-20.9),.90)
	for shore_spec:Array in [[Vector3(111.8,-.10,-2.5),Vector3(1.59,1.32,1.25)],[Vector3(91.8,-.08,-8.33),Vector3(1.38,1.21,1.23)],[Vector3(102,.01,-15.8),Vector3(3.1,1.95,1.48)],[Vector3(104.8,-.13,2.1),Vector3(1.52,.72,.82)]]:
		var shore:=_model(_country,"spring_shore","NorthSlopeShore",shore_spec[0])
		shore.scale=shore_spec[1]
	_model(_country,"moso_grove","NorthSlopeBamboo",Vector3(112.49,-.18,-2.8),.79)
	var woodland:=_model(_country,"moso_grove","WestBankBamboo",Vector3(91.8,-.19,-8.33),.63)
	woodland.rotation.y=-.74
	var reservoir:=ShaderMaterial.new()
	reservoir.shader=preload("res://tasks/five_villages_river/reservoir.gdshader")
	_palette["reservoir"]=reservoir
	_box(_country,Vector3(105,-.16,-13.3),Vector3(32,.305,27),reservoir)
	_make_tea_shelter()
	_make_raindrop()

func _hills(parent:Node3D) -> void:
	for row in 2:
		var strip:=SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ridge_mat:=ShaderMaterial.new()
		ridge_mat.shader=preload("res://tasks/five_villages_river/spring_ridge.gdshader")
		ridge_mat.set_shader_parameter("canopy",preload("res://assets/textures/qingshan/forestFloor.webp"))
		ridge_mat.set_shader_parameter("mist",.72 if row==0 else .38)
		strip.set_material(ridge_mat)
		for x in range(-48,161):
			for k in [0,1,2,2,1,3]:
				var xx:float=x+(k%2)
				var base:bool=k>1
				var ridge:float=6.13+2.5*sin(xx*.081+.53*row)+2.02*sin(xx*.145+row*2.7)+.31*sin(xx*1.26+row)+.18*sin(xx*3.72)
				var zz:float=-34.-(1.-row)*15.-1.6*cos(xx*.14)
				strip.add_vertex(Vector3(xx,-1.0 if base else ridge+(1-row)*2.7,zz+(12 if base else 0)))
		strip.generate_normals()
		var shape:=MeshInstance3D.new()
		shape.name="EasternRidge%d"%row
		shape.mesh=strip.commit()
		parent.add_child(shape)

func _make_tea_shelter() -> void:
	var hut:=_group(_country,"KangboTeaShelter",TEA)
	_box(hut,Vector3(0,-.063,.23),Vector3(5.14,.158,2.58),_palette.wood)
	for x in [-2.21,2.21]:
		for z in [-.91,1.15]:
			_rod(hut,Vector3(x,0,z),Vector3(x,2.43,z),.064,_palette.bamboo,.053)
		_rod(hut,Vector3(x,2.37,-1.19),Vector3(x,2.44,1.43),.063,_palette.dark)
	var roof:=_box(hut,Vector3(0,2.50,0),Vector3(5.22,.134,3.08),_palette.wood)
	roof.rotation.x=-.080
	for i in 32:
		var xx:float=-2.49+i*.16
		_rod(hut,Vector3(xx,2.38,-1.48),Vector3(xx,2.61,1.50),.034,_palette.bamboo,.027)
	_rod(hut,Vector3(-2.21,.52,-.91),Vector3(2.21,.52,-.91),.050,_palette.bamboo)
	var board_at:=Vector3(-.96,1.44,-.48)
	_box(hut,board_at,Vector3(.91,.32,.044),_palette.dark)
	for x in [-.34,.34]:
		_rod(hut,board_at+Vector3(x,.13,0),Vector3(board_at.x+x,2.44,-.48),.007,_palette.bamboo)
	_label(hut,"北坡茶棚",board_at+Vector3(0,.008,.026),.0028,Color("#e8d8b1"))
	_table(hut,Vector3(0,0,-.08),.56,.437,.44)
	_table(hut,Vector3(.90,0,.10),.80,.64,.67)
	_rod(hut,Vector3(.87,.66,.03),Vector3(.87,.91,.03),.093,_palette.jade,.078,24)
	_rod(hut,Vector3(.87,.92,.03),Vector3(.87,.95,.03),.083,_palette.dark,.055,24)
	_face(hut,"TeaLabel",Vector3(.87,.794,.119),Vector2(.11,.10),_palette.paper)
	_label(hut,"春 茶",Vector3(.87,.797,.122),.00069,Color("#4e503f"))
	var old_man:=_model(hut,"kangbo","Kangbo2035",Vector3(0,.025,0))
	_tea_rig=FieldNpcRig.new(old_man)
	_seek_pose(_tea_rig,&"last_sip",0.0)
	_hand=old_man.find_children("*","Skeleton3D",true,false)[0]
	_finger=_hand.find_bone("finger2-1.R")
	_cup=Node3D.new()
	_cup.name="MendedCeramicTeacup"
	hut.add_child(_cup)
	_rod(_cup,Vector3.ZERO,Vector3.UP*.073,.039,_palette.jade,.068,28)
	_rod(_cup,Vector3.UP*.073,Vector3.UP*.076,.061,_palette.tea,.061,28)
	for i in 18:
		var a:=TAU*i/18.
		var b:=TAU*(i+1)/18.
		_rod(_cup,Vector3(.066*cos(a),.075,.066*sin(a)),Vector3(.066*cos(b),.075,.066*sin(b)),.0017,_palette.gold)
	var crack:=[Vector3(-.017,.005,.035),Vector3(.005,.025,.050),Vector3(-.004,.049,.058),Vector3(.014,.073,.064)]
	for i in 3: _rod(_cup,crack[i],crack[i+1],.0025,_palette.gold)

func _make_raindrop() -> void:
	var branch:=_group(_country,"LastSpringRain",LEAF)
	_rod(branch,Vector3(-1.28,.54,-.38),Vector3(-.38,.18,-.09),.034,_palette.bamboo,.016)
	_rod(branch,Vector3(-.38,.18,-.09),Vector3(.28,.03,-.04),.016,_palette.leaf,.006)
	_leaf(branch,Vector3(-.34,.153,-.08),Vector3(.64,-.18,.11),.076)
	_leaf(branch,Vector3(-.54,.23,-.09),Vector3(-.44,-.15,.31),.067)
	_leaf(branch,Vector3(-.27,.16,-.09),Vector3(.25,.013,-.33),.057)
	_leaf(branch,Vector3(-.65,.26,-.14),Vector3(-.32,-.18,-.33),.067)
	_leaf(branch,Vector3(.13,.049,-.059),Vector3(.30,-.17,-.18),.046)
	var bead:=SphereMesh.new()
	bead.radius=.034
	bead.height=.078
	var glaze:=_tone("#9dbab3",.085,.20)
	glaze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glaze.albedo_color.a=.81
	_rain_drop=_mesh(_country,bead,LEAF,glaze)
	var glint:=SphereMesh.new()
	glint.radius=.007
	glint.height=.012
	_mesh(_rain_drop,glint,Vector3(-.011,.012,.029),_palette.pale)
	var ring:=TorusMesh.new()
	ring.inner_radius=.232
	ring.outer_radius=.244
	ring.rings=36
	ring.ring_segments=5
	_ripple=_mesh(_country,ring,LEAF+Vector3(.30, -1.419,.03),_palette.pale)
	_ripple.scale=Vector3(1,.13,1)
	var rain_mesh:=CylinderMesh.new()
	rain_mesh.height=.124
	rain_mesh.top_radius=.0013
	rain_mesh.bottom_radius=.0014
	rain_mesh.radial_segments=4
	rain_mesh.rings=1
	var drops:=MultiMesh.new()
	drops.transform_format=MultiMesh.TRANSFORM_3D
	drops.mesh=rain_mesh
	drops.instance_count=102
	var rng:=RandomNumberGenerator.new()
	rng.seed=203513
	for i in drops.instance_count:
		drops.set_instance_transform(i,Transform3D(Basis(Vector3.FORWARD,.13),Vector3(rng.randf_range(-3,3),rng.randf_range(.0,4.),rng.randf_range(-3.8,.6))))
	_rain=MultiMeshInstance3D.new()
	_rain.multimesh=drops
	_rain.material_override=_palette.pale
	_rain.position=Vector3(98,.1,-1)
	_country.add_child(_rain)

func _leaf(parent:Node3D,at:Vector3,dir:Vector3,width:float) -> void:
	var side:=Vector3(-dir.z,0,dir.x).normalized()*width
	var mid:=at+dir*.46
	var fold:=mid+Vector3.UP*width*.32
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint:StandardMaterial3D=_palette.leaf
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	for p:Vector3 in [at,mid+side,fold,mid+side,at+dir,fold,fold,at+dir,mid-side,at,fold,mid-side]:
		strip.add_vertex(p)
	strip.generate_normals()
	_mesh(parent,strip.commit(),Vector3.ZERO,paint)
	_rod(parent,at,fold,.0025,_palette.vein,.0018,5)
	_rod(parent,fold,at+dir,.0018,_palette.vein,.0007,5)

func epilogue_eye(t:float) -> Vector3: return _travel(CAMERA,t)
func epilogue_look(t:float) -> Vector3: return _travel(LOOK,t)

func _travel(path:Array,t:float) -> Vector3:
	t=clampf(t,0,1)
	for i in range(TRACK.size()-1):
		if t<=TRACK[i+1]:
			var u:float=inverse_lerp(TRACK[i],TRACK[i+1],t)
			var origin:Vector3=path[i]
			# Cubic Hermite segments respect non-uniform chapter timing during the macro lens passage.
			var next:Vector3=path[i+1]
			var l:int=maxi(i-1,0)
			var r:int=mini(i+2,TRACK.size()-1)
			var da:Vector3=(path[i+1]-path[l])/(TRACK[i+1]-TRACK[l])*(TRACK[i+1]-TRACK[i])
			var db:Vector3=(path[r]-path[i])/(TRACK[r]-TRACK[i])*(TRACK[i+1]-TRACK[i])
			return origin*(2*u*u*u-3*u*u+1)+da*(u*u*u-2*u*u+u)+next*(-2*u*u*u+3*u*u)+db*(u*u*u-u*u)
	return path.back()

func set_epilogue(t:float) -> void:
	if _country.get_child_count()==0: _make_epilogue()
	epilogue_active=true
	epilogue_progress=clampf(t,0,1)
	_country.show()
	_people.visible=t<.16
	_stage.visible=t<.16
	_palette.reservoir.set_shader_parameter("spring_time",t*18.)
	var slide:=smoothstep(.77,.837,t)
	var fall:=smoothstep(.84,.888,t)
	_rain_drop.position=LEAF+Vector3(lerpf(-.29,.30,slide),lerpf(.178,-.035,slide)-1.375*fall,lerpf(-.075,.03,slide))
	_rain_drop.visible=t>=.70 and t<.889
	_ripple.visible=t>=.886 and t<.925
	var spread:=lerpf(.12,2.15,smoothstep(.886,.925,t))
	_ripple.scale=Vector3(spread,.12,spread)
	_rain.visible=t>=.71 and t<.925 and not EntryPreferences.reduced_motion
	_rain.position.y=.12-fmod(t*22.,1.15)
	if t>=.916:
		var sip:=smoothstep(.924,1.,t)
		_seek_pose(_tea_rig,&"last_sip",sip)
		_cup.global_position=_hand.to_global(_hand.get_bone_global_pose(_finger).origin)+Vector3(.016,-.022,.013)
		_cup.rotation.x=-.20*sin(sip*PI)
		_cup.rotation.z=-.09*sin(sip*PI)

func end_epilogue() -> void:
	epilogue_active=false
	epilogue_progress=0.
	_country.hide()
	_stage.show()
	_people.show()

func _table(parent:Node3D,at:Vector3,width:float,height:float,depth:float) -> void:
	_box(parent,at+Vector3.UP*(height-.041),Vector3(width,.082,depth),_palette.wood)
	for sx in [-1,1]:
		for sz in [-1,1]:
			_box(parent,at+Vector3(sx*(width*.5-.078),height*.48,sz*(depth*.5-.067)),Vector3(.071,height*.96,.071),_palette.dark)

func _printed(id:String,transparent:=false) -> StandardMaterial3D:
	var paper:=StandardMaterial3D.new()
	paper.albedo_texture=load(PACK+id+".webp")
	paper.roughness=.95
	paper.metallic_specular=.071
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if transparent: paper.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return paper

func _model(parent:Node3D,asset:String,id:String,at:Vector3,factor:=1.) -> Node3D:
	var pack:=load(PACK+asset+".glb") as PackedScene
	var instance:=pack.instantiate() as Node3D
	instance.name=id
	instance.position=at
	instance.scale=Vector3.ONE*factor
	parent.add_child(instance)
	return instance

func _group(parent:Node3D,id:String,at:Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = id
	n.position = at
	parent.add_child(n)
	return n

func _tone(hex:String,roughness:=.91,metallic:=0.) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(hex)
	paint.roughness = roughness
	paint.metallic = metallic
	return paint

func _mesh(parent:Node3D,shape:Mesh,at:Vector3,mat:Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part


func _box(parent:Node3D,at:Vector3,size:Vector3,mat:Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent,shape,at,mat)


func _face(parent:Node3D,id:String,at:Vector3,size:Vector2,mat:Material) -> MeshInstance3D:
	var shape := QuadMesh.new()
	shape.size = size
	var part := _mesh(parent,shape,at,mat)
	part.name = id
	return part


func _rod(parent:Node3D,a:Vector3,b:Vector3,r:float,mat:Material,top:float=-1.,sides:int=12) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.height = a.distance_to(b)
	shape.rings = 1
	shape.radial_segments = sides
	shape.top_radius = top if top>0 else r
	shape.bottom_radius = r
	var part := _mesh(parent,shape,(a+b)*.5,mat)
	part.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return part


func _label(parent:Node3D,s:String,at:Vector3,size:float,ink:Color) -> Label3D:
	var label := Label3D.new()
	label.text = s
	label.font = FONT
	label.pixel_size = size
	label.font_size = 45
	label.modulate = ink
	label.position = at
	label.outline_size = 0
	parent.add_child(label)
	return label
