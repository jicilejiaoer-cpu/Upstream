extends Node3D

const BANK := preload("res://tasks/viral_weekend/assets/stone_step_inlet.glb")
const DAM := preload("res://tasks/viral_weekend/assets/reservoir_dam.glb")
const CONTRACT := preload("res://tasks/viral_weekend/assets/camp_contract.glb")
const STAMP := preload("res://tasks/viral_weekend/assets/veto_stamp.glb")
const ZHOU := preload("res://tasks/viral_weekend/assets/zhou.glb")
const ADVISOR := preload("res://tasks/viral_weekend/assets/advisor.glb")
const AJIE := preload("res://tasks/viral_weekend/assets/ajie.glb")
const DEVELOPER := preload("res://tasks/viral_weekend/assets/developer.glb")
const LW := preload("res://tasks/viral_weekend/assets/lw_marker.webp")
const SURVEY := preload("res://tasks/viral_weekend/assets/habitat_survey.webp")
const PRESERVE := preload("res://tasks/viral_weekend/assets/protection_board.webp")
const GATE_OPEN := preload("res://tasks/viral_weekend/assets/booking_sign.webp")
const GATE_CLOSED := preload("res://tasks/viral_weekend/assets/closed_gate.webp")
const PHONE_LIVE := preload("res://tasks/viral_weekend/assets/phone_live.webp")
const PHONE_BOOK := preload("res://tasks/viral_weekend/assets/phone_book.webp")
const PHONE_OFF := preload("res://tasks/viral_weekend/assets/phone_off.webp")
const GROUND_SHADER := preload("res://tasks/viral_weekend/inlet_ground.gdshader")
const RIDGE_SHADER := preload("res://tasks/viral_weekend/forested_ridge.gdshader")
const TRAIL_IMAGE := preload("res://assets/textures/qingshan/footpath.webp")
const CANOPY_IMAGE := preload("res://assets/textures/qingshan/forestFloor.webp")
const WATER :=  preload("res://tasks/viral_weekend/inlet_water.gdshader")
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const NIGHT := preload("res://components/field_env/env_rainy_night.tscn")
const FONT := preload("res://assets/fonts/village_print.otf")
const STANDS := {"shore":Vector3(-8.0,0,.52),"creek":Vector3(-3.25,0,.65),
	"ajie":Vector3(2.53,0,4.05),"contract":Vector3(7.53,0,1.99),"gate":Vector3(.58,0,.58)}
const LITTER_AT := Vector3(-8.13,0.15,-1.66)
const SAMPLE_AT := Vector3(-7.30,0.94,-1.79)
const HABITAT_AT := Vector3(-2.98,0.37,-1.59)
const PHONE_AT := Vector3(2.29,1.36,2.88)
const DOCUMENT_AT := Vector3(7.42,0.887,0.075)
const STAMP_AT := Vector3(6.80,0.887,0.10)
const GATE_AT := Vector3(0.32,1.52,-2.13)
const SPILL := Vector3(-3.21,0.02,-2.64)

var evidence_mask := 0
var restored := false
var vetoed := false
var storm_active := false
var appointment := false
var _record: Dictionary = {}
var _is_built := false
var _mat: Dictionary = {}
var _day: Environment
var _night: Environment
var _environment: WorldEnvironment
var _key: DirectionalLight3D
var _fill: DirectionalLight3D
var _water := ShaderMaterial.new()
var _hills := ShaderMaterial.new()
var _camp: Node3D
var _restoration := Node3D.new()
var _stakes := Node3D.new()
var _gate := Node3D.new()
var _storm := Node3D.new()
var _people := Node3D.new()
var _actors: Array[Node3D] = []
var _rigs: Array[FieldNpcRig] = []
var _phone := Node3D.new()
var _screen: MeshInstance3D
var _phone_modes: Array[StandardMaterial3D] = []
var _contract: Node3D
var _imprint: Node3D
var _stamp: Node3D
var _barrier: Node3D
var _precaution: Node3D
var _gate_notice: MeshInstance3D
var _gate_open: StandardMaterial3D
var _gate_closed: StandardMaterial3D
var _alarm_lamp: OmniLight3D
var _rain: CPUParticles3D
var _reading: Label3D
var _survey := Node3D.new()
var _recovering: Label3D
var _stamp_tween: Tween


func approach(id: String) -> Vector3:
	return STANDS[id]


