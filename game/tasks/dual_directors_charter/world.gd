extends Node3D

const ACADEMY := preload("res://tasks/dual_directors_charter/assets/academy.glb")
const BANK := preload("res://tasks/dual_directors_charter/assets/stone_steps.glb")
const DAM := preload("res://tasks/dual_directors_charter/assets/dam.glb")
const BUS := preload("res://tasks/dual_directors_charter/assets/field_shuttle.glb")
const COLONY := preload("res://tasks/dual_directors_charter/firefly_colony.tscn")
const CHEN := preload("res://tasks/dual_directors_charter/assets/chen.glb")
const PRINCIPAL := preload("res://tasks/dual_directors_charter/assets/principal.glb")
const DESIGNER := preload("res://tasks/dual_directors_charter/assets/designer.glb")
const ZHOU := preload("res://tasks/dual_directors_charter/assets/zhou.glb")
const AJIE := preload("res://tasks/dual_directors_charter/assets/ajie.glb")
const GUIDE := preload("res://tasks/dual_directors_charter/assets/guide.glb")
const PUPIL := preload("res://tasks/dual_directors_charter/assets/pupil.glb")
const EXPANSION := preload("res://tasks/dual_directors_charter/assets/expansion_map.webp")
const MANDATES := [preload("res://tasks/dual_directors_charter/assets/mandate_0.webp"),preload("res://tasks/dual_directors_charter/assets/mandate_1.webp")]
const MARKS := [preload("res://tasks/dual_directors_charter/assets/imprint_0.webp"),preload("res://tasks/dual_directors_charter/assets/imprint_1.webp")]
const LIVERY := preload("res://tasks/dual_directors_charter/assets/bus_livery.webp")
const TRAIL_SIGN := preload("res://tasks/dual_directors_charter/assets/trail_sign.webp")
const RIVER := preload("res://tasks/dual_directors_charter/moon_creek.gdshader")
const RIDGE := preload("res://tasks/dual_directors_charter/forested_ridge.gdshader")
const FOREST := preload("res://assets/textures/qingshan/forestFloor.webp")
const FONT := preload("res://assets/fonts/village_print.otf")
const DUSK := preload("res://components/field_env/env_summer_dusk.tscn")
const NIGHT := preload("res://components/field_env/env_rainy_night.tscn")
const STANDS := {"map":Vector3(-4.51,0,2.87),"charter":Vector3(.54,0,2.89),"bus":Vector3(9.12,0,2.32),
	"trail":Vector3(-7.89,0,5.02),"watch":Vector3(-3.07,0,1.53)}
const MAP_AT := Vector3(-4.60,1.225,1.26)
const BOOK_X := [-0.06,1.05]
const STAMP_X := [-.80,1.78]
const BUS_AT := Vector3(7.55,0,-.02)
const ARRIVAL := Vector3(-10.15,0,3.18)
const WATCH_AT := Vector3(-3.05,.99,-.09)
const LAMPS := [Vector3(-3.63,.910,-.036),Vector3(-2.50,.988,-.052)]

var phase_two_expanded := false
var seal_mask := 0
var directors_signed := false
var valley_active := false
var lights_off := false
var watch_elapsed := 0.0
var watch_complete := false
var bus_open := false
var _built := false
var _record: Dictionary = {}
var _campus := Node3D.new()
var _valley := Node3D.new()
var _school_people := Node3D.new()
var _creek_people := Node3D.new()
var _palette: Dictionary = {}
var _creek_material := ShaderMaterial.new()
var _day: Environment
var _night: Environment
var _environment: WorldEnvironment
var _key: DirectionalLight3D
var _fill: DirectionalLight3D
var _map_tag: Label3D
var _seals: Array[Node3D] = []
var _imprints: Array[Node3D] = []
var _sheets: Array[Node3D] = []
var _doors: Array[Node3D] = []
var _rigs: Array[FieldNpcRig] = []
var _dispatchers: Array[Node3D] = []
var _colony: Node3D
var _field_light := SpotLight3D.new()
var _phone_glow: OmniLight3D
var _arrival_glow: OmniLight3D
var _screen: MeshInstance3D
var _flash_lens: MeshInstance3D
var _bus_tween: Tween
var _bus_slide := 0.0


func approach(id: String) -> Vector3: return STANDS[id]


