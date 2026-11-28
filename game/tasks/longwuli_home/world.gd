extends Node3D

const COOP := preload("res://tasks/longwuli_home/assets/youth_coop.glb")
const SCHOOL := preload("res://tasks/longwuli_home/assets/qingshan_school.glb")
const YARD := preload("res://tasks/longwuli_home/assets/supper_yard.glb")
const KANG := preload("res://tasks/longwuli_home/assets/kangbo.glb")
const MAKER := preload("res://tasks/longwuli_home/assets/maker.glb")
const LIPING := preload("res://tasks/longwuli_home/assets/liping.glb")
const JIANG := preload("res://tasks/longwuli_home/assets/jiang.glb")
const READER := preload("res://tasks/longwuli_home/assets/reader.glb")
const NEIGHBOR := preload("res://tasks/longwuli_home/assets/neighbor.glb")
const MANAGER :=  preload("res://tasks/longwuli_home/assets/manager.glb")
const FOOD := [preload("res://tasks/longwuli_home/assets/dish_bamboo.glb"),
	preload("res://tasks/longwuli_home/assets/dish_cakes.glb"),preload("res://tasks/longwuli_home/assets/dish_bread.glb"),
	preload("res://tasks/longwuli_home/assets/dish_tea.glb")]
const DISH_CARDS := preload("res://tasks/longwuli_home/assets/dish_cards.webp")
const POSTER_OLD := preload("res://tasks/longwuli_home/assets/poster_before.webp")
const POSTER_NEW := preload("res://tasks/longwuli_home/assets/poster_after.webp")
const OFFICE_LEDGER := preload("res://tasks/longwuli_home/assets/ledger.webp")
const COVENANT := preload("res://tasks/longwuli_home/assets/covenant.webp")
const APPOINTMENT := preload("res://tasks/longwuli_home/assets/appointment.webp")
const CLASSES := [preload("res://tasks/longwuli_home/assets/wednesday.webp"),preload("res://tasks/longwuli_home/assets/friday.webp")]
const FONT := preload("res://assets/fonts/village_print.otf")
const ENV := preload("res://components/field_env/env_summer_dusk.tscn")
const STANDS := {"terrace":Vector3(-12.35,0,2.83),"poster":Vector3(-9.52,0,2.78),"office":Vector3(.27,0,2.82),
	"dinner":Vector3(-5.55,0,3.87),"school":Vector3(9.09,0,3.37)}
const DESK_AT := Vector3(.005,1.009,1.32)
const POSTER_AT := Vector3(-9.50,1.27,1.143)
const SPEAKER_AT := Vector3(-11.77,1.002,1.59)
const MENU_X := [-7.22,-6.27,-5.31,-4.35]
const MENU_Z := [2.06,2.08,2.04,2.05]
const SIGN_AT := Vector3(-3.47,.981,2.042)
const CLASS_X := [8.093,8.95]
const LETTER_AT := Vector3(11.21,.988,1.225)

var friction_mask := 0
var dish_mask := 0
var course_mask := 0
var term_mask := 0
var history_heard := false
var dinner_shared := false
var hired := false
var _built := false
var _record: Dictionary = {}
var _palette: Dictionary = {}
var _people := Node3D.new()
var _cast: Array[Node3D] = []
var _rigs: Array[FieldNpcRig] = []
var _dishes := Node3D.new()
var _plates: Array[Node3D] = []
var _poster: MeshInstance3D
var _posters: Array[StandardMaterial3D] = []
var _cup := Node3D.new()
var _hand_skeleton: Skeleton3D
var _finger := -1
var _covenant: Node3D
var _terms: Array[MeshInstance3D] = []
var _slots: Array[Label3D] = []
var _letter := Node3D.new()
var _issued: Label3D
var _display := Node3D.new()
var _meal_lights := Node3D.new()
var _school_lights := Node3D.new()
var _key: DirectionalLight3D
var _environment: Environment
var _sky: ShaderMaterial
var _transition: Tween


func approach(id: String) -> Vector3:
	return STANDS[id]


func anchor(id: String) -> Vector3:
	match id:
		"terrace": return SPEAKER_AT
		"poster": return POSTER_AT
		"office": return DESK_AT
		"dinner": return Vector3(-5.57,1.04,2.09)
	return Vector3(8.58,1.20,1.04)


