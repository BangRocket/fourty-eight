## EventBus - Global Signal Hub
## Central message bus so different parts of the game communicate without
## needing direct references to each other.
extends Node

# ─── Block Signals ───────────────────────────────────────────────────────────
signal block_unlocked(block_id: String)
signal block_assigned(block_id: String, character_id: String)
signal block_reordered(block_id: String, new_index: int)
signal keyword_clicked(keyword: String, source_block_id: String)

# ─── Character Signals ───────────────────────────────────────────────────────
signal character_revealed(character_id: String, reveal_type: String)

# ─── Puzzle / Progress Signals ───────────────────────────────────────────────
signal puzzle_condition_met(condition_id: String)
signal case_solved()
signal narrative_triggered(narrative_id: String)

# ─── UI Signals ──────────────────────────────────────────────────────────────
signal minimap_focus_requested(block_id: String)
signal board_pan_requested(target_position: Vector2)

# ─── Game State Signals ──────────────────────────────────────────────────────
signal game_state_changed(new_state: String, old_state: String)
