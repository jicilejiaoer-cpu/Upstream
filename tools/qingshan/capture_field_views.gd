extends SceneTree
## Run against the game project with a rendering window at 1280 × 800.
## Capture the same camera pose that opens each destination in the old village.

func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capturing field views requires a graphics display.")
		quit(1)
		return
	var scratch := DirAccess.create_temp("qingshan-view-capture")
	root.get_node("OldVisit").save_path = scratch.get_current_dir().path_join("visits.json")
	change_scene_to_file("res://scenes/world/old_qingshan.tscn")
	await scene_changed
	var rig = current_scene.get_node("CameraRig")
	current_scene.get_node("Overlay").hide()
	for index in rig.sites.size():
		rig.show_site(index)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var path := "res://assets/field_desk/views/%s.webp" % rig.sites[index].id
		if frame.save_webp(path, true, 0.88) != OK:
			push_error("Could not save " + path)
			quit(1)
			return
		print(path)
	quit()
