extends SceneTree

const ACTOR := preload("res://characters/fieldworker/fieldworker.tscn")
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)

func floor_box(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	parent.add_child(body)
	body.position = center

func run() -> void:
	var level := Node3D.new()
	root.add_child(level)
	floor_box(level, Vector3(0,-0.10,0), Vector3(20,.20,20))
	floor_box(level, Vector3(1.5,1,0), Vector3(.2,2,4))

	var body: Fieldworker = ACTOR.instantiate()
	body.automatic_input = false
	level.add_child(body)
	var other: Fieldworker = ACTOR.instantiate()
	other.automatic_input = false
	level.add_child(other)
	for tick in 120:
		await physics_frame
		body.advance(1.0/60.0, Vector2.RIGHT, true)
	check(body.position.x > .9 and body.position.x < 1.20 and body.is_on_floor(), "Capsule follows the floor and stops at a solid wall")
	check(body.pose == &"idle" and other.pose == &"idle", "Wall contact does not keep the walk cycle running")

	var outcomes: Array[bool] = []
	body.route_finished.connect(func(reached: bool) -> void: outcomes.append(reached))
	body.use_heightfield(func(p: Vector2) -> float: return p.y*.12,
		func(_from: Vector2, to: Vector2) -> bool: return to.x < 2.0)
	body.place(Vector3.ZERO, 0)
	body.follow_path(PackedVector2Array([Vector2(0,1),Vector2(1,1)]))
	for tick in 140:
		body.advance(1.0/60.0)
	check(outcomes == [true] and body.position.distance_to(Vector3(1,.12,1)) < .06, "Route crosses the slope and emits arrival once")
	body.follow_path(PackedVector2Array([Vector2(4,1)]))
	for tick in 180:
		body.advance(1.0/60.0)
	check(outcomes == [true,false] and body.position.x < 2.0, "Blocked route ends once")
	body.follow_path(PackedVector2Array([Vector2(0,0)]))
	body.advance(1.0/60.0, Vector2.DOWN)
	check(not body.following_path and outcomes == [true,false,false], "Manual input cancels automatic travel")
	body.reduced_motion = true
	for tick in 55:
		body.advance(1.0/60.0,Vector2.DOWN*.5)
	check(body.pose == &"walk" and other.pose == &"idle", "Analog movement preserves readable gait and independent playback")
	for tick in 55:
		body.advance(1.0/60.0,Vector2.DOWN,true)
	check(body.pose == &"jog", "Jogging is available through the shared scene")

	var skeleton: Skeleton3D = body.find_children("*","Skeleton3D",true,false)[0]
	var anim: AnimationPlayer = body.find_child("AnimationPlayer",true,false)
	anim.play("jog",0)
	anim.advance(.3)
	for phase in [0.0,.25,.5,.75]:
		anim.seek(phase*anim.current_animation_length,true)
		for side in [".L",".R"]:
			var joints: Array[Vector3] = []
			for name in ["Arm","Forearm","Hand","finger3-1","finger2-1","finger2-3"]:
				joints.append(skeleton.get_bone_global_pose(skeleton.find_bone(name+side)).origin)
			var arm := joints[1]-joints[0]
			var forearm := joints[2]-joints[1]
			var palm := joints[3]-joints[2]
			var elbow := rad_to_deg((-arm).angle_to(forearm))
			check(elbow > 65 and elbow < 106, "Jog elbow folds naturally on both sides")
			check(rad_to_deg(forearm.angle_to(palm)) < 12, "Wrist follows the forearm")
			check(rad_to_deg((joints[4]-joints[2]).angle_to(joints[5]-joints[4])) > 55, "Fingers turn into the palm")
	body.stop()
	check(body.pose == &"idle" and body.velocity.is_zero_approx(), "Stop returns both body and gait to rest")
	level.queue_free()
	await process_frame
	for detail in failures:
		push_error(detail)
	if failures.is_empty():
		print("PASS: shared fieldworker, capsule and heightfield movement, route events, separate instances and running hands")
	quit(0 if failures.is_empty() else 1)