func anchor(id: String) -> Vector3:
	match id:
		"map": return MAP_AT
		"charter": return Vector3(.50,1.17,1.32)
		"bus": return BUS_AT+Vector3(1.56,1.20,1.071)
		"trail": return Vector3(-7.03,1.28,3.12)
	return WATCH_AT


func focus_eye(id: String) -> Vector3:
	match id:
		"map": return Vector3(-4.38,2.04,3.73)
		"charter": return Vector3(0.96,2.12,4.68)
		"bus": return Vector3(9.54,1.73,6.35)
		"ride": return (ARRIVAL if valley_active else BUS_AT)+Vector3(-1.68,1.53,.00)
		"trail": return Vector3(-7.20,1.57,6.43)
		"watch": return Vector3(-2.70,1.56,2.95)
		"swarm": return Vector3(-2.45,1.38,2.17)
	return Vector3(0,2,4)


func focus_look(id: String) -> Vector3:
	match id:
		"map": return Vector3(-4.30,1.19,1.18)
		"charter": return Vector3(0.96,1.12,1.24)
		"bus": return Vector3(7.55,1.20,.10)
		"ride": return (ARRIVAL if valley_active else BUS_AT)+Vector3(1.74,1.39,-.04)
		"trail": return Vector3(-7.61,1.15,3.19)
		"watch": return Vector3(-2.86,.92,-1.58)
		"swarm": return Vector3(-3.32,1.22,-5.37)
	return Vector3.ZERO


func walkable(x: float,z: float) -> bool:
	if valley_active:
		if x < -14.8 or x > 8.5 or z < -.22 or z > 7.35: return false
		if absf(x-ARRIVAL.x)<2.76 and absf(z-ARRIVAL.z)<1.14:
			return _bus_floor_access(x-ARRIVAL.x,z-ARRIVAL.z,true)
		return not (x>-5.19 and x<-1.16 and z<.47)
	if x < -10.4 or x > 13.8 or z < -1.80 or z > 7.22: return false
	if absf(x-BUS_AT.x)<2.76 and absf(z-BUS_AT.z)<1.14: return _bus_floor_access(x-BUS_AT.x,z-BUS_AT.z,bus_open)
	if x>=-6.17 and x<=-2.85 and z<1.97: return false
	if x>=-1.30 and x<=2.43 and z<2.03: return false
	return z>=.10


func _bus_floor_access(x: float,z: float,open: bool) -> bool:
	if not open: return false
	return (x>1.13 and x<2.00 and z>=-.07) or (absf(z)<.26 and x> -2.13 and x<2.04)


func ground_height(x: float,z: float) -> float:
	var origin := ARRIVAL if valley_active else BUS_AT
	var xx := x-origin.x
	var zz := z-origin.z
	if absf(xx)>2.54 or zz<-.93 or zz>1.22: return 0.
	if xx>1.10 and xx<2.01 and zz>.48: return clampf((1.24-zz)*.85,0,.63)
	return .65


func map_center() -> Vector3: return MAP_AT
func seal_center(i: int) -> Vector3: return Vector3(STAMP_X[clampi(i,0,1)],1.02,1.48)
func bus_center() -> Vector3: return (ARRIVAL if valley_active else BUS_AT)+Vector3(1.56,1.07,1.07)
func watch_center() -> Vector3: return WATCH_AT
func light_center(i: int) -> Vector3: return LAMPS[clampi(i,0,1)]


