extends Node3D

const CENTER := preload("res://tasks/good_neighbor_pact/assets/visitor_center.glb")
const OLD_YARD := preload("res://tasks/good_neighbor_pact/assets/timber_yard.glb")
const PORCH := preload("res://tasks/good_neighbor_pact/assets/pact_porch.glb")
const PLAQUE := preload("res://tasks/good_neighbor_pact/assets/cedar_plaque.glb")
const AFEN := preload("res://tasks/good_neighbor_pact/assets/afen.glb")
const ZHOU := preload("res://tasks/good_neighbor_pact/assets/zhou.glb")
const WANG := preload("res://tasks/good_neighbor_pact/assets/wang.glb")
const PRINCIPAL := preload("res://tasks/good_neighbor_pact/assets/principal.glb")
const WITNESSES := preload("res://tasks/good_neighbor_pact/assets/sixty_households.webp")
const LEDGER_PAGES := [
	preload("res://tasks/good_neighbor_pact/assets/ledger_0.webp"),
	preload("res://tasks/good_neighbor_pact/assets/ledger_1.webp"),
	preload("res://tasks/good_neighbor_pact/assets/ledger_2.webp")]
const FOLIOS := [
	preload("res://tasks/good_neighbor_pact/assets/clause_0.webp"),
	preload("res://tasks/good_neighbor_pact/assets/clause_1.webp"),
	preload("res://tasks/good_neighbor_pact/assets/clause_2.webp")]
const DAY := preload("res://components/field_env/env_daylight_spring.tscn")
const FONT := preload("res://assets/fonts/village_print.otf")
const STANDS := {
	"ledger": Vector3(-7.72,0,2.92), "pact": Vector3(-3.33,0,2.92),
	"plaque": Vector3(0.83,0,2.93), "wall": Vector3(5.71,0,2.69),
	"door": Vector3(10.36,0,2.64)}
const BOOK_AT := Vector3(-7.74,1.10,1.33)
const FOLIO_X := [-4.20,-3.40,-2.60]
const WORK_AT := Vector3(0.57,1.115,1.41)
const WALL_AT := Vector3(6.29,1.46,0.839)
const DOOR_AT := Vector3(10.35,2.38,0.523)
const SEAL_AT := Vector3(1.51,0.968,1.52)

var concern_mask := 0
var clause_count := 0
var branded := false
var sealed := false
var wall_hung := false
var door_hung := false
var opened := false
var witness_count := 0
var _ready_for_record := false
var _record: Dictionary = {}
var _materials: Dictionary = {}
var _page := 0
var _clause := 0
var _page_mesh: MeshInstance3D
var _leaf_materials: Array[StandardMaterial3D] = []
var _tabs: Array[MeshInstance3D] = []
var _folio_edges: Array[MeshInstance3D] = []
var _accept_marks: Array[Label3D] = []
var _plaques: Array[Node3D] = []
var _iron := Node3D.new()
var _seal := Node3D.new()
var _wall := Node3D.new()
var _prints: MeshInstance3D
var _empty_sheet: Label3D
var _wall_hook: MeshInstance3D
var _door_hook: MeshInstance3D
var _people := Node3D.new()
var _ledger_bundle := Node3D.new()
var _actors: Array[Node3D] = []
var _rigs: Array[FieldNpcRig] = []
var _reveal: Tween


func approach(id: String) -> Vector3:
	return STANDS[id]


func anchor(id: String) -> Vector3:
	match id:
		"ledger": return BOOK_AT
		"pact": return clause_center(1)
		"plaque": return WORK_AT
		"wall": return WALL_AT
	return DOOR_AT


func focus_eye(id: String) -> Vector3:
	match id:
		"ledger": return Vector3(-7.52,1.95,3.54)
		"pact": return Vector3(-3.07,2.23,3.95)
		"plaque": return Vector3(0.96,1.68,3.42)
		"wall": return Vector3(5.81,1.72,4.72)
		"door": return Vector3(10.92,1.79,4.51)
		"ceremony": return Vector3(6.11,1.99,7.82)
	return Vector3(0,2,6)