func focus_eye(id: String) -> Vector3:
	match id:
		"terrace": return Vector3(-12.12,1.53,3.37)
		"poster": return Vector3(-9.16,1.48,3.30)
		"office": return Vector3(.54,1.83,3.19)
		"dinner": return Vector3(-5.31,2.23,5.23)
		"feast": return Vector3(-5.64,2.15,5.64)
		"hire": return Vector3(11.60,1.53,3.37)
		"night_class": return Vector3(11.04,2.08,7.99)
	return Vector3(9.06,1.68,3.85)


func focus_look(id: String) -> Vector3:
	match id:
		"terrace": return Vector3(-12.08,1.08,1.46)
		"poster": return Vector3(-9.27,1.26,1.11)
		"office": return Vector3(.34,1.05,1.29)
		"dinner": return Vector3(-5.19,.945,2.02)
		"feast": return Vector3(-5.49,1.03,1.96)
		"hire": return Vector3(11.52,1.15,1.15)
		"night_class": return Vector3(10.29,1.87,.46)
	return Vector3(8.73,1.14,1.05)


func walkable(x: float,z: float) -> bool:
	if x < -16.0 or x > 16.1 or z < .34 or z > 7.58: return false
	if x >= -8.25 and x <= -2.91 and z < 2.89: return false
	if x < -11.16 and z < 2.01: return false
	if x >= -10.24 and x <= -8.82 and z < 1.47: return false
	if x >= -1.02 and x <= 1.75 and z < 1.98: return false
	if x > 5.57 and x < 14.16 and z < 2.31: return false
	return true


func ground_height(_x: float,_z: float) -> float: return 0.0


func friction_center(index: int) -> Vector3:
	return [SPEAKER_AT,POSTER_AT,DESK_AT][clampi(index,0,2)]


func dish_center(index: int) -> Vector3:
	var i := clampi(index,0,3)
	return Vector3(MENU_X[i],.917,MENU_Z[i])


func covenant_center() -> Vector3: return SIGN_AT
func cup_center() -> Vector3: return _cup.global_position+Vector3.UP*.043
func lesson_center(i: int) -> Vector3: return Vector3(CLASS_X[clampi(i,0,1)],1.35,.947)
func letter_center() -> Vector3: return _letter.global_position


func _ready() -> void:
	var day := ENV.instantiate()
	add_child(day)
	var sky_node := day.get_node("WorldEnvironment") as WorldEnvironment
	_environment = sky_node.environment.duplicate() as Environment
	sky_node.environment = _environment
	_environment.sky = _environment.sky.duplicate() as Sky
	_sky = _environment.sky.sky_material.duplicate() as ShaderMaterial
	_environment.sky.sky_material = _sky
	_key = day.get_node("DuskSun")
	_palette = {"elm":FieldPropKit.qingshan_pbr("timber",Color("#ad9171"),.92,Vector3.ONE*1.40),
		"darkwood":FieldPropKit.qingshan_pbr("timber",Color("#816d55"),.93,Vector3.ONE*.9),
		"plaster":FieldPropKit.qingshan_pbr("plaster",Color("#d0c7b1"),.95,Vector3.ONE),
		"stone":FieldPropKit.qingshan_pbr("paving",Color("#aba995"),.93,Vector3.ONE*.80),
		"ground":FieldPropKit.qingshan_pbr("paving",Color("#b4ac98"),.94,Vector3.ONE*.62),
		"red":_tone("#924938"),"green":_tone("#3c6254"),"blue":_tone("#456270"),
		"ink":_tone("#303b38"),"iron":_tone("#666f67",.62,.47),"linen":_tone("#c9b388"),
		"paper":_tone("#e8d9b7"),"gold":_tone("#caa161",.40,.53),"jade":_tone("#82988a",.43),
		"tea":_tone("#666542",.42),"brass":_tone("#a78958",.50,.43),"glow":_tone("#ffe2ab")}
	_palette.glow.emission_enabled = true
	_palette.glow.emission = Color("#ffc789")
	_palette.glow.emission_energy_multiplier = 1.45
	_box(self,Vector3(0,-.187,0),Vector3(108,.27,104),_palette.ground)
	_model(COOP,self,"YouthCooperative",Vector3(-10.64,-.063,-7.64),.75)
	_model(SCHOOL,self,"QingshanAcademy",Vector3(17.67,-.096,-5.65),.69)
	var yard := _model(YARD,self,"Yard",Vector3.ZERO,1)
	var keyed := {"Yard_Elm":"elm","Yard_Chestnut":"darkwood","Yard_Plaster":"plaster","Yard_Stone":"stone"}
	for key in keyed:
		var mesh := yard.find_child(key,true,false) as MeshInstance3D
		if mesh: mesh.material_override = _palette[keyed[key]]
	_studio()
	_food()
	_classroom()
	_villagers()
	_lights()
	_built = true
	set_progress(_record)


