# UNSOLVED LÖVE Rewrite — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Rewrite the UNSOLVED mystery investigation game from Godot 4 to LÖVE (Lua), producing a playable game that loads the existing `sample_case.json` and supports the full gameplay loop.

**Architecture:** Pure component architecture — each system is a standalone module with `update`/`draw`/input methods. Main loop dispatches to active systems based on game state. No scene graph, no ECS.

**Tech Stack:** LÖVE 2D, Lua, classic (OOP), hump (camera/timer/signal/vector), rxi/json.lua

**Design doc:** `docs/plans/2026-03-17-love-rewrite-design.md`

---

## Task 1: Project Scaffolding & Library Setup

**Files:**
- Create: `love/conf.lua`
- Create: `love/main.lua`
- Create: `love/lib/classic.lua`
- Create: `love/lib/hump/` (camera.lua, timer.lua, signal.lua, vector.lua, class.lua)
- Create: `love/lib/json.lua`
- Copy: `data/sample_case.json` → `love/data/sample_case.json`

**Step 1: Create the `love/` directory structure**

```bash
mkdir -p love/lib/hump love/src/ui love/src/util love/data
```

**Step 2: Download libraries**

```bash
# classic
curl -sL https://raw.githubusercontent.com/rxi/classic/master/classic.lua -o love/lib/classic.lua

# hump modules
for mod in camera timer signal vector class; do
  curl -sL "https://raw.githubusercontent.com/vrld/hump/master/${mod}.lua" -o "love/lib/hump/${mod}.lua"
done

# json.lua
curl -sL https://raw.githubusercontent.com/rxi/json.lua/master/json.lua -o love/lib/json.lua
```

**Step 3: Copy case data**

```bash
cp data/sample_case.json love/data/sample_case.json
```

**Step 4: Create `love/conf.lua`**

```lua
function love.conf(t)
    t.title = "UNSOLVED"
    t.version = "11.4"
    t.window.width = 1280
    t.window.height = 720
    t.window.resizable = true
    t.window.minwidth = 960
    t.window.minheight = 540
    t.console = false
end
```

**Step 5: Create minimal `love/main.lua`**

```lua
function love.load()
    love.graphics.setBackgroundColor(0.12, 0.12, 0.15)
end

function love.draw()
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("UNSOLVED — LÖVE Engine", 20, 20)
end

function love.keypressed(key)
    if key == "escape" then
        love.event.quit()
    end
end
```

**Step 6: Run to verify**

```bash
cd love && love .
```

Expected: Dark window with "UNSOLVED — LÖVE Engine" text. Escape quits.

**Step 7: Commit**

```bash
git add love/
git commit -m "feat: scaffold LÖVE project with libraries"
```

---

## Task 2: Color Utilities & Constants

**Files:**
- Create: `love/src/util/colors.lua`

**Step 1: Create color utilities**

```lua
-- Converts hex "#6B8FCC" to LÖVE {r, g, b, a} (0-1 range)
local Colors = {}

function Colors.fromHex(hex)
    hex = hex:gsub("#", "")
    return {
        tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255,
        1
    }
end

-- Block type colors
Colors.BLOCK_BLUE   = {0.40, 0.56, 0.80, 1}
Colors.BLOCK_PURPLE = {0.60, 0.40, 0.80, 1}
Colors.BLOCK_YELLOW = {0.80, 0.72, 0.40, 1}
Colors.BLOCK_LOCKED = {0.40, 0.40, 0.40, 1}

-- UI colors
Colors.BG            = {0.12, 0.12, 0.15, 1}
Colors.PANEL         = {0.18, 0.18, 0.22, 1}
Colors.PANEL_BORDER  = {0.30, 0.30, 0.35, 1}
Colors.TEXT           = {0.90, 0.90, 0.90, 1}
Colors.TEXT_DIM       = {0.55, 0.55, 0.60, 1}
Colors.CORRECT_GREEN = {0.30, 0.75, 0.40, 1}
Colors.ERROR_RED     = {0.85, 0.30, 0.30, 1}
Colors.INFO_BLUE     = {0.40, 0.65, 0.90, 1}
Colors.WARNING_ORANGE = {0.90, 0.65, 0.25, 1}

-- Overlay
Colors.DIM_OVERLAY = {0, 0, 0, 0.5}

return Colors
```

**Step 2: Verify it loads**

Add to `main.lua`:
```lua
local Colors = require("src.util.colors")
```

Run `love .` — no errors.

**Step 3: Commit**

```bash
git add love/src/util/colors.lua love/main.lua
git commit -m "feat: add color utilities and constants"
```

---

## Task 3: Event Bus

**Files:**
- Create: `love/src/event_bus.lua`

**Step 1: Create event bus module**

Thin wrapper around hump.signal that names our events for discoverability:

```lua
local Signal = require("lib.hump.signal")

local EventBus = {}

-- Create a dedicated signal registry
local registry = Signal.new()

function EventBus.emit(name, ...)
    registry:emit(name, ...)
end

function EventBus.on(name, fn)
    registry:register(name, fn)
    return fn  -- return handle for later removal
end

function EventBus.off(name, fn)
    registry:remove(fn)
end

function EventBus.clear()
    registry:clear()
end

return EventBus
```

**Step 2: Smoke-test in main.lua**

```lua
local EventBus = require("src.event_bus")

function love.load()
    EventBus.on("test", function(msg) print("Got: " .. msg) end)
    EventBus.emit("test", "hello")
end
```

Run `love .` — console prints "Got: hello".

**Step 3: Remove smoke test, commit**

```bash
git add love/src/event_bus.lua love/main.lua
git commit -m "feat: add event bus wrapping hump.signal"
```

---

## Task 4: CaseData — JSON Loading & Data Structures

**Files:**
- Create: `love/src/case_data.lua`

**Step 1: Create case_data module**

```lua
local json = require("lib.json")
local Colors = require("src.util.colors")
local Object = require("lib.classic")

local CaseData = Object:extend()

function CaseData:new()
    self.case_info = {}
    self.characters = {}   -- keyed by id
    self.blocks = {}       -- keyed by id
    self.block_order = {}  -- ordered list of block ids (by true_order)
    self.conditions = {}   -- keyed by id
    self.narratives = {}   -- keyed by id
end

function CaseData:load(path)
    local contents = love.filesystem.read(path)
    if not contents then
        error("Could not read case file: " .. path)
    end
    local data = json.decode(contents)

    self.case_info = data.case_info or {}

    -- Characters
    self.characters = {}
    for _, char in ipairs(data.characters) do
        char.color_table = Colors.fromHex(char.color)
        char.shown_name = char.is_revealed and char.display_name or char.redacted_name
        self.characters[char.id] = char
    end

    -- Blocks
    self.blocks = {}
    self.block_order = {}
    for _, block in ipairs(data.blocks) do
        block.current_order = block.true_order
        block.assigned_speaker = block.assigned_speaker
        if block.assigned_speaker == "" then
            block.assigned_speaker = nil
        end
        self.blocks[block.id] = block
        table.insert(self.block_order, block.id)
    end
    -- Sort by true_order
    table.sort(self.block_order, function(a, b)
        return self.blocks[a].true_order < self.blocks[b].true_order
    end)

    -- Conditions
    self.conditions = {}
    for _, cond in ipairs(data.conditions) do
        cond.is_met = false
        self.conditions[cond.id] = cond
    end

    -- Narratives
    self.narratives = {}
    for _, narr in ipairs(data.narratives) do
        self.narratives[narr.id] = narr
    end
end

function CaseData:get_blocks_for_character(char_id)
    local result = {}
    for _, block in pairs(self.blocks) do
        if block.assigned_speaker == char_id then
            table.insert(result, block)
        end
    end
    table.sort(result, function(a, b) return a.current_order < b.current_order end)
    return result
end

function CaseData:get_unassigned_blocks()
    local result = {}
    for _, block in pairs(self.blocks) do
        if not block.assigned_speaker and block.is_unlocked then
            table.insert(result, block)
        end
    end
    table.sort(result, function(a, b) return a.true_order < b.true_order end)
    return result
end

function CaseData:is_correctly_placed(block_id)
    local block = self.blocks[block_id]
    if not block then return false end
    return block.assigned_speaker == block.true_speaker
       and block.current_order == block.true_order
end

function CaseData:get_blocks_with_keyword(keyword)
    local result = {}
    for _, block in pairs(self.blocks) do
        for _, kw in ipairs(block.keywords or {}) do
            if kw == keyword then
                table.insert(result, block)
                break
            end
        end
    end
    return result
end

return CaseData
```

**Step 2: Smoke-test loading**

In main.lua:
```lua
local CaseData = require("src.case_data")

function love.load()
    local case = CaseData()
    case:load("data/sample_case.json")
    print("Loaded case: " .. case.case_info.title)
    print("Characters: " .. #case.characters) -- won't work, keyed table
    local count = 0
    for _ in pairs(case.characters) do count = count + 1 end
    print("Characters: " .. count)
    for _ in pairs(case.blocks) do count = count + 1 end
    print("Total items: " .. count)
end
```

Run `love .` — prints case title and counts.

**Step 3: Clean up smoke test, commit**

```bash
git add love/src/case_data.lua love/main.lua
git commit -m "feat: add case data loader with JSON parsing"
```

---

## Task 5: GameManager — State Machine & Condition Evaluation

**Files:**
- Create: `love/src/game_manager.lua`

**Step 1: Create game_manager module**