func focus_look(id: String) -> Vector3:
	match id:
		"ledger": return Vector3(-7.44,1.13,1.30)
		"pact": return Vector3(-3.07,1.05,1.41)
		"plaque": return Vector3(0.94,1.08,1.38)
		"wall": return Vector3(5.47,1.43,0.77)
		"door": return Vector3(10.73,1.98,0.47)
		"ceremony": return Vector3(5.72,1.86,0.66)
	return Vector3.ZERO


func walkable(x: float,z: float) -> bool:
	# The long apron is continuous. Its north edge follows the desks and tea-door steps.
	return x >= -13.2 and x <= 14.0 and z <= 6.50 and z >= (2.14 if x < 2.30 else 1.45)


func ground_height(_x: float,_z: float) -> float:
	return 0.0


func ledger_center(i: int) -> Vector3:
	return Vector3(BOOK_AT.x + (clampi(i,0,2)-1)*0.445,0.93,1.859)


func clause_center(i: int) -> Vector3:
	return Vector3(FOLIO_X[clampi(i,0,2)],1.092,1.39)


func plaque_center() -> Vector3:
	return WORK_AT


func seal_center() -> Vector3:
	return SEAL_AT


func wall_center() -> Vector3:
	return WALL_AT


func door_center() -> Vector3:
	return DOOR_AT


func _ready() -> void:
	var day := DAY.instantiate()
	add_child(day)
	var light := day.get_node("Sunlight") as DirectionalLight3D
	light.light_color = Color("#ffecd2")
	light.light_energy = 0.72
	_materials = {
		"timber": FieldPropKit.qingshan_pbr("timber",Color("#b49c7a"),0.86,Vector3.ONE*1.4),
		"wood": FieldPropKit.qingshan_pbr("timber",Color("#91785d"),0.92,Vector3.ONE*1.15),
		"stone": FieldPropKit.qingshan_pbr("paving",Color("#b9b5a3"),0.94,Vector3.ONE*0.60),
		"roof": FieldPropKit.qingshan_pbr("roof",Color("#828784"),0.92,Vector3.ONE*1.24),
		"plaster": FieldPropKit.qingshan_pbr("plaster",Color("#d5cbb6"),0.90,Vector3.ONE*0.72),
		"earth": FieldPropKit.qingshan_pbr("earth",Color("#9d967d"),0.91,Vector3.ONE*0.68),
		"red": _tone("#8c3732"), "paper": _tone("#e5d4a8"), "ink": _tone("#39463c"),
		"gold": _tone("#d4a15b",0.58,0.18), "green": _tone("#526d53"),
		"iron": _tone("#534d43",0.63,0.52), "brass": _tone("#ae8654",0.49,0.46),
		"jade": _tone("#3b6854",0.39), "linen": _tone("#cbbd99"), "navy": _tone("#384958")}
	_box(self,Vector3(0,-0.24,0),Vector3(110,0.36,106),_materials.earth)
	_model(CENTER,self,"VisitorCenter",Vector3(-3.1,-0.157,-6.67),0.78)
	var porch := _model(PORCH,self,"VisitorsPorch",Vector3.ZERO,1.0)
	var finishes := {"Porch_Wood":"timber","Porch_Frame":"wood","Porch_Roof":"roof","Porch_Stone":"stone","Porch_Plaster":"plaster"}
	for node_name in finishes:
		var part := porch.find_child(node_name,true,false) as MeshInstance3D
		if part:
			part.material_override = _materials[finishes[node_name]]
	_gallery()
	_ledger()
	_terms()
	_workbench()
	_covenant_wall()
	_characters()
	_ready_for_record = true
	set_progress(_record)


func _gallery() -> void:
	_box(self,Vector3(-11.38,0.925,0.67),Vector3(1.78,0.09,1.04),_materials.wood)
	_model(OLD_YARD,self,"HistoricBambooYard",Vector3(-11.38,0.99,0.67),0.058)
	_label(self,"老竹料场　·　建馆前",Vector3(-11.38,0.86,1.205),0.00155,Color("#f3dcb1"))
	_box(self,Vector3(-4.59,3.90,-1.55),Vector3(5.83,0.61,0.12),_materials.wood)
	_label(self,"青 山 访 客 中 心",Vector3(-4.59,3.905,-1.477),0.0068,Color("#ecd2a5"))
	_box(self,Vector3(11.95,2.24,0.31),Vector3(1.45,0.37,0.07),_materials.wood)
	_label(self,"阿芬茶宿",Vector3(11.95,2.24,0.356),0.0042,Color("#f2dbb6"))


