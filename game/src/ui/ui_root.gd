extends Control

signal enter_requested
signal continue_requested
signal skip_prologue_requested
signal return_requested
signal close_household_requested

const DialogPanelScript = preload("res://src/ui/dialog_panel.gd")
const OfferPanelScript = preload("res://src/ui/offer_panel.gd")
const CouncilPanelScript = preload("res://src/ui/council_panel.gd")
const InterludePanelScript = preload("res://src/ui/interlude_panel.gd")
const PrologueOverlayScript = preload("res://src/ui/prologue_overlay.gd")
const EndingFlowScript = preload("res://src/ui/ending_flow_panel.gd")
const HudOverlaysScript = preload("res://src/ui/hud_overlays.gd")
const RoundtablePanel = preload("res://src/ui/roundtable_panel.gd")
const MarketPanel = preload("res://src/ui/market_panel.gd")

@onready var title_screen: Control = $Title
@onready var guide = $Preview/Guide
@onready var preview_screen: Control = $Preview
@onready var enter_button: Button = $Title/TitleBox/Entry/Enter
@onready var return_button: Button = $Preview/Return
@onready var household_panel: Control = $HouseholdPanel

var continue_button: Button
var skip_prologue_button: Button
var title_mute_button: Button
var demo_button: Button

var dialog_panel: Control
var offer_panel: Control
var council_panel: Control
var interlude_panel: Control
var prologue_overlay: Control
var ending_flow: Control
var hud_overlays: Control
var roundtable_panel: Control
var market_panel: Control

var _copy: Dictionary = {}


func _ready() -> void:
	var content: Variant = GameStore.content.ui
	if not content is Dictionary or content.is_empty():
		content = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui.json"))
	if not content is Dictionary:
		push_error("res://data/ui.json must contain a JSON object")
		return
	_copy = content
	_apply_copy(content)
	_build_extra_title_buttons()
	_mount_game_panels()

	enter_button.pressed.connect(func() -> void: enter_requested.emit())
	return_button.pressed.connect(func() -> void: return_requested.emit())
	household_panel.close_requested.connect(func() -> void: close_household_requested.emit())
	GameStore.phase_changed.connect(show_phase)
	GameStore.mute_changed.connect(_refresh_title_buttons)

	if not GameStore.content.errors.is_empty():
		enter_button.disabled = true
		var error_dialog := AcceptDialog.new()
		error_dialog.title = "Content Validation Error"
		error_dialog.dialog_text = "\n".join(GameStore.content.errors)
		add_child(error_dialog)
		error_dialog.popup_centered(Vector2i(760, 320))


func bind_world(valley: Node3D, camera: Camera3D) -> void:
	hud_overlays.valley_ref = valley
	hud_overlays.camera_ref = camera


func show_phase(phase: int) -> void:
	var is_title := phase == GameStore.Phase.TITLE
	var is_map_play := (phase == GameStore.Phase.LOOK or phase == GameStore.Phase.WALK)

	title_screen.visible = is_title
	preview_screen.visible = is_map_play
	household_panel.visible = false
	$Header.visible = is_title
	$Footer.visible = is_title

	dialog_panel.visible = (phase == GameStore.Phase.DIALOG)
	offer_panel.visible = (phase == GameStore.Phase.OFFER)
	council_panel.visible = (phase == GameStore.Phase.COUNCIL or phase == GameStore.Phase.ARCHIVE)
	interlude_panel.visible = (phase == GameStore.Phase.INTERLUDE)
	prologue_overlay.visible = (phase == GameStore.Phase.PROLOGUE)
	if roundtable_panel.journal_open:
		roundtable_panel.journal_open = false
		roundtable_panel.journal_toggled.emit(false)
	roundtable_panel.show_screen()
	market_panel.visible = phase == GameStore.Phase.MARKET_DAY
	if market_panel.visible:
		market_panel.show_day()

	if not is_map_play:
		guide.close_modal()

	match phase:
		GameStore.Phase.TITLE:
			ending_flow.hide_all()
			hud_overlays.close_pause_menu()
			_refresh_title_buttons(GameStore.muted)
			enter_button.grab_focus.call_deferred()
		GameStore.Phase.PROLOGUE:
			ending_flow.hide_all()
			prologue_overlay.start_display(GameStore.content.prologue)
		GameStore.Phase.ROUND_INTRO:
			ending_flow.show_round_intro(int(GameStore.sim.get("round", 1)))
		GameStore.Phase.LOOK, GameStore.Phase.WALK:
			ending_flow.hide_all()
			hud_overlays.refresh_hud()
		GameStore.Phase.DIALOG:
			ending_flow.hide_all()
			if not GameStore.focus.is_empty():
				dialog_panel.open_for_household(GameStore.focus)
		GameStore.Phase.OFFER:
			ending_flow.hide_all()
			if not GameStore.focus.is_empty():
				offer_panel.open_for_household(GameStore.focus)
		GameStore.Phase.COUNCIL:
			ending_flow.hide_all()
			council_panel.show_council(GameStore.active_card_id)
		GameStore.Phase.ARCHIVE:
			ending_flow.hide_all()
			council_panel.show_archive(GameStore.active_card_id)
		GameStore.Phase.FLOW, GameStore.Phase.FOLLOWUP_FLOW:
			ending_flow.show_flow()
		GameStore.Phase.INTERLUDE:
			ending_flow.hide_all()
			interlude_panel.open_interlude()
		GameStore.Phase.YEAR_END:
			ending_flow.show_year_end()
		GameStore.Phase.ENDING:
			ending_flow.show_ending()
		GameStore.Phase.LEDGER:
			ending_flow.show_ledger()
		GameStore.Phase.UPSTREAM:
			ending_flow.show_upstream()
		GameStore.Phase.TEASER:
			ending_flow.show_teaser()
		GameStore.Phase.FIELDWORK, GameStore.Phase.ROUND_TABLE, GameStore.Phase.MINUTES, GameStore.Phase.MARKET_DAY:
			ending_flow.hide_all()


