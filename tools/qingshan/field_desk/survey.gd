extends SceneTree
## Render the seven reference prints used as architectural sketches on the walking map.
const Display := preload("res://scenes/world/landmark_display.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(680, 480)
	root.transparent_bg = true
	var display := Display.instantiate()
	root.add_child(display)
	display.get_node("Floor").hide()
	var studio: Environment = display.get_node("Studio").environment
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color.TRANSPARENT
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/old_sites.json"))
	for site: Dictionary in catalog.sites:
		display.show_model(load(site.model))
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(out.path_join(site.id + ".png"))
	quit()
