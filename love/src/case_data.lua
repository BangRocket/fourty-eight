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
        if block.assigned_speaker == "" then
            block.assigned_speaker = nil
        end
        self.blocks[block.id] = block
        table.insert(self.block_order, block.id)
    end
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
