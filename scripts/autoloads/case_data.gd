## CaseData - Data Layer
## Loads the case definition from JSON and provides access to characters,
## blocks, keywords, and puzzle conditions.
extends Node

var characters: Dictionary = {}
var blocks: Dictionary = {}
var conditions: Dictionary = {}
var narratives: Dictionary = {}
var case_info: Dictionary = {}


func _ready() -> void:
	load_case("res://data/sample_case.json")


func load_case(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_warning("CaseData: Case file not found at '%s'." % path)
		_create_empty_case()
		return

	var file := FileAccess.open(path, FileAccess.READ)
	var json_text := file.get_as_text()
	file.close()

	var json := JSON.new()
	var error := json.parse(json_text)
	if error != OK:
		push_error("CaseData: JSON parse error line %d: %s" % [json.get_error_line(), json.get_error_message()])
		_create_empty_case()
		return

	var data: Dictionary = json.data
	case_info = data.get("case_info", {})

	characters.clear()
	for char_data in data.get("characters", []):
		var id: String = char_data.get("id", "")
		if id != "":
			characters[id] = CharacterData.new(char_data)

	blocks.clear()
	for block_data in data.get("blocks", []):
		var id: String = block_data.get("id", "")
		if id != "":
			blocks[id] = TestimonyBlockData.new(block_data)

	conditions.clear()
	for cond_data in data.get("conditions", []):
		var id: String = cond_data.get("id", "")
		if id != "":
			conditions[id] = UnlockCondition.new(cond_data)

	narratives.clear()
	for narr_data in data.get("narratives", []):
		var id: String = narr_data.get("id", "")
		if id != "":
			narratives[id] = narr_data

	print("CaseData: Loaded '%s' — %d characters, %d blocks, %d conditions." % [
		case_info.get("title", "Untitled"), characters.size(), blocks.size(), conditions.size()
	])


func get_blocks_for_character(character_id: String) -> Array:
	var result := []
	for block: TestimonyBlockData in blocks.values():
		if block.true_speaker == character_id:
			result.append(block)
	return result


func get_blocks_with_keyword(keyword: String) -> Array:
	var result := []
	for block: TestimonyBlockData in blocks.values():
		if keyword in block.keywords:
			result.append(block)
	return result


func _create_empty_case() -> void:
	case_info = {"title": "Empty Case", "description": "No case data loaded."}
	characters.clear()
	blocks.clear()
	conditions.clear()
	narratives.clear()


# ═══════════════════════════════════════════════════════════════════════════════
# INNER CLASSES
# ═══════════════════════════════════════════════════════════════════════════════

class CharacterData:
	var id: String = ""
	var display_name: String = "???"
	var redacted_name: String = "Unknown"
	var title: String = ""
	var portrait_path: String = ""
	var is_revealed: bool = false
	var reveal_condition: String = ""
	var color: Color = Color.WHITE

	func _init(data: Dictionary = {}) -> void:
		id = data.get("id", "")
		display_name = data.get("display_name", "???")
		redacted_name = data.get("redacted_name", "Unknown")
		title = data.get("title", "")
		portrait_path = data.get("portrait_path", "")
		is_revealed = data.get("is_revealed", false)
		reveal_condition = data.get("reveal_condition", "")
		if data.has("color"):
			color = Color.html(data["color"])

	func get_shown_name() -> String:
		return display_name if is_revealed else redacted_name


class TestimonyBlockData:
	var id: String = ""
	var text: String = ""
	var illustration_path: String = ""
	var block_type: String = "blue"
	var true_speaker: String = ""
	var assigned_speaker: String = ""
	var true_order: int = 0
	var current_order: int = -1
	var keywords: Array = []
	var hashtags: Array = []
	var required_evidence: String = ""
	var is_unlocked: bool = false
	var unlock_condition: String = ""
	var unlock_triggers: Array = []

	func _init(data: Dictionary = {}) -> void:
		id = data.get("id", "")
		text = data.get("text", "")
		illustration_path = data.get("illustration_path", "")
		block_type = data.get("block_type", "blue")
		true_speaker = data.get("true_speaker", "")
		assigned_speaker = data.get("assigned_speaker", "")
		true_order = data.get("true_order", 0)
		current_order = data.get("current_order", -1)
		keywords = data.get("keywords", [])
		hashtags = data.get("hashtags", [])
		required_evidence = data.get("required_evidence", "")
		is_unlocked = data.get("is_unlocked", false)
		unlock_condition = data.get("unlock_condition", "")
		unlock_triggers = data.get("unlock_triggers", [])

	func is_correctly_placed() -> bool:
		return assigned_speaker == true_speaker and current_order == true_order


class UnlockCondition:
	var id: String = ""
	var type: String = "keyword"
	var description: String = ""
	var required_keywords: Array = []
	var required_evidence: String = ""
	var required_blocks_correct: Array = []
	var required_conditions: Array = []
	var is_met: bool = false

	func _init(data: Dictionary = {}) -> void:
		id = data.get("id", "")
		type = data.get("type", "keyword")
		description = data.get("description", "")
		required_keywords = data.get("required_keywords", [])
		required_evidence = data.get("required_evidence", "")
		required_blocks_correct = data.get("required_blocks_correct", [])
		required_conditions = data.get("required_conditions", [])
		is_met = data.get("is_met", false)