func anchor(id: String) -> Vector3:
	match id:
		"shore": return SAMPLE_AT
		"creek": return HABITAT_AT
		"ajie": return PHONE_AT
		"contract": return DOCUMENT_AT+Vector3.UP*.15
	return GATE_AT


func focus_eye(id: String) -> Vector3:
	match id:
		"shore": return Vector3(-7.75,1.47,1.90)
		"creek": return Vector3(-2.61,1.37,1.87)
		"ajie": return Vector3(2.56,1.49,4.26)
		"guide": return Vector3(1.88,1.50,-.03)
		"contract": return Vector3(7.72,2.13,1.27)
		"storm": return Vector3(-2.43,1.43,1.64)
		"restored": return Vector3(-.22,1.88,4.68)
	return Vector3(.85,1.64,1.36)


func focus_look(id: String) -> Vector3:
	match id:
		"shore": return Vector3(-7.66,.74,-1.56)
		"creek": return Vector3(-2.86,.52,-1.75)
		"ajie": return Vector3(2.52,1.37,2.71)
		"guide": return Vector3(1.85,1.37,-1.56)
		"contract": return Vector3(7.55,.892,.045)
		"storm": return Vector3(-2.82,.37,-2.75)
		"restored": return Vector3(-1.23,1.03,-2.28)
	return Vector3(.76,1.28,-2.05)


func ground_height(_x: float,_z: float) -> float:
	return 0.0


func walkable(x: float,z: float) -> bool:
	if x < -11.1 or x > 15.6 or z < -.18 or z > 6.48:
		return false
	if x > 6.03 and x < 9.06 and z < .83:
		return false
	if x > 2.15 and x < 2.90 and z > 2.12 and z < 2.90:
		return false
	if z > 4.68 and x < -7.26: return false
	return true


func litter_center() -> Vector3: return LITTER_AT
func sample_center() -> Vector3: return SAMPLE_AT
func habitat_center() -> Vector3: return HABITAT_AT
func phone_center() -> Vector3: return _phone.global_position+Vector3.UP*.22
func contract_center() -> Vector3: return DOCUMENT_AT+Vector3.UP*.015
func stamp_center() -> Vector3: return STAMP_AT+Vector3.UP*.14
func gate_center() -> Vector3: return GATE_AT
func storm_center() -> Vector3: return SPILL
func silt_center() -> Vector3: return SPILL


func _ready() -> void:
	var light_rig := DAY.instantiate()
	add_child(light_rig)
	_environment = light_rig.get_node("WorldEnvironment")
	_day = _environment.environment
	_key = light_rig.get_node("Sunlight")
	_fill = light_rig.get_node("SkyFill")
	var night_rig := NIGHT.instantiate()
	_night = night_rig.get_node("WorldEnvironment").environment
	night_rig.free()
	_mat = {"wood":FieldPropKit.qingshan_pbr("timber",Color("#a38a66"),.93,Vector3.ONE*1.28),
		"bark":FieldPropKit.qingshan_pbr("bark",Color("#92816b"),.94,Vector3.ONE),
		"mud":FieldPropKit.qingshan_pbr("earth",Color("#a69578"),.94,Vector3.ONE*.70),
		"stone":FieldPropKit.qingshan_pbr("stone",Color("#a8a99a"),.94,Vector3.ONE*.86),
		"wet":FieldPropKit.qingshan_pbr("earth",Color("#746951"),.76,Vector3.ONE*1.22),
		"moss":FieldPropKit.qingshan_pbr("forest",Color("#90a16a"),.94,Vector3.ONE*.78),
		"jute":_tone("#b29870"),"black":_tone("#303735"),"metal":_tone("#696f68",.56,.48),
		"brass":_tone("#ae8960",.5,.4),"red":_tone("#ae483c"),"ochre":_tone("#cea071"),
		"green":_tone("#567958"),"paper":_tone("#d9ccb0"),"band":_tone("#dcb44f"),
		"larva":_tone("#584837"),"plate":_tone("#8d704d"),"leaf":_tone("#78845a")}
	_water.shader = WATER
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(105,44)
	_mesh(self,water_mesh,Vector3(0,-.21,-17.1),_water).name = "ReservoirSurface"
	var bank := _model(BANK,self,"StoneStepInlet",Vector3.ZERO,1)
	var ground := ShaderMaterial.new()
	ground.shader = GROUND_SHADER
	ground.set_shader_parameter("floor_image",CANOPY_IMAGE)
	ground.set_shader_parameter("track_image",TRAIL_IMAGE)
	_hills.shader = RIDGE_SHADER
	_hills.set_shader_parameter("canopy",CANOPY_IMAGE)
	var dam := _model(DAM,self,"ReservoirDam",Vector3(0,-1.02,-20.9),.74)
	dam.rotation.y = PI
	_camp = bank.find_child("CampPressure",true,false)
	var finish := {"Bank_Wet":"wet","Bank_Basalt":"stone","Bank_Stone":"stone",
		"Bank_Moss":"moss","Bank_Wood":"wood","Bank_Bark":"bark","CampPressure_Track":"wet"}
	for id in finish:
		var target := bank.find_child(id,true,false) as MeshInstance3D
		if target: target.material_override = _mat[finish[id]]
	for part in bank.find_children("*","MeshInstance3D",true,false):
		if String(part.name).begins_with("ReservoirRidge"):
			part.material_override = _hills
		elif part.name == &"Bank_Soil":
			part.material_override = ground
	_restoration.name = "Restoration"
	add_child(_restoration)
	var growth := bank.find_child("RestoredBank",true,false) as Node3D
	if growth: growth.reparent(_restoration,true)
	_monitoring()
	_habitat()
	_entry_gate()
	_handset()
	_table()
	_weather()
	_characters()
	_is_built = true
	set_progress(_record)


