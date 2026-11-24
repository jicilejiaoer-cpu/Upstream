extends SceneTree
## Bake seven independent, locally centred first-act landmarks, with +Z at the front.
const Architecture = preload("old_architecture.gd")
const OUT := "res://assets/models/old_qingshan/"
var a: RefCounted

func _initialize() -> void:
	a = Architecture.new()
	for id: String in ["library", "school", "market", "visitor", "nature", "hall", "lake"]:
		a.start(id)
		call("_" + id)
		var packed := PackedScene.new()
		var result := packed.pack(a.root)
		if result == OK:
			result = ResourceSaver.save(packed, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS)
		a.root.free()
		if result != OK:
			push_error("Could not bake %s (%s)" % [id, error_string(result)])
			quit(1)
			return
		print("Baked " + id)
	quit()

func _grass(center: Vector3, width: float, depth: float, tufts: int) -> void:
	var greens := [Color("62643b"), Color("818050"), Color("586445"), Color("9e915f")]
	for i in tufts:
		var foot := center + Vector3(a.rng.randf_range(-width*.5,width*.5),0,a.rng.randf_range(-depth*.5,depth*.5))
		for j in 8:
			var angle: float = a.rng.randf()*TAU
			var lean := Vector3(sin(angle),0,cos(angle))
			var across := Vector3(lean.z,0,-lean.x)
			var h: float = a.rng.randf_range(.24,.76)
			var base := foot+lean*.05
			var middle := foot+Vector3.UP*h*.67+lean*.12
			var tip := foot+Vector3.UP*h+lean*.34
			var col: Color = greens[(i+j)%greens.size()]
			a.geo.quad("Pigment",base-across*.017,base+across*.017,middle+across*.035,middle-across*.035,col)
			a.geo.quad("Pigment",middle-across*.035,middle+across*.035,tip+across*.003,tip-across*.003,col)

func _steps(x: float, z: float, width: float, count: int, riser := .16) -> void:
	for i in count:
		var height := (count-i)*riser
		a.box("Stone",x,height*.5-.015,z+i*.36,width,height,.38,a.tint(.82,.96))

func _star(center: Vector3, r: float) -> void:
	for i in 5:
		var angle := i*TAU/5.0
		var points := PackedVector3Array()
		for offset in [-1,0,1]:
			var theta: float = angle+offset*PI/5.0
			var radius := r if offset == 0 else r*.4
			points.append(center+Vector3(sin(theta),cos(theta),0)*radius)
		a.geo.quad("Pigment",center,points[0],points[1],points[2],Color("af8d75"))

