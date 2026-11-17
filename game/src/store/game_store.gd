extends Node
## T01 调度标题、场景和人物内容预览，T06 接入模拟状态、dispatch 和存档。

const ContentCatalog = preload("res://src/content/content_catalog.gd")

signal phase_changed(phase: Phase)

enum Phase {
	BOOT, TITLE, PROLOGUE, ROUND_INTRO, LOOK, WALK, DIALOG, OFFER,
	COUNCIL, ARCHIVE, FLOW, INTERLUDE, YEAR_END, ENDING, LEDGER,
	UPSTREAM, TEASER,
}

var phase: Phase = Phase.BOOT
var focus: String = ""
var content := ContentCatalog.new()


func _ready() -> void:
	content.load_households()
	for error in content.errors:
		push_error(error)


func set_phase(next_phase: Phase) -> void:
	if phase == next_phase:
		return
	if next_phase != Phase.DIALOG:
		focus = ""
	phase = next_phase
	phase_changed.emit(phase)


func inspect_household(id: String) -> void:
	if phase != Phase.LOOK or not content.households.has(id):
		return
	focus = id
	set_phase(Phase.DIALOG)
