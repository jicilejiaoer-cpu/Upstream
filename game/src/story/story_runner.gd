class_name StoryRunner
extends RefCounted
## Pure-GDScript Ink story runner executing compiled game/data/story.json.
## Supports EXTERNAL state bindings, conditional blocks, diverts, choices, and # action: tags.

var _story: Dictionary = {}
var _externals: Dictionary = {}
var _current_knot: String = ""
var _lines: Array[String] = []
var _choices: Array[Dictionary] = []
var _done: bool = false


func load_story(story_data: Dictionary) -> void:
	_story = story_data


func bind_external(func_name: String, callable: Callable) -> void:
	_externals[func_name] = callable


func start(knot_name: String) -> void:
	_lines.clear()
	_choices.clear()
	_done = false
	_enter_knot(knot_name)


func get_lines() -> Array[String]:
	return _lines.duplicate()


func get_choices() -> Array[Dictionary]:
	return _choices.duplicate(true)


func is_done() -> bool:
	return _done


func choose(index: int) -> Dictionary:
	if index < 0 or index >= _choices.size():
		return {"actions": [], "done": true}
	var chosen: Dictionary = _choices[index]
	var actions: Array[String] = []
	for tag: String in chosen.get("tags", []):
		if tag.begins_with("action:"):
			actions.append(tag.substr(7).strip_edges())
	var divert: String = String(chosen.get("divert", ""))
	_lines.clear()
	_choices.clear()
	if divert.is_empty() or divert == "DONE" or divert == "END":
		_done = true
	else:
		_enter_knot(divert)
	return {
		"actions": actions,
		"done": _done,
	}


func _enter_knot(knot_name: String) -> void:
	_current_knot = knot_name
	var knots: Dictionary = _story.get("knots", {})
	if not knots.has(knot_name):
		push_error("StoryRunner: unknown knot '%s'" % knot_name)
		_done = true
		return
	var nodes: Array = knots[knot_name]
	_execute_nodes(nodes)


func _execute_nodes(nodes: Array) -> void:
	for node: Dictionary in nodes:
		var op: String = String(node.get("op", ""))
		match op:
			"text":
				_lines.append(String(node["text"]))
			"branch":
				for branch: Dictionary in node.get("branches", []):
					if _eval_condition(String(branch.get("cond", ""))):
						_execute_nodes(branch.get("body", []))
						break
			"choice":
				_choices.append({
					"text": String(node["text"]),
					"tags": node.get("tags", []).duplicate(),
					"divert": String(node.get("divert", "")),
				})
			"divert":
				var target: String = String(node.get("target", ""))
				if target == "DONE" or target == "END" or target.is_empty():
					_done = true
				else:
					_enter_knot(target)
				return


func _eval_condition(expr: String) -> bool:
	var trimmed := expr.strip_edges()
	if trimmed == "else" or trimmed == "true":
		return true
	if trimmed == "false":
		return false
	if trimmed.begins_with("not "):
		return not _eval_condition(trimmed.substr(4))
	# Check comparisons: ==, !=, >=, <=, >, <
	for cmp in ["==", "!=", ">=", "<=", ">", "<"]:
		var pos := trimmed.find(cmp)
		if pos != -1:
			var lhs: Variant = _eval_value(trimmed.substr(0, pos).strip_edges())
			var rhs: Variant = _eval_value(trimmed.substr(pos + cmp.length()).strip_edges())
			match cmp:
				"==": return lhs == rhs
				"!=": return lhs != rhs
				">=": return float(lhs) >= float(rhs)
				"<=": return float(lhs) <= float(rhs)
				">": return float(lhs) > float(rhs)
				"<": return float(lhs) < float(rhs)
	return bool(_eval_value(trimmed))


func _eval_value(token: String) -> Variant:
	var t := token.strip_edges()
	if t == "true":
		return true
	if t == "false":
		return false
	if (t.begins_with("\"") and t.ends_with("\"")) or (t.begins_with("'") and t.ends_with("'")):
		return t.substr(1, t.length() - 2)
	if t.is_valid_int():
		return int(t)
	if t.is_valid_float():
		return float(t)
	# External function call: name("arg")
	var paren := t.find("(")
	if paren != -1 and t.ends_with(")"):
		var fn := t.substr(0, paren).strip_edges()
		var arg_raw := t.substr(paren + 1, t.length() - paren - 2).strip_edges()
		if _externals.has(fn):
			var cb: Callable = _externals[fn]
			if arg_raw.is_empty():
				return cb.call()
			return cb.call(_eval_value(arg_raw))
		push_error("StoryRunner: unbound external '%s'" % fn)
	return false