func _studio() -> void:
	# The speakers still plugged in beside the late-night laptop are the first clue.
	_box(self,Vector3(-12.53,.834,1.46),Vector3(.45,.036,.32),_palette.iron)
	var laptop := _box(self,Vector3(-12.53,.999,1.30),Vector3(.454,.338,.02),_palette.ink)
	laptop.rotation.x = -.12
	var screen := _box(laptop,Vector3(0,0,.013),Vector3(.418,.303,.006),_palette.blue)
	_label(screen,"LWL STUDIO\n23:00",Vector3(0,0,.005),.00106,Color("#e5dec1"))
	_box(self,SPEAKER_AT,Vector3(.24,.387,.215),_palette.ink)
	for dy in [-.10,.075]:
		var center := SPEAKER_AT+Vector3(0,dy,.113)
		_rod(self,center,center+Vector3(0,0,.008),.068,_palette.iron)
		_rod(self,center+Vector3(0,0,.009),center+Vector3(0,0,.018),.043,_palette.ink)
	_posters = [_print(POSTER_OLD),_print(POSTER_NEW)]
	_box(self,POSTER_AT-Vector3(0,0,.033),Vector3(.88,1.20,.061),_palette.darkwood)
	_poster = _face(self,"StudioNotice",POSTER_AT,Vector2(.827,1.15),_posters[0])
	_box(self,DESK_AT-Vector3(0,.085,0),Vector3(.76,.07,.56),_palette.darkwood)
	var register := _face(self,"EventLedger",DESK_AT,Vector2(.756,.53),_print(OFFICE_LEDGER))
	register.rotation.x = deg_to_rad(-59)
	_label(self,"研学排期 · 物业登记",Vector3(.35,.755,1.759),.00154,Color("#e0cc9e"))
	var ink := _tone("#e3d0ae")
	_box(self,Vector3(-7.14,1.77,-.911),Vector3(2.15,.34,.07),_palette.darkwood)
	_label(self,"龙坞里 · 共享厨房",Vector3(-7.14,1.77,-.872),.00338,ink.albedo_color)


func _food() -> void:
	_dishes.name = "Dishes"
	add_child(_dishes)
	for i in 4:
		var plate := _model(FOOD[i],_dishes,["BambooPork","HoneyCakes","Sourdough","SpringTea"][i],Vector3(MENU_X[i],.832,MENU_Z[i]),1.54 if i!=3 else 1.40)
		_plates.append(plate)
		var card := _print(DISH_CARDS)
		card.uv1_scale = Vector3(.25,1,1)
		card.uv1_offset = Vector3(.25*i,0,0)
		var label_at := Vector3(MENU_X[i],.908,2.604)
		_box(self,label_at-Vector3(0,0,.011),Vector3(.47,.139,.024),_palette.elm)
		_face(self,"Menu%d"%i,label_at+Vector3(0,0,.005),Vector2(.453,.121),card)
	_covenant = Node3D.new()
	_covenant.name = "HouseholdCovenant"
	_covenant.position = SIGN_AT
	_covenant.rotation.x = deg_to_rad(-53)
	add_child(_covenant)
	_box(_covenant,Vector3(0,0,-.021),Vector3(.55,.51,.044),_palette.red)
	_face(_covenant,"CovenantPaper",Vector3(0,0,.004),Vector2(.518,.473),_print(COVENANT))
	for i in 3:
		_terms.append(_box(_covenant,Vector3(.2,.005-i*.048,.011),Vector3(.037,.018,.009),_palette.red))
	# Village porcelain cup with a gold-filled branching seam, distinct from the cold-tea cups.
	_cup.name = "MendedTeacup"
	add_child(_cup)
	_rod(_cup,Vector3(0,0,0),Vector3(0,.077,0),.043,_palette.jade,.074,28)
	_rod(_cup,Vector3(0,.076,0),Vector3(0,.079,0),.065,_palette.tea,.065,28)
	for i in 12:
		var a := i*TAU/12.
		var b := (i+1)*TAU/12.
		_rod(_cup,Vector3(.073*cos(a),.078,.073*sin(a)),Vector3(.073*cos(b),.078,.073*sin(b)),.0024,_palette.gold)
	for segment in [[Vector3(-.015,.008,.046),Vector3(.009,.036,.057)],[Vector3(.009,.036,.057),Vector3(-.004,.054,.063)],[Vector3(-.004,.054,.063),Vector3(.018,.077,.070)],[Vector3(-.004,.054,.063),Vector3(-.036,.066,.061)]]:
		_rod(_cup,segment[0],segment[1],.0026,_palette.gold)


