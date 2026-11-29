extends RefCounted
## A turn selected on the small Web desk is consumed once by the full village.

const DESK := "res://scenes/ui/web_field_entry.tscn"

static var uses_light_desk := false
static var turn := ""


static func take_turn() -> String:
	var selected := turn
	turn = ""
	return selected


static func developer_requested() -> bool:
	if "--field-map-dev" in OS.get_cmdline_user_args() or ProjectSettings.get_setting("field_records/start_in_developer", false):
		return true
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		return String(window.location.search).trim_prefix("?").split("&").has("mode=developer")
	return false


static func mark_drawn(control: Control, mark: String) -> void:
	if not OS.has_feature("web"):
		return
	await RenderingServer.frame_post_draw
	if is_instance_valid(control) and control.is_visible_in_tree():
		JavaScriptBridge.get_interface("performance").mark(mark)
