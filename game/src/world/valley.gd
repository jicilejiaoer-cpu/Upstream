extends Node3D
## T01 八户内容入口。复用测试 GLB 房屋，T07 换入正式场景契约。

signal household_selected(id: String)

const HOUSE_SCENE = preload("res://scenes/world/house_hotspot.tscn")


func _ready() -> void:
	var template := $TestValley.find_child("test_house_1", true, false) as Node3D
	for original in $TestValley.find_children("test_house_*", "Node3D", true, false):
		original.hide()
	for marker in $HouseMarkers.get_children():
		var id := String(marker.name)
		if not GameStore.content.households.has(id):
			continue
		var house := HOUSE_SCENE.instantiate()
		house.name = id
		house.household_id = id
		house.position = marker.position
		var model := template.duplicate() as Node3D
		model.position = Vector3.ZERO
		model.rotation = Vector3.ZERO
		model.visible = true
		house.add_child(model)
		house.selected.connect(func(selected_id: String) -> void: household_selected.emit(selected_id))
		$Houses.add_child(house)