func _library() -> void:
	# Approximate 16.8 by 39.45 m footprint of the existing library reconstruction.
	# The old entrance photograph shows a stepped rendered front and infilled brick bays.
	a.box("Stone",0,-.12,0,17.15,.85,39.8)
	a.box("Soil",0,.33,0,16.6,.2,39.2)
	for side in [-1,1]:
		a.box("Earth",side*8.25,2.90,0,.38,5.25,39.2)
		a.box("Stone",side*8.26,.55,0,.42,.75,39.3)
		for i in 9:
			var z := -15.8+i*3.64
			a.box("DarkWood",side*8.46,3.54,z,.09,1.34,1.18)
			for k in 4:
				a.box("Wood",side*8.53,3.54,z-.52+k*.34,.08,1.33,.08)
	a.box("Earth",0,2.87,-19.56,16.82,5.16,.42)
	a.box("Wood",0,.62,-17.67,15.8,.55,3.1)
	a.part("EarthenHallAndStage")
	for i in range(1,11):
		var z := -19.7+i*39.4/11.0
		var bow: float = a.rng.randf_range(-.14,.14)
		for side in [-1,1]:
			var foot := Vector3(side*5.32,.43,z)
			a.beam("Stone",foot,foot+Vector3.UP*.42,.40,.33)
			a.beam("DarkWood",foot+Vector3.UP*.40,Vector3(side*5.32+bow,6.19,z+.12),.22,.17)
			a.beam("Wood",Vector3(side*8.34,5.20,z),Vector3(bow,8.46,z+.04),.19,.135)
			a.beam("Wood",Vector3(side*4.6,5.45,z),Vector3(side*2.0+bow,7.5,z),.13,.11)
		a.beam("DarkWood",Vector3(-8.4,5.28,z+.09),Vector3(0,5.48,z+bow),.22,.19)
		a.beam("DarkWood",Vector3(0,5.48,z+bow),Vector3(8.4,5.25,z),.19,.22)
		a.beam("Wood",Vector3(0,5.44,z),Vector3(bow,8.45,z),.13,.11)
	a.part("TenTimberTrusses")
	a.roof(Vector3.ZERO,40.25,8.95,5.27,3.38,true,true)
	a.part("BrokenPantilesAndExposedPurlins")
	var face := 19.78
	a.box("Pebble",0,5.90,face,17.2,1.55,.44)
	a.box("Pebble",0,7.75,face,9.25,2.15,.46)
	for sx in [-1,1]:
		a.box("Lime",sx*6.68,2.91,face,3.75,5.0,.44)
		a.box("Brick",sx*3.37,1.63,face,2.50,2.58,.40)
		a.box("Pebble",sx*6.31,6.69,face,3.56,.33,.52)
		a.box("Concrete",sx*6.4,6.92,face,4.39,.17,.62)
		for x in [sx*8.36,sx*4.65]:
			var h := 8.7 if absf(x)<5 else 6.92
			a.box("Concrete",x,h*.50,face+.13,.37,h,.49)
		a.window(sx*6.53,4.34,face+.23,1.65,1.12,true)
		a.beam("Concrete",Vector3(sx*2.35,.45,face+.88),Vector3(sx*2.35,3.16,face+.88),.23,.19)
		a.box("Concrete",sx*2.35,3.10,face+.88,.58,.20,.55)
	a.door(0,face,2.16,2.68)
	a.box("Concrete",0,3.26,face+.57,9.28,.32,1.74)
	for i in 37:
		a.box("Wood",-4.49+i*.249,3.94,face+1.36,.064,1.08,.075,a.tint(.63,.88))
	for h in [3.45,4.46]:
		a.box("DarkWood",0,h,face+1.36,9.14,.09,.12)
	for i in 6:
		a.box("Lime",-4.00+i*1.60,4.65,face,.35,1.6,.36)
	a.plate("library",0,7.20,face+.24,5.05,.97)
	_star(Vector3(0,8.12,face+.25),.32)
	a.box("Concrete",0,8.88,face,9.62,.18,.64)
	_steps(0,face+.71,3.02,3)
	a.part("SteppedEntranceAndBalcony")
	for i in 53:
		var x: float = a.rng.randf_range(-7.8,7.8)
		var z: float = a.rng.randf_range(-1,12)
		a.box("Roof",x,.45+a.rng.randf()*.12,z,.26,.08,.35,a.tint(.65,.92))
	for side in [-1,1]:
		_grass(Vector3(side*6.42,.12,20.83),3.25,1.45,41)
		_grass(Vector3(side*8.8,.12,0),.7,34,65)
	a.part("FallenTilesAndWeeds")

func _school() -> void:
	a.building(Vector3(-4.4,0,-5.4),32,8.0,3.95,1.93,"Lime",8)
	a.door(-4.4,-1.33,2.0,2.75)
	a.plate("school",-4.4,3.42,-1.27,3.15,.67)
	a.part("DisusedClassroomRange")
	a.building(Vector3(15.4,0,-1.0),6.6,12.8,3.1,1.34,"Brick",2)
	a.door(15.4,5.47,2.31,2.5)
	a.part("WorkshopWing")
	for i in 7:
		for j in range(4-i%3):
			a.box("Wood",3+i*.45,.20+j*.19,5.3,.38,.18,4.7-j*.16,a.tint(.72,.99))
	for i in 5:
		for j in 4:
			a.box("Brick",-11.0+i*.75,.24+j*.31,6.7,.74,.30,1.9,a.tint(.80,1.0))
	for sx in [-1,1]:
		a.box("Brick",sx*4.55,1.24,9.45,.76,2.80,.78)
		a.box("Concrete",sx*4.55,2.68,9.45,.89,.18,.90)
		a.box("Lime",sx*9.9,.75,9.45,10.0,1.57,.34)
	_grass(Vector3(-14,.04,8.2),8,2,31)
	a.part("FactoryYardAndGate")