```lua
local Object = require("lib.classic")
local EventBus = require("src.event_bus")
local json = require("lib.json")

local GameManager = Object:extend()

GameManager.STATE = {
    MENU = "menu",
    BOARD = "board",
    DIALOGUE = "dialogue",
}

function GameManager:new(case_data)
    self.case_data = case_data
    self.current_state = GameManager.STATE.MENU

    -- Progress tracking
    self.met_conditions = {}        -- set of condition ids
    self.unlocked_blocks = {}       -- set of block ids
    self.revealed_characters = {}   -- set of character ids
    self.clicked_keywords = {}      -- keyword -> {source_block_id, ...}
    self.correctly_placed_count = 0
    self.total_block_count = 0

    -- Subscribe to events
    EventBus.on("keyword_clicked", function(keyword, block_id)
        self:on_keyword_clicked(keyword, block_id)
    end)
    EventBus.on("block_assigned", function(block_id, char_id)
        self:on_block_changed()
    end)
    EventBus.on("block_reordered", function(block_id, new_index)
        self:on_block_changed()
    end)
end

function GameManager:start_new_game(case_path)
    self.case_data:load(case_path)

    -- Reset tracking
    self.met_conditions = {}
    self.unlocked_blocks = {}
    self.revealed_characters = {}
    self.clicked_keywords = {}
    self.correctly_placed_count = 0
    self.total_block_count = 0

    -- Count blocks, track initially unlocked
    for id, block in pairs(self.case_data.blocks) do
        self.total_block_count = self.total_block_count + 1
        if block.is_unlocked then
            self.unlocked_blocks[id] = true
        end
    end

    -- Track initially revealed characters
    for id, char in pairs(self.case_data.characters) do
        if char.is_revealed then
            self.revealed_characters[id] = true
        end
    end

    self.current_state = GameManager.STATE.BOARD
    EventBus.emit("game_state_changed", self.current_state)
end

function GameManager:set_state(new_state)
    local old = self.current_state
    self.current_state = new_state
    EventBus.emit("game_state_changed", new_state, old)
end

-- Keyword handling
function GameManager:on_keyword_clicked(keyword, source_block_id)
    if not self.clicked_keywords[keyword] then
        self.clicked_keywords[keyword] = {}
    end
    -- Track which block it was clicked from
    local dominated = false
    for _, bid in ipairs(self.clicked_keywords[keyword]) do
        if bid == source_block_id then dominated = true; break end
    end
    if not dominated then
        table.insert(self.clicked_keywords[keyword], source_block_id)
    end

    self:try_unlock_blocks()
    self:try_reveal_characters()
end

function GameManager:on_block_changed()
    self:recount_correct()
    self:try_unlock_blocks()
    self:try_reveal_characters()
end

-- Condition evaluation
function GameManager:check_condition(cond_id)
    local cond = self.case_data.conditions[cond_id]
    if not cond then return false end
    if self.met_conditions[cond_id] then return true end

    if cond.type == "keyword" then
        for _, kw in ipairs(cond.required_keywords or {}) do
            if not self.clicked_keywords[kw] then return false end
        end
        return true

    elseif cond.type == "evidence" then
        -- Evidence conditions are met when the evidence_input panel submits correct answer
        -- They get marked via meet_condition() directly
        return false

    elseif cond.type == "timeline" then
        for _, block_id in ipairs(cond.required_blocks_correct or {}) do
            if not self.case_data:is_correctly_placed(block_id) then
                return false
            end
        end
        return true

    elseif cond.type == "composite" then
        for _, sub_id in ipairs(cond.required_conditions or {}) do
            if not self.met_conditions[sub_id] then return false end
        end
        return true
    end

    return false
end

function GameManager:meet_condition(cond_id)
    if self.met_conditions[cond_id] then return end
    self.met_conditions[cond_id] = true
    EventBus.emit("puzzle_condition_met", cond_id)
    -- Cascade: check if this unlocks more
    self:try_unlock_blocks()
    self:try_reveal_characters()
end

function GameManager:try_unlock_blocks()
    local changed = true
    while changed do
        changed = false
        for id, block in pairs(self.case_data.blocks) do
            if not block.is_unlocked and block.unlock_condition ~= "" then
                -- Check condition
                if self:check_condition(block.unlock_condition) then
                    self:meet_condition(block.unlock_condition)
                end
                if self.met_conditions[block.unlock_condition] then
                    -- For purple blocks, need evidence — don't auto-unlock
                    if block.block_type == "purple" and block.required_evidence then
                        -- Only unlock if the evidence condition is met
                        -- (handled via evidence_input panel calling meet_condition)
                        if self.met_conditions[block.unlock_condition] then
                            block.is_unlocked = true
                            self.unlocked_blocks[id] = true
                            EventBus.emit("block_unlocked", id)
                            changed = true
                            -- Fire unlock triggers
                            for _, trigger in ipairs(block.unlock_triggers or {}) do
                                self:meet_condition(trigger)
                            end
                        end
                    else
                        block.is_unlocked = true
                        self.unlocked_blocks[id] = true
                        EventBus.emit("block_unlocked", id)
                        changed = true
                        -- Fire unlock triggers
                        for _, trigger in ipairs(block.unlock_triggers or {}) do
                            self:meet_condition(trigger)
                        end
                    end
                end
            end
        end
    end
end

function GameManager:try_reveal_characters()
    for id, char in pairs(self.case_data.characters) do
        if not self.revealed_characters[id] and char.reveal_condition ~= "" then
            if self.met_conditions[char.reveal_condition] then
                char.is_revealed = true
                char.shown_name = char.display_name
                self.revealed_characters[id] = true
                EventBus.emit("character_revealed", id)
            end
        end
    end
end

function GameManager:recount_correct()
    self.correctly_placed_count = 0
    for id, block in pairs(self.case_data.blocks) do
        if self.case_data:is_correctly_placed(id) then
            self.correctly_placed_count = self.correctly_placed_count + 1
        end
    end
end

function GameManager:check_case_solved()
    self:recount_correct()
    return self.correctly_placed_count == self.total_block_count
end

function GameManager:get_progress()
    if self.total_block_count == 0 then return 0 end
    return self.correctly_placed_count / self.total_block_count
end

-- Save/Load
function GameManager:save_game()
    local save = {
        met_conditions = {},
        unlocked_blocks = {},
        revealed_characters = {},
        clicked_keywords = self.clicked_keywords,
        block_assignments = {},
        block_orders = {},
    }
    for k in pairs(self.met_conditions) do table.insert(save.met_conditions, k) end
    for k in pairs(self.unlocked_blocks) do table.insert(save.unlocked_blocks, k) end
    for k in pairs(self.revealed_characters) do table.insert(save.revealed_characters, k) end
    for id, block in pairs(self.case_data.blocks) do
        save.block_assignments[id] = block.assigned_speaker or ""
        save.block_orders[id] = block.current_order
    end
    local data = json.encode(save)
    love.filesystem.write("savegame.json", data)
    EventBus.emit("game_saved")
end

function GameManager:load_game()
    if not love.filesystem.getInfo("savegame.json") then return false end
    local contents = love.filesystem.read("savegame.json")
    local save = json.decode(contents)

    self.clicked_keywords = save.clicked_keywords or {}

    self.met_conditions = {}
    for _, id in ipairs(save.met_conditions or {}) do self.met_conditions[id] = true end

    self.unlocked_blocks = {}
    for _, id in ipairs(save.unlocked_blocks or {}) do
        self.unlocked_blocks[id] = true
        if self.case_data.blocks[id] then
            self.case_data.blocks[id].is_unlocked = true
        end
    end

    self.revealed_characters = {}
    for _, id in ipairs(save.revealed_characters or {}) do
        self.revealed_characters[id] = true
        if self.case_data.characters[id] then
            self.case_data.characters[id].is_revealed = true
            self.case_data.characters[id].shown_name = self.case_data.characters[id].display_name
        end
    end

    for id, speaker in pairs(save.block_assignments or {}) do
        if self.case_data.blocks[id] then
            self.case_data.blocks[id].assigned_speaker = speaker ~= "" and speaker or nil
        end
    end
    for id, order in pairs(save.block_orders or {}) do
        if self.case_data.blocks[id] then
            self.case_data.blocks[id].current_order = order
        end
    end

    self:recount_correct()
    return true
end

return GameManager
```

**Step 2: Smoke-test in main.lua**

Load case, verify condition evaluation:
```lua
local CaseData = require("src.case_data")
local GameManager = require("src.game_manager")

function love.load()
    local case = CaseData()
    local gm = GameManager(case)
    gm:start_new_game("data/sample_case.json")
    print("State: " .. gm.current_state)
    print("Unlocked blocks: " .. gm.total_block_count)
    print("Progress: " .. gm:get_progress())
end
```

Run `love .` — prints state, counts.

**Step 3: Commit**

```bash
git add love/src/game_manager.lua love/main.lua
git commit -m "feat: add game manager with state machine and condition evaluation"
```

---

## Task 6: Rich Text System

**Files:**
- Create: `love/src/ui/rich_text.lua`

**Step 1: Create rich text module**

This is the most complex custom piece. It parses text + keyword list into styled, word-wrapped, clickable segments.