func _ledger() -> void:
	var book := Node3D.new()
	book.name = "RedLedger"
	add_child(book)
	book.position = BOOK_AT
	book.rotation.x = deg_to_rad(-55)
	_box(book,Vector3(0,0,-0.035),Vector3(1.53,0.82,0.066),_materials.red)
	_box(book,Vector3(0,0,0.001),Vector3(1.44,0.76,0.032),_materials.paper)
	for face in LEDGER_PAGES:
		_leaf_materials.append(_print(face))
	_page_mesh = _face(book,"OpenSpread",Vector3(0,0,0.025),Vector2(1.425,0.748),_leaf_materials[0])
	for i in 3:
		var tab := _box(self,ledger_center(i),Vector3(0.41,0.072,0.197),_materials.red)
		tab.rotation.x = deg_to_rad(-20)
		_tabs.append(tab)
		var tab_title := _label(tab,["抽成","公账","客源"][i],Vector3(0,0.04,0.006),0.00167,Color("#f5e1b2"))
		tab_title.rotation.x = deg_to_rad(-68)


func _terms() -> void:
	for i in 3:
		var folio := Node3D.new()
		folio.name = "Clause%d" % (i+1)
		folio.position = clause_center(i)
		folio.rotation.x = deg_to_rad(-56)
		add_child(folio)
		_folio_edges.append(_box(folio,Vector3(0,0,-0.018),Vector3(0.752,0.736,0.05),_materials.wood))
		_face(folio,"Folio",Vector3(0,0,0.011),Vector2(0.718,0.703),_print(FOLIOS[i]))
		var marker := _label(folio,"议定",Vector3(0.236,-0.235,0.028),0.00166,Color("#923d31"))
		marker.rotation.z = 0.11
		_accept_marks.append(marker)
	_label(self,"自然好邻居　议约长案",Vector3(-3.33,0.762,1.95),0.0021,Color("#e9d0a3"))


func _workbench() -> void:
	_model_stand(WORK_AT)
	_plaques.append(_model(PLAQUE,self,"WorkbenchPlaque",WORK_AT,1.55))
	_iron.name = "BrandingIron"
	add_child(_iron)
	_rod(_iron,Vector3.ZERO,Vector3(0.06,0.12,0.16),0.021,_materials.iron)
	_rod(_iron,Vector3(0.06,0.12,0.15),Vector3(0.155,0.32,0.34),0.038,_materials.wood)
	_box(_iron,Vector3.ZERO,Vector3(0.197,0.081,0.066),_materials.iron)
	_seal.name = "GreenStamp"
	add_child(_seal)
	_seal.position = SEAL_AT
	_box(_seal,Vector3(0,-0.042,0),Vector3(0.168,0.032,0.152),_materials.wood)
	_box(_seal,Vector3(0,-0.016,0),Vector3(0.148,0.048,0.134),_materials.jade)
	_box(_seal,Vector3(0,0.012,0),Vector3(0.122,0.014,0.110),_materials.gold)
	_rod(_seal,Vector3(0,0.014,0),Vector3(0,0.112,0),0.034,_materials.brass)
	_rod(_seal,Vector3(0,0.088,0),Vector3(0,0.138,0),0.056,_materials.jade)
	_box(self,Vector3(1.784,0.903,1.25),Vector3(0.275,0.071,0.195),_materials.wood)
	_box(self,Vector3(1.784,0.94,1.25),Vector3(0.23,0.015,0.16),_materials.green)
	_label(self,"善水绿印",Vector3(1.54,0.90,1.78),0.00155,Color("#ead6b2"))


func _model_stand(at: Vector3) -> void:
	for side in [-1,1]:
		var x: float = at.x+side*0.416
		_rod(self,Vector3(x,0.866,at.z-0.040),Vector3(x,1.27,at.z-0.09),0.025,_materials.wood)
		_rod(self,Vector3(x,0.872,at.z-0.21),Vector3(x,1.19,at.z-0.089),0.022,_materials.wood)
		_box(self,Vector3(x,0.913,at.z+0.004),Vector3(0.080,0.055,0.16),_materials.brass)


