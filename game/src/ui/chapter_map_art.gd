extends RefCounted


static func texture(folder: String, id: String) -> Texture2D:
	for extension in ["png", "webp"]:
		var path := "res://assets/chapter_map/%s/%s.%s" % [folder, id, extension]
		if ResourceLoader.exists(path, "Texture2D"):
			return load(path) as Texture2D
	return null
