## DialogueUI - Visual-novel-style narrative dialogue system.
## Typewriter text, portraits, choices, triggered from EventBus.
extends CanvasLayer
class_name DialogueUI

var dialogue_panel: PanelContainer
var speaker_label: Label
var text_label: RichTextLabel
var portrait_left: TextureRect
var portrait_right: TextureRect
var continue_indicator: Label
var choice_container: VBoxContainer
var backdrop: ColorRect

var current_narrative: Dictionary = {}
var current_lines: Array = []
var current_line_index: int = 0
var is_typing: bool = false
var displayed_text: String = ""
var full_text: String = ""
var type_speed: float = 0.03
var type_timer: float = 0.0
var is_active: bool = false

signal dialogue_finished(narrative_id: String)


func _ready() -> void:
	layer = 10
	_build_ui()
	_set_visible(false)
	EventBus.narrative_triggered.connect(_on_narrative_triggered)


func _process(delta: float) -> void:
	if not is_active or not is_typing:
		return
	type_timer += delta
	if type_timer >= type_speed:
		type_timer = 0.0
		if displayed_text.length() < full_text.length():
			displayed_text += full_text[displayed_text.length()]
			text_label.text = displayed_text
		else:
			is_typing = false
			continue_indicator.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or \
	   (event is InputEventKey and event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
		_advance()
		get_viewport().set_input_as_handled()


func play_narrative(narrative_id: String) -> void:
	if narrative_id not in CaseData.narratives:
		return
	current_narrative = CaseData.narratives[narrative_id]
	current_lines = current_narrative.get("lines", [])
	current_line_index = 0
	is_active = true
	GameManager.change_state(GameManager.State.DIALOGUE)
	_set_visible(true)
	_show_line(0)


func _advance() -> void:
	if is_typing:
		displayed_text = full_text
		text_label.text = full_text
		is_typing = false
		continue_indicator.visible = true
		return
	current_line_index += 1
	if current_line_index >= current_lines.size():
		_finish_narrative()
	else:
		_show_line(current_line_index)


func _show_line(index: int) -> void:
	if index < 0 or index >= current_lines.size():
		return
	var line: Dictionary = current_lines[index]
	var speaker_id: String = line.get("speaker", "")
	if speaker_id in CaseData.characters:
		var ch: CaseData.CharacterData = CaseData.characters[speaker_id]
		speaker_label.text = ch.get_shown_name()
		speaker_label.add_theme_color_override("font_color", ch.color)
	else:
		speaker_label.text = line.get("speaker_name", "")
		speaker_label.remove_theme_color_override("font_color")
	portrait_left.visible = false
	portrait_right.visible = false
	var lp: String = line.get("portrait_left", "")
	if lp != "" and ResourceLoader.exists(lp):
		portrait_left.texture = load(lp)
		portrait_left.visible = true
	var rp: String = line.get("portrait_right", "")
	if rp != "" and ResourceLoader.exists(rp):
		portrait_right.texture = load(rp)
		portrait_right.visible = true
	full_text = line.get("text", "")
	displayed_text = ""
	text_label.text = ""
	is_typing = true
	type_timer = 0.0
	continue_indicator.visible = false
	_clear_choices()
	var choices: Array = line.get("choices", [])
	if choices.size() > 0:
		is_typing = false
		displayed_text = full_text
		text_label.text = full_text
		_show_choices(choices)


func _show_choices(choices: Array) -> void:
	for cd in choices:
		var btn := Button.new()
		btn.text = cd.get("text", "...")
		var target_line: int = cd.get("goto_line", current_line_index + 1)
		var trigger_cond: String = cd.get("trigger_condition", "")
		btn.pressed.connect(func():
			if trigger_cond != "":
				EventBus.puzzle_condition_met.emit(trigger_cond)
			current_line_index = target_line - 1
			_clear_choices()
			_advance()
		)
		choice_container.add_child(btn)
	choice_container.visible = true
	continue_indicator.visible = false


func _clear_choices() -> void:
	for child in choice_container.get_children():
		child.queue_free()
	choice_container.visible = false


func _finish_narrative() -> void:
	is_active = false
	_set_visible(false)
	var nid: String = current_narrative.get("id", "")
	for trigger_id in current_narrative.get("triggers_on_complete", []):
		EventBus.puzzle_condition_met.emit(trigger_id)
	match current_narrative.get("next_state", "board"):
		"board": GameManager.change_state(GameManager.State.BOARD)
		"review": GameManager.change_state(GameManager.State.REVIEW)
		"menu": GameManager.change_state(GameManager.State.MENU)
	dialogue_finished.emit(nid)


func _set_visible(v: bool) -> void:
	backdrop.visible = v
	dialogue_panel.visible = v


func _on_narrative_triggered(narrative_id: String) -> void:
	play_narrative(narrative_id)


func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.7)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_top = -220
	dialogue_panel.offset_left = 40
	dialogue_panel.offset_right = -40
	dialogue_panel.offset_bottom = -20
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	ps.border_color = Color(0.3, 0.3, 0.5, 0.8)
	ps.border_width_top = 2
	ps.corner_radius_top_left = 8
	ps.corner_radius_top_right = 8
	ps.content_margin_left = 20
	ps.content_margin_right = 20
	ps.content_margin_top = 15
	ps.content_margin_bottom = 15
	dialogue_panel.add_theme_stylebox_override("panel", ps)
	add_child(dialogue_panel)

	var ihbox := HBoxContainer.new()
	ihbox.add_theme_constant_override("separation", 16)
	dialogue_panel.add_child(ihbox)

	portrait_left = TextureRect.new()
	portrait_left.custom_minimum_size = Vector2(100, 100)
	portrait_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_left.visible = false
	ihbox.add_child(portrait_left)

	var tvbox := VBoxContainer.new()
	tvbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvbox.add_theme_constant_override("separation", 6)
	ihbox.add_child(tvbox)

	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 16)
	speaker_label.add_theme_color_override("font_color", Color(0.8, 0.7, 0.5))
	tvbox.add_child(speaker_label)

	text_label = RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.add_theme_font_size_override("normal_font_size", 15)
	text_label.add_theme_color_override("default_color", Color(0.85, 0.85, 0.9))
	tvbox.add_child(text_label)

	choice_container = VBoxContainer.new()
	choice_container.visible = false
	choice_container.add_theme_constant_override("separation", 4)
	tvbox.add_child(choice_container)

	continue_indicator = Label.new()
	continue_indicator.text = "▼ Click to continue"
	continue_indicator.add_theme_font_size_override("font_size", 11)
	continue_indicator.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	continue_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_indicator.visible = false
	tvbox.add_child(continue_indicator)

	portrait_right = TextureRect.new()
	portrait_right.custom_minimum_size = Vector2(100, 100)
	portrait_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_right.visible = false
	ihbox.add_child(portrait_right)