```lua
local Object = require("lib.classic")
local Colors = require("src.util.colors")

local RichText = Object:extend()

function RichText:new(text, keywords, keyword_color, font, max_width)
    self.raw_text = text
    self.keywords = keywords or {}
    self.keyword_color = keyword_color or Colors.BLOCK_BLUE
    self.font = font or love.graphics.getFont()
    self.max_width = max_width or 260
    self.normal_color = Colors.TEXT
    self.hover_keyword = nil  -- currently hovered keyword string

    self.words = {}      -- parsed word objects: {text, is_keyword, keyword_str, x, y, w, h}
    self.height = 0      -- total rendered height

    self:_parse()
end

function RichText:_parse()
    self.words = {}

    -- Split text into words (preserving spaces for reconstruction)
    local raw_words = {}
    for word in self.raw_text:gmatch("%S+") do
        table.insert(raw_words, word)
    end

    -- For each word, check if it matches a keyword or is part of a multi-word keyword
    -- Build a lookup of multi-word keywords and single-word keywords
    local multi_keywords = {}
    local single_keywords = {}
    for _, kw in ipairs(self.keywords) do
        if kw:find(" ") then
            table.insert(multi_keywords, kw)
        else
            single_keywords[kw:lower()] = kw
        end
    end

    -- First pass: mark words that are part of multi-word keywords
    local word_keyword_map = {}  -- index -> keyword string
    for _, kw in ipairs(multi_keywords) do
        local kw_words = {}
        for w in kw:gmatch("%S+") do table.insert(kw_words, w) end

        for i = 1, #raw_words - #kw_words + 1 do
            local match = true
            for j = 1, #kw_words do
                -- Strip punctuation for matching
                local clean = raw_words[i + j - 1]:gsub("[%.,!?;:\"'%(%)%[%]]", "")
                if clean:lower() ~= kw_words[j]:lower() then
                    match = false
                    break
                end
            end
            if match then
                for j = 0, #kw_words - 1 do
                    word_keyword_map[i + j] = kw
                end
            end
        end
    end

    -- Second pass: check single keywords
    for i, word in ipairs(raw_words) do
        if not word_keyword_map[i] then
            local clean = word:gsub("[%.,!?;:\"'%(%)%[%]]", "")
            if single_keywords[clean:lower()] then
                word_keyword_map[i] = single_keywords[clean:lower()]
            end
        end
    end

    -- Layout: word wrap
    local x = 0
    local y = 0
    local line_height = self.font:getHeight() * 1.3
    local space_width = self.font:getWidth(" ")

    for i, word_text in ipairs(raw_words) do
        local w = self.font:getWidth(word_text)

        -- Wrap to next line if needed
        if x > 0 and x + w > self.max_width then
            x = 0
            y = y + line_height
        end

        local entry = {
            text = word_text,
            is_keyword = word_keyword_map[i] ~= nil,
            keyword_str = word_keyword_map[i],
            x = x,
            y = y,
            w = w,
            h = self.font:getHeight(),
        }
        table.insert(self.words, entry)

        x = x + w + space_width
    end

    self.height = y + line_height
end

function RichText:draw(ox, oy)
    local prev_font = love.graphics.getFont()
    love.graphics.setFont(self.font)

    for _, word in ipairs(self.words) do
        if word.is_keyword then
            local is_hovered = self.hover_keyword == word.keyword_str
            love.graphics.setColor(self.keyword_color)
            love.graphics.print(word.text, ox + word.x, oy + word.y)
            -- Underline on hover
            if is_hovered then
                local uy = oy + word.y + word.h
                love.graphics.line(ox + word.x, uy, ox + word.x + word.w, uy)
            end
        else
            love.graphics.setColor(self.normal_color)
            love.graphics.print(word.text, ox + word.x, oy + word.y)
        end
    end

    love.graphics.setFont(prev_font)
end

function RichText:hitTest(mx, my, ox, oy)
    -- mx, my are in the same coordinate space as draw offset ox, oy
    local lx = mx - ox
    local ly = my - oy

    for _, word in ipairs(self.words) do
        if word.is_keyword then
            if lx >= word.x and lx <= word.x + word.w
               and ly >= word.y and ly <= word.y + word.h then
                return word.keyword_str
            end
        end
    end
    return nil
end

function RichText:updateHover(mx, my, ox, oy)
    self.hover_keyword = self:hitTest(mx, my, ox, oy)
    return self.hover_keyword ~= nil
end

function RichText:getHeight()
    return self.height
end

return RichText
```

**Step 2: Visual test in main.lua**

```lua
local RichText = require("src.ui.rich_text")

local rt
function love.load()
    rt = RichText(
        "I was at the park with Lily around 3 PM. She was on the swings. I turned away for just a moment to answer my phone.",
        {"park", "Lily", "3 PM", "swings", "phone"},
        {0.40, 0.56, 0.80, 1},
        love.graphics.newFont(14),
        400
    )
end

function love.draw()
    rt:draw(20, 20)
end

function love.mousemoved(x, y)
    rt:updateHover(x, y, 20, 20)
end
```

Run `love .` — keywords render in blue, underline on hover.

**Step 3: Commit**

```bash
git add love/src/ui/rich_text.lua love/main.lua
git commit -m "feat: add rich text system with keyword detection and hover"
```

---

## Task 7: Button Primitive

**Files:**
- Create: `love/src/ui/button.lua`

**Step 1: Create button module**

```lua
local Object = require("lib.classic")
local Colors = require("src.util.colors")

local Button = Object:extend()

function Button:new(text, x, y, w, h, opts)
    opts = opts or {}
    self.text = text
    self.x = x
    self.y = y
    self.w = w or 120
    self.h = h or 32
    self.font = opts.font or love.graphics.getFont()
    self.color = opts.color or Colors.PANEL
    self.text_color = opts.text_color or Colors.TEXT
    self.border_color = opts.border_color or Colors.PANEL_BORDER
    self.hover_color = opts.hover_color or {0.25, 0.25, 0.30, 1}
    self.disabled = opts.disabled or false
    self.on_click = opts.on_click or function() end
    self.is_hovered = false
    self.visible = true
end

function Button:draw()
    if not self.visible then return end

    local bg = self.is_hovered and self.hover_color or self.color
    if self.disabled then bg = {0.15, 0.15, 0.18, 1} end

    -- Background
    love.graphics.setColor(bg)
    love.graphics.rectangle("fill", self.x, self.y, self.w, self.h, 4, 4)

    -- Border
    love.graphics.setColor(self.border_color)
    love.graphics.rectangle("line", self.x, self.y, self.w, self.h, 4, 4)

    -- Text (centered)
    local tc = self.disabled and Colors.TEXT_DIM or self.text_color
    love.graphics.setColor(tc)
    local tw = self.font:getWidth(self.text)
    local th = self.font:getHeight()
    love.graphics.setFont(self.font)
    love.graphics.print(self.text, self.x + (self.w - tw) / 2, self.y + (self.h - th) / 2)
end

function Button:containsPoint(mx, my)
    return self.visible
       and mx >= self.x and mx <= self.x + self.w
       and my >= self.y and my <= self.y + self.h
end

function Button:mousemoved(mx, my)
    self.is_hovered = self:containsPoint(mx, my)
    return self.is_hovered
end

function Button:mousepressed(mx, my, button)
    if button == 1 and not self.disabled and self:containsPoint(mx, my) then
        self.on_click()
        return true
    end
    return false
end

return Button
```

**Step 2: Commit**

```bash
git add love/src/ui/button.lua
git commit -m "feat: add reusable button primitive"
```

---

## Task 8: Testimony Block UI

**Files:**
- Create: `love/src/ui/block.lua`

**Step 1: Create block UI module**

```lua
local Object = require("lib.classic")
local Colors = require("src.util.colors")
local RichText = require("src.ui.rich_text")
local EventBus = require("src.event_bus")

local Block = Object:extend()

Block.WIDTH = 280
Block.HEIGHT = 200
Block.PADDING = 10
Block.HEADER_HEIGHT = 28

local TYPE_COLORS = {
    blue = Colors.BLOCK_BLUE,
    purple = Colors.BLOCK_PURPLE,
    yellow = Colors.BLOCK_YELLOW,
}

function Block:new(block_data, font)
    self.data = block_data
    self.id = block_data.id
    self.font = font or love.graphics.getFont()

    -- Position (set by column/board layout)
    self.x = 0
    self.y = 0

    -- Visual state
    self.alpha = block_data.is_unlocked and 1 or 0
    self.target_alpha = block_data.is_unlocked and 1 or 0
    self.border_color = Colors.PANEL_BORDER
    self.is_hovered = false
    self.is_dragging = false
    self.drag_offset_y = 0

    -- Rich text (only for unlocked blocks)
    self.rich_text = nil
    if block_data.is_unlocked then
        self:_build_rich_text()
    end

    -- Listen for unlock
    EventBus.on("block_unlocked", function(bid)
        if bid == self.id then
            self.target_alpha = 1
            self:_build_rich_text()
        end
    end)
end

function Block:_build_rich_text()
    local color = TYPE_COLORS[self.data.block_type] or Colors.BLOCK_BLUE
    self.rich_text = RichText(
        self.data.text,
        self.data.keywords,
        color,
        self.font,
        Block.WIDTH - Block.PADDING * 2
    )
end

function Block:_get_type_color()
    return TYPE_COLORS[self.data.block_type] or Colors.BLOCK_LOCKED
end

function Block:_get_speaker_label()
    if self.data.assigned_speaker then
        return self.data.assigned_speaker
    end
    return "Unassigned"
end

function Block:update(dt)
    -- Fade in animation
    if self.alpha ~= self.target_alpha then
        local speed = 2.0
        if self.alpha < self.target_alpha then
            self.alpha = math.min(self.alpha + speed * dt, self.target_alpha)
        else
            self.alpha = math.max(self.alpha - speed * dt, self.target_alpha)
        end
    end

    -- Update border color based on correctness
    if self.data.is_unlocked and self.data.assigned_speaker then
        local case_data = require("src.case_data")  -- avoid circular; block checks own data
        if self.data.assigned_speaker == self.data.true_speaker
           and self.data.current_order == self.data.true_order then
            self.border_color = Colors.CORRECT_GREEN
        else
            self.border_color = Colors.PANEL_BORDER
        end
    else
        self.border_color = Colors.PANEL_BORDER
    end
end

function Block:draw()
    if self.alpha <= 0 then return end

    local prev_color = {love.graphics.getColor()}
    local x, y = self.x, self.y

    -- Background
    love.graphics.setColor(Colors.PANEL[1], Colors.PANEL[2], Colors.PANEL[3], self.alpha)
    love.graphics.rectangle("fill", x, y, Block.WIDTH, Block.HEIGHT, 6, 6)

    -- Border
    love.graphics.setColor(self.border_color[1], self.border_color[2], self.border_color[3], self.alpha)
    love.graphics.rectangle("line", x, y, Block.WIDTH, Block.HEIGHT, 6, 6)

    -- Type indicator dot
    local dot_color = self:_get_type_color()
    love.graphics.setColor(dot_color[1], dot_color[2], dot_color[3], self.alpha)
    love.graphics.circle("fill", x + 16, y + Block.HEADER_HEIGHT / 2, 5)

    -- Header: speaker label + order
    love.graphics.setColor(Colors.TEXT[1], Colors.TEXT[2], Colors.TEXT[3], self.alpha)
    love.graphics.setFont(self.font)
    local label = self:_get_speaker_label()
    if self.data.current_order then
        label = "#" .. (self.data.current_order + 1) .. " " .. label
    end
    love.graphics.print(label, x + 28, y + 6)

    -- Content area
    if not self.data.is_unlocked then
        -- Locked overlay
        love.graphics.setColor(0, 0, 0, 0.5 * self.alpha)
        love.graphics.rectangle("fill", x + 2, y + Block.HEADER_HEIGHT, Block.WIDTH - 4, Block.HEIGHT - Block.HEADER_HEIGHT - 2, 0, 0)
        love.graphics.setColor(Colors.TEXT_DIM[1], Colors.TEXT_DIM[2], Colors.TEXT_DIM[3], self.alpha)
        local lock_text = "Locked"
        if self.data.block_type == "purple" then
            lock_text = "Evidence required"
        elseif self.data.block_type == "yellow" then
            lock_text = "Arrange timeline correctly"
        else
            local kws = {}
            local cond_id = self.data.unlock_condition
            -- We'd need condition data here; for now show generic
            lock_text = "Find keywords to unlock"
        end
        local tw = self.font:getWidth(lock_text)
        love.graphics.print(lock_text, x + (Block.WIDTH - tw) / 2, y + Block.HEIGHT / 2)
    elseif self.rich_text then
        -- Draw rich text body
        self.rich_text:draw(x + Block.PADDING, y + Block.HEADER_HEIGHT + 4)
    end

    love.graphics.setColor(prev_color)
end

function Block:containsPoint(mx, my)
    return mx >= self.x and mx <= self.x + Block.WIDTH
       and my >= self.y and my <= self.y + Block.HEIGHT
end

function Block:mousemoved(mx, my)
    self.is_hovered = self:containsPoint(mx, my)
    if self.rich_text and self.data.is_unlocked then
        local text_ox = self.x + Block.PADDING
        local text_oy = self.y + Block.HEADER_HEIGHT + 4
        return self.rich_text:updateHover(mx, my, text_ox, text_oy)
    end
    return false
end

function Block:mousepressed(mx, my, button)
    if not self:containsPoint(mx, my) then return false end
    if not self.data.is_unlocked then return false end

    if button == 1 then
        -- Check keyword click
        if self.rich_text then
            local text_ox = self.x + Block.PADDING
            local text_oy = self.y + Block.HEADER_HEIGHT + 4
            local keyword = self.rich_text:hitTest(mx, my, text_ox, text_oy)
            if keyword then
                EventBus.emit("keyword_clicked", keyword, self.id)
                return true
            end
        end
        -- Start drag (for reordering)
        self.is_dragging = true
        self.drag_offset_y = my - self.y
        return true
    elseif button == 2 then
        -- Right click — request context menu
        EventBus.emit("block_right_clicked", self.id, mx, my)
        return true
    end

    return false
end

function Block:mousereleased(mx, my, button)
    if button == 1 and self.is_dragging then
        self.is_dragging = false
        return true
    end
    return false
end

return Block
```