func _basket(center: Vector3, radius: float, height: float) -> void:
	# Open, flared willow baskets with four visible hoops and interlaced uprights.
	for i in 14:
		var angle := TAU*i/14
		var dr := Vector3(cos(angle),0,sin(angle))
		var next := Vector3(cos(angle+TAU/14),0,sin(angle+TAU/14))
		a.beam("Bamboo",center+dr*radius*.66,center+dr*radius+Vector3.UP*height,.024)
		for j in 4:
			var t := (j+1)/4.0
			var lift := Vector3.UP*height*t
			var r := radius*lerpf(.66,1,t)
			a.beam("Bamboo",center+dr*r+lift,center+next*r+lift,.028)
		a.geo.quad("Thatch",center+dr*radius*.66,center+next*radius*.66,center+next*radius*.93+Vector3.UP*height*.90,center+dr*radius*.93+Vector3.UP*height*.90)

func _awning(center: Vector3, w: float, d: float, h: float, mat: String, col: Color) -> void:
	for sx in [-1,1]:
		for sz in [-1,1]:
			var foot := center+Vector3(sx*(w*.5-.23),0,sz*(d*.5-.24))
			a.beam("Bamboo",foot,foot+Vector3(.08,h-.40*sz,.12),.11,.075)
	var nr := ceili(w/.65)
	for i in nr:
		var x0 := w*(float(i)/nr-.5)
		var x1 := w*(float(i+1)/nr-.5)
		var sag0 := .13*sin(i*PI/nr)+.065*sin(i*.8)
		var sag1 := .13*sin((i+1)*PI/nr)+.065*sin((i+1)*.8)
		var near0 := center+Vector3(x0,h-.40-sag0,d*.5)
		var near1 := center+Vector3(x1,h-.40-sag1,d*.5)
		var far0 := center+Vector3(x0,h+.4-sag0,-d*.5)
		var far1 := center+Vector3(x1,h+.4-sag1,-d*.5)
		var mid0 := near0.lerp(far0,.53)-Vector3.UP*.18
		var mid1 := near1.lerp(far1,.53)-Vector3.UP*.18
		var stripe := col.darkened(.11) if mat == "Canvas" and i%5==1 else col
		a.geo.quad(mat,near0,near1,mid1,mid0,stripe)
		a.geo.quad(mat,mid0,mid1,far1,far0,stripe)
		a.geo.quad(mat,near0-Vector3.UP*.19,near1-Vector3.UP*.19,near1,near0,col)
	for sz in [-1,1]:
		a.beam("Bamboo",center+Vector3(-w*.49,h-.40*sz-.11,sz*d*.48),center+Vector3(w*.49,h-.40*sz-.11,sz*d*.48),.105,.085)

func _market() -> void:
	for i in 3:
		var x := (i-1)*6.45
		var offset := Vector3(x,0, -1.3+(.82 if i==1 else 0.0))
		var fabric: Color = [Color("777f86"),Color("c1a682"),Color("79918a")][i]
		_awning(offset,6.1,4.35,3.36,"Canvas",fabric)
		a.box("Wood",x,.96,offset.z+.84,5.31,.21,1.45)
		for sx in [-1,1]:
			for sz in [-1,1]:
				a.box("DarkWood",x+sx*2.1,.45,offset.z+.84+sz*.5,.16,.94,.16)
		for j in 4:
			var c := Vector3(x+(j-1.5)*1.05,1.08,offset.z+.82)
			_basket(c,.44,.29)
			for n in 5:
				var p := c+Vector3(.19*cos(n*2.4),.18,.19*sin(n*2.4))
				var color: Color = [Color("778151"),Color("927d51"),Color("9e7051")][(i+j)%3]
				a.beam("Pigment",p,p+Vector3.UP*.20,.14,.07,color)
		_basket(Vector3(x+2.16,.04,offset.z+2.82),.54,.66)
	a.part("ThreeBambooStallsAndWovenBaskets")
	for i in 6:
		a.box("Wood",-5.6+i*.95,.39,4.85,.94,.16,.66)
	for x in [-5.2,-1.45]:
		a.box("Stone",x,.16,4.85,.37,.40,.62)
	_grass(Vector3(1,.03,-4.8),19,1.2,45)
	a.part("BenchesAndVerge")

