@tool
extends EditorPlugin

var _exporter := FieldPacks.new()

func _enter_tree() -> void:
	add_export_plugin(_exporter)

func _exit_tree() -> void:
	remove_export_plugin(_exporter)


class FieldPacks extends EditorExportPlugin:
	const Credits := preload("res://src/content/game_credits.gd")
	var _html_path := ""

	func _get_name() -> String:
		return "QingshanFieldPacks"

	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		_html_path = path if "web" in features and path.get_extension() == "html" else ""
		var source := ProjectSettings.globalize_path(Credits.REPOSITORY_LEDGER)
		var file := FileAccess.open(source, FileAccess.READ)
		if file == null:
			_ledger_error(source, error_string(FileAccess.get_open_error()))
			return
		var size := file.get_length()
		var bytes := file.get_buffer(size)
		if size == 0 or bytes.size() != size:
			_ledger_error(source, "expected a complete, nonempty file")
			return
		add_file(Credits.PACKED_LEDGER, bytes, false)

	func _ledger_error(source: String, reason: String) -> void:
		var message := "Cannot package CREDITS.md from %s: %s" % [source, reason]
		get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, "Credits", message)

	func _export_end() -> void:
		if _html_path.is_empty():
			return
		var tool := ProjectSettings.globalize_path("res://../tools/qingshan/web_field_packs.py")
		var output := []
		var python := "python" if OS.get_name() == "Windows" else "python3"
		var result := OS.execute(python, [tool, ProjectSettings.globalize_path(_html_path)], output, true)
		_html_path = ""
		if result != 0:
			var message := "Web 资源分包失败（%s） %s" % [result, "\n".join(output)]
			get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, "Web", message)
			push_error(message)
		else:
			print("\n".join(output).strip_edges())
