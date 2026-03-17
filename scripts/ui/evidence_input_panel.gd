## EvidenceInputPanel - Popup for entering evidence (dates, codes, names).
## For purple block unlocks.
extends PanelContainer
class_name EvidenceInputPanel

var prompt_label: Label
var input_field: LineEdit
var submit_button: Button
var cancel_button: Button
var feedback_label: Label
var target_condition_id: String = ""
var expected_answer: String = ""
var is_active: bool = false

signal evidence_submitted(condition_id: String, is_correct: bool)


func _ready() -> void:
	_build_ui()
	visible = false


func show_for_condition(condition_id: String) -> void:
	if condition_id not in CaseData.conditions:
		return
	var cond: CaseData.UnlockCondition = CaseData.conditions[condition_id]
	target_condition_id = condition_id
	expected_answer = cond.required_evidence.to_lower().strip_edges()
	prompt_label.text = cond.description
	input_field.text = ""
	feedback_label.text = ""
	feedback_label.visible = false
	visible = true
	is_active = true
	input_field.grab_focus()


func dismiss() -> void:
	visible = false
	is_active = false


func _on_submit() -> void:
	if not is_active:
		return
	var answer := input_field.text.to_lower().strip_edges()
	if answer == expected_answer:
		feedback_label.text = "Correct!"
		feedback_label.add_theme_color_override("font_color", Color(0.3, 0.9, 0.4))
		feedback_label.visible = true
		EventBus.puzzle_condition_met.emit(target_condition_id)
		evidence_submitted.emit(target_condition_id, true)
		await get_tree().create_timer(0.8).timeout
		dismiss()
	else:
		feedback_label.text = "That's not right. Keep investigating."
		feedback_label.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
		feedback_label.visible = true
		evidence_submitted.emit(target_condition_id, false)
		var orig := position
		var tw := create_tween()
		tw.tween_property(self, "position:x", orig.x + 8, 0.05)
		tw.tween_property(self, "position:x", orig.x - 8, 0.05)
		tw.tween_property(self, "position:x", orig.x, 0.05)


func _build_ui() -> void:
	custom_minimum_size = Vector2(400, 180)
	set_anchors_and_offsets_preset(PRESET_CENTER)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.15, 0.98)
	style.border_color = Color(0.6, 0.3, 0.7, 0.8)
	style.set_border_width_all(2)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 15
	style.content_margin_bottom = 15
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	prompt_label = Label.new()
	prompt_label.text = "Enter evidence:"
	prompt_label.add_theme_font_size_override("font_size", 14)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(prompt_label)

	input_field = LineEdit.new()
	input_field.placeholder_text = "Type your answer..."
	input_field.add_theme_font_size_override("font_size", 16)
	input_field.text_submitted.connect(func(_t): _on_submit())
	vbox.add_child(input_field)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	cancel_button = Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(dismiss)
	row.add_child(cancel_button)
	submit_button = Button.new()
	submit_button.text = "Submit"
	submit_button.pressed.connect(_on_submit)
	row.add_child(submit_button)

	feedback_label = Label.new()
	feedback_label.add_theme_font_size_override("font_size", 13)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.visible = false
	vbox.add_child(feedback_label)
