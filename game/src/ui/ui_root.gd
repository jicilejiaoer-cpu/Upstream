extends Control

signal enter_requested
signal return_requested
signal close_household_requested

@onready var title_screen: Control = $Title
@onready var guide = $Preview/Guide
@onready var preview_screen: Control = $Preview
@onready var enter_button: Button = $Title/TitleBox/Entry/Enter
@onready var return_button: Button = $Preview/Return
@onready var household_panel: Control = $HouseholdPanel

var _copy: Dictionary = {}


func _ready() -> void:
	var content: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui.json"))
	if not content is Dictionary:
		push_error("res://data/ui.json must contain a JSON object")
		return
	_apply_copy(content)
	_copy = content
	enter_button.pressed.connect(func() -> void: enter_requested.emit())
	return_button.pressed.connect(func() -> void: return_requested.emit())
	household_panel.close_requested.connect(func() -> void: close_household_requested.emit())
	GameStore.phase_changed.connect(show_phase)
	if not GameStore.content.errors.is_empty():
		enter_button.disabled = true
		var error_dialog := AcceptDialog.new()
		error_dialog.title = "households.json"
		error_dialog.dialog_text = "\n".join(GameStore.content.errors)
		add_child(error_dialog)
		error_dialog.popup_centered(Vector2i(760, 280))


func show_phase(phase: int) -> void:
	var is_title := phase == GameStore.Phase.TITLE
	title_screen.visible = is_title
	preview_screen.visible = phase == GameStore.Phase.LOOK
	household_panel.visible = phase == GameStore.Phase.DIALOG
	$Header.visible = is_title
	$Footer.visible = is_title
	if not preview_screen.visible:
		guide.close_modal()
	if household_panel.visible:
		household_panel.show_household(GameStore.content.households[GameStore.focus], _copy)
	if is_title:
		enter_button.grab_focus.call_deferred()
	elif preview_screen.visible:
		return_button.grab_focus.call_deferred()


func _apply_copy(copy: Dictionary) -> void:
	$Header/Wordmark.text = copy["englishTitle"]
	$Header/PreviewLabel.text = copy["previewLabel"]
	$Title/TitleBox/Chapter.text = copy["chapter"]
	$Title/TitleBox/Heading.text = copy["title"]
	$Title/TitleBox/English.text = copy["englishTitle"]
	$Title/TitleBox/Tagline.text = copy["tagline"]
	$Footer/Competition.text = copy["competition"]
	$Footer/Notice.text = copy["fictionNotice"]
	enter_button.text = copy["enter"]
	return_button.text = copy["returnToTitle"]
