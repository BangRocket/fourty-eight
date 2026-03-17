# UNSOLVED: LOVE 2D Rewrite Design

## Overview

Rewrite the "UNSOLVED" mystery investigation game from Godot 4 to LOVE (Lua). Faithful to core mechanics, open to simplifying or improving UI/architecture where LOVE's strengths allow. Mouse-driven interactions replicated as closely as possible.

## Architecture: Pure Component

No scene graph or ECS. Each system (board, blocks, columns, HUD) is a standalone module with its own `update`/`draw`/`mousepressed` functions. Main loop dispatches to active systems based on game state.

## Project Structure

```
fourty-eight-love/
├── main.lua                 -- LOVE entry point, game loop dispatch
├── conf.lua                 -- LOVE configuration (window, modules)
├── lib/                     -- Third-party libraries
│   ├── classic.lua          -- OOP classes
│   ├── hump/                -- Camera, timer, vector, signal
│   └── json.lua             -- JSON parsing (rxi/json.lua)
├── src/
│   ├── event_bus.lua        -- Global signal hub (hump.signal directly)
│   ├── case_data.lua        -- Loads & serves case JSON data
│   ├── game_manager.lua     -- State machine, progress, condition eval, save/load
│   ├── input.lua            -- Centralized input handling, routes to active system
│   ├── ui/
│   │   ├── board.lua        -- Pan/zoom evidence board (uses hump.camera)
│   │   ├── column.lua       -- Character column with block slots
│   │   ├── block.lua        -- Testimony block rendering + interaction
│   │   ├── rich_text.lua    -- Keyword-aware text rendering + click detection
│   │   ├── hud.lua          -- Top bar: progress, notifications, buttons
│   │   ├── minimap.lua      -- Board overview with clickable dots
│   │   ├── dialogue.lua     -- Typewriter narrative sequences
│   │   ├── evidence_input.lua -- Purple block answer popup
│   │   ├── context_menu.lua -- Right-click assignment menu
│   │   └── button.lua       -- Reusable clickable button primitive
│   └── util/
│       ├── colors.lua       -- Color constants
│       └── tween.lua        -- Wraps hump.timer for animation helpers
└── data/
    └── sample_case.json     -- Same format as Godot version, unchanged
```

## Core Loop

```lua
function love.load()     -- init game_manager, load case, build UI systems
function love.update(dt) -- update active systems based on game state
function love.draw()     -- draw active systems in layer order
function love.mousepressed(x, y, button)  -- route to active system
function love.mousereleased(x, y, button)
function love.mousemoved(x, y, dx, dy)
function love.wheelmoved(x, y)
function love.keypressed(key)
```

## Game States

| State | Active Systems |
|-------|---------------|
| MENU | Title screen only |
| BOARD | Board, HUD, Minimap (+ context menu, evidence input as overlays) |
| DIALOGUE | Dialogue (board drawn underneath, dimmed) |

Input routing: `input.lua` checks game state and forwards events to the right system. Overlays (context menu, evidence input) consume events first when visible.

## Data Layer

### Event Bus

Thin usage of hump.signal directly:

- `block_unlocked`, `block_assigned`, `block_reordered`
- `keyword_clicked`, `character_revealed`
- `puzzle_condition_met`, `case_solved`
- `narrative_triggered`, `minimap_focus_requested`

### CaseData

Loads `sample_case.json` unchanged into Lua tables:

- `case_info` — title, description
- `characters[id]` — display_name, redacted_name, title, color, is_revealed, reveal_condition
- `blocks[id]` — text, block_type, true_speaker, assigned_speaker, true_order, current_order, keywords, is_unlocked, unlock_condition
- `conditions[id]` — type (keyword/evidence/timeline/composite), requirements
- `narratives[id]` — lines with speaker, text, optional choices

Methods: `load_case(path)`, `get_blocks_for_character(id)`, `get_blocks_with_keyword(kw)`, `is_correctly_placed(block_id)`.

### GameManager

- Tracks: `met_conditions`, `unlocked_blocks`, `revealed_characters`, `clicked_keywords`, `correctly_placed_count`
- `check_condition(id)` — evaluates keyword/evidence/timeline/composite types
- `try_unlock_blocks()` — cascade unlock loop
- `try_reveal_characters()` — reveal identities based on conditions
- `check_case_solved()` — all blocks correctly placed?
- `save_game()` / `load_game()` — writes to LOVE's save directory via `love.filesystem`
- Subscribes to EventBus for `keyword_clicked`, `block_assigned`, `block_reordered`