func _covenant_wall() -> void:
	_wall.name = "Wall"
	add_child(_wall)
	_box(_wall,Vector3(4.17,1.37,0.727),Vector3(2.82,1.70,0.075),_materials.paper)
	_prints = _face(_wall,"HouseholdPrints",Vector3(4.17,1.37,0.78),Vector2(2.82,1.70),_print(WITNESSES))
	_empty_sheet = _label(_wall,"青山自然好邻居\n\n商 户 联 名 榜",Vector3(4.17,1.49,0.774),0.0050,Color("#71523b"))
	_box(_wall,Vector3(6.29,1.35,0.734),Vector3(1.14,1.67,0.065),_materials.linen)
	_label(_wall,"示范一号",Vector3(6.29,2.02,0.779),0.00265,Color("#594b35"))
	_wall_hook = _hook(_wall,WALL_AT+Vector3(0,0.35,-0.02))
	_door_hook = _hook(self,DOOR_AT+Vector3(0,0.39,-0.055))
	_plaques.append(_model(PLAQUE,self,"WallPlaque",WALL_AT,1.42))
	_plaques.append(_model(PLAQUE,self,"DoorPlaque",DOOR_AT,1.52))


func _hook(parent: Node3D,at: Vector3) -> MeshInstance3D:
	_rod(parent,at-Vector3(0,0,0.05),at+Vector3(0,0,0.035),0.018,_materials.iron)
	return _rod(parent,at+Vector3(0,0,0.035),at+Vector3(0,0.046,0.045),0.019,_materials.brass)


func _characters() -> void:
	_people.name = "People"
	add_child(_people)
	for item in [[ZHOU,"ZhouSao",-8.82,0.62,13.0],[PRINCIPAL,"Principal",-4.65,0.47,9.0],[WANG,"WangKangyun",2.73,0.98,18.0],[AFEN,"Afen",9.08,0.90,12.0]]:
		var character := _model(item[0],_people,item[1],Vector3(item[2],0,item[3]),1.0)
		character.rotation_degrees.y = item[4]
		_actors.append(character)
		_rigs.append(FieldNpcRig.new(character,&"idle_walker" if character.name == &"WangKangyun" else &"idle",_actors.size()*0.13))
	for i in [0,3]:
		var cloth: Material = _materials.navy if i == 0 else _materials.linen
		_box(_actors[i],Vector3(0,0.83,0.154),Vector3(0.28,0.40,0.014),cloth)
		_box(_actors[i],Vector3(0,1.14,0.144),Vector3(0.21,0.22,0.014),cloth)
		_box(_actors[i],Vector3(0,1.01,0.156),Vector3(0.30,0.028,0.016),cloth)
		for s in [-1,1]:
			_rod(_actors[i],Vector3(s*.08,1.25,.144),Vector3(s*.068,1.39,.096),.008,cloth)

	_ledger_bundle.name = "SignedRegister"
	_actors[0].add_child(_ledger_bundle)
	_ledger_bundle.position = Vector3(-0.202,0.879,0.125)
	_ledger_bundle.rotation.z = -0.18
	_ledger_bundle.rotation.y = 0.24
	_box(_ledger_bundle,Vector3.ZERO,Vector3(0.237,0.313,0.036),_materials.paper)
	for depth in [-0.022,0.022]:
		_box(_ledger_bundle,Vector3(0,0,depth),Vector3(0.252,0.33,0.012),_materials.red)
	_box(_ledger_bundle,Vector3(-0.122,0,0),Vector3(0.023,0.33,0.055),_materials.red)
	_box(_ledger_bundle,Vector3(0,0.062,0.030),Vector3(0.145,0.065,0.007),_materials.paper)
	_label(_ledger_bundle,"联名册",Vector3(0,0.063,0.036),0.00082,Color("#654931"))


func show_page(i: int) -> void:
	_page = clampi(i,0,2)
	if not _ready_for_record:
		return
	_page_mesh.material_override = _leaf_materials[_page]
	for k in 3:
		_tabs[k].material_override = _materials.gold if k == _page else (_materials.green if concern_mask & (1<<k) else _materials.red)


func show_clause(i: int) -> void:
	_clause = clampi(i,0,2)
	if not _ready_for_record:
		return
	for k in 3:
		_folio_edges[k].material_override = _materials.green if k < clause_count else (_materials.gold if k == _clause else _materials.wood)
		_accept_marks[k].visible = k < clause_count