**Step 2: Commit**

```bash
git add love/src/ui/block.lua
git commit -m "feat: add testimony block UI with rich text and interaction"
```

---

## Task 9: Character Column

**Files:**
- Create: `love/src/ui/column.lua`

**Step 1: Create column module**

```lua
local Object = require("lib.classic")
local Colors = require("src.util.colors")
local Block = require("src.ui.block")
local EventBus = require("src.event_bus")

local Column = Object:extend()

Column.WIDTH = 300
Column.HEADER_HEIGHT = 50
Column.BLOCK_GAP = 8
Column.PADDING = 10

function Column:new(char_data, font)
    self.char_data = char_data
    self.char_id = char_data.id
    self.font = font or love.graphics.getFont()

    self.x = 0
    self.y = 0
    self.scroll_offset = 0
    self.max_scroll = 0

    self.block_uis = {}  -- ordered list of Block instances
end

function Column:addBlock(block_ui, index)
    if index then
        table.insert(self.block_uis, index, block_ui)
    else
        table.insert(self.block_uis, block_ui)
    end
    self:_layout()
end

function Column:removeBlock(block_id)
    for i, bui in ipairs(self.block_uis) do
        if bui.id == block_id then
            table.remove(self.block_uis, i)
            self:_layout()
            return bui
        end
    end
    return nil
end

function Column:getBlockIndex(block_id)
    for i, bui in ipairs(self.block_uis) do
        if bui.id == block_id then return i end
    end
    return nil
end

function Column:_layout()
    local y = self.y + Column.HEADER_HEIGHT
    for i, bui in ipairs(self.block_uis) do
        bui.x = self.x + Column.PADDING
        bui.y = y - self.scroll_offset
        bui.data.current_order = i - 1  -- 0-based order
        y = y + Block.HEIGHT + Column.BLOCK_GAP
    end
    self.max_scroll = math.max(0, y - self.y - love.graphics.getHeight())
end

function Column:setPosition(x, y)
    self.x = x
    self.y = y
    self:_layout()
end

function Column:update(dt)
    for _, bui in ipairs(self.block_uis) do
        bui:update(dt)
    end
end

function Column:draw(visible_top, visible_bottom)
    -- Header
    local color = self.char_data.color_table or Colors.PANEL_BORDER
    love.graphics.setColor(color[1], color[2], color[3], 0.3)
    love.graphics.rectangle("fill", self.x, self.y, Column.WIDTH, Column.HEADER_HEIGHT, 4, 4)

    love.graphics.setColor(color)
    love.graphics.rectangle("line", self.x, self.y, Column.WIDTH, Column.HEADER_HEIGHT, 4, 4)

    -- Name
    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    local name = self.char_data.is_revealed and self.char_data.display_name or self.char_data.redacted_name
    love.graphics.print(name, self.x + Column.PADDING, self.y + 6)

    -- Title
    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.print(self.char_data.title, self.x + Column.PADDING, self.y + 24)

    -- Blocks
    for _, bui in ipairs(self.block_uis) do
        -- Only draw if visible
        if bui.y + Block.HEIGHT >= (visible_top or -math.huge)
           and bui.y <= (visible_bottom or math.huge) then
            bui:draw()
        end
    end
end

function Column:mousemoved(mx, my)
    for _, bui in ipairs(self.block_uis) do
        bui:mousemoved(mx, my)
    end
end

function Column:mousepressed(mx, my, button)
    for _, bui in ipairs(self.block_uis) do
        if bui:mousepressed(mx, my, button) then
            return true
        end
    end
    return false
end

function Column:mousereleased(mx, my, button)
    for _, bui in ipairs(self.block_uis) do
        if bui:mousereleased(mx, my, button) then
            return true
        end
    end
    return false
end

function Column:wheelmoved(mx, my, wx, wy)
    -- Check if mouse is within column bounds
    if mx >= self.x and mx <= self.x + Column.WIDTH then
        self.scroll_offset = math.max(0, math.min(self.max_scroll, self.scroll_offset - wy * 30))
        self:_layout()
        return true
    end
    return false
end

function Column:containsPoint(mx, my)
    return mx >= self.x and mx <= self.x + Column.WIDTH
end

function Column:getTotalHeight()
    return Column.HEADER_HEIGHT + #self.block_uis * (Block.HEIGHT + Column.BLOCK_GAP)
end

return Column
```

**Step 2: Commit**

```bash
git add love/src/ui/column.lua
git commit -m "feat: add character column with block layout and scrolling"
```

---

## Task 10: Evidence Board with Camera

**Files:**
- Create: `love/src/ui/board.lua`

**Step 1: Create board module**

