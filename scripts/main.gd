## Main - Root scene controller. Ties everything together.
## Creates all UI systems and manages state transitions.
extends Control

var evidence_board: EvidenceBoard
var minimap: Minimap
var hud: HUD
var dialogue_ui: DialogueUI
var evidence_input: EvidenceInputPanel
var assignment_menu: AssignmentMenu
var title_screen: CanvasLayer


func _ready() -> void:
	# Make this root control fill the entire window
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_build_title_screen()
	_build_game_systems()
	_show_title_screen()
	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.case_solved.connect(_on_case_solved)


func _build_game_systems() -> void:
	# Evidence Board - main gameplay surface
	evidence_board = EvidenceBoard.new()
	evidence_board.visible = false
	add_child(evidence_board)

	# HUD overlay (CanvasLayer, renders above board)
	hud = HUD.new()
	hud.visible = false
	add_child(hud)

	# Minimap - anchored bottom-right via CanvasLayer so it's always on screen
	var minimap_layer := CanvasLayer.new()
	minimap_layer.layer = 5
	add_child(minimap_layer)
	minimap = Minimap.new()
	minimap.visible = false
	minimap_layer.add_child(minimap)

	# Dialogue UI (CanvasLayer at layer 10)
	dialogue_ui = DialogueUI.new()
	add_child(dialogue_ui)

	# Evidence Input Panel
	var input_layer := CanvasLayer.new()
	input_layer.layer = 8
	add_child(input_layer)
	evidence_input = EvidenceInputPanel.new()
	input_layer.add_child(evidence_input)

	# Assignment Menu (right-click context menu)
	assignment_menu = AssignmentMenu.new()
	assignment_menu.board_ref = evidence_board
	add_child(assignment_menu)


func _build_title_screen() -> void:
	title_screen = CanvasLayer.new()
	title_screen.layer = 20
	add_child(title_screen)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.05, 0.08, 1.0)
	title_screen.add_child(bg)

	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 20)
	title_screen.add_child(center)

	var title := Label.new()
	title.text = "UNSOLVED"
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "A Mystery Investigation Engine"
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 30
	center.add_child(spacer)

	var new_btn := Button.new()
	new_btn.text = "New Investigation"
	new_btn.custom_minimum_size = Vector2(220, 45)
	new_btn.add_theme_font_size_override("font_size", 16)
	new_btn.pressed.connect(_on_new_game)
	center.add_child(new_btn)

	var cont_btn := Button.new()
	cont_btn.text = "Continue"
	cont_btn.custom_minimum_size = Vector2(220, 45)
	cont_btn.add_theme_font_size_override("font_size", 16)
	cont_btn.pressed.connect(_on_continue)
	cont_btn.disabled = not FileAccess.file_exists(GameManager.SAVE_PATH)
	center.add_child(cont_btn)

	var credits := Label.new()
	credits.text = "Built with the Unsolved Engine\nInspired by 'No Case Should Remain Unsolved' by Somi"
	credits.add_theme_font_size_override("font_size", 11)
	credits.add_theme_color_override("font_color", Color(0.3, 0.3, 0.4))
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	credits.offset_top = -50
	title_screen.add_child(credits)


func _on_new_game() -> void:
	GameManager.start_new_game()
	_start_board()


func _on_continue() -> void:
	GameManager.start_new_game()
	GameManager.load_game()
	_start_board()


func _start_board() -> void:
	title_screen.visible = false
	evidence_board.initialize_board()
	evidence_board.visible = true
	minimap.connect_to_board(evidence_board)
	minimap.visible = true
	hud.visible = true
	hud.initialize()
	if "intro" in CaseData.narratives:
		EventBus.narrative_triggered.emit("intro")


func _show_title_screen() -> void:
	title_screen.visible = true
	evidence_board.visible = false
	minimap.visible = false
	hud.visible = false


func _on_game_state_changed(new_state: String, _old_state: String) -> void:
	match new_state:
		"MENU": _show_title_screen()
		"BOARD":
			evidence_board.visible = true
			minimap.visible = true
			hud.visible = true


func _on_case_solved() -> void:
	if "ending" in CaseData.narratives:
		await get_tree().create_timer(1.0).timeout
		EventBus.narrative_triggered.emit("ending")


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.current_state != GameManager.State.BOARD:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var clicked := _find_block_at(event.global_position)
		if clicked and clicked.block_data and clicked.block_data.is_unlocked:
			assignment_menu.show_for_block(clicked.block_id, event.global_position)
			get_viewport().set_input_as_handled()


func _find_block_at(pos: Vector2) -> TestimonyBlockUI:
	for block_id: String in evidence_board.block_uis:
		var ui: TestimonyBlockUI = evidence_board.block_uis[block_id]
		if Rect2(ui.global_position, ui.size).has_point(pos):
			return ui
	return null
