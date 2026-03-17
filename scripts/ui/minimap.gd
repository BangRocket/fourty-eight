## Minimap - Board overview in the corner. Colored dots for blocks.
## Flashing = solvable. Click to navigate.
extends PanelContainer
class_name Minimap

@export var minimap_size: Vector2 = Vector2(220, 160)

var draw_area: Control
var progress_label: Label
var board_ref: EvidenceBoard = null
var flash_timer: float = 0.0
var flash_on: bool = true
var block_dots: Dictionary = {}


func _ready() -> void:
	_build_ui()
	EventBus.block_unlocked.connect(func(_id: String) -> void: _rebuild_dots())
	EventBus.block_assigned.connect(func(_id: String, _cid: String) -> void: _rebuild_dots())
	EventBus.block_reordered.connect(func(_id: String, _idx: int) -> void: _rebuild_dots())
	EventBus.minimap_focus_requested.connect(_on_focus_requested)


func connect_to_board(board: EvidenceBoard) -> void:
	board_ref = board
	_rebuild_dots()


func _process(delta: float) -> void:
	flash_timer += delta
	if flash_timer > 0.5:
		flash_timer = 0.0
		flash_on = not flash_on
		draw_area.queue_redraw()
	progress_label.text = "%d%%" % int(GameManager.get_progress() * 100)


func _rebuild_dots() -> void:
	block_dots.clear()
	if board_ref == null:
		return
	var total_cols: int = CaseData.characters.size() + 1
	var unassigned_index: int = 0
	for block_id: String in CaseData.blocks:
		var block: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
		if block.assigned_speaker == "":
			block_dots[block_id] = {
				"position": Vector2(0.05, clampf(0.15 + unassigned_index * 0.08, 0.0, 0.95)),
				"color": _get_dot_color(block),
				"is_solvable": _is_solvable(block),
				"is_correct": block.is_correctly_placed(),
			}
			unassigned_index += 1
	var col_index: int = 1
	for char_id: String in CaseData.characters:
		var block_index: int = 0
		for block_id: String in CaseData.blocks:
			var block: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
			if block.assigned_speaker == char_id:
				block_dots[block_id] = {
					"position": Vector2(clampf(float(col_index) / float(total_cols), 0.0, 1.0), clampf(0.15 + block_index * 0.08, 0.0, 0.95)),
					"color": _get_dot_color(block),
					"is_solvable": _is_solvable(block),
					"is_correct": block.is_correctly_placed(),
				}
				block_index += 1
		col_index += 1
	draw_area.queue_redraw()


func _get_dot_color(block: CaseData.TestimonyBlockData) -> Color:
	if not block.is_unlocked:
		return Color(0.3, 0.3, 0.3, 0.5)
	if block.is_correctly_placed():
		return Color(0.3, 0.9, 0.4)
	match block.block_type:
		"blue": return Color(0.3, 0.5, 0.9)
		"purple": return Color(0.7, 0.3, 0.8)
		"yellow": return Color(0.9, 0.8, 0.2)
	return Color.WHITE


func _is_solvable(block: CaseData.TestimonyBlockData) -> bool:
	if block.is_unlocked or block.unlock_condition == "":
		return false
	return GameManager.check_condition(block.unlock_condition)


func _on_draw() -> void:
	var s: Vector2 = draw_area.size
	var total_cols: int = CaseData.characters.size() + 1
	for i: int in range(1, total_cols):
		var x_pos: float = float(i) / float(total_cols) * s.x
		draw_area.draw_line(Vector2(x_pos, 0), Vector2(x_pos, s.y), Color(0.3, 0.3, 0.4, 0.3), 1.0)
	for block_id: String in block_dots:
		var dot: Dictionary = block_dots[block_id]
		var pos: Vector2 = Vector2(dot["position"]) * s
		var color: Color = Color(dot["color"])
		var radius: float = 4.0
		if dot["is_solvable"] and not flash_on:
			color.a = 0.2
		if dot["is_correct"]:
			radius = 3.0
			draw_area.draw_circle(pos, radius + 2, Color(0.3, 0.9, 0.4, 0.3))
		draw_area.draw_circle(pos, radius, color)


func _on_draw_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		var click_norm: Vector2 = mouse_event.position / draw_area.size
		var closest_id: String = ""
		var closest_dist: float = 999.0
		for block_id: String in block_dots:
			var dot_pos: Vector2 = Vector2(block_dots[block_id]["position"])
			var dist: float = click_norm.distance_to(dot_pos)
			if dist < closest_dist:
				closest_dist = dist
				closest_id = block_id
		if closest_id != "" and closest_dist < 0.1 and board_ref:
			board_ref.pan_to_block(closest_id)


func _on_focus_requested(block_id: String) -> void:
	if board_ref:
		board_ref.pan_to_block(block_id)


func _build_ui() -> void:
	custom_minimum_size = minimap_size
	size = minimap_size

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.9)
	style.border_color = Color(0.3, 0.3, 0.4, 0.6)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "BOARD MAP"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	progress_label = Label.new()
	progress_label.text = "0%"
	progress_label.add_theme_font_size_override("font_size", 10)
	progress_label.add_theme_color_override("font_color", Color(0.4, 0.8, 0.5))
	header.add_child(progress_label)

	draw_area = Control.new()
	draw_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	draw_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	draw_area.draw.connect(_on_draw)
	draw_area.gui_input.connect(_on_draw_input)
	vbox.add_child(draw_area)