```lua
local Object = require("lib.classic")
local Camera = require("lib.hump.camera")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local Column = require("src.ui.column")
local Block = require("src.ui.block")
local EventBus = require("src.event_bus")

local Board = Object:extend()

Board.UNASSIGNED_WIDTH = 320
Board.COLUMN_GAP = 20

function Board:new(case_data, game_manager, font)
    self.case_data = case_data
    self.game_manager = game_manager
    self.font = font

    self.camera = Camera(0, 0)
    self.zoom = 1.0
    self.zoom_min = 0.3
    self.zoom_max = 1.5

    -- Pan state
    self.is_panning = false
    self.pan_speed = 400

    -- UI elements
    self.columns = {}          -- char_id -> Column
    self.column_order = {}     -- ordered list of char_ids
    self.block_uis = {}        -- block_id -> Block UI
    self.unassigned_blocks = {} -- ordered list of Block UIs

    -- Timer for tweens
    self.timer = Timer.new()

    -- Listen for events
    EventBus.on("block_unlocked", function(block_id)
        self:_on_block_unlocked(block_id)
    end)
    EventBus.on("minimap_focus_requested", function(block_id)
        self:panToBlock(block_id)
    end)
    EventBus.on("character_revealed", function(char_id)
        -- Column header will update via char_data reference
    end)
end

function Board:initialize()
    -- Create columns for each character
    local char_list = {}
    for id, char in pairs(self.case_data.characters) do
        table.insert(char_list, char)
    end
    -- Sort by some stable order (alphabetical id)
    table.sort(char_list, function(a, b) return a.id < b.id end)

    local col_x = Board.UNASSIGNED_WIDTH + Board.COLUMN_GAP
    for _, char in ipairs(char_list) do
        local col = Column(char, self.font)
        col:setPosition(col_x, 0)
        self.columns[char.id] = col
        table.insert(self.column_order, char.id)
        col_x = col_x + Column.WIDTH + Board.COLUMN_GAP
    end

    -- Create block UIs
    self.block_uis = {}
    self.unassigned_blocks = {}

    for _, block_id in ipairs(self.case_data.block_order) do
        local block_data = self.case_data.blocks[block_id]
        local bui = Block(block_data, self.font)
        self.block_uis[block_id] = bui

        if block_data.assigned_speaker and self.columns[block_data.assigned_speaker] then
            self.columns[block_data.assigned_speaker]:addBlock(bui)
        elseif block_data.is_unlocked then
            table.insert(self.unassigned_blocks, bui)
        end
    end

    self:_layout_unassigned()

    -- Center camera
    self.camera:lookAt(col_x / 2, love.graphics.getHeight() / 2)
end

function Board:_layout_unassigned()
    local y = 10
    for _, bui in ipairs(self.unassigned_blocks) do
        bui.x = 10
        bui.y = y
        y = y + Block.HEIGHT + 8
    end
end

function Board:_on_block_unlocked(block_id)
    local bui = self.block_uis[block_id]
    if bui and not bui.data.assigned_speaker then
        -- Add to unassigned if not already there
        local found = false
        for _, b in ipairs(self.unassigned_blocks) do
            if b.id == block_id then found = true; break end
        end
        if not found then
            table.insert(self.unassigned_blocks, bui)
            self:_layout_unassigned()
        end
    end
end

function Board:assignBlock(block_id, char_id)
    local bui = self.block_uis[block_id]
    if not bui then return end

    -- Remove from current location
    if bui.data.assigned_speaker then
        local old_col = self.columns[bui.data.assigned_speaker]
        if old_col then old_col:removeBlock(block_id) end
    else
        for i, b in ipairs(self.unassigned_blocks) do
            if b.id == block_id then
                table.remove(self.unassigned_blocks, i)
                self:_layout_unassigned()
                break
            end
        end
    end

    if char_id then
        -- Assign to column
        bui.data.assigned_speaker = char_id
        self.columns[char_id]:addBlock(bui)
        EventBus.emit("block_assigned", block_id, char_id)
    else
        -- Unassign
        bui.data.assigned_speaker = nil
        table.insert(self.unassigned_blocks, bui)
        self:_layout_unassigned()
        EventBus.emit("block_assigned", block_id, nil)
    end
end

function Board:panToBlock(block_id)
    local bui = self.block_uis[block_id]
    if not bui then return end
    local tx = bui.x + Block.WIDTH / 2
    local ty = bui.y + Block.HEIGHT / 2
    self.timer:tween(0.4, self.camera, {x = tx, y = ty}, "out-quad")
end

function Board:update(dt)
    self.timer:update(dt)

    -- Keyboard pan
    local dx, dy = 0, 0
    if love.keyboard.isDown("left", "a") then dx = dx - self.pan_speed * dt end
    if love.keyboard.isDown("right", "d") then dx = dx + self.pan_speed * dt end
    if love.keyboard.isDown("up", "w") then dy = dy - self.pan_speed * dt end
    if love.keyboard.isDown("down", "s") then dy = dy + self.pan_speed * dt end
    if dx ~= 0 or dy ~= 0 then
        self.camera:move(dx / self.zoom, dy / self.zoom)
    end

    -- Update all blocks
    for _, bui in pairs(self.block_uis) do
        bui:update(dt)
    end
    for _, col in pairs(self.columns) do
        col:update(dt)
    end
end

function Board:draw()
    self.camera:attach()

    -- Draw unassigned area background
    love.graphics.setColor(Colors.PANEL[1], Colors.PANEL[2], Colors.PANEL[3], 0.3)
    love.graphics.rectangle("fill", 0, 0, Board.UNASSIGNED_WIDTH, love.graphics.getHeight() * 3)

    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.setFont(self.font)
    love.graphics.print("Unassigned", 10, -20)

    -- Draw unassigned blocks
    for _, bui in ipairs(self.unassigned_blocks) do
        bui:draw()
    end

    -- Draw columns
    for _, char_id in ipairs(self.column_order) do
        self.columns[char_id]:draw()
    end

    self.camera:detach()
end

function Board:toWorld(sx, sy)
    return self.camera:worldCoords(sx, sy)
end

function Board:mousemoved(sx, sy, sdx, sdy)
    local wx, wy = self:toWorld(sx, sy)

    -- Middle mouse pan
    if self.is_panning then
        self.camera:move(-sdx / self.zoom, -sdy / self.zoom)
        return
    end

    -- Hover detection
    for _, bui in ipairs(self.unassigned_blocks) do
        bui:mousemoved(wx, wy)
    end
    for _, col in pairs(self.columns) do
        col:mousemoved(wx, wy)
    end

    -- Handle drag
    for _, bui in pairs(self.block_uis) do
        if bui.is_dragging then
            bui.y = wy - bui.drag_offset_y
            return
        end
    end
end

function Board:mousepressed(sx, sy, button)
    local wx, wy = self:toWorld(sx, sy)

    if button == 3 then -- middle mouse
        self.is_panning = true
        return true
    end

    -- Check unassigned blocks
    for _, bui in ipairs(self.unassigned_blocks) do
        if bui:mousepressed(wx, wy, button) then return true end
    end

    -- Check columns
    for _, char_id in ipairs(self.column_order) do
        if self.columns[char_id]:mousepressed(wx, wy, button) then return true end
    end

    return false
end

function Board:mousereleased(sx, sy, button)
    local wx, wy = self:toWorld(sx, sy)

    if button == 3 then
        self.is_panning = false
        return true
    end

    -- Handle block drop (reordering)
    for block_id, bui in pairs(self.block_uis) do
        if bui.is_dragging then
            bui.is_dragging = false
            -- Find which column the block was dropped in and at what index
            if bui.data.assigned_speaker then
                local col = self.columns[bui.data.assigned_speaker]
                if col then
                    -- Determine insertion index by Y position
                    local drop_y = wy
                    local best_index = #col.block_uis
                    for i, other in ipairs(col.block_uis) do
                        if other.id ~= block_id and drop_y < other.y + Block.HEIGHT / 2 then
                            best_index = i
                            break
                        end
                    end
                    -- Remove and reinsert
                    col:removeBlock(block_id)
                    col:addBlock(bui, best_index)
                    EventBus.emit("block_reordered", block_id, best_index - 1)
                end
            end
            return true
        end
    end

    for _, col in pairs(self.columns) do
        col:mousereleased(wx, wy, button)
    end

    return false
end

function Board:wheelmoved(sx, sy, wx, wy)
    local old_zoom = self.zoom
    self.zoom = math.max(self.zoom_min, math.min(self.zoom_max, self.zoom + wy * 0.1))
    self.camera:zoomTo(self.zoom)
    return true
end

return Board
```

**Step 2: Commit**

```bash
git add love/src/ui/board.lua
git commit -m "feat: add evidence board with camera pan/zoom and block management"
```

---

## Task 11: HUD

**Files:**
- Create: `love/src/ui/hud.lua`

**Step 1: Create HUD module**

```lua
local Object = require("lib.classic")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local Button = require("src.ui.button")
local EventBus = require("src.event_bus")

local HUD = Object:extend()

HUD.HEIGHT = 44
HUD.NOTIFICATION_DURATION = 3.0

function HUD:new(game_manager, font)
    self.gm = game_manager
    self.font = font
    self.timer = Timer.new()
    self.notifications = {}

    local w = love.graphics.getWidth()

    -- Buttons
    self.check_btn = Button("Check Solution", w - 270, 6, 130, 32, {
        font = font,
        on_click = function() self:_check_solution() end,
    })
    self.save_btn = Button("Save", w - 130, 6, 80, 32, {
        font = font,
        on_click = function()
            self.gm:save_game()
            self:notify("Game saved!", Colors.INFO_BLUE)
        end,
    })

    -- Listen for events
    EventBus.on("block_unlocked", function(block_id)
        self:notify("New testimony unlocked!", Colors.INFO_BLUE)
    end)
    EventBus.on("character_revealed", function(char_id)
        local char = self.gm.case_data.characters[char_id]
        if char then
            self:notify("Identity revealed: " .. char.display_name, Colors.WARNING_ORANGE)
        end
    end)
    EventBus.on("puzzle_condition_met", function(cond_id)
        local cond = self.gm.case_data.conditions[cond_id]
        if cond and cond.description then
            self:notify(cond.description, Colors.INFO_BLUE)
        end
    end)
    EventBus.on("game_saved", function()
        self:notify("Game saved!", Colors.CORRECT_GREEN)
    end)
end

function HUD:_check_solution()
    if self.gm:check_case_solved() then
        EventBus.emit("case_solved")
        self:notify("Case solved!", Colors.CORRECT_GREEN)
    else
        local remaining = self.gm.total_block_count - self.gm.correctly_placed_count
        self:notify(remaining .. " blocks need attention", Colors.WARNING_ORANGE)
    end
end

function HUD:notify(text, color)
    local notif = {
        text = text,
        color = color or Colors.TEXT,
        alpha = 1,
        y = HUD.HEIGHT + 10,
    }
    table.insert(self.notifications, notif)

    self.timer:after(HUD.NOTIFICATION_DURATION, function()
        self.timer:tween(0.5, notif, {alpha = 0}, "linear", function()
            for i, n in ipairs(self.notifications) do
                if n == notif then
                    table.remove(self.notifications, i)
                    break
                end
            end
        end)
    end)
end

function HUD:update(dt)
    self.timer:update(dt)
end

function HUD:draw()
    local w = love.graphics.getWidth()

    -- Top bar background
    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", 0, 0, w, HUD.HEIGHT)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.line(0, HUD.HEIGHT, w, HUD.HEIGHT)

    -- Case title (left)
    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    love.graphics.print(self.gm.case_data.case_info.title or "UNSOLVED", 12, 12)

    -- Progress (center)
    local progress = self.gm:get_progress()
    local correct = self.gm.correctly_placed_count
    local total = self.gm.total_block_count
    local prog_text = correct .. " / " .. total .. " correct"
    local ptw = self.font:getWidth(prog_text)
    love.graphics.setColor(Colors.TEXT)
    love.graphics.print(prog_text, (w - ptw) / 2, 14)

    -- Progress bar
    local bar_w = 150
    local bar_h = 6
    local bar_x = (w - bar_w) / 2
    local bar_y = 32
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("fill", bar_x, bar_y, bar_w, bar_h, 3, 3)
    love.graphics.setColor(Colors.CORRECT_GREEN)
    love.graphics.rectangle("fill", bar_x, bar_y, bar_w * progress, bar_h, 3, 3)

    -- Buttons
    self.check_btn.x = w - 270
    self.save_btn.x = w - 130
    self.check_btn:draw()
    self.save_btn:draw()

    -- Notifications
    for _, notif in ipairs(self.notifications) do
        love.graphics.setColor(notif.color[1], notif.color[2], notif.color[3], notif.alpha)
        local nw = self.font:getWidth(notif.text)
        love.graphics.print(notif.text, (w - nw) / 2, notif.y)
    end
end

function HUD:mousemoved(mx, my)
    self.check_btn:mousemoved(mx, my)
    self.save_btn:mousemoved(mx, my)
end

function HUD:mousepressed(mx, my, button)
    if my > HUD.HEIGHT then return false end
    if self.check_btn:mousepressed(mx, my, button) then return true end
    if self.save_btn:mousepressed(mx, my, button) then return true end
    return false
end

return HUD
```

**Step 2: Commit**

```bash
git add love/src/ui/hud.lua
git commit -m "feat: add HUD with progress bar, buttons, and notifications"
```

---

## Task 12: Context Menu

**Files:**
- Create: `love/src/ui/context_menu.lua`

**Step 1: Create context menu module**

