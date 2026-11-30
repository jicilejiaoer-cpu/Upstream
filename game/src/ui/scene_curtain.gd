extends CanvasLayer
## Frameless Xuan-ink chapter curtain inspired by Oriental cinema & Black Myth title cards.

const FONT_MED := preload("res://assets/fonts/lxgw_wenkai_medium.ttf")
const SFX_CURTAIN := preload("res://assets/audio/sfx/curtain_xuan_ink.wav")
const FONT_REG := preload("res://assets/fonts/lxgw_wenkai_regular.ttf")

const CURTAIN_SHADER_CODE := "shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.18, 1.0);
	float dist = clamp(length(centered) * 1.35, 0.0, 1.0);
	vec3 center_ink = vec3(0.055, 0.092, 0.088);
	vec3 deep_xuan = vec3(0.020, 0.034, 0.033);
	vec3 col = mix(center_ink, deep_xuan, smoothstep(0.0, 1.0, dist));
	COLOR = vec4(col, 0.985);
}
"


static func _tracked_font(base: Font, glyph_space: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = glyph_space
	return fv


static func _build_gossamer_wing(left_side: bool) -> HBoxContainer:
	var wing := HBoxContainer.new()
	wing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing.alignment = BoxContainer.ALIGNMENT_CENTER
	wing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wing.add_theme_constant_override("separation", 8)

	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(76, 1)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.color = Color(0.847, 0.729, 0.494, 0.38)

	var mark := Label.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.text = "◇"
	mark.add_theme_font_override("font", FONT_REG)
	mark.add_theme_font_size_override("font_size", 11)
	mark.add_theme_color_override("font_color", Color(0.847, 0.729, 0.494, 0.68))

	if left_side:
		wing.add_child(line)
		wing.add_child(mark)
	else:
		wing.add_child(mark)
		wing.add_child(line)
	return wing


static func transition_to_scene(
	tree: SceneTree,
	scene_path: String,
	place_text: String,
	title_text: String,
	subtitle_text: String,
	before_swap: Callable,
	on_fail: Callable
) -> void:
	var curtain := CanvasLayer.new()
	curtain.layer = 96
	var root_rect := Control.new()
	root_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	root_rect.modulate.a = 0.0
	curtain.add_child(root_rect)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = CURTAIN_SHADER_CODE
	var smat := ShaderMaterial.new()
	smat.shader = sh
	backdrop.material = smat
	backdrop.color = Color(0.025, 0.045, 0.043, 0.98)
	root_rect.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_rect.add_child(center)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	if not place_text.is_empty():
		var place_lbl := Label.new()
		place_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place_lbl.text = "·   " + place_text + "   ·"
		place_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place_lbl.add_theme_font_override("font", _tracked_font(FONT_REG, 3))
		place_lbl.add_theme_font_size_override("font_size", 15)
		place_lbl.add_theme_color_override("font_color", Color(0.847, 0.729, 0.494, 0.90))
		box.add_child(place_lbl)

	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 24)
	box.add_child(title_row)

	title_row.add_child(_build_gossamer_wing(true))

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = title_text
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", _tracked_font(FONT_MED, 8))
	title_lbl.add_theme_font_size_override("font_size", 38)
	title_lbl.add_theme_color_override("font_color", Color(0.961, 0.941, 0.894, 1.0))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	title_row.add_child(title_lbl)

	title_row.add_child(_build_gossamer_wing(false))

	if not subtitle_text.is_empty():
		var sub_lbl := Label.new()
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.text = subtitle_text
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.add_theme_font_override("font", _tracked_font(FONT_REG, 2))
		sub_lbl.add_theme_font_size_override("font_size", 15)
		sub_lbl.add_theme_color_override("font_color", Color(0.77, 0.80, 0.78, 0.82))
		box.add_child(sub_lbl)

	tree.root.add_child(curtain)
	if DisplayServer.get_name() != "headless":
		var c_sfx := AudioStreamPlayer.new()
		c_sfx.stream = SFX_CURTAIN
		c_sfx.bus = &"UI" if AudioServer.get_bus_index("UI") >= 0 else &"Master"
		c_sfx.volume_db = -11.5
		curtain.add_child(c_sfx)
		c_sfx.play()
	var fade_in := curtain.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade_in.tween_property(root_rect, "modulate:a", 1.0, 0.28)
	await fade_in.finished

	if not before_swap.call():
		on_fail.call()
		curtain.queue_free()
		return

	if tree.change_scene_to_file(scene_path) != OK:
		on_fail.call()
		curtain.queue_free()
		return

	await tree.scene_changed
	root_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	await tree.process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var fade_out := curtain.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade_out.tween_property(root_rect, "modulate:a", 0.0, 0.40)
	await fade_out.finished
	curtain.queue_free()


static func unveil_over_scene(tree: SceneTree, tint := Color(0.03, 0.055, 0.052, 0.76), duration := 0.32) -> void:
	var prefs := tree.root.get_node_or_null("EntryPreferences")
	if DisplayServer.get_name() == "headless" or (prefs != null and bool(prefs.get("reduced_motion"))):
		return
	var curtain := CanvasLayer.new()
	curtain.layer = 95
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = tint
	curtain.add_child(veil)
	tree.root.add_child(curtain)
	var tw := curtain.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(veil, "modulate:a", 0.0, duration)
	tw.tween_callback(curtain.queue_free)