func _ready() -> void:
	var rig := DUSK.instantiate()
	add_child(rig)
	_environment = rig.get_node("WorldEnvironment")
	_day = _environment.environment.duplicate() as Environment
	_day.background_energy_multiplier = .62
	_day.ambient_light_energy = .54
	_day.sky = _day.sky.duplicate() as Sky
	var sky := _day.sky.sky_material.duplicate() as ShaderMaterial
	sky.set_shader_parameter("dusk",.66)
	_day.sky.sky_material = sky
	_key = rig.get_node("DuskSun")
	_fill = rig.get_node("CoolTwilightFill")
	var night := NIGHT.instantiate()
	_night = night.get_node("WorldEnvironment").environment.duplicate() as Environment
	_night.background_energy_multiplier = .115
	_night.ambient_light_color = Color("#526778")
	_night.ambient_light_energy = .37
	_night.fog_light_color = Color("#30424d")
	_night.fog_density = .010
	night.free()
	_palette = {"wood":FieldPropKit.qingshan_pbr("timber",Color("#a18a6d"),.92,Vector3.ONE*1.33),
		"darkwood":FieldPropKit.qingshan_pbr("timber",Color("#77614d"),.94,Vector3.ONE*1.06),
		"stone":FieldPropKit.qingshan_pbr("paving",Color("#a9a695"),.92,Vector3.ONE*.83),
		"mud":FieldPropKit.qingshan_pbr("footpath",Color("#7c8066"),.91,Vector3.ONE*.69),
		"moss":FieldPropKit.qingshan_pbr("footpath",Color("#627658"),.92,Vector3.ONE*.79),
		"paper":_tone("#e3d1a8"),"ink":_tone("#363e3b"),"green":_tone("#54735d"),"red":_tone("#954f43"),
		"brass":_tone("#ab8e65",.45,.43),"iron":_tone("#5f716c",.55,.38),
		"linen":_tone("#c2b08c"),"glow":_tone("#ffe0a5"),"screen":_tone("#aac7b9"),"closed":_tone("#3b4645")}
	_palette.glow.emission_enabled = true
	_palette.glow.emission = Color("#ffc881")
	_palette.glow.emission_energy_multiplier = 1.30
	_palette.screen.emission_enabled = true
	_palette.screen.emission = Color("#9fb9b0")
	_palette.screen.emission_energy_multiplier = .65
	_campus.name = "CouncilYard"
	_valley.name = "StoneStepValley"
	add_child(_campus)
	add_child(_valley)
	_school_people.name = "People"
	_creek_people.name = "People"
	_campus.add_child(_school_people)
	_valley.add_child(_creek_people)
	_make_campus()
	_make_valley()
	_built = true
	set_progress(_record)
	set_valley(valley_active)


func _make_campus() -> void:
	_box(_campus,Vector3(0,-.16,0),Vector3(94,.25,90),_palette.mud)
	_model(ACADEMY,_campus,"AcademyUmbrellas",Vector3(8.00,-.097,-6.26),.67)
	_table(_campus,-4.51,1.24,3.08,.86,1.14)
	_table(_campus,.56,1.30,3.45,.86,1.18)
	var atlas := _group(_campus,"PhaseTwoPlan",MAP_AT)
	atlas.rotation.x = deg_to_rad(-56)
	_box(atlas,Vector3(0,0,-.026),Vector3(1.77,1.22,.051),_palette.darkwood)
	_face(atlas,"CatchmentMap",Vector3(0,0,.005),Vector2(1.72,1.18),_print(EXPANSION))
	_map_tag = _label(atlas,"二期核定",Vector3(.48,-.34,.017),.00224,Color("#a64634"))
	_map_tag.rotation.z = -.12
	for i in 2:
		var sheet := _group(_campus,["EnvironmentCharter","AestheticsCharter"][i],Vector3(BOOK_X[i],1.113,1.25))
		sheet.rotation.x = deg_to_rad(-55)
		_sheets.append(sheet)
		_box(sheet,Vector3(0,0,-.018),Vector3(.995,.823,.037),_palette.darkwood)
		_face(sheet,"Mandate",Vector3(0,0,.004),Vector2(.954,.791),_print(MANDATES[i]))
		var ink := _print(MARKS[i])
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mark := _face(sheet,"SignedImpression",Vector3(.207,-.207,.013),Vector2(.283,.210),ink)
		mark.rotation.z = -.12 if i==0 else .11
		_imprints.append(mark)
		var stamp := _group(_campus,["EnvironmentSeal","AestheticsSeal"][i],_stamp_rest(i))
		var color: Material = _palette.green if i==0 else _palette.red
		_box(stamp,Vector3(0,.032,0),Vector3(.25,.064,.230),_palette.darkwood)
		_box(stamp,Vector3(0,.076,0),Vector3(.215,.030,.195),_palette.brass)
		_rod(stamp,Vector3(0,.09,0),Vector3(0,.222,0),.066,color,.042,18)
		_rod(stamp,Vector3(0,.220,0),Vector3(0,.272,0),.054,color,.072,18)
		_rod(stamp,Vector3(0,.272,0),Vector3(0,.288,0),.042,_palette.brass,.022,18)
		_box(stamp,Vector3(0,.010,0),Vector3(.242,.012,.222),_palette.red)
		_seals.append(stamp)
		var tag := _label(_campus,["环境顾问印","美学顾问印"][i],Vector3(STAMP_X[i],.874,1.75),.00138,Color("#f4dcaf"))
		tag.rotation.x = deg_to_rad(-65)
	# Warm ribbons are confined to the academy. There are no artificial fixtures in the firefly bed.
	for i in 9:
		var x := -6.47+1.0*i
		var y := 2.52+.27*pow((i-4.)/4.,2)
		_rod(_campus,Vector3(x,y+.06,.32),Vector3(x,y-.035,.32),.008,_palette.ink)
		var globe := SphereMesh.new()
		globe.radius = .051
		globe.height = .123
		globe.radial_segments = 9
		globe.rings = 5
		_mesh(_campus,globe,Vector3(x,y-.08,.32),_palette.glow)
		if i<8:
			var next_y := 2.52+.27*pow((i-3.)/4.,2)
			_rod(_campus,Vector3(x,y+.06,.32),Vector3(x+1,next_y+.06,.32),.006,_palette.ink)
	for x in [-5.,.6]:
		_lamp(_campus,Vector3(x,2.53,1.16),Color("#ffd2a4"),.77,4.)
	_stage_bus(_campus,BUS_AT)
	_actor(CHEN,_school_people,"Chen",Vector3(-5.79,0,.472),18.)
	_actor(PRINCIPAL,_school_people,"EnvironmentAdvisor",Vector3(-.46,0,.443),14.)
	_actor(DESIGNER,_school_people,"AestheticAdvisor",Vector3(1.42,0,.426),-12.)
	_dispatchers.append(_actor(ZHOU,_school_people,"ZhouSao",Vector3(9.85,0,1.33),11.))
	_dispatchers.append(_actor(AJIE,_school_people,"Ajie",Vector3(5.15,0,1.33),14.))
	_actor(PUPIL,_school_people,"Passenger",BUS_AT+Vector3(-.55,.65,.51),90.,.80,&"seated_idle")