```lua
local Object = require("lib.classic")
local Colors = require("src.util.colors")

local ContextMenu = Object:extend()

ContextMenu.ITEM_HEIGHT = 30
ContextMenu.WIDTH = 200
ContextMenu.PADDING = 4

function ContextMenu:new(font)
    self.font = font or love.graphics.getFont()
    self.visible = false
    self.x = 0
    self.y = 0
    self.items = {}          -- {text, id, disabled, color}
    self.hovered_index = nil
    self.on_select = nil     -- callback(item_id)
    self.block_id = nil      -- which block this menu is for
end

function ContextMenu:show(block_id, mx, my, characters, current_speaker, on_select)
    self.block_id = block_id
    self.on_select = on_select
    self.items = {}
    self.visible = true
    self.hovered_index = nil

    -- Build item list from characters
    for _, char in ipairs(characters) do
        local name = char.is_revealed and char.display_name or char.redacted_name
        table.insert(self.items, {
            text = name,
            id = char.id,
            disabled = (char.id == current_speaker),
            color = char.color_table,
        })
    end

    -- Add "Remove assignment" if currently assigned
    if current_speaker then
        table.insert(self.items, {
            text = "Remove assignment",
            id = nil,  -- nil means unassign
            disabled = false,
            color = Colors.ERROR_RED,
        })
    end

    -- Position menu, keeping it on screen
    local menu_h = #self.items * ContextMenu.ITEM_HEIGHT + ContextMenu.PADDING * 2
    local sw, sh = love.graphics.getDimensions()
    self.x = math.min(mx, sw - ContextMenu.WIDTH - 4)
    self.y = math.min(my, sh - menu_h - 4)
end

function ContextMenu:hide()
    self.visible = false
    self.block_id = nil
    self.items = {}
end

function ContextMenu:draw()
    if not self.visible then return end

    local menu_h = #self.items * ContextMenu.ITEM_HEIGHT + ContextMenu.PADDING * 2

    -- Shadow
    love.graphics.setColor(0, 0, 0, 0.3)
    love.graphics.rectangle("fill", self.x + 3, self.y + 3, ContextMenu.WIDTH, menu_h, 4, 4)

    -- Background
    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", self.x, self.y, ContextMenu.WIDTH, menu_h, 4, 4)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", self.x, self.y, ContextMenu.WIDTH, menu_h, 4, 4)

    -- Items
    for i, item in ipairs(self.items) do
        local iy = self.y + ContextMenu.PADDING + (i - 1) * ContextMenu.ITEM_HEIGHT

        -- Hover highlight
        if i == self.hovered_index and not item.disabled then
            love.graphics.setColor(0.25, 0.25, 0.30, 1)
            love.graphics.rectangle("fill", self.x + 2, iy, ContextMenu.WIDTH - 4, ContextMenu.ITEM_HEIGHT, 2, 2)
        end

        -- Text
        if item.disabled then
            love.graphics.setColor(Colors.TEXT_DIM)
        elseif item.color then
            love.graphics.setColor(item.color)
        else
            love.graphics.setColor(Colors.TEXT)
        end
        love.graphics.setFont(self.font)
        love.graphics.print(item.text, self.x + 12, iy + 6)
    end
end

function ContextMenu:mousemoved(mx, my)
    if not self.visible then return false end
    self.hovered_index = nil
    for i, _ in ipairs(self.items) do
        local iy = self.y + ContextMenu.PADDING + (i - 1) * ContextMenu.ITEM_HEIGHT
        if mx >= self.x and mx <= self.x + ContextMenu.WIDTH
           and my >= iy and my < iy + ContextMenu.ITEM_HEIGHT then
            self.hovered_index = i
            return true
        end
    end
    return true  -- still consume move while visible
end

function ContextMenu:mousepressed(mx, my, button)
    if not self.visible then return false end

    if button == 1 and self.hovered_index then
        local item = self.items[self.hovered_index]
        if not item.disabled and self.on_select then
            self.on_select(item.id)
        end
        self:hide()
        return true
    end

    -- Click outside = dismiss
    self:hide()
    return true
end

function ContextMenu:keypressed(key)
    if not self.visible then return false end
    if key == "escape" then
        self:hide()
        return true
    end
    return false
end

return ContextMenu
```

**Step 2: Commit**

```bash
git add love/src/ui/context_menu.lua
git commit -m "feat: add right-click context menu for block assignment"
```

---

## Task 13: Evidence Input Panel

**Files:**
- Create: `love/src/ui/evidence_input.lua`

**Step 1: Create evidence input module**

```lua
local Object = require("lib.classic")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local Button = require("src.ui.button")
local EventBus = require("src.event_bus")

local EvidenceInput = Object:extend()

function EvidenceInput:new(game_manager, font)
    self.gm = game_manager
    self.font = font
    self.visible = false
    self.condition_id = nil
    self.input_text = ""
    self.feedback = nil      -- {text, color}
    self.shake_offset = 0
    self.timer = Timer.new()

    self.panel_w = 400
    self.panel_h = 200
end

function EvidenceInput:show(condition_id)
    local cond = self.gm.case_data.conditions[condition_id]
    if not cond then return end

    self.condition_id = condition_id
    self.condition = cond
    self.input_text = ""
    self.feedback = nil
    self.shake_offset = 0
    self.visible = true
end

function EvidenceInput:hide()
    self.visible = false
    self.condition_id = nil
    self.input_text = ""
    self.feedback = nil
end

function EvidenceInput:_submit()
    if not self.condition then return end

    local answer = self.input_text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    local expected = (self.condition.required_evidence or ""):lower()

    if answer == expected then
        self.feedback = {text = "Correct!", color = Colors.CORRECT_GREEN}
        self.gm:meet_condition(self.condition_id)
        self.timer:after(0.8, function()
            self:hide()
        end)
    else
        self.feedback = {text = "That's not right.", color = Colors.ERROR_RED}
        -- Shake animation
        self.timer:tween(0.1, self, {shake_offset = 8}, "linear", function()
            self.timer:tween(0.1, self, {shake_offset = -8}, "linear", function()
                self.timer:tween(0.1, self, {shake_offset = 0}, "linear")
            end)
        end)
    end
end

function EvidenceInput:update(dt)
    self.timer:update(dt)
end

function EvidenceInput:draw()
    if not self.visible then return end
    local sw, sh = love.graphics.getDimensions()

    -- Dimmed backdrop
    love.graphics.setColor(Colors.DIM_OVERLAY)
    love.graphics.rectangle("fill", 0, 0, sw, sh)

    -- Panel
    local px = (sw - self.panel_w) / 2 + self.shake_offset
    local py = (sh - self.panel_h) / 2

    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", px, py, self.panel_w, self.panel_h, 8, 8)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", px, py, self.panel_w, self.panel_h, 8, 8)

    -- Description
    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    local desc = self.condition and self.condition.description or "Enter evidence:"
    love.graphics.printf(desc, px + 20, py + 20, self.panel_w - 40, "center")

    -- Input field
    local fx = px + 40
    local fy = py + 80
    local fw = self.panel_w - 80
    local fh = 32
    love.graphics.setColor(0.1, 0.1, 0.13, 1)
    love.graphics.rectangle("fill", fx, fy, fw, fh, 4, 4)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", fx, fy, fw, fh, 4, 4)

    love.graphics.setColor(Colors.TEXT)
    love.graphics.print(self.input_text .. "_", fx + 8, fy + 7)

    -- Submit hint
    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.printf("Press Enter to submit, Escape to cancel", px + 20, py + 125, self.panel_w - 40, "center")

    -- Feedback
    if self.feedback then
        love.graphics.setColor(self.feedback.color)
        love.graphics.printf(self.feedback.text, px + 20, py + 155, self.panel_w - 40, "center")
    end
end

function EvidenceInput:textinput(t)
    if not self.visible then return false end
    self.input_text = self.input_text .. t
    return true
end

function EvidenceInput:keypressed(key)
    if not self.visible then return false end
    if key == "return" then
        self:_submit()
        return true
    elseif key == "backspace" then
        self.input_text = self.input_text:sub(1, -2)
        return true
    elseif key == "escape" then
        self:hide()
        return true
    end
    return true  -- consume all keys while visible
end

function EvidenceInput:mousepressed(mx, my, button)
    if not self.visible then return false end
    return true  -- consume all clicks while visible (modal)
end

return EvidenceInput
```

**Step 2: Commit**

```bash
git add love/src/ui/evidence_input.lua
git commit -m "feat: add evidence input panel for purple block answers"
```

---

## Task 14: Dialogue UI

**Files:**
- Create: `love/src/ui/dialogue.lua`

**Step 1: Create dialogue module**