func _visitor() -> void:
	_awning(Vector3(-4.8,0,-1.9),11.6,7.1,3.72,"Thatch",Color.WHITE)
	for i in 44:
		var x := -10.4+i*.26
		a.beam("Thatch",Vector3(x,4.06,-5.5),Vector3(x+.03,3.18,1.77),.082,.064,a.tint(.72,1.0))
	for i in 23:
		a.box("Wood",-10.36+i*.49,1.57,-5.32,.44,3.61,.14,a.tint(.59,.93))
	a.part("OpenSidedBambooShed")
	for layer in 5:
		for i in range(8-layer):
			var p := Vector3(4.55,-.01+layer*.265+.14,-2.10+i*.33+layer*.16)
			var l: float = a.rng.randf_range(8.9,11.6)
			var col: Color = [Color("c8ae74"),Color("b8ae83"),Color("969a74")][i%3]
			a.beam("Bamboo",p+Vector3.LEFT*l*.50,p+Vector3.RIGHT*l*.50,.15,.12,col)
			for j in 12:
				var q := p+Vector3.RIGHT*(j-5.5)*.73
				a.beam("Bamboo",q,q+Vector3.RIGHT*.045,.151,.151,Color("7e785a"))
	for x in [-8.1,-2.8]:
		a.box("Wood",x,.82,1.0,2.39,.18,1.2)
		for sx in [-1,1]:
			a.box("Wood",x+sx*.9,.42,1.0,.19,.83,.93)
	_grass(Vector3(5,.02,1.15),10,.9,22)
	a.part("CutCulmsAndSawBenches")

func _nature() -> void:
	# Dongwu Primary School had a two-storey brick-and-concrete block and a separate earth store.
	var x := -4.6
	var z := -1.9
	a.box("Stone",x,.14,z,18.45,.70,7.2)
	a.box("Brick",x,3.56,z,18.2,6.78,7.0)
	for y in [.41,3.46,6.88]:
		a.box("Concrete",x,y,z,18.62,.24,7.35)
	a.box("Lime",x,7.21,z+3.49,18.57,.64,.23)
	for i in 7:
		for y in [1.91,5.13]:
			a.window(x-7.45+i*2.5,y,z+3.55,1.66,1.53,i%3==1)
	for i in 5:
		var cx := x-8.68+i*4.34
		a.box("Concrete",cx,3.36,z+5.0,.29,6.69,.36)
		if i < 4:
			a.box("Brick",cx+2.16,3.88,z+5.0,4.02,.71,.19)
			a.box("Concrete",cx+2.16,4.32,z+5.0,4.25,.14,.25)
	for y in [3.42,6.80]:
		a.box("Concrete",x,y,z+4.16,18.26,.24,2.1)
	a.door(x,1.67,1.53,2.59)
	a.plate("nature",x,2.99,1.72,2.55,.54)
	for i in 18:
		var h := (i+1)*.181
		a.box("Concrete",x-8.65+i*.27,h*.5,z+4.11,.29,h,1.42)
	a.part("BrickSchoolAndAccessGallery")
	a.building(Vector3(10.1,0,-.8),8.3,6.12,3.12,1.44,"Earth",2)
	a.door(10.1,2.32,1.42,2.37)
	_grass(Vector3(10,.04,3.71),7.8,1.3,36)
	a.part("RammedEarthStore")