func _monitoring() -> void:
	_post(self,Vector3(SAMPLE_AT.x,0,SAMPLE_AT.z-.05),1.35,.065)
	_box(self,SAMPLE_AT,Vector3(.47,.46,.042),_mat.wood)
	_face(self,"MonitoringTag",SAMPLE_AT+Vector3(0,0,.027),Vector2(.445,.439),_print(LW))
	# A translucent sampling tube and rugged turbidity meter hang at the post.
	_rod(self,Vector3(-7.01,.29,-1.77),Vector3(-7.01,.54,-1.77),.044,_mat.green)
	_rod(self,Vector3(-7.01,.53,-1.77),Vector3(-7.01,.567,-1.77),.047,_mat.brass)
	_box(self,Vector3(-7.31,.60,-1.71),Vector3(.24,.138,.066),_mat.black)
	_reading = _label(self,"浊度 ↑",Vector3(-7.31,.60,-1.670),.00092,Color("#ccdf9b"))
	_precaution = Node3D.new()
	_precaution.name = "CrowdCord"
	add_child(_precaution)
	for x in [-10.48,-9.14]:
		_post(_precaution,Vector3(x,0,-.41),.95,.043)
	for i in 12:
		var a := Vector3(-10.48+i*.112,.84-.09*sin(i*PI/12.),-.41)
		var b := Vector3(-10.48+(i+1)*.112,.84-.09*sin((i+1)*PI/12.),-.41)
		_rod(_precaution,a,b,.018,_mat.band if i%2 else _mat.black)


func _habitat() -> void:
	_survey.name = "SurveyTag"
	add_child(_survey)
	var survey_at := HABITAT_AT+Vector3(.19,.015,0)
	_post(_survey,Vector3(survey_at.x,0,survey_at.z-.025),.68,.032)
	_box(_survey,survey_at,Vector3(.59,.275,.043),_mat.bark)
	_face(_survey,"LarvalTransect",survey_at+Vector3(0,0,.025),Vector2(.562,.250),_print(SURVEY))
	# A survey frame lies directly around moss, low tussocks and the collapsed tire track.
	var corners := [Vector3(-3.83,.065,-1.91),Vector3(-3.19,.065,-1.91),Vector3(-3.19,.067,-1.35),Vector3(-3.83,.065,-1.35)]
	for i in 4:
		_rod(self,corners[i],corners[(i+1)%4],.009,_mat.paper)
	for j in 3:
		var origin := Vector3(-3.49+.11*j,.063,-1.67+.064*sin(j*1.7))
		for i in 7:
			var plate := _box(self,origin+Vector3(.013*i,.002*sin(i*.5),.008*sin(i*.47)),Vector3(.017,.013,.029-.0015*i),_mat.plate if i%2 else _mat.larva)
			plate.rotation.y = -.16*cos(i*.47)
	_stakes.name = "HabitatStakes"
	add_child(_stakes)
	for i in 5:
		var x := -5.24+i*.81
		var pos := Vector3(x,0,-1.08-.11*sin(i*.74))
		_post(_stakes,pos,.78 if i%2==0 else .69,.054)
		_rod(_stakes,pos+Vector3.UP*.60,pos+Vector3.UP*.651,.057,_mat.green)
		if i<4:
			var b := Vector3(x+.81,.57,-1.08-.11*sin((i+1)*.74))
			var a := pos+Vector3.UP*.57
			var mid := a.lerp(b,.5)-Vector3.UP*.083
			_rod(_stakes,a,mid,.011,_mat.jute)
			_rod(_stakes,mid,b,.011,_mat.jute)
	var notice := Vector3(-3.08,1.02,-1.75)
	for offset in [-.57,.57]: _post(_stakes,notice+Vector3(offset,-1.02,-.05),1.28,.04)
	_box(_stakes,notice,Vector3(1.55,.62,.073),_mat.wood)
	_face(_stakes,"ProtectedHabitat",notice+Vector3(0,0,.041),Vector2(1.50,.576),_print(PRESERVE))
	_recovering = _label(_restoration,"清淤复绿样段",Vector3(-2.10,.41,-1.19),.00175,Color("#f2e2be"))
	_box(_restoration,Vector3(-2.10,.41,-1.21),Vector3(.66,.15,.038),_mat.wood)
	_post(_restoration,Vector3(-2.10,0,-1.22),.47,.027)


