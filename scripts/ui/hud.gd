## HUD - Progress bar, case title, buttons, notifications overlay.
extends CanvasLayer
class_name HUD

var progress_bar: ProgressBar
var progress_label: Label
var case_title_label: Label
var check_button: Button
var save_button: Button
var notification_label: Label
var notification_timer: float = 0.0


func _ready() -> void:
	layer = 5
	_build_ui()
	EventBus.block_unlocked.connect(func(_id): _update_progress())
	EventBus.block_assigned.connect(func(_id, _cid): _update_progress())
	EventBus.block_reordered.connect(func(_id, _idx): _update_progress())
	EventBus.case_solved.connect(func(): show_notification("CASE SOLVED!", 5.0, Color(0.3, 0.9, 0.4)))
	EventBus.puzzle_condition_met.connect(_on_condition_met)


func _process(delta: float) -> void:
	if notification_timer > 0:
		notification_timer -= delta
		if notification_timer <= 0:
			notification_label.visible = false


func initialize() -> void:
	case_title_label.text = CaseData.case_info.get("title", "Untitled Case")
	_update_progress()


func show_notification(text: String, duration: float = 3.0, color: Color = Color(0.8, 0.8, 0.9)) -> void:
	notification_label.text = text
	notification_label.add_theme_color_override("font_color", color)
	notification_label.visible = true
	notification_timer = duration


func _update_progress() -> void:
	var p := GameManager.get_progress()
	progress_bar.value = p * 100.0
	progress_label.text = "%d / %d correct" % [GameManager.correctly_placed_count, GameManager.total_block_count]


func _on_check_pressed() -> void:
	if GameManager.check_case_solved():
		show_notification("CASE SOLVED! All testimony correctly arranged!", 5.0, Color(0.3, 0.9, 0.4))
	else:
		var wrong := 0
		for bid in CaseData.blocks:
			if not CaseData.blocks[bid].is_correctly_placed():
				wrong += 1
		show_notification("%d blocks still need attention." % wrong, 3.0, Color(0.9, 0.7, 0.3))


func _on_save_pressed() -> void:
	GameManager.save_game()
	show_notification("Game saved.", 2.0)


func _on_condition_met(condition_id: String) -> void:
	if condition_id in CaseData.conditions:
		var desc: String = CaseData.conditions[condition_id].description
		if desc != "":
			show_notification(desc, 2.5, Color(0.5, 0.8, 1.0))


func _build_ui() -> void:
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 50
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.06, 0.06, 0.09, 0.85)
	ts.border_color = Color(0.2, 0.2, 0.3, 0.5)
	ts.border_width_bottom = 1
	ts.content_margin_left = 16
	ts.content_margin_right = 16
	ts.content_margin_top = 8
	ts.content_margin_bottom = 8
	top_bar.add_theme_stylebox_override("panel", ts)
	add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	top_bar.add_child(hbox)

	case_title_label = Label.new()
	case_title_label.text = "UNSOLVED CASE"
	case_title_label.add_theme_font_size_override("font_size", 18)
	case_title_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	hbox.add_child(case_title_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	var pvbox := VBoxContainer.new()
	pvbox.add_theme_constant_override("separation", 2)
	hbox.add_child(pvbox)
	progress_label = Label.new()
	progress_label.text = "0 / 0 correct"
	progress_label.add_theme_font_size_override("font_size", 11)
	progress_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pvbox.add_child(progress_label)
	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(180, 8)
	progress_bar.max_value = 100.0
	progress_bar.show_percentage = false
	pvbox.add_child(progress_bar)

	check_button = Button.new()
	check_button.text = "Check Solution"
	check_button.pressed.connect(_on_check_pressed)
	hbox.add_child(check_button)

	save_button = Button.new()
	save_button.text = "Save"
	save_button.pressed.connect(_on_save_pressed)
	hbox.add_child(save_button)

	var controls := Label.new()
	controls.text = "Right-click: Pan / Assign  |  Scroll: Zoom  |  WASD: Navigate"
	controls.add_theme_font_size_override("font_size", 11)
	controls.add_theme_color_override("font_color", Color(0.4, 0.4, 0.5))
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.offset_left = 10
	controls.offset_bottom = -10
	controls.offset_top = -30
	add_child(controls)

	notification_label = Label.new()
	notification_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notification_label.offset_top = 60
	notification_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification_label.add_theme_font_size_override("font_size", 16)
	notification_label.visible = false
	add_child(notification_label)
