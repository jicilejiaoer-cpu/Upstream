extends PanelContainer

@export var inset := Vector2(34.0, 29.0)

func _ready() -> void:
	position = inset

func set_location(region: String, place: String) -> void:
	%Region.text = region
	%Place.text = place
	%Region.visible = not region.is_empty()
	%Place.visible = not place.is_empty()
	visible = %Region.visible or %Place.visible
	reset_size()
