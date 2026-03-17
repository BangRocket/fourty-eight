## GameManager - Game State & Progress Controller
## Manages game state, tracks progress, checks unlock conditions, save/load.
extends Node

enum State { MENU, BOARD, DIALOGUE, REVIEW, PAUSED }

var current_state: State = State.MENU
var previous_state: State = State.MENU
var met_conditions: Dictionary = {}
var unlocked_blocks: Dictionary = {}
var revealed_characters: Dictionary = {}
var clicked_keywords: Dictionary = {}
var correctly_placed_count: int = 0
var total_block_count: int = 0

const SAVE_PATH := "user://savegame.json"


func _ready() -> void:
	EventBus.block_unlocked.connect(_on_block_unlocked)
	EventBus.block_assigned.connect(_on_block_assigned)
	EventBus.block_reordered.connect(_on_block_reordered)
	EventBus.keyword_clicked.connect(_on_keyword_clicked)
	EventBus.puzzle_condition_met.connect(_on_condition_met)


func change_state(new_state: State) -> void:
	if new_state == current_state:
		return
	previous_state = current_state
	current_state = new_state
	EventBus.game_state_changed.emit(State.keys()[new_state], State.keys()[previous_state])


func start_new_game(case_path: String = "res://data/sample_case.json") -> void:
	met_conditions.clear()
	unlocked_blocks.clear()
	revealed_characters.clear()
	clicked_keywords.clear()
	correctly_placed_count = 0
	CaseData.load_case(case_path)
	total_block_count = CaseData.blocks.size()
	for block_id in CaseData.blocks:
		var block: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
		if block.is_unlocked:
			unlocked_blocks[block_id] = true
	for char_id in CaseData.characters:
		var character: CaseData.CharacterData = CaseData.characters[char_id]
		if character.is_revealed:
			revealed_characters[char_id] = true
	change_state(State.BOARD)


func check_condition(condition_id: String) -> bool:
	if condition_id in met_conditions:
		return true
	if condition_id not in CaseData.conditions:
		return false
	var condition: CaseData.UnlockCondition = CaseData.conditions[condition_id]
	var is_satisfied := false
	match condition.type:
		"keyword":
			is_satisfied = true
			for kw in condition.required_keywords:
				if kw not in clicked_keywords:
					is_satisfied = false
					break
		"evidence":
			is_satisfied = condition.is_met
		"timeline":
			is_satisfied = true
			for bid in condition.required_blocks_correct:
				if bid in CaseData.blocks:
					if not CaseData.blocks[bid].is_correctly_placed():
						is_satisfied = false
						break
				else:
					is_satisfied = false
					break
		"composite":
			is_satisfied = true
			for sub_id in condition.required_conditions:
				if sub_id not in met_conditions:
					is_satisfied = false
					break
	if is_satisfied:
		_mark_condition_met(condition_id)
	return is_satisfied


func try_unlock_blocks() -> void:
	for block_id in CaseData.blocks:
		var block: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
		if block.is_unlocked or block.unlock_condition == "":
			continue
		if check_condition(block.unlock_condition):
			block.is_unlocked = true
			unlocked_blocks[block_id] = true
			EventBus.block_unlocked.emit(block_id)
			for trigger_id in block.unlock_triggers:
				check_condition(trigger_id)


func try_reveal_characters() -> void:
	for char_id in CaseData.characters:
		var character: CaseData.CharacterData = CaseData.characters[char_id]
		if character.is_revealed or character.reveal_condition == "":
			continue
		if check_condition(character.reveal_condition):
			character.is_revealed = true
			revealed_characters[char_id] = true
			EventBus.character_revealed.emit(char_id, "full")


func check_case_solved() -> bool:
	for block_id in CaseData.blocks:
		if not CaseData.blocks[block_id].is_correctly_placed():
			return false
	EventBus.case_solved.emit()
	return true


func get_progress() -> float:
	if total_block_count == 0:
		return 0.0
	return float(correctly_placed_count) / float(total_block_count)


func _on_block_unlocked(_block_id: String) -> void:
	try_reveal_characters()

func _on_block_assigned(block_id: String, character_id: String) -> void:
	if block_id in CaseData.blocks:
		CaseData.blocks[block_id].assigned_speaker = character_id
		_recount_correct()
		try_unlock_blocks()
		try_reveal_characters()

func _on_block_reordered(block_id: String, new_index: int) -> void:
	if block_id in CaseData.blocks:
		CaseData.blocks[block_id].current_order = new_index
		_recount_correct()
		try_unlock_blocks()
		try_reveal_characters()

func _on_keyword_clicked(keyword: String, source_block_id: String) -> void:
	if keyword not in clicked_keywords:
		clicked_keywords[keyword] = []
	if source_block_id not in clicked_keywords[keyword]:
		clicked_keywords[keyword].append(source_block_id)
	try_unlock_blocks()

func _on_condition_met(condition_id: String) -> void:
	_mark_condition_met(condition_id)
	try_unlock_blocks()
	try_reveal_characters()

func _mark_condition_met(condition_id: String) -> void:
	if condition_id not in met_conditions:
		met_conditions[condition_id] = true
		if condition_id in CaseData.conditions:
			CaseData.conditions[condition_id].is_met = true
		EventBus.puzzle_condition_met.emit(condition_id)

func _recount_correct() -> void:
	correctly_placed_count = 0
	for block_id in CaseData.blocks:
		if CaseData.blocks[block_id].is_correctly_placed():
			correctly_placed_count += 1


func save_game() -> void:
	var save_data := {
		"met_conditions": met_conditions.keys(),
		"unlocked_blocks": unlocked_blocks.keys(),
		"revealed_characters": revealed_characters.keys(),
		"clicked_keywords": clicked_keywords,
		"block_assignments": {},
		"block_orders": {},
	}
	for block_id in CaseData.blocks:
		var block: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
		save_data["block_assignments"][block_id] = block.assigned_speaker
		save_data["block_orders"][block_id] = block.current_order
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(save_data, "\t"))
	file.close()
	print("GameManager: Game saved.")


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var json := JSON.new()
	json.parse(file.get_as_text())
	file.close()
	var save_data: Dictionary = json.data
	met_conditions.clear()
	for cid in save_data.get("met_conditions", []):
		met_conditions[cid] = true
		if cid in CaseData.conditions:
			CaseData.conditions[cid].is_met = true
	unlocked_blocks.clear()
	for bid in save_data.get("unlocked_blocks", []):
		unlocked_blocks[bid] = true
		if bid in CaseData.blocks:
			CaseData.blocks[bid].is_unlocked = true
	revealed_characters.clear()
	for cid in save_data.get("revealed_characters", []):
		revealed_characters[cid] = true
		if cid in CaseData.characters:
			CaseData.characters[cid].is_revealed = true
	clicked_keywords = save_data.get("clicked_keywords", {})
	var assignments: Dictionary = save_data.get("block_assignments", {})
	var orders: Dictionary = save_data.get("block_orders", {})
	for block_id in CaseData.blocks:
		var block: CaseData.TestimonyBlockData = CaseData.blocks[block_id]
		if block_id in assignments:
			block.assigned_speaker = assignments[block_id]
		if block_id in orders:
			block.current_order = int(orders[block_id])
	_recount_correct()
	print("GameManager: Game loaded.")