```lua
local Object = require("lib.classic")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local EventBus = require("src.event_bus")

local Dialogue = Object:extend()

Dialogue.BAR_HEIGHT = 200
Dialogue.CHARS_PER_SEC = 33  -- ~0.03s per char

function Dialogue:new(case_data, font)
    self.case_data = case_data
    self.font = font
    self.timer = Timer.new()

    self.active = false
    self.narrative_id = nil
    self.lines = {}
    self.current_line = 0
    self.displayed_text = ""
    self.full_text = ""
    self.is_typing = false
    self.char_index = 0
    self.speaker_name = ""
    self.speaker_color = Colors.TEXT

    self.on_complete = nil  -- callback when narrative ends
end

function Dialogue:play(narrative_id)
    local narr = self.case_data.narratives[narrative_id]
    if not narr then return end

    self.narrative_id = narrative_id
    self.lines = narr.lines
    self.current_line = 0
    self.active = true
    self.triggers_on_complete = narr.triggers_on_complete or {}
    self.next_state = narr.next_state

    self:_advance()
end

function Dialogue:_advance()
    self.current_line = self.current_line + 1

    if self.current_line > #self.lines then
        -- Narrative complete
        self.active = false
        -- Fire triggers
        for _, trigger in ipairs(self.triggers_on_complete) do
            EventBus.emit("puzzle_condition_met", trigger)
        end
        EventBus.emit("narrative_complete", self.narrative_id, self.next_state)
        return
    end

    local line = self.lines[self.current_line]
    self.full_text = line.text
    self.displayed_text = ""
    self.char_index = 0
    self.is_typing = true

    -- Speaker
    local speaker_id = line.speaker
    if speaker_id and self.case_data.characters[speaker_id] then
        local char = self.case_data.characters[speaker_id]
        self.speaker_name = char.is_revealed and char.display_name or char.redacted_name
        self.speaker_color = char.color_table or Colors.TEXT
    else
        self.speaker_name = line.speaker_name or ""
        self.speaker_color = Colors.TEXT
    end
end

function Dialogue:update(dt)
    if not self.active then return end
    self.timer:update(dt)

    if self.is_typing then
        self.char_index = self.char_index + Dialogue.CHARS_PER_SEC * dt
        local idx = math.floor(self.char_index)
        if idx >= #self.full_text then
            self.displayed_text = self.full_text
            self.is_typing = false
        else
            self.displayed_text = self.full_text:sub(1, idx)
        end
    end
end

function Dialogue:draw()
    if not self.active then return end
    local sw, sh = love.graphics.getDimensions()

    -- Dimmed backdrop
    love.graphics.setColor(Colors.DIM_OVERLAY)
    love.graphics.rectangle("fill", 0, 0, sw, sh)

    -- Dialogue bar at bottom
    local bar_y = sh - Dialogue.BAR_HEIGHT
    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", 0, bar_y, sw, Dialogue.BAR_HEIGHT)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.line(0, bar_y, sw, bar_y)

    -- Speaker name
    if self.speaker_name ~= "" then
        love.graphics.setColor(self.speaker_color)
        love.graphics.setFont(self.font)
        love.graphics.print(self.speaker_name, 30, bar_y + 20)
    end

    -- Dialogue text
    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    love.graphics.printf(self.displayed_text, 30, bar_y + 50, sw - 60, "left")

    -- Continue hint
    if not self.is_typing then
        love.graphics.setColor(Colors.TEXT_DIM)
        love.graphics.printf("Click or press Space to continue", 30, bar_y + Dialogue.BAR_HEIGHT - 30, sw - 60, "center")
    end
end

function Dialogue:mousepressed(mx, my, button)
    if not self.active then return false end
    if button == 1 then
        if self.is_typing then
            -- Skip to end of line
            self.displayed_text = self.full_text
            self.is_typing = false
        else
            self:_advance()
        end
        return true
    end
    return true  -- consume all clicks while active
end

function Dialogue:keypressed(key)
    if not self.active then return false end
    if key == "space" or key == "return" then
        if self.is_typing then
            self.displayed_text = self.full_text
            self.is_typing = false
        else
            self:_advance()
        end
        return true
    end
    return true  -- consume all keys while active
end

return Dialogue
```

**Step 2: Commit**

```bash
git add love/src/ui/dialogue.lua
git commit -m "feat: add dialogue UI with typewriter effect"
```

---

## Task 15: Minimap

**Files:**
- Create: `love/src/ui/minimap.lua`

**Step 1: Create minimap module**

```lua
local Object = require("lib.classic")
local Colors = require("src.util.colors")
local EventBus = require("src.event_bus")

local Minimap = Object:extend()

Minimap.WIDTH = 220
Minimap.HEIGHT = 160
Minimap.MARGIN = 10
Minimap.DOT_RADIUS = 5

local TYPE_COLORS = {
    blue = Colors.BLOCK_BLUE,
    purple = Colors.BLOCK_PURPLE,
    yellow = Colors.BLOCK_YELLOW,
}

function Minimap:new(case_data, game_manager, font)
    self.case_data = case_data
    self.gm = game_manager
    self.font = font
    self.dots = {}  -- {block_id, x, y, color, is_correct}

    -- Position (bottom-right)
    self.x = 0
    self.y = 0

    -- Column mapping
    self.column_positions = {}  -- char_id -> x offset within minimap
    self.unassigned_x = 0

    EventBus.on("block_assigned", function() self:rebuild() end)
    EventBus.on("block_reordered", function() self:rebuild() end)
    EventBus.on("block_unlocked", function() self:rebuild() end)
    EventBus.on("character_revealed", function() self:rebuild() end)
end

function Minimap:rebuild()
    self.dots = {}

    local sw, sh = love.graphics.getDimensions()
    self.x = sw - Minimap.WIDTH - Minimap.MARGIN
    self.y = sh - Minimap.HEIGHT - Minimap.MARGIN

    -- Map characters to horizontal positions
    local chars = {}
    for id, _ in pairs(self.case_data.characters) do
        table.insert(chars, id)
    end
    table.sort(chars)

    local col_count = #chars + 1  -- +1 for unassigned
    local col_width = (Minimap.WIDTH - 20) / col_count

    self.unassigned_x = 10
    self.column_positions = {}
    for i, char_id in ipairs(chars) do
        self.column_positions[char_id] = 10 + i * col_width
    end

    -- Build dots
    local unassigned_y = 0
    local col_y_counts = {}  -- char_id -> count

    for _, block_id in ipairs(self.case_data.block_order) do
        local block = self.case_data.blocks[block_id]
        if not block.is_unlocked then goto continue end

        local dot_x, dot_y
        if block.assigned_speaker and self.column_positions[block.assigned_speaker] then
            dot_x = self.column_positions[block.assigned_speaker] + col_width / 2
            col_y_counts[block.assigned_speaker] = (col_y_counts[block.assigned_speaker] or 0) + 1
            dot_y = 25 + (col_y_counts[block.assigned_speaker] - 1) * 14
        else
            dot_x = self.unassigned_x + col_width / 2
            unassigned_y = unassigned_y + 1
            dot_y = 25 + (unassigned_y - 1) * 14
        end

        local color = TYPE_COLORS[block.block_type] or Colors.BLOCK_LOCKED
        local is_correct = self.case_data:is_correctly_placed(block_id)

        table.insert(self.dots, {
            block_id = block_id,
            x = dot_x,
            y = dot_y,
            color = color,
            is_correct = is_correct,
        })

        ::continue::
    end
end

function Minimap:draw()
    local sw, sh = love.graphics.getDimensions()
    self.x = sw - Minimap.WIDTH - Minimap.MARGIN
    self.y = sh - Minimap.HEIGHT - Minimap.MARGIN

    -- Background
    love.graphics.setColor(Colors.PANEL[1], Colors.PANEL[2], Colors.PANEL[3], 0.85)
    love.graphics.rectangle("fill", self.x, self.y, Minimap.WIDTH, Minimap.HEIGHT, 6, 6)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", self.x, self.y, Minimap.WIDTH, Minimap.HEIGHT, 6, 6)

    -- Header
    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.setFont(self.font)
    local progress = math.floor(self.gm:get_progress() * 100)
    love.graphics.print("Map " .. progress .. "%", self.x + 8, self.y + 4)

    -- Column separator lines
    for _, cx in pairs(self.column_positions) do
        love.graphics.setColor(Colors.PANEL_BORDER)
        love.graphics.line(self.x + cx, self.y + 20, self.x + cx, self.y + Minimap.HEIGHT - 5)
    end

    -- Dots
    for _, dot in ipairs(self.dots) do
        if dot.is_correct then
            -- Green glow
            love.graphics.setColor(Colors.CORRECT_GREEN[1], Colors.CORRECT_GREEN[2], Colors.CORRECT_GREEN[3], 0.4)
            love.graphics.circle("fill", self.x + dot.x, self.y + dot.y, Minimap.DOT_RADIUS + 3)
        end
        love.graphics.setColor(dot.color)
        love.graphics.circle("fill", self.x + dot.x, self.y + dot.y, Minimap.DOT_RADIUS)
    end
end

function Minimap:mousepressed(mx, my, button)
    if button ~= 1 then return false end
    if mx < self.x or mx > self.x + Minimap.WIDTH then return false end
    if my < self.y or my > self.y + Minimap.HEIGHT then return false end

    -- Find closest dot
    local best_dot = nil
    local best_dist = math.huge
    for _, dot in ipairs(self.dots) do
        local dx = mx - (self.x + dot.x)
        local dy = my - (self.y + dot.y)
        local dist = dx * dx + dy * dy
        if dist < best_dist and dist < 200 then  -- within ~14px
            best_dist = dist
            best_dot = dot
        end
    end

    if best_dot then
        EventBus.emit("minimap_focus_requested", best_dot.block_id)
        return true
    end

    return true  -- consume click on minimap area
end

function Minimap:containsPoint(mx, my)
    return mx >= self.x and mx <= self.x + Minimap.WIDTH
       and my >= self.y and my <= self.y + Minimap.HEIGHT
end

return Minimap
```

**Step 2: Commit**

```bash
git add love/src/ui/minimap.lua
git commit -m "feat: add minimap with colored dots and click-to-focus"
```

---

## Task 16: Input Router

**Files:**
- Create: `love/src/input.lua`

**Step 1: Create input router module**

This routes input to the correct system based on game state and overlay visibility.

```lua
local Input = {}

-- Systems will be set from main.lua
Input.dialogue = nil
Input.evidence_input = nil
Input.context_menu = nil
Input.hud = nil
Input.board = nil
Input.minimap = nil
Input.title_screen = nil
Input.game_manager = nil

function Input.mousepressed(x, y, button)
    local state = Input.game_manager and Input.game_manager.current_state or "menu"

    -- Modal overlays first (consume everything)
    if Input.evidence_input and Input.evidence_input.visible then
        return Input.evidence_input:mousepressed(x, y, button)
    end
    if Input.context_menu and Input.context_menu.visible then
        return Input.context_menu:mousepressed(x, y, button)
    end
    if Input.dialogue and Input.dialogue.active then
        return Input.dialogue:mousepressed(x, y, button)
    end

    if state == "menu" then
        if Input.title_screen then
            return Input.title_screen:mousepressed(x, y, button)
        end
    elseif state == "board" then
        -- HUD first (screen space)
        if Input.hud and Input.hud:mousepressed(x, y, button) then return true end
        -- Minimap (screen space)
        if Input.minimap and Input.minimap:mousepressed(x, y, button) then return true end
        -- Board (world space)
        if Input.board then return Input.board:mousepressed(x, y, button) end
    end

    return false
end

function Input.mousereleased(x, y, button)
    if Input.board then Input.board:mousereleased(x, y, button) end
end

function Input.mousemoved(x, y, dx, dy)
    if Input.evidence_input and Input.evidence_input.visible then return end
    if Input.context_menu and Input.context_menu.visible then
        Input.context_menu:mousemoved(x, y)
        return
    end

    local state = Input.game_manager and Input.game_manager.current_state or "menu"
    if state == "board" then
        if Input.hud then Input.hud:mousemoved(x, y) end
        if Input.board then Input.board:mousemoved(x, y, dx, dy) end
    end
end

function Input.wheelmoved(x, y)
    local state = Input.game_manager and Input.game_manager.current_state or "menu"
    if state == "board" then
        -- Check if mouse is over minimap
        local mx, my = love.mouse.getPosition()
        if Input.minimap and Input.minimap:containsPoint(mx, my) then
            return  -- don't zoom when over minimap
        end
        if Input.board then Input.board:wheelmoved(mx, my, x, y) end
    end
end

function Input.keypressed(key)
    -- Modal overlays first
    if Input.evidence_input and Input.evidence_input.visible then
        return Input.evidence_input:keypressed(key)
    end
    if Input.context_menu and Input.context_menu.visible then
        return Input.context_menu:keypressed(key)
    end
    if Input.dialogue and Input.dialogue.active then
        return Input.dialogue:keypressed(key)
    end

    -- Global
    if key == "escape" then
        love.event.quit()
    end
end

function Input.textinput(t)
    if Input.evidence_input and Input.evidence_input.visible then
        return Input.evidence_input:textinput(t)
    end
end

return Input
```

