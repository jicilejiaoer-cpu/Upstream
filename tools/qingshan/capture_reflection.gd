extends SceneTree
## Four 90-degree faces from the reservoir, sampled by the water material at runtime.

func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var world := load("res://scenes/world/valley.tscn").instantiate() as Node3D
	root.add_child(world)
	world.set_mood(0)
	world.set_process(false)
	world.get_node("Waterfront").planar_enabled = false
	world.get_node("EcoVisuals").hide()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(512,512)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 90.
	camera.far = 12000.
	camera.position = Vector3(1380.10,130.40,-484.62)
	viewport.add_child(camera)
	camera.current = true
	world.get_node("Civic/Reservoir_Longwu").hide()
	var strip := Image.create_empty(2048,512,false,Image.FORMAT_RGB8)
	var directions := [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
	for i in directions.size():
		camera.look_at(camera.position+directions[i],Vector3.UP)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var face := viewport.get_texture().get_image()
		face.convert(Image.FORMAT_RGB8)
		strip.blit_rect(face,Rect2i(0,0,512,512),Vector2i(i*512,0))
	var err := strip.save_webp("res://assets/textures/qingshan/lake-shore.webp",true,.92)
	world.queue_free()
	await process_frame
	print("Reservoir shoreline capture: ",error_string(err))
	quit(0 if err == OK else 1)