func handle_confirm() -> bool:
	if dialog_panel.visible and dialog_panel.handle_confirm():
		return true
	if interlude_panel.visible and interlude_panel.handle_confirm():
		return true
	if ending_flow.visible and ending_flow.handle_confirm():
		return true
	return false


func _build_extra_title_buttons() -> void:
	var entry_row: HBoxContainer = $Title/TitleBox/Entry
	var map_button := Button.new()
	map_button.name = "ChapterMap"
	map_button.theme_type_variation = &"PaperButton"
	map_button.text = _copy["chapterMap"]
	map_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	map_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/chapter_map.tscn"))
	entry_row.add_child(map_button)
	demo_button = Button.new()
	demo_button.theme_type_variation = &"PaperButton"
	demo_button.text = _copy["demo"]
	demo_button.tooltip_text = _copy["demoHint"]
	demo_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	demo_button.pressed.connect(GameStore.start_market_demo)
	entry_row.add_child(demo_button)
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.theme_type_variation = &"PaperButton"
	continue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	continue_button.pressed.connect(func() -> void: continue_requested.emit())
	entry_row.add_child(continue_button)

	skip_prologue_button = Button.new()
	skip_prologue_button.name = "SkipPrologue"
	skip_prologue_button.theme_type_variation = &"PaperButton"
	skip_prologue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip_prologue_button.pressed.connect(func() -> void: skip_prologue_requested.emit())
	entry_row.add_child(skip_prologue_button)

	title_mute_button = Button.new()
	title_mute_button.name = "Mute"
	title_mute_button.theme_type_variation = &"PaperButton"
	title_mute_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	title_mute_button.pressed.connect(func() -> void: GameStore.toggle_mute())
	entry_row.add_child(title_mute_button)

	_refresh_title_buttons(GameStore.muted)


func _refresh_title_buttons(is_muted: bool) -> void:
	if continue_button == null:
		return
	continue_button.text = String(_copy.get("continueSave", "继续走访"))
	continue_button.visible = GameStore.has_save()
	skip_prologue_button.text = String(_copy.get("skipPrologue", "跳过序章"))
	skip_prologue_button.visible = GameStore.prologue_completed
	title_mute_button.text = String(_copy.get("muteOff", "声音：静音")) if is_muted else String(_copy.get("muteOn", "声音：开"))


func _mount_game_panels() -> void:
	hud_overlays = _mount_full(HudOverlaysScript.new(), "HudOverlays", true)
	dialog_panel = _mount_full(DialogPanelScript.new(), "DialogPanel", false)
	offer_panel = _mount_full(OfferPanelScript.new(), "OfferPanel", false)
	council_panel = _mount_full(CouncilPanelScript.new(), "CouncilPanel", false)
	interlude_panel = _mount_full(InterludePanelScript.new(), "InterludePanel", false)
	prologue_overlay = _mount_full(PrologueOverlayScript.new(), "PrologueOverlay", false)
	ending_flow = _mount_full(EndingFlowScript.new(), "EndingFlow", false)
	roundtable_panel = _mount_full(RoundtablePanel.new(), "VillageLedger", false)
	market_panel = _mount_full(MarketPanel.new(), "CreekMarket", false)
	market_panel.is_paused = hud_overlays.is_pause_open
	market_panel.pause_requested.connect(hud_overlays.toggle_pause_menu)
	hud_overlays.journal_requested.connect(roundtable_panel.toggle_journal)
	var menus := _mount_full(Control.new(), "Menus", true)
	menus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_overlays.mount_menus(menus)


func _mount_full(node: Control, node_name: String, start_visible: bool) -> Control:
	node.name = node_name
	node.visible = start_visible
	add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node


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