func set_progress(record: Dictionary,animate := false) -> void:
	_record = record.duplicate()
	if not _ready_for_record:
		return
	var was_open := opened
	opened = bool(record.get("done",false))
	concern_mask = int(record.get("concern_mask",7 if record.get("merchants_surveyed",false) or opened else 0))
	clause_count = int(record.get("clause_count",3 if record.get("pact_drafted",false) or opened else 0))
	branded = bool(record.get("branded",opened))
	sealed = bool(record.get("sealed",opened))
	wall_hung = bool(record.get("wall_hung",opened))
	door_hung = bool(record.get("door_hung",opened))
	witness_count = 60 if opened else 0
	show_page(_page)
	show_clause(mini(clause_count,2))
	for i in _plaques.size():
		var board := _plaques[i]
		var writing := board.find_child("BurntInscription",true,false) as Node3D
		var stamp := board.find_child("GreenSeal",true,false) as Node3D
		if writing: writing.visible = branded or i > 0
		if stamp: stamp.visible = sealed or i > 0
		board.visible = [not wall_hung,wall_hung,door_hung][i]
	_wall_hook.visible = not wall_hung
	_door_hook.visible = not door_hung
	_prints.visible = opened
	_empty_sheet.visible = not opened
	set_brand_press(0)
	var positions := [Vector3(2.96,0,1.56),Vector3(2.12,0,1.66),Vector3(3.96,0,1.46),Vector3(7.46,0,1.32)] if opened else [Vector3(-8.82,0,.62),Vector3(-4.65,0,.47),Vector3(2.73,0,.98),Vector3(9.08,0,.90)]
	var yaws := [14.0, 18.0, 10.0, -16.0] if opened else [13.0, 9.0, 18.0, 12.0]
	for k in _actors.size():
		_actors[k].position = positions[k]
		_actors[k].rotation_degrees.y = yaws[k]
	_ledger_bundle.visible = opened
	_rigs[2].set_pose(&"explain_hand" if opened else &"idle_walker",true)
	if _reveal: _reveal.kill()
	_prints.scale = Vector3.ONE
	if opened and not was_open and animate and not EntryPreferences.reduced_motion:
		_prints.scale.y = 0.05
		_reveal = create_tween()
		_reveal.tween_property(_prints,"scale:y",1.0,0.42).set_trans(Tween.TRANS_SINE)


func set_brand_press(progress: float) -> void:
	var amount := 0.0 if EntryPreferences.reduced_motion else clampf(progress,0.0,1.0)
	_iron.position = Vector3(-0.07,1.034,1.11).lerp(WORK_AT+Vector3(-0.12,0,0.087),amount)
	_iron.rotation.z = lerpf(0.72,0.0,amount)
	_iron.rotation.y = lerpf(-0.78,0.0,amount)


func _model(scene: PackedScene,parent: Node3D,id: String,at: Vector3,factor: float) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.name = id
	model.position = at
	model.scale = Vector3.ONE*factor
	parent.add_child(model)
	return model


func _tone(tint: String,roughness := 0.9,metallic := 0.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(tint)
	paint.roughness = roughness
	paint.metallic = metallic
	return paint


func _print(texture: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.roughness = 0.97
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _mesh(parent: Node3D,shape: Mesh,at: Vector3,m: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = m
	instance.position = at
	parent.add_child(instance)
	return instance


func _face(parent: Node3D,id: String,at: Vector3,size: Vector2,m: Material) -> MeshInstance3D:
	var face := QuadMesh.new()
	face.size = size
	var slide := _mesh(parent,face,at,m)
	slide.name = id
	return slide


func _box(parent: Node3D,at: Vector3,size: Vector3,m: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,at,m)


func _rod(parent: Node3D,a: Vector3,b: Vector3,radius: float,m: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 14
	mesh.rings = 1
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	var rod := _mesh(parent,mesh,(a+b)*0.5,m)
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return rod


func _label(parent: Node3D,words: String,at: Vector3,size: float,color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 48
	label.pixel_size = size
	label.position = at
	label.outline_size = 0
	label.modulate = color
	parent.add_child(label)
	return label