func _classroom() -> void:
	for i in 2:
		var location := lesson_center(i)
		_box(self,location-Vector3(0,0,.032),Vector3(.824,.86,.055),_palette.darkwood)
		_face(self,["Wednesday","Friday"][i],location,Vector2(.788,.825),_print(CLASSES[i]))
		var badge := _label(self,"待排",Vector3(location.x,location.y-.485,location.z+.015),.0020,Color("#f0d4a3"))
		_box(self,badge.position-Vector3(0,0,.022),Vector3(.72,.16,.029),_palette.green)
		_slots.append(badge)
	_letter.name = "AppointmentLetter"
	add_child(_letter)
	_box(_letter,Vector3(0,0,-.018),Vector3(.65,.45,.034),_palette.red)
	_face(_letter,"CompanyAppointment",Vector3(0,0,.002),Vector2(.625,.425),_print(APPOINTMENT))
	_issued = _label(_letter,"受 聘",Vector3(.215,-.125,.007),.0012,Color("#a43d2f"))
	_issued.rotation.z = .16
	_display.name = "AppointmentDisplay"
	add_child(_display)
	_display.position = Vector3(11.31,1.24,1.07)
	_box(_display,Vector3(0,0,-.04),Vector3(.81,.61,.079),_palette.darkwood)
	for dx in [-.32,.32]:
		_rod(_display,Vector3(dx,-.40,-.02),Vector3(dx,-.01,-.06),.021,_palette.elm)
	_box(self,Vector3(10.71,2.38,-.20),Vector3(1.82,.38,.080),_palette.darkwood)
	_label(self,"青 山 学 堂",Vector3(10.71,2.385,-.151),.0044,Color("#f3d7a0"))


func _villagers() -> void:
	_people.name = "People"
	add_child(_people)
	for spec in [[KANG,"Kangbo",-10.56,.74,18.0,"idle"],[MAKER,"Maker",-12.48,.77,9.0,"at_supper"],
			[LIPING,"Liping",6.65,.47,16.0,"idle"],[JIANG,"Jiang",7.09,1.90,15.0,"seated_idle"],
			[MANAGER,"Manager",1.13,.53,2.0,"idle"],[READER,"YoungReader",-7.46,1.07,13.0,"seated_talk"],
			[NEIGHBOR,"LocalNeighbor",-3.56,1.07,-13.0,"at_supper"]]:
		var actor := _model(spec[0],_people,spec[1],Vector3(spec[2],0,spec[3]),1.0)
		actor.rotation_degrees.y = spec[4]
		_cast.append(actor)
		_rigs.append(FieldNpcRig.new(actor,StringName(spec[5]),_cast.size()*.13))
	_hand_skeleton = _cast[0].find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	_finger = _hand_skeleton.find_bone("finger2-1.R")
	var badge := Vector3(.065,1.19,.154)
	_box(_cast[4],badge,Vector3(.104,.073,.014),_palette.paper)
	_box(_cast[4],badge+Vector3(0,.023,.009),Vector3(.092,.011,.006),_palette.blue)
	for s in [-1,1]:
		_rod(_cast[4],badge+Vector3(0,.041,.009),Vector3(s*.067,1.415,.095),.006,_palette.blue)