func _make_valley() -> void:
	var bank := _model(BANK,_valley,"Inlet",Vector3.ZERO,1)
	var hill := ShaderMaterial.new()
	hill.shader = RIDGE
	hill.set_shader_parameter("canopy",FOREST)
	hill.set_shader_parameter("night",true)
	for part in bank.find_children("*","MeshInstance3D",true,false):
		if String(part.name).begins_with("ReservoirRidge"):
			part.material_override = hill
		elif part.name in [&"Bank_Soil",&"Bank_Wet",&"Bank_Track"]: part.material_override = _palette.mud
		elif part.name in [&"Bank_Stone",&"Bank_Basalt"]: part.material_override = _palette.stone
		elif part.name == &"Bank_Moss": part.material_override = _palette.moss
	var dam := _model(DAM,_valley,"ReservoirDam",Vector3(0,-1.02,-20.9),.74)
	dam.rotation.y = PI
	_creek_material.shader = RIVER
	var water := PlaneMesh.new()
	water.size = Vector2(105,44)
	_mesh(_valley,water,Vector3(0,-.206,-17.1),_creek_material).name = "DarkCreek"
	_colony = COLONY.instantiate() as Node3D
	_colony.name = "FireflyColony"
	_colony.position = Vector3(-3.04,-.09,-4.57)
	_valley.add_child(_colony)
	_stage_bus(_valley,ARRIVAL)
	_actor(GUIDE,_creek_people,"Guide",Vector3(-6.62,0,3.12),7.,1.,&"talk")
	# The shielded courtesy light belongs to the loading bay and goes out with the visitors' lights.
	_arrival_glow = _lamp(_valley,Vector3(-7.43,1.82,4.37),Color("#f2c79a"),.82,3.35)
	# A cedar boardwalk, a low boundary rail and a few field lights resting on the visitor's rail.
	for n in 29:
		var t := n/28.0
		var x := lerpf(-8.48,-3.12,t)
		var z := lerpf(4.75,.97,t)+.36*sin(PI*t)
		var plank := _box(_valley,Vector3(x,-.002,z),Vector3(.296,.06,.96),_palette.wood)
		plank.rotation.y = .59
	for i in 16:
		_box(_valley,Vector3(-4.88+i*.229,.022,.54),Vector3(.221,.065,1.07),_palette.darkwood)
	for x in [-4.91,-3.10,-1.42]:
		_rod(_valley,Vector3(x,-.08,-.09),Vector3(x,.8,-.09),.05,_palette.wood)
	_box(_valley,Vector3(-3.17,.786,-.08),Vector3(3.66,.109,.17),_palette.wood)
	for x in [-7.76,-6.70]:
		_rod(_valley,Vector3(x,-.08,2.59),Vector3(x,1.66,2.59),.042,_palette.darkwood)
	var sign_pos := Vector3(-7.22,1.48,2.59)
	_box(_valley,sign_pos,Vector3(1.25,.481,.075),_palette.darkwood)
	_face(_valley,"DarkTrail",sign_pos+Vector3(0,0,.041),Vector2(1.19,.433),_print(TRAIL_SIGN))
	var torch := _group(_valley,"Flashlight",LAMPS[0])
	_rod(torch,Vector3(-.116,0,.03),Vector3(.085,0,-.027),.039,_palette.iron,.042,16)
	_rod(torch,Vector3(.065,0,-.020),Vector3(.141,0,-.047),.045,_palette.ink,.064,18)
	_flash_lens = _rod(torch,Vector3(.14,0,-.046),Vector3(.144,0,-.048),.058,_palette.screen,.058,18)
	_box(torch,Vector3(0,.041,.007),Vector3(.044,.013,.031),_palette.green)
	var display := _group(_valley,"VisitorPhone",LAMPS[1])
	display.rotation.x = deg_to_rad(-32)
	_box(display,Vector3(0,0,-.016),Vector3(.163,.271,.022),_palette.brass)
	_box(display,Vector3(0,0,-.012),Vector3(.151,.259,.020),_palette.ink)
	_screen = _face(display,"Screen",Vector3(0,0,.001),Vector2(.132,.230),_palette.screen)
	_field_light.name = "PocketTorch"
	_field_light.position = LAMPS[0]+Vector3(0,.084,0)
	_field_light.light_color = Color("#e1dcc2")
	_field_light.light_energy = 1.65
	_field_light.spot_range = 9.
	_field_light.spot_angle = 22.
	_valley.add_child(_field_light)
	_field_light.look_at(Vector3(-3.22,.03,-3.5),Vector3.UP)
	_phone_glow = _lamp(_valley,LAMPS[1]+Vector3.UP*.10,Color("#c1d7d0"),.38,1.8)