func _entry_gate() -> void:
	for x in [-.22,1.30]: _post(self,Vector3(x,0,-2.19),1.86,.067)
	var gate_label := GATE_AT+Vector3(0,.19,0)
	_box(self,gate_label,Vector3(1.88,.48,.08),_mat.wood)
	_gate_open = _print(GATE_OPEN)
	_gate_closed = _print(GATE_CLOSED)
	_gate_notice = _face(self,"TrailHeadNotice",gate_label+Vector3(0,0,.051),Vector2(1.83,.44),_gate_closed)
	_gate.name = "BookingGate"
	add_child(_gate)
	for x in [-.11,1.02]:
		_box(_gate,Vector3(x,.44,-1.96),Vector3(.31,.88,.425),_mat.metal)
		_box(_gate,Vector3(x,.90,-1.92),Vector3(.32,.078,.43),_mat.wood)
	_barrier = Node3D.new()
	_barrier.name = "EntryArm"
	_barrier.position = Vector3(-.11,.71,-1.77)
	_gate.add_child(_barrier)
	for i in 7:
		_box(_barrier,Vector3(.062+i*.127,0,0),Vector3(.127,.074,.068),_mat.green if i%2 else _mat.paper)
	_rod(_gate,Vector3(1.015,.93,-1.95),Vector3(1.015,1.186,-1.95),.018,_mat.metal)
	_box(_gate,Vector3(1.015,1.18,-1.95),Vector3(.228,.223,.041),_mat.black)
	_face(_gate,"BookingCode",Vector3(1.015,1.181,-1.924),Vector2(.171,.19),_print(PHONE_BOOK))


func _handset() -> void:
	_phone.name = "CrackedGimbal"
	add_child(_phone)
	_phone.position = PHONE_AT-Vector3.UP*.22
	_rod(_phone,Vector3(0,-.15,.01),Vector3(0,.04,0),.035,_mat.black)
	_rod(_phone,Vector3(0,.015,0),Vector3(-.119,.125,0),.020,_mat.metal)
	_rod(_phone,Vector3(-.119,.125,0),Vector3(-.119,.213,0),.018,_mat.metal)
	_rod(_phone,Vector3(-.123,.217,0),Vector3(.059,.217,0),.018,_mat.metal)
	_box(_phone,Vector3(0,.235,.025),Vector3(.197,.333,.026),_mat.black)
	_phone_modes = [_print(PHONE_LIVE,true),_print(PHONE_BOOK,true),_print(PHONE_OFF,true)]
	_screen = _face(_phone,"LiveScreen",Vector3(0,.235,.041),Vector2(.175,.306),_phone_modes[0])


func _table() -> void:
	_contract = _model(CONTRACT,self,"ContractDocument",DOCUMENT_AT,1.36)
	_imprint = _contract.find_child("VetoImprint",true,false)
	for face_name in ["Proposal","VetoImprint"]:
		var piece := _contract.find_child(face_name,true,false) as MeshInstance3D
		if piece:
			var paper := piece.get_active_material(0).duplicate() as StandardMaterial3D
			paper.albedo_color *= Color(.82,.82,.82,1)
			piece.set_surface_override_material(0,paper)
	_stamp = _model(STAMP,self,"EcologicalVetoSeal",STAMP_AT,.51)
	_box(self,Vector3(8.22,.901,-.11),Vector3(.35,.035,.48),_mat.green)
	_box(self,Vector3(8.22,.928,-.11),Vector3(.32,.016,.448),_mat.paper)
	_rod(self,Vector3(8.05,.954,.09),Vector3(8.143,.954,-.189),.011,_mat.black)
	var note := _label(self,"溪 口 实 勘",Vector3(8.20,.94,-.20),.00116,Color("#37584d"))
	note.rotation.x = -PI/2


