## AssignmentMenu - Right-click popup to assign a block to a character.
extends PopupMenu
class_name AssignmentMenu

var target_block_id: String = ""
var board_ref: EvidenceBoard = null


func _ready() -> void:
	id_pressed.connect(_on_id_pressed)


func show_for_block(block_id: String, at_position: Vector2) -> void:
	target_block_id = block_id
	clear()
	var index := 0
	for char_id in CaseData.characters:
		var ch: CaseData.CharacterData = CaseData.characters[char_id]
		var label := ch.get_shown_name()
		if ch.title != "" and ch.is_revealed:
			label += " (%s)" % ch.title
		add_item(label, index)
		set_item_metadata(index, char_id)
		if block_id in CaseData.blocks:
			if CaseData.blocks[block_id].assigned_speaker == char_id:
				set_item_disabled(index, true)
		index += 1
	add_separator()
	add_item("Remove assignment", index)
	set_item_metadata(index, "")
	position = Vector2i(int(at_position.x), int(at_position.y))
	popup()


func _on_id_pressed(id: int) -> void:
	var char_id: String = get_item_metadata(id)
	if board_ref:
		board_ref.reassign_block(target_block_id, char_id)
