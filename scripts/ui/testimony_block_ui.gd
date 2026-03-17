## TestimonyBlockUI - A Single Testimony Card on the Board
## Shows text, illustration, keywords, lock state. Color-coded by type.
extends PanelContainer
class_name TestimonyBlockUI

@export var block_id: String = ""

var header_label: Label
var text_label: RichTextLabel
var lock_overlay: ColorRect
var lock_label: Label
var type_indicator: ColorRect
var speaker_label: Label
var order_label: Label
var highlight_effect: ColorRect
var block_data: CaseData.TestimonyBlockData = null
var is_dragging: bool = false
var drag_offset: Vector2 = Vector2.ZERO

const TYPE_COLORS: Dictionary = {
	"blue": Color(0.3, 0.5, 0.8, 1.0),
	"purple": Color(0.6, 0.3, 0.7, 1.0),
	"yellow": Color(0.8, 0.7, 0.2, 1.0),
}
const BLOCK_SIZE := Vector2(280, 200)

func _ready() -> void:
	custom_minimum_size = BLOCK_SIZE
	size = BLOCK_SIZE
	_build_ui()
	EventBus.keyword_clicked.connect(_on_global_keyword_clicked)
	EventBus.block_unlocked.connect(_on_block_unlocked)
	if block_id != "":
		load_block_data(block_id)

func load_block_data(id: String) -> void:
	block_id = id
	if block_id not in CaseData.blocks:
		return
	block_data = CaseData.blocks[block_id]
	_update_display()

func _update_display() -> void:
	if block_data == null:
		return
	var type_color: Color = Color.GRAY
	if block_data.block_type in TYPE_COLORS:
		type_color = TYPE_COLORS[block_data.block_type]
	type_indicator.color = type_color
	if block_data.is_unlocked:
		lock_overlay.visible = false
		text_label.visible = true
		_set_rich_text_with_keywords()
	else:
		lock_overlay.visible = true
		text_label.visible = false
		match block_data.block_type:
			"blue":
				lock_label.text = "Find keywords: %s" % ", ".join(block_data.hashtags)
			"purple":
				lock_label.text = "Evidence required"
			"yellow":
				lock_label.text = "Arrange timeline correctly"

	if block_data.assigned_speaker != "" and block_data.assigned_speaker in CaseData.characters:
		speaker_label.text = CaseData.characters[block_data.assigned_speaker].get_shown_name()
	elif block_data.assigned_speaker != "":
		speaker_label.text = block_data.assigned_speaker
	else:
		speaker_label.text = "[ Unassigned ]"

	order_label.text = "#%d" % (block_data.current_order + 1) if block_data.current_order >= 0 else "#?"

	# Style based on correct placement
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	if block_data.is_unlocked and block_data.is_correctly_placed():
		style.bg_color = Color(0.15, 0.15, 0.2, 0.95)
		style.border_color = Color(0.3, 0.8, 0.4, 0.8)
		style.set_border_width_all(2)
	else:
		style.bg_color = Color(0.12, 0.12, 0.18, 0.95)
		style.border_color = type_color * 0.7
		style.set_border_width_all(1)
	add_theme_stylebox_override("panel", style)

func _set_rich_text_with_keywords() -> void:
	if block_data == null:
		return
	var display_text: String = block_data.text
	for keyword: String in block_data.keywords:
		var kw_color: Color = Color.CYAN
		if block_data.block_type in TYPE_COLORS:
			kw_color = TYPE_COLORS[block_data.block_type]
		var color_hex: String = kw_color.to_html(false)
		display_text = display_text.replace(
			keyword,
			"[url=%s][color=#%s]%s[/color][/url]" % [keyword, color_hex, keyword]
		)
	text_label.clear()
	text_label.append_text(display_text)

func set_highlighted(highlighted: bool) -> void:
	highlight_effect.visible = highlighted
	if highlighted:
		var tween := create_tween()
		tween.tween_property(highlight_effect, "modulate:a", 0.0, 1.5)
		tween.tween_callback(func() -> void: highlight_effect.visible = false)

func _gui_input(event: InputEvent) -> void:
	if not block_data or not block_data.is_unlocked:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				drag_offset = event.position
				var p := get_parent()
				if p:
					p.move_child(self, p.get_child_count() - 1)
			else:
				is_dragging = false
	if event is InputEventMouseMotion and is_dragging:
		position += event.relative

func _on_text_meta_clicked(meta: Variant) -> void:
	EventBus.keyword_clicked.emit(str(meta), block_id)

func _on_global_keyword_clicked(keyword: String, source_block_id: String) -> void:
	if source_block_id == block_id:
		return
	if block_data and keyword in block_data.keywords and block_data.is_unlocked:
		set_highlighted(true)
		EventBus.minimap_focus_requested.emit(block_id)

func _on_block_unlocked(unlocked_id: String) -> void:
	if unlocked_id == block_id:
		_update_display()
		modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.5)

func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	vbox.add_child(header_row)

	type_indicator = ColorRect.new()
	type_indicator.custom_minimum_size = Vector2(8, 8)
	type_indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(type_indicator)

	speaker_label = Label.new()
	speaker_label.text = "[ Unassigned ]"
	speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker_label.add_theme_font_size_override("font_size", 12)
	speaker_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	header_row.add_child(speaker_label)

	order_label = Label.new()
	order_label.text = "#?"
	order_label.add_theme_font_size_override("font_size", 11)
	order_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	header_row.add_child(order_label)

	text_label = RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.fit_content = true
	text_label.scroll_active = true
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.add_theme_font_size_override("normal_font_size", 13)
	text_label.add_theme_color_override("default_color", Color(0.85, 0.85, 0.9))
	text_label.meta_clicked.connect(_on_text_meta_clicked)
	vbox.add_child(text_label)

	lock_overlay = ColorRect.new()
	lock_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	lock_overlay.color = Color(0.05, 0.05, 0.1, 0.92)
	lock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lock_overlay)

	lock_label = Label.new()
	lock_label.set_anchors_and_offsets_preset(PRESET_CENTER)
	lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_label.add_theme_font_size_override("font_size", 12)
	lock_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	lock_overlay.add_child(lock_label)

	highlight_effect = ColorRect.new()
	highlight_effect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	highlight_effect.color = Color(1.0, 1.0, 0.5, 0.15)
	highlight_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight_effect.visible = false
	add_child(highlight_effect)

	var default_style := StyleBoxFlat.new()
	default_style.bg_color = Color(0.12, 0.12, 0.18, 0.95)
	default_style.border_color = Color(0.3, 0.3, 0.4, 0.5)
	default_style.set_border_width_all(1)
	default_style.corner_radius_top_left = 4
	default_style.corner_radius_top_right = 4
	default_style.corner_radius_bottom_left = 4
	default_style.corner_radius_bottom_right = 4
	default_style.content_margin_left = 8
	default_style.content_margin_right = 8
	default_style.content_margin_top = 6
	default_style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", default_style)