func _lights() -> void:
	_meal_lights.name = "DinnerLights"
	add_child(_meal_lights)
	_school_lights.name = "SchoolLights"
	add_child(_school_lights)
	# Actual string lights weave across the loading yard and the original wooden umbrellas.
	for k in 2:
		var parent := _meal_lights if k==0 else _school_lights
		var a := Vector3(-9.38,2.78,.44) if k==0 else Vector3(5.76,3.18,.38)
		var b := Vector3(-2.22,2.82,.44) if k==0 else Vector3(13.40,3.14,.40)
		for end in [a,b]:
			_rod(self,Vector3(end.x,0,end.z),end,.038,_palette.darkwood)
		var sag := .20 if k==0 else .14
		for i in 9:
			var t := i/8.
			var pt := a.lerp(b,t)-Vector3.UP*sag*sin(PI*t)
			if i<8:
				var t2 := (i+1)/8.
				_rod(self,pt,a.lerp(b,t2)-Vector3.UP*sag*sin(PI*t2),.007,_palette.ink)
			_rod(self,pt,pt-Vector3.UP*.070,.009,_palette.ink)
			var sphere := SphereMesh.new()
			sphere.radius = .052
			sphere.height = .113
			sphere.radial_segments = 10
			sphere.rings = 4
			_mesh(parent,sphere,pt-Vector3.UP*.116,_palette.glow)
		for i in 3:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("#ffd09a")
			lamp.omni_range = 5.3
			lamp.omni_attenuation = 1.30
			lamp.light_energy = 1.42 if k==0 else 1.68
			lamp.position = a.lerp(b,.16+.34*i)+Vector3(0,-.46,1.08)
			parent.add_child(lamp)


func set_progress(record: Dictionary,animate := false) -> void:
	_record = record.duplicate()
	if not _built: return
	var prev_hired := hired
	hired = bool(record.get("done",false))
	dinner_shared = bool(record.get("dinner_shared",hired))
	friction_mask = int(record.get("friction_mask",7 if record.get("frictions_resolved",hired) else 0))
	dish_mask = int(record.get("dish_mask",15 if dinner_shared else 0))
	course_mask = int(record.get("course_mask",3 if hired else 0))
	term_mask = int(record.get("term_mask",7 if dinner_shared else 0))
	history_heard = bool(record.get("history_heard",dinner_shared))
	var seated := dish_mask != 0 or dinner_shared
	var class_time := dinner_shared or hired
	_poster.material_override = _posters[1 if history_heard or dinner_shared else 0]
	for i in 4: _plates[i].visible = (dish_mask & (1<<i)) != 0
	for i in 3: _terms[i].visible = (term_mask & (1<<i)) != 0
	_covenant.visible = dish_mask == 15 or dinner_shared
	for i in 2:
		var scheduled := (course_mask & (1<<i)) != 0
		_slots[i].text = "本周开课" if scheduled else "待排"
		_slots[i].modulate = Color("#f8e5a8" if scheduled else "#d8d2bd")
	_meal_lights.visible = seated
	_school_lights.visible = class_time
	_issued.visible = hired
	_display.visible = hired
	_cast[0].position = Vector3(-6.53,0,1.055) if seated else Vector3(-10.56,0,.74)
	_cast[0].rotation_degrees.y = 9 if seated else 18
	_rigs[0].set_pose(&"tea_story" if seated else &"idle")
	_cast[1].position = Vector3(-5.26,0,1.07) if seated else Vector3(-12.48,0,.77)
	_cast[1].rotation_degrees.y = -7 if seated else 9
	_cast[2].position = Vector3(6.42,0,.56) if class_time or not seated else Vector3(-4.42,0,.70)
	_cast[2].rotation_degrees.y = 16. if class_time or not seated else 8.
	_cast[3].position = Vector3(7.04,0,.65)
	_cast[4].position = Vector3(11.95,0,.50) if class_time else Vector3(1.13,0,.53)
	_cast[5].position = Vector3(8.20,0,2.12) if class_time else Vector3(-7.46,0,1.07)
	_cast[6].position = Vector3(10.05,0,2.10) if class_time else Vector3(-3.56,0,1.07)
	_cast[5].rotation_degrees.y = 112. if class_time else 13.
	_cast[6].rotation_degrees.y = -115. if class_time else -13.
	_cast[5].visible = seated
	_cast[6].visible = seated
	_rigs[4].set_pose(&"receive" if class_time else &"idle")
	set_process(seated)
	if seated: _follow_cup()
	else: _cup.position = Vector3(-6.58,.83,1.70)
	_set_time(class_time,seated)
	if _transition: _transition.kill()
	if hired and not prev_hired and animate and not EntryPreferences.reduced_motion:
		_position_letter(1)
		_transition = create_tween()
		_transition.tween_interval(.15)
		_transition.tween_method(_mount_letter,0.,1.,.36)
	else:
		set_letter_offer(0)


