extends PanelContainer

@export var inset := Vector2(34.0, 24.0)


func _ready() -> void:
	position = inset
	if get_viewport() and not get_viewport().size_changed.is_connected(_sync_density):
		get_viewport().size_changed.connect(_sync_density)
	_sync_density()


func _sync_density() -> void:
	if not is_node_ready():
		return
	var compact := get_viewport() != null and get_viewport().get_visible_rect().size.x <= 1020.0
	%Region.add_theme_font_size_override("font_size", 12 if compact else 13)
	%Place.add_theme_font_size_override("font_size", 20 if compact else 24)
	if has_node("%MapMark"):
		%MapMark.custom_minimum_size = Vector2(34, 36) if compact else Vector2(38, 40)
	reset_size()


func set_location(region: String, place: String) -> void:
	%Region.text = region
	%Place.text = place
	%Region.visible = not region.is_empty()
	%Place.visible = not place.is_empty()
	visible = %Region.visible or %Place.visible
	_sync_density()