func _weather() -> void:
	_storm.name = "Storm"
	add_child(_storm)
	var drift := Vector3(-3.79,.29,-2.09)
	_post(_storm,Vector3(drift.x,0,drift.z),.57,.035)
	_box(_storm,drift,Vector3(.31,.17,.11),_mat.black)
	_label(_storm,"水质警报",drift+Vector3(0,0,.064),.000997,Color("#f4b280"))
	_alarm_lamp = OmniLight3D.new()
	_alarm_lamp.position = Vector3(-3.31,1.18,-2.06)
	_alarm_lamp.light_color = Color("#ffab77")
	_alarm_lamp.light_energy = .97
	_alarm_lamp.omni_range = 4.0
	_storm.add_child(_alarm_lamp)
	_rain = CPUParticles3D.new()
	_rain.amount = 170
	_rain.lifetime = .68
	_rain.preprocess = .68
	_rain.position = Vector3(-2,4.2,-1.28)
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(8,.12,4.75)
	_rain.direction = Vector3(-.15,-1,.055)
	_rain.spread = 2
	_rain.initial_velocity_min = 7
	_rain.initial_velocity_max = 9
	_rain.gravity = Vector3(0,-1,0)
	var drop := BoxMesh.new()
	drop.size = Vector3(.008,.137,.008)
	drop.material = _tone("#9aaeb4")
	_rain.mesh = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_storm.add_child(_rain)


func _characters() -> void:
	_people.name = "People"
	add_child(_people)
	for spec in [[ZHOU,"ZhouSao",-9.18,-.64,18.0],[ADVISOR,"Advisor",-4.00,-1.12,20.0],[AJIE,"Ajie",2.52,2.53,15.0],[DEVELOPER,"Developer",8.52,-.88,-12.0]]:
		var person := _model(spec[0],_people,spec[1],Vector3(spec[2],0,spec[3]),1)
		person.rotation_degrees.y = spec[4]
		_actors.append(person)
		var primary_pose: StringName = &"idle"
		if person.name == &"Ajie": primary_pose = &"hold_gimbal"
		if person.name == &"Advisor": primary_pose = &"inspect_bank"
		_rigs.append(FieldNpcRig.new(person,primary_pose,_actors.size()*.15))
	var apron := _tone("#3c5468",.96)
	_box(_actors[0],Vector3(0,.83,.154),Vector3(.28,.40,.014),apron)
	_box(_actors[0],Vector3(0,1.14,.144),Vector3(.21,.22,.014),apron)
	_box(_actors[0],Vector3(0,1.01,.156),Vector3(.30,.028,.016),apron)
	for i in [-1,1]:_rod(_actors[0],Vector3(i*.078,1.25,.144),Vector3(i*.068,1.39,.096),.008,apron)
	# A surveyor's sampling pouch and a press pass distinguish the ecology and investment roles.

	_box(_actors[3],Vector3(0,1.17,.16),Vector3(.086,.12,.014),_mat.paper)


