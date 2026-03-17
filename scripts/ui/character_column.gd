## CharacterColumn - Vertical column on the board for one person of interest.
## Has a header (portrait + name) and vertical slots for testimony blocks.
extends VBoxContainer
class_name CharacterColumn

@export var character_id: String = ""

var header_panel: PanelContainer
var portrait_rect: TextureRect
var name_label: Label
var title_label: Label
var blocks_container: VBoxContainer
var character_data: CaseData.CharacterData = null
var assigned_block_ids: Array = []

const COLUMN_WIDTH := 300


func _ready() -> void:
	_build_ui()
	EventBus.character_revealed.connect(_on_character_revealed)
	if character_id != "":
		load_character(character_id)


func load_character(id: String) -> void:
	character_id = id
	if character_id not in CaseData.characters:
		return
	character_data = CaseData.characters[character_id]
	_update_header()


func _update_header() -> void:
	if character_data == null:
		return
	name_label.text = character_data.get_shown_name()
	title_label.text = character_data.title if character_data.is_revealed else "???"
	if character_data.portrait_path != "" and ResourceLoader.exists(character_data.portrait_path):
		portrait_rect.texture = load(character_data.portrait_path)
	if not character_data.is_revealed:
		name_label.add_theme_color_override("font_color", Color(0.4, 0.4, 0.5))
		title_label.add_theme_color_override("font_color", Color(0.3, 0.3, 0.4))
	else:
		name_label.add_theme_color_override("font_color", character_data.color)
		title_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))


func add_block(block_ui: TestimonyBlockUI, at_index: int = -1) -> void:
	if at_index < 0 or at_index >= blocks_container.get_child_count():
		blocks_container.add_child(block_ui)
	else:
		blocks_container.add_child(block_ui)
		blocks_container.move_child(block_ui, at_index)
	if block_ui.block_id not in assigned_block_ids:
		assigned_block_ids.append(block_ui.block_id)
	EventBus.block_assigned.emit(block_ui.block_id, character_id)
	_update_block_orders()


func remove_block(block_ui: TestimonyBlockUI) -> void:
	if block_ui.get_parent() == blocks_container:
		blocks_container.remove_child(block_ui)
	assigned_block_ids.erase(block_ui.block_id)
	_update_block_orders()


func get_block_count() -> int:
	return blocks_container.get_child_count()


func _update_block_orders() -> void:
	var index := 0
	for child in blocks_container.get_children():
		if child is TestimonyBlockUI:
			EventBus.block_reordered.emit(child.block_id, index)
			index += 1


func _on_character_revealed(char_id: String, _reveal_type: String) -> void:
	if char_id == character_id:
		_update_header()


func _build_ui() -> void:
	custom_minimum_size.x = COLUMN_WIDTH
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation", 4)

	header_panel = PanelContainer.new()
	header_panel.custom_minimum_size = Vector2(COLUMN_WIDTH, 80)
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0.1, 0.1, 0.15, 0.9)
	hs.border_color = Color(0.3, 0.3, 0.4, 0.5)
	hs.border_width_bottom = 2
	hs.corner_radius_top_left = 6
	hs.corner_radius_top_right = 6
	hs.content_margin_left = 8
	hs.content_margin_right = 8
	hs.content_margin_top = 6
	hs.content_margin_bottom = 6
	header_panel.add_theme_stylebox_override("panel", hs)
	add_child(header_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	header_panel.add_child(hbox)

	portrait_rect = TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2(48, 48)
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hbox.add_child(portrait_rect)

	var nvbox := VBoxContainer.new()
	nvbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(nvbox)

	name_label = Label.new()
	name_label.text = "???"
	name_label.add_theme_font_size_override("font_size", 16)
	nvbox.add_child(name_label)

	title_label = Label.new()
	title_label.text = "???"
	title_label.add_theme_font_size_override("font_size", 12)
	title_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	nvbox.add_child(title_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	blocks_container = VBoxContainer.new()
	blocks_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blocks_container.add_theme_constant_override("separation", 6)
	scroll.add_child(blocks_container)
