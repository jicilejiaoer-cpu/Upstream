@tool
extends EditorScenePostImport

const Materials = preload("res://src/world/qingshan/materials.gd")


func _post_import(scene: Node) -> Object:
	var palette := Materials.new()
	for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := instance.mesh as ArrayMesh
		for i in mesh.get_surface_count():
			var original := mesh.surface_get_material(i)
			if original:
				mesh.surface_set_material(i, palette.get_material(original.resource_name))
		if String(instance.name).begins_with("Roads") or String(instance.name).begins_with("Pond") or String(instance.name).begins_with("Reservoir"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return scene
