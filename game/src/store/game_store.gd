extends Node
## T01 只调度标题和场景预览，T06 在此接入模拟状态、dispatch 和存档。

signal phase_changed(phase: Phase)

enum Phase {
	BOOT, TITLE, PROLOGUE, ROUND_INTRO, LOOK, WALK, DIALOG, OFFER,
	COUNCIL, ARCHIVE, FLOW, INTERLUDE, YEAR_END, ENDING, LEDGER,
	UPSTREAM, TEASER,
}

var phase: Phase = Phase.BOOT


func set_phase(next_phase: Phase) -> void:
	if phase == next_phase:
		return
	phase = next_phase
	phase_changed.emit(phase)