func set_progress(record: Dictionary,animate := false) -> void:
	_record = record.duplicate()
	if not _is_built:return
	var was_vetoed := vetoed
	evidence_mask = int(record.get("evidence_mask",0))
	restored = bool(record.get("done",false))
	vetoed = str(record.get("resolution","")) == "cast_veto" or bool(record.get("veto_stamped",false))
	appointment = str(record.get("ajie_mode","")) == "appointment_guide"
	storm_active = bool(record.get("compromise_accepted",false)) and not restored
	var rectified := restored and not vetoed
	_camp.visible = not restored
	_stakes.visible = restored
	_gate.visible = restored
	_storm.visible = storm_active
	_restoration.visible = restored
	_recovering.visible = rectified
	for c in _restoration.get_children():
		if c is MeshInstance3D: c.visible = rectified
	_survey.visible = not restored
	_imprint.visible = vetoed
	_precaution.visible = not restored
	_gate_notice.material_override = _gate_open if restored else _gate_closed
	_screen.material_override = _phone_modes[1 if appointment else (2 if record.get("ajie_guided",false) else 0)]
	_reading.text = ("浊度平稳" if vetoed else "复测中") if restored else ("超警戒线" if storm_active else "浊度 ↑")
	_environment.environment = _night if storm_active else _day
	_key.light_color = Color("#acbbc1" if storm_active else "#ffe7be")
	_key.light_energy = .27 if storm_active else .76
	_fill.light_energy = .16 if storm_active else .22
	_water.set_shader_parameter("water_tone",Color("#52675f" if storm_active else ("#588b84" if vetoed else ("#72887a" if rectified else "#69877a"))))
	_water.set_shader_parameter("storm",storm_active)
	_hills.set_shader_parameter("night",storm_active)
	_water.set_shader_parameter("motion",0.0 if EntryPreferences.reduced_motion else 1.0)
	_rain.emitting = storm_active and not EntryPreferences.reduced_motion
	_actors[0].position = Vector3(-.85,0,-1.80) if restored else Vector3(-9.18,0,-.64)
	_actors[1].position = Vector3(-5.64,0,-1.50) if restored else Vector3(-4.0,0,-1.12)
	_actors[2].position = Vector3(1.84,0,-1.75) if restored and appointment else Vector3(2.52,0,2.53)
	_rigs[1].set_pose(&"idle" if restored else &"inspect_bank")
	_rigs[2].set_pose(&"idle" if record.get("ajie_mode","") == "ban_filming" else &"hold_gimbal")
	_actors[3].visible = not restored
	_phone.position = _actors[2].position+Vector3(.24,1.01,.40)
	_phone.rotation.z = -.07 if not record.get("ajie_guided",false) else 0.
	if not appointment and record.get("ajie_guided",false):
		_phone.position.y -= .49
		_phone.rotation.z = -.35
	if _stamp_tween: _stamp_tween.kill()
	if vetoed and not was_vetoed and animate and not EntryPreferences.reduced_motion:
		_press_position(1)
		_stamp_tween = create_tween()
		_stamp_tween.tween_interval(.14)
		_stamp_tween.tween_method(_press_position,1.0,0.0,.32)
	else:
		_press_position(0)


func set_veto_press(progress: float) -> void:
	if not _is_built or (vetoed and _stamp_tween and _stamp_tween.is_running()): return
	_press_position(progress if not EntryPreferences.reduced_motion else 0.0)


func _press_position(value: float) -> void:
	var amount := clampf(value,0,1)
	var target := _contract.to_global(Vector3(.10,.011,.21))
	var carry := smoothstep(0,.72,amount)
	_stamp.position = STAMP_AT.lerp(target,carry)+Vector3.UP*(.23*sin(PI*amount))
	_stamp.rotation.y = lerpf(-.15,0.0,carry)


func _post(parent:Node3D,base:Vector3,height:float,rad:float) -> void:
	_rod(parent,base+Vector3.DOWN*.045,base+Vector3.UP*height,rad,_mat.wood)
	_rod(parent,base+Vector3.UP*(height-.032),base+Vector3.UP*(height+.019),rad*.98,_mat.bark)


func _model(packed:PackedScene,parent:Node3D,id:String,at:Vector3,factor:float) -> Node3D:
	var model := packed.instantiate() as Node3D
	model.name = id
	model.position = at
	model.scale = Vector3.ONE*factor
	parent.add_child(model)
	return model


func _tone(hex:String,roughness:=.91,metallic:=0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = roughness
	material.metallic = metallic
	return material


func _print(texture:Texture2D,luminous:=false) -> StandardMaterial3D:
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = texture
	paper.roughness = .93
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if luminous:paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paper


func _mesh(parent:Node3D,shape:Mesh,at:Vector3,m:Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.position = at
	piece.material_override = m
	parent.add_child(piece)
	return piece


func _face(parent:Node3D,id:String,at:Vector3,size:Vector2,m:Material) -> MeshInstance3D:
	var face := QuadMesh.new()
	face.size = size
	var piece := _mesh(parent,face,at,m)
	piece.name = id
	return piece


func _box(parent:Node3D,at:Vector3,size:Vector3,m:Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,at,m)


func _rod(parent:Node3D,a:Vector3,b:Vector3,radius:float,m:Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.height = a.distance_to(b)
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	var rod := _mesh(parent,mesh,(a+b)*.5,m)
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return rod


func _label(parent:Node3D,words:String,at:Vector3,size:float,color:Color) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 46
	label.pixel_size = size
	label.position = at
	label.outline_size = 0
	label.modulate = color
	parent.add_child(label)
	return label