func _process(_delta: float) -> void:
	_follow_cup()


func _follow_cup() -> void:
	if _hand_skeleton and _finger >= 0:
		var grip := _hand_skeleton.get_bone_global_pose(_finger).origin
		_cup.global_position = _hand_skeleton.to_global(grip)+Vector3(.016,-.022,.013)


func set_letter_offer(progress: float) -> void:
	if not _built or (_transition and _transition.is_running()): return
	if hired: _mount_letter(1)
	else: _position_letter(0 if EntryPreferences.reduced_motion else clampf(progress,0,1))


func _position_letter(value: float) -> void:
	_letter.position = LETTER_AT.lerp(Vector3(11.63,1.14,.85),value)+Vector3.UP*.091*sin(value*PI)
	_letter.rotation.x = lerpf(deg_to_rad(-53),deg_to_rad(-9),value)


func _mount_letter(value: float) -> void:
	_letter.position = Vector3(11.63,1.14,.85).lerp(_display.position+Vector3(0,0,.006),value)
	_letter.rotation.x = lerpf(deg_to_rad(-9),0.,value)


func _set_time(night: bool,meal: bool) -> void:
	_sky.set_shader_parameter("dusk",.91 if night else (.63 if meal else .23))
	_environment.background_energy_multiplier = .30 if night else (.56 if meal else .83)
	_environment.ambient_light_color = Color("#a0b0b7" if night else "#d0c5b1")
	_environment.ambient_light_energy = .52 if night else .53
	_environment.fog_light_color = Color("#65777b" if night else "#b1b6a7")
	_key.light_color = Color("#c4cbd2" if night else ("#f2c997" if meal else "#f4d8ac"))
	_key.light_energy = .22 if night else (.43 if meal else .59)


func _model(packed:PackedScene,parent:Node3D,id:String,at:Vector3,factor:float) -> Node3D:
	var model := packed.instantiate() as Node3D
	model.name = id
	model.position = at
	model.scale = Vector3.ONE*factor
	parent.add_child(model)
	return model


func _tone(hex:String,roughness:=.92,metallic:=0.) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(hex)
	paint.roughness = roughness
	paint.metallic = metallic
	return paint


func _print(image:Texture2D) -> StandardMaterial3D:
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = image
	paper.roughness = .97
	paper.metallic_specular = .06
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return paper


func _mesh(parent:Node3D,shape:Mesh,at:Vector3,mat:Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = mat
	piece.position = at
	parent.add_child(piece)
	return piece


func _face(parent:Node3D,id:String,at:Vector3,size:Vector2,mat:Material) -> MeshInstance3D:
	var face := QuadMesh.new()
	face.size = size
	var piece := _mesh(parent,face,at,mat)
	piece.name = id
	return piece


func _box(parent:Node3D,at:Vector3,size:Vector3,mat:Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent,shape,at,mat)


func _rod(parent:Node3D,a:Vector3,b:Vector3,rad:float,mat:Material,top:float=-1.,edges:int=12) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.height = a.distance_to(b)
	shape.radial_segments = edges
	shape.rings = 1
	shape.bottom_radius = rad
	shape.top_radius = top if top>0 else rad
	var rod := _mesh(parent,shape,(a+b)*.5,mat)
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return rod


func _label(parent:Node3D,words:String,at:Vector3,size:float,color:Color) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 48
	label.pixel_size = size
	label.position = at
	label.modulate = color
	label.outline_size = 0
	parent.add_child(label)
	return label