func _stage_bus(parent: Node3D,origin: Vector3) -> void:
	var vehicle := _model(BUS,parent,"FieldShuttle",origin,1.)
	var door := vehicle.find_child("SlidingDoor",true,false) as Node3D
	_doors.append(door)
	if parent == _valley: door.position = Vector3(-.91,0,.078)
	var glass := _tone("#687f80",.32,.09)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = .60
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part in vehicle.find_children("*","MeshInstance3D",true,false):
		if String(part.name).ends_with("_Glass"): part.material_override = glass
	# The livery is fitted to the broad, unbroken panel behind the entry leaf.
	var livery := _print(LIVERY)
	_face(vehicle,"InkWashRoute",Vector3(-.69,.847,1.042),Vector2(3.24,.55),livery)
	var far := _face(vehicle,"OppositeLivery",Vector3(-.18,.847,-1.043),Vector2(4.24,.55),livery)
	far.rotation.y = PI
	var dash := _label(vehicle,"青山共乘",Vector3(2.54,1.901,.025),.00296,Color("#f3db9b"))
	dash.rotation.y = PI/2
	dash.double_sided = false
	var next_stop := _label(vehicle,"下一站　石扶梯",Vector3(2.33,1.940,.005),.00209,Color("#eddaaa"))
	next_stop.rotation.y = -PI/2
	next_stop.double_sided = false
	var rear := _label(vehicle,"保持安静　·　研学共乘",Vector3(-2.558,1.38,0),.00177,Color("#e8d6a7"))
	rear.rotation.y = -PI/2


func _table(parent:Node3D,x:float,z:float,width:float,height:float,depth:float) -> void:
	for i in 5:
		_box(parent,Vector3(x,height-.031,z+(i-2)*depth/5.),Vector3(width,.062,depth/5.-.005),_palette.wood)
	for s in [-1,1]:
		for t in [-1,1]:
			_box(parent,Vector3(x+s*(width/2.-.15),height*.465,z+t*(depth/2.-.12)),Vector3(.089,height*.93,.095),_palette.darkwood)
		_box(parent,Vector3(x,height-.116,z+s*(depth/2.-.05)),Vector3(width-.12,.142,.062),_palette.darkwood)


