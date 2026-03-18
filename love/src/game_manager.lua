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

function GameManager:on_keyword_clicked(keyword, source_block_id)
    if not self.clicked_keywords[keyword] then
        self.clicked_keywords[keyword] = {}
    end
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
    self:try_unlock_blocks()
    self:try_reveal_characters()
end

function GameManager:try_unlock_blocks()
    local changed = true
    while changed do
        changed = false
        for id, block in pairs(self.case_data.blocks) do
            if not block.is_unlocked and block.unlock_condition ~= "" then
                if self:check_condition(block.unlock_condition) then
                    self:meet_condition(block.unlock_condition)
                end
                if self.met_conditions[block.unlock_condition] then
                    block.is_unlocked = true
                    self.unlocked_blocks[id] = true
                    EventBus.emit("block_unlocked", id)
                    changed = true
                    for _, trigger in ipairs(block.unlock_triggers or {}) do
                        self:meet_condition(trigger)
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
    for id in pairs(self.case_data.blocks) do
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