func _hall() -> void:
	a.building(Vector3(0,0,-1.3),23.8,11.8,4.65,1.82,"Brick",7)
	a.part("VillageMeetingHall")
	var face := 4.69
	for x in [-2.0,0,2.0]:
		a.door(x,face,1.76,2.76)
	a.box("Lime",0,3.95,face+.10,7.40,1.25,.30)
	a.box("Concrete",0,3.14,face+1.04,8.70,.26,2.73)
	a.plate("hall",0,3.98,face+.27,3.62,.86)
	for x in [-3.89,3.89]:
		a.box("Concrete",x,1.75,face+2.11,.34,2.87,.37)
	_steps(0,face+2.05,8.62,3)
	var sign := Vector3(8.20,0,6.23)
	for sx in [-1,1]:
		a.beam("Wood",sign+Vector3(sx*1.52,0,0),sign+Vector3(sx*1.52,2.37,0),.09)
	a.box("DarkWood",sign.x,1.65,sign.z,3.32,1.38,.18)
	for i in 6:
		a.box("Pigment",sign.x-1.16+.46*i,1.72,sign.z+.101,.33,.56,.02,Color("c0ad84"))
	a.box("Roof",sign.x,2.47,sign.z,3.62,.14,.57)
	_grass(Vector3(-8,.04,5.89),5,1.3,27)
	a.part("PorchAndNoticeBoard")

func _lake() -> void:
	# The local zero is the bank crest. The boat floats .36 m below it in the original reservoir.
	for i in 8:
		var y := .24-i*.18
		var w := 3.95-.14*i
		a.box("Stone",-.9,y-.34,-3.56+i*.79,w,.68,.86,a.tint(.74,1.0))
	for side in [-1,1]:
		for i in 11:
			var x: float = -1.0+side*(2.25+a.rng.randf_range(.0,1.45))
			var z: float = a.rng.randf_range(-2.1,3.3)
			var y := -.18-(z+2.1)*.12
			a.beam("Stone",Vector3(x,y-.48,z),Vector3(x+.06,y+.12,z+.05),a.rng.randf_range(.35,.68),a.rng.randf_range(.16,.43),a.tint(.69,.98))
	a.part("OldStoneWaterSteps")
	var boat := Vector3(3.07,-.36,3.42)
	# Planked hull curves up and narrows at both ends; thwarts remain visible from shore.
	for i in 16:
		var t0 := -1.0+i/8.0
		var t1 := t0+.125
		for side in [-1,1]:
			for j in 3:
				var u0 := j/3.0
				var u1 := (j+1)/3.0
				var p := _hull(boat,t0,u0,side)
				var q := _hull(boat,t1,u0,side)
				var r := _hull(boat,t1,u1,side)
				var s := _hull(boat,t0,u1,side)
				a.geo.quad("Wood",p,q,r,s,a.tint(.68,.91))
				if j==2:
					a.beam("DarkWood",s,r,.044)
	a.box("DarkWood",boat.x,boat.y+.04,boat.z,.58,.13,3.99)
	for i in [-1,0,1]:
		a.box("Wood",boat.x,boat.y+.26,boat.z+i*1.16,1.12,.109,.28)
	a.beam("Wood",boat+Vector3(-.49,.35,-1.73),boat+Vector3(.48,.45,2.18),.042,.06)
	var pole := Vector3(-3.6,-1.36,2.64)
	a.box("Wood",pole.x,pole.y+1.16,pole.z,.16,2.65,.14)
	for i in 12:
		var red := Color("9a4537") if i%2==0 else Color("d3cab0")
		a.box("Pigment",pole.x,pole.y+i*.18+.12,pole.z+.085,.13,.17,.021,red)
	a.beam("Wood",Vector3(1.55,-.69,1.44),Vector3(1.55,.38,1.44),.10,.085)
	a.beam("Bamboo",Vector3(1.55,.18,1.44),boat+Vector3(0,.34,-2.0),.022)
	_grass(Vector3(-4,.0,-2.55),1.31,2.24,31)
	a.part("PuntMooringAndLevelGauge")

func _hull(center: Vector3, t: float, u: float, side: int) -> Vector3:
	var half_width := .73*(1-pow(absf(t),2.35))+.045
	return center+Vector3(side*half_width*lerpf(.47,1,u),-.13+.50*u+.24*pow(absf(t),2.5),t*2.55)
