extends RefCounted
## T01 内容预览的最小校验。事件 effects、CSV 和 Ink 管线在 T05 接入。

const HOUSEHOLD_IDS: Array[String] = ["h01", "h02", "h03", "h04", "h05", "h06", "h07", "h08"]
const TEXT_FIELDS: Array[String] = ["name", "who", "needText", "keepsake", "quote", "arc"]

var households: Dictionary = {}
var errors: PackedStringArray = []


func load_households(path: String = "res://data/households.json") -> void:
	households.clear()
	var parser := JSON.new()
	var result := parser.parse(FileAccess.get_file_as_string(path))
	if result != OK:
		errors = ["%s line %d: %s" % [path, parser.get_error_line(), parser.get_error_message()]]
		return
	errors = validate_households(parser.data)
	if not errors.is_empty():
		return
	for record: Dictionary in parser.data:
		households[record["id"]] = record


static func validate_households(value: Variant) -> PackedStringArray:
	var issues: PackedStringArray = []
	if not value is Array:
		return ["households: expected an array"]
	var seen: Array[String] = []
	for index in value.size():
		var record: Variant = value[index]
		var location := "households[%d]" % index
		if not record is Dictionary:
			issues.append("%s: expected an object" % location)
			continue
		var id: Variant = record.get("id")
		if not id is String or not id in HOUSEHOLD_IDS:
			issues.append("%s.id: expected h01 through h08" % location)
		elif id in seen:
			issues.append("%s.id: duplicate %s" % [location, id])
		else:
			seen.append(id)
		for field in TEXT_FIELDS:
			var text: Variant = record.get(field)
			if not text is String or text.strip_edges().is_empty():
				issues.append("%s.%s: expected non-empty text" % [location, field])
		if not record.get("draft") is bool:
			issues.append("%s.draft: expected a boolean" % location)
	for id in HOUSEHOLD_IDS:
		if not id in seen:
			issues.append("households: missing %s" % id)
	return issues
