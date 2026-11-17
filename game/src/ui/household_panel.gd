extends Control

signal close_requested

@onready var close_button: Button = $Paper/Content/Header/Close


func _ready() -> void:
	close_button.pressed.connect(func() -> void: close_requested.emit())


func show_household(record: Dictionary, copy: Dictionary) -> void:
	$Paper/Content/Header/Caption.text = copy["householdPreview"]
	$Paper/Content/Body/Person/Name.text = record["name"]
	$Paper/Content/Body/Person/Who.text = record["who"]
	$Paper/Content/Body/Person/KeepsakeLabel.text = copy["keepsakeLabel"]
	$Paper/Content/Body/Person/Keepsake.text = record["keepsake"]
	$Paper/Content/Body/Story/Quote.text = record["quote"]
	$Paper/Content/Body/Story/NeedLabel.text = copy["needLabel"]
	$Paper/Content/Body/Story/Need.text = record["needText"]
	close_button.text = copy["closeHousehold"]
	close_button.grab_focus.call_deferred()
