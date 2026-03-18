local Object = require("lib.classic")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local EventBus = require("src.event_bus")

local Dialogue = Object:extend()

Dialogue.BAR_HEIGHT = 200
Dialogue.CHARS_PER_SEC = 33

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
        self.active = false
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

    love.graphics.setColor(Colors.DIM_OVERLAY)
    love.graphics.rectangle("fill", 0, 0, sw, sh)

    local bar_y = sh - Dialogue.BAR_HEIGHT
    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", 0, bar_y, sw, Dialogue.BAR_HEIGHT)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.line(0, bar_y, sw, bar_y)

    if self.speaker_name ~= "" then
        love.graphics.setColor(self.speaker_color)
        love.graphics.setFont(self.font)
        love.graphics.print(self.speaker_name, 30, bar_y + 20)
    end

    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    love.graphics.printf(self.displayed_text, 30, bar_y + 50, sw - 60, "left")

    if not self.is_typing then
        love.graphics.setColor(Colors.TEXT_DIM)
        love.graphics.printf("Click or press Space to continue", 30, bar_y + Dialogue.BAR_HEIGHT - 30, sw - 60, "center")
    end
end

function Dialogue:mousepressed(mx, my, button)
    if not self.active then return false end
    if button == 1 then
        if self.is_typing then
            self.displayed_text = self.full_text
            self.is_typing = false
        else
            self:_advance()
        end
        return true
    end
    return true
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
    return true
end

return Dialogue
