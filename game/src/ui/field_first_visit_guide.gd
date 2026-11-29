extends PanelContainer
## A foldout on the village map, populated by the same live pin as its task card.

signal go(task_id: String)
signal skipped

var task_id := ""


func _ready() -> void:
	minimum_size_changed.connect(reset_size)
	%GuideGo.pressed.connect(func() -> void: go.emit(task_id))
	%GuideSkip.pressed.connect(func() -> void: skipped.emit())


func present(pin: Dictionary, copy: Dictionary) -> void:
	task_id = String(pin.id)
	%Place.text = String(pin.place)
	%Title.text = String(pin.title)
	var reason := String(pin.summary)
	var first_stop := reason.find("。")
	%Reason.text = reason.left(first_stop + 1) if first_stop >= 0 else reason
	var person := String(pin.who)
	var go_label := String(copy.meet) % person if not person.is_empty() and person.length() <= 5 else String(copy.open_card)
	%GuideGo.text = go_label
	%GuideSkip.text = copy.skip
	%GuideGo.accessibility_description = "%s　%s" % [%Title.text, %Reason.text]
	show()
	%GuideGo.grab_focus()


func choices() -> Array[Button]:
	return [%GuideGo, %GuideSkip]
