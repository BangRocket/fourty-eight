## EvidenceBoard - The main pannable/zoomable board surface.
## Contains character columns and an unassigned area. Handles pan/zoom input.
extends Control
class_name EvidenceBoard

@export var min_zoom: float = 0.3
@export var max_zoom: float = 1.5
@export var zoom_step: float = 0.1
@export var pan_speed: float = 600.0

var current_zoom: float = 0.8
var board_offset: Vector2 = Vector2.ZERO
var is_panning: bool = false

var board_content: Control
var columns_container: HBoxContainer
var unassigned_area: VBoxContainer
var unassigned_header: Label
var columns: Dictionary = {}
var block_uis: Dictionary = {}


func _ready() -> void:
	_build_board()
	EventBus.board_pan_requested.connect(_on_pan_requested)
	EventBus.block_unlocked.connect(_on_block_unlocked)


func initialize_board() -> void:
	# Clear existing content
	for child in columns_container.get_children():
		child.queue_free()
	for child in unassigned_area.get_children():
		child.queue_free()
	columns.clear()
	block_uis.clear()

	# Create a column for each character
	for char_id: String in CaseData.characters:
		var column := CharacterColumn.new()
		column.character_id = char_id
		columns_container.add_child(column)
		columns[char_id] = column
		column.load_character(char_id)

	# Create block UIs for all blocks
	for block_id: String in CaseData.blocks:
		var block_data: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
		var block_ui := TestimonyBlockUI.new()
		block_ui.block_id = block_id
		block_uis[block_id] = block_ui
		if block_data.assigned_speaker != "" and block_data.assigned_speaker in columns:
			columns[block_data.assigned_speaker].add_block(block_ui)
		else:
			unassigned_area.add_child(block_ui)
		block_ui.load_block_data(block_id)

	# Center the board view
	await get_tree().process_frame
	_center_board()


func _process(delta: float) -> void:
	var pan_input := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		pan_input.x += 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		pan_input.x -= 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		pan_input.y += 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		pan_input.y -= 1
	if pan_input != Vector2.ZERO:
		board_offset += pan_input * pan_speed * delta
		_apply_transform()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_at(event.position, zoom_step)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_at(event.position, -zoom_step)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
			is_panning = event.pressed
			accept_event()
	if event is InputEventMouseMotion and is_panning:
		board_offset += event.relative
		_apply_transform()
		accept_event()


func _zoom_at(screen_pos: Vector2, zoom_delta: float) -> void:
	var old_zoom := current_zoom
	current_zoom = clampf(current_zoom + zoom_delta, min_zoom, max_zoom)
	if current_zoom != old_zoom:
		var zoom_ratio := current_zoom / old_zoom
		board_offset = screen_pos - (screen_pos - board_offset) * zoom_ratio
		_apply_transform()


func _apply_transform() -> void:
	board_content.scale = Vector2(current_zoom, current_zoom)
	board_content.position = board_offset


func _center_board() -> void:
	board_offset = Vector2(10, 60)
	_apply_transform()


func pan_to_block(block_id: String) -> void:
	if block_id not in block_uis:
		return
	var block_ui: TestimonyBlockUI = block_uis[block_id]
	var viewport_center := get_viewport_rect().size / 2.0
	var block_center := block_ui.global_position + block_ui.size / 2.0
	var target_offset := board_offset + (viewport_center - block_center)
	var tween := create_tween()
	tween.tween_property(self, "board_offset", target_offset, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(_apply_transform)


func reassign_block(block_id: String, target_character_id: String, at_index: int = -1) -> void:
	if block_id not in block_uis:
		return
	var block_ui: TestimonyBlockUI = block_uis[block_id]
	var current_parent := block_ui.get_parent()
	if current_parent:
		current_parent.remove_child(block_ui)
	for col: CharacterColumn in columns.values():
		col.assigned_block_ids.erase(block_id)
	if target_character_id in columns:
		columns[target_character_id].add_block(block_ui, at_index)
	else:
		unassigned_area.add_child(block_ui)
		EventBus.block_assigned.emit(block_id, "")
	block_ui._update_display()


func _on_pan_requested(target_position: Vector2) -> void:
	var viewport_center := get_viewport_rect().size / 2.0
	var target_offset := viewport_center - target_position * current_zoom
	var tween := create_tween()
	tween.tween_property(self, "board_offset", target_offset, 0.3)
	tween.tween_callback(_apply_transform)


func _on_block_unlocked(block_id: String) -> void:
	if block_id in block_uis:
		block_uis[block_id]._update_display()


func _build_board() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true

	# Dark background
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.06, 0.09, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# The movable/zoomable content layer
	board_content = Control.new()
	board_content.custom_minimum_size = Vector2(4000, 3000)
	board_content.size = Vector2(4000, 3000)
	add_child(board_content)

	# Main horizontal layout: unassigned area | character columns
	# Using explicit sizes instead of anchors since board_content is transformed
	var main_hbox := HBoxContainer.new()
	main_hbox.custom_minimum_size = Vector2(4000, 3000)
	main_hbox.size = Vector2(4000, 3000)
	main_hbox.add_theme_constant_override("separation", 20)
	board_content.add_child(main_hbox)

	# -- Unassigned area on the left --
	var ua_panel := PanelContainer.new()
	var ua_style := StyleBoxFlat.new()
	ua_style.bg_color = Color(0.08, 0.08, 0.12, 0.8)
	ua_style.border_color = Color(0.4, 0.35, 0.3, 0.4)
	ua_style.border_width_right = 2
	ua_style.content_margin_left = 10
	ua_style.content_margin_right = 10
	ua_style.content_margin_top = 10
	ua_style.content_margin_bottom = 10
	ua_panel.add_theme_stylebox_override("panel", ua_style)
	ua_panel.custom_minimum_size.x = 310
	main_hbox.add_child(ua_panel)

	var ua_scroll := ScrollContainer.new()
	ua_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ua_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ua_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ua_panel.add_child(ua_scroll)

	var ua_inner := VBoxContainer.new()
	ua_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ua_inner.add_theme_constant_override("separation", 8)
	ua_scroll.add_child(ua_inner)

	unassigned_header = Label.new()
	unassigned_header.text = "UNASSIGNED TESTIMONY"
	unassigned_header.add_theme_font_size_override("font_size", 14)
	unassigned_header.add_theme_color_override("font_color", Color(0.7, 0.6, 0.4))
	unassigned_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ua_inner.add_child(unassigned_header)

	var separator := HSeparator.new()
	ua_inner.add_child(separator)

	unassigned_area = VBoxContainer.new()
	unassigned_area.add_theme_constant_override("separation", 8)
	unassigned_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ua_inner.add_child(unassigned_area)

	# -- Character columns area --
	var cols_scroll := ScrollContainer.new()
	cols_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	cols_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	main_hbox.add_child(cols_scroll)

	columns_container = HBoxContainer.new()
	columns_container.add_theme_constant_override("separation", 16)
	columns_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols_scroll.add_child(columns_container)