**Step 2: Commit**

```bash
git add love/src/input.lua
git commit -m "feat: add input router with modal overlay priority"
```

---

## Task 17: Main Loop Integration

**Files:**
- Modify: `love/main.lua` (full rewrite)

**Step 1: Wire everything together in main.lua**

```lua
-- UNSOLVED — LÖVE Engine
local CaseData = require("src.case_data")
local GameManager = require("src.game_manager")
local EventBus = require("src.event_bus")
local Input = require("src.input")
local Colors = require("src.util.colors")

local Board = require("src.ui.board")
local HUD = require("src.ui.hud")
local Minimap = require("src.ui.minimap")
local ContextMenu = require("src.ui.context_menu")
local EvidenceInput = require("src.ui.evidence_input")
local Dialogue = require("src.ui.dialogue")
local Button = require("src.ui.button")

-- Systems
local case_data
local game_manager
local board
local hud
local minimap
local context_menu
local evidence_input
local dialogue

-- Title screen
local title_buttons = {}
local game_font

function love.load()
    love.graphics.setBackgroundColor(Colors.BG)
    game_font = love.graphics.newFont(14)
    love.graphics.setFont(game_font)

    -- Core systems
    case_data = CaseData()
    game_manager = GameManager(case_data)

    -- UI systems
    board = Board(case_data, game_manager, game_font)
    hud = HUD(game_manager, game_font)
    minimap = Minimap(case_data, game_manager, game_font)
    context_menu = ContextMenu(game_font)
    evidence_input = EvidenceInput(game_manager, game_font)
    dialogue = Dialogue(case_data, game_font)

    -- Wire input router
    Input.game_manager = game_manager
    Input.board = board
    Input.hud = hud
    Input.minimap = minimap
    Input.context_menu = context_menu
    Input.evidence_input = evidence_input
    Input.dialogue = dialogue

    -- Title screen buttons
    local sw, sh = love.graphics.getDimensions()
    title_buttons.new_game = Button("New Investigation", sw/2 - 100, sh/2, 200, 40, {
        font = game_font,
        on_click = function()
            game_manager:start_new_game("data/sample_case.json")
            board:initialize()
            minimap:rebuild()
            -- Play intro narrative
            dialogue:play("intro")
            game_manager:set_state(GameManager.STATE.DIALOGUE)
        end,
    })
    Input.title_screen = {
        mousepressed = function(_, mx, my, button)
            return title_buttons.new_game:mousepressed(mx, my, button)
        end
    }

    -- Event wiring: right-click on block -> show context menu
    EventBus.on("block_right_clicked", function(block_id, mx, my)
        local block = case_data.blocks[block_id]
        if not block or not block.is_unlocked then return end

        -- Build character list for menu
        local chars = {}
        for _, char_id in ipairs({"detective", "father", "mother", "neighbor", "teacher"}) do
            local char = case_data.characters[char_id]
            if char then table.insert(chars, char) end
        end

        context_menu:show(block_id, mx, my, chars, block.assigned_speaker, function(char_id)
            board:assignBlock(block_id, char_id)
        end)
    end)

    -- Narrative complete -> return to board or menu
    EventBus.on("narrative_complete", function(narr_id, next_state)
        if next_state == "board" then
            game_manager:set_state(GameManager.STATE.BOARD)
        elseif next_state == "menu" then
            game_manager:set_state(GameManager.STATE.MENU)
        end
    end)

    -- Case solved -> play ending
    EventBus.on("case_solved", function()
        dialogue:play("ending")
        game_manager:set_state(GameManager.STATE.DIALOGUE)
    end)
end

function love.update(dt)
    local state = game_manager.current_state

    if state == GameManager.STATE.BOARD then
        board:update(dt)
        hud:update(dt)
        evidence_input:update(dt)
    elseif state == GameManager.STATE.DIALOGUE then
        dialogue:update(dt)
    end
end

function love.draw()
    local state = game_manager.current_state

    if state == GameManager.STATE.MENU then
        -- Title screen
        love.graphics.setColor(Colors.TEXT)
        love.graphics.setFont(game_font)
        local sw = love.graphics.getWidth()
        love.graphics.printf("UNSOLVED", 0, love.graphics.getHeight() / 2 - 60, sw, "center")
        love.graphics.setColor(Colors.TEXT_DIM)
        love.graphics.printf("A Mystery Investigation Engine", 0, love.graphics.getHeight() / 2 - 30, sw, "center")
        title_buttons.new_game.x = sw/2 - 100
        title_buttons.new_game:draw()

    elseif state == GameManager.STATE.BOARD or state == GameManager.STATE.DIALOGUE then
        -- Board (always drawn as background)
        board:draw()

        -- HUD (screen space)
        hud:draw()

        -- Minimap (screen space)
        minimap:draw()

        -- Context menu overlay
        context_menu:draw()

        -- Evidence input overlay
        evidence_input:draw()

        -- Dialogue overlay (on top of everything)
        dialogue:draw()
    end
end

-- Input callbacks -> route through Input module
function love.mousepressed(x, y, button)
    Input.mousepressed(x, y, button)
end

function love.mousereleased(x, y, button)
    Input.mousereleased(x, y, button)
end

function love.mousemoved(x, y, dx, dy)
    Input.mousemoved(x, y, dx, dy)
    -- Title screen hover
    if game_manager and game_manager.current_state == GameManager.STATE.MENU then
        title_buttons.new_game:mousemoved(x, y)
    end
end

function love.wheelmoved(x, y)
    Input.wheelmoved(x, y)
end

function love.keypressed(key)
    Input.keypressed(key)
end

function love.textinput(t)
    Input.textinput(t)
end

function love.resize(w, h)
    if minimap then minimap:rebuild() end
end
```

**Step 2: Run and test**

```bash
cd love && love .
```

Expected: Title screen with "UNSOLVED" and "New Investigation" button. Clicking starts the game with intro dialogue, then transitions to the evidence board with blocks, columns, HUD, and minimap.

**Step 3: Commit**

```bash
git add love/main.lua
git commit -m "feat: wire up main loop with all UI systems and game flow"
```

---

## Task 18: Tween Utilities

**Files:**
- Create: `love/src/util/tween.lua`

**Step 1: Create tween helper**

```lua
-- Thin convenience wrappers around hump.timer
local Timer = require("lib.hump.timer")

local Tween = {}

-- Shared timer instance for global tweens
Tween._timer = Timer.new()

function Tween.update(dt)
    Tween._timer:update(dt)
end

function Tween.to(target, duration, props, easing, callback)
    return Tween._timer:tween(duration, target, props, easing or "out-quad", callback)
end

function Tween.after(delay, fn)
    return Tween._timer:after(delay, fn)
end

function Tween.every(interval, fn)
    return Tween._timer:every(interval, fn)
end

return Tween
```

**Step 2: Commit**

```bash
git add love/src/util/tween.lua
git commit -m "feat: add tween utility wrapper"
```

---

## Task 19: Integration Testing & Polish

**Step 1: Run the game end-to-end**

```bash
cd love && love .
```

**Step 2: Test the full gameplay loop manually:**

1. Click "New Investigation" — intro dialogue plays
2. Click through dialogue — transitions to board
3. See 3 unlocked blocks in unassigned area
4. Click keywords (park, Lily) in blocks — verify new blocks unlock
5. Right-click a block — context menu appears with character names
6. Assign block to character — block moves to column
7. Check minimap updates with dots
8. Check HUD progress counter updates
9. Pan with WASD/arrows, zoom with scroll wheel
10. Click "Save" — verify no errors
11. Verify notifications appear and auto-dismiss

**Step 3: Fix any issues found during testing**

This is an iterative step. Common things to fix:
- Coordinate transform issues (screen vs world space)
- Layout/spacing adjustments
- Event ordering bugs
- Font sizing

**Step 4: Commit fixes**

```bash
git add -A love/
git commit -m "fix: integration testing fixes and polish"
```

---

## Task 20: Final Commit & Push

**Step 1: Verify clean state**

```bash
cd love && love .
```

Full gameplay loop works: title → dialogue → board → keywords → unlocks → assign → reorder → solve.

**Step 2: Commit and push**

```bash
git add love/
git commit -m "feat: complete LÖVE engine rewrite of UNSOLVED"
git push
```

---

## Dependency Graph

```
Task 1 (scaffold)
  ├── Task 2 (colors)
  │     └── Task 3 (event bus)
  │           ├── Task 4 (case data)
  │           │     └── Task 5 (game manager)
  │           ├── Task 6 (rich text)
  │           │     └── Task 8 (block UI)
  │           │           └── Task 9 (column)
  │           │                 └── Task 10 (board)
  │           ├── Task 7 (button)
  │           │     ├── Task 11 (HUD)
  │           │     └── Task 13 (evidence input)
  │           ├── Task 12 (context menu)
  │           ├── Task 14 (dialogue)
  │           └── Task 15 (minimap)
  └── Task 16 (input router)
        └── Task 17 (main loop — wires everything)
              └── Task 18 (tweens)
                    └── Task 19 (integration test)
                          └── Task 20 (final commit)
```

Tasks 6–15 can be parallelized after their dependencies are met. Tasks 7, 12, 14, 15 are independent of each other and only depend on Tasks 1–3.