func _actor(packed:PackedScene,parent:Node3D,id:String,at:Vector3,yaw:float,scale_factor:=1.,pose:=&"idle") -> Node3D:
	var person := _model(packed,parent,id,at,scale_factor)
	person.rotation_degrees.y = yaw
	_rigs.append(FieldNpcRig.new(person,pose,_rigs.size()*.135))
	return person


func _stamp_rest(i: int) -> Vector3:
	return Vector3(STAMP_X[i],.870,1.47)


func set_progress(record:Dictionary,_animate:=false) -> void:
	_record = record.duplicate()
	if not _built:return
	phase_two_expanded = bool(record.get("phase_two_expanded",false))
	directors_signed = bool(record.get("directors_signed",false))
	seal_mask = int(record.get("seal_mask",3 if directors_signed else 0))
	_map_tag.visible = phase_two_expanded
	for i in 2:
		_imprints[i].visible = bool(seal_mask&(1<<i))
		set_seal_press(i,0)


func set_seal_press(i:int,value:float) -> void:
	if not _built:return
	var idx := clampi(i,0,1)
	var amount := 0.0 if EntryPreferences.reduced_motion else clampf(value,0,1)
	var seal := _seals[idx]
	var at := _sheets[idx].to_global(Vector3(.208,-.208,.023))
	seal.position = _stamp_rest(idx).lerp(at,smoothstep(0.,.82,amount))+Vector3.UP*.21*sin(PI*amount)
	seal.rotation.x = lerpf(0.,deg_to_rad(35),amount)


func set_valley(active: bool) -> void:
	valley_active = active
	if not _built: return
	_campus.visible = not active
	_valley.visible = active
	_environment.environment = _night if active else _day
	_key.light_color = Color("#9bb0c2" if active else "#f1c59b")
	_key.light_energy = .15 if active else .56
	_fill.light_energy = .12 if active else .25
	_creek_material.set_shader_parameter("motion",0.0 if EntryPreferences.reduced_motion else 1.0)
	if active: set_watch(watch_elapsed,lights_off,watch_complete)
	else: _colony.call("set_watch",0.,false,false)


func set_bus_open(open:bool) -> void:
	bus_open = open
	if not _built:return
	if _bus_tween: _bus_tween.kill()
	var target := .91 if open else 0.
	if EntryPreferences.reduced_motion:
		_move_door(target)
	else:
		_bus_tween = create_tween()
		_bus_tween.tween_method(_move_door,_bus_slide,target,.29).set_trans(Tween.TRANS_SINE)


func _move_door(amount:float) -> void:
	_bus_slide = amount
	_doors[0].position = Vector3(-amount,0,.086*amount)
	_doors[1].position = Vector3(-.91,0,.078)


func set_watch(elapsed:float,off:bool,complete:bool) -> void:
	watch_elapsed = maxf(elapsed,0.)
	lights_off = off or complete
	watch_complete = complete
	if not _built: return
	_field_light.visible = not lights_off
	_phone_glow.visible = not lights_off
	_arrival_glow.visible = not lights_off
	_screen.material_override = _palette.closed if lights_off else _palette.screen
	_flash_lens.material_override = _palette.closed if lights_off else _palette.screen
	_colony.call("set_watch",watch_elapsed,lights_off and valley_active,watch_complete and valley_active)


func _lamp(parent:Node3D,at:Vector3,tint:Color,energy:float,reach:float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.17
	parent.add_child(lamp)
	return lamp


func _group(parent:Node3D,id:String,at:Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = id
	n.position = at
	parent.add_child(n)
	return n


func _model(packed:PackedScene,parent:Node3D,id:String,at:Vector3,factor:float) -> Node3D:
	var n := packed.instantiate() as Node3D
	n.name = id
	n.position = at
	n.scale = Vector3.ONE*factor
	parent.add_child(n)
	return n


func _tone(hex:String,roughness:=.91,metallic:=0.) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(hex)
	paint.roughness = roughness
	paint.metallic = metallic
	return paint


func _print(tex:Texture2D) -> StandardMaterial3D:
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = tex
	paper.roughness = .96
	paper.metallic_specular = .08
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return paper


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