## Evidence Board & Camera

Board uses hump.camera for pan/zoom:

- All block/column positions in world space; camera converts to/from screen space
- **Pan:** Arrow keys / WASD, or middle-mouse drag
- **Zoom:** Mouse wheel toward cursor, clamped 0.3x-1.5x
- `board:toWorld(sx, sy)` and `board:toScreen(wx, wy)` for coordinate conversion

### Layout

```
[  Unassigned Area  ] [ Column 1 ] [ Column 2 ] [ Column 3 ] ...
   (left panel)         (horizontal character columns)
```

- Unassigned area: fixed-width left panel for unassigned blocks
- Character columns: horizontal layout, one per character
- Vertical scrolling within columns via scroll offset clamping

### Block Assignment Flow

1. Right-click unlocked block -> context menu at cursor
2. Select character -> `block_assigned` event
3. Block tweens from old position to new column
4. "Remove assignment" sends block back to unassigned area

### Block Reordering

1. Left-click and drag block vertically within column
2. Other blocks shift to show insertion point
3. On release -> `block_reordered` event

### Pan-to-Block

`board:panTo(block_id)` tweens camera to center on target block. Triggered by minimap clicks or keyword connections.

## Testimony Blocks

Each block is a 280x200 rect:

- Type indicator dot (top-left, colored by block_type)
- Speaker label + order number (top bar)
- Rich text body with clickable keywords
- Lock overlay when locked (semi-transparent with hint text)
- Border: gray default, green when correctly placed
- Fade-in animation on unlock (alpha tween)

## Rich Text System

Custom implementation (or existing LOVE library if suitable):

1. Parse block text + keyword list into segments: `{ text, color, keyword?, bbox? }`
2. Word-wrap to fit block width (~260px)
3. Render keywords in distinct color (matched to block type)
4. Track keyword bounding boxes for hit detection
5. Hover: hand cursor + underline
6. Click: `keyword_clicked` event

## HUD

Drawn above camera (screen space):

- Top bar, full window width
- Left: case title
- Center: progress bar + "X / 12 correct"
- Right: "Check Solution" and "Save" buttons
- Notifications: slide in from top-center, auto-dismiss 3s, color-coded (green/orange/blue), queued

## Minimap

Bottom-right, ~220x160:

- Vertical lines separating columns
- Colored dots per block (type color, gray if locked, green glow if correct)
- Dot position: X = character, Y = order
- Click dot -> `minimap_focus_requested` -> board pans to block
- Redraws on assignment/reorder/unlock events

## Context Menu

Right-click on unlocked block:

- Vertical list of character names at cursor
- Currently assigned character grayed out
- "Remove assignment" at bottom
- Modal: consumes all input, dismiss with click-outside or Escape

## Evidence Input Panel

Modal popup for purple blocks:

- Centered with dimmed backdrop
- Condition description text
- Text input field (via `love.textinput`)
- Submit button
- Case-insensitive match against `required_evidence`
- Correct: green flash, auto-dismiss 0.8s
- Incorrect: red text + shake animation
- Escape to cancel

## Dialogue UI

Narrative sequences:

- Full-width bottom bar ~200px, dimmed backdrop
- Speaker name (color-coded) left-aligned
- Typewriter effect (0.03s per char via hump.timer)
- Click/Space/Enter: finish typewriter or advance
- Choice buttons rendered vertically when applicable
- On complete: emits `puzzle_condition_met` if narrative has triggers

## Dependencies

| Library | Purpose |
|---------|---------|
| classic | OOP classes |
| hump | Camera, timer/tweens, signals, vectors |
| json.lua (rxi) | JSON parsing for case data + save/load |

Rich text: research existing LOVE libraries first, custom fallback.

## Differences from Godot Version

### Kept the same
- JSON case format (sample_case.json unchanged)
- Event-driven architecture
- Game state machine (MENU/BOARD/DIALOGUE)
- Condition evaluation logic (keyword/evidence/timeline/composite)
- All interactions: click keywords, right-click assign, drag reorder, pan/zoom, minimap
- Save/load to JSON
- Notifications, typewriter dialogue, evidence input popup

### Simplified for LOVE
- No character portraits (can add later)
- No CanvasLayer — manual draw order
- No scene tree — modules with update/draw/input
- Column scroll via offset clamping, not ScrollContainer
- Manual positioning, not auto-layout containers
- Custom rich text, not RichTextLabel

### Not building yet (YAGNI)
- Continue/load from title screen
- Multiple case selection
- Portrait rendering
- Sound/audio
