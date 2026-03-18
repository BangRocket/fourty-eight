local Object = require("lib.classic")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local EventBus = require("src.event_bus")

local EvidenceInput = Object:extend()

function EvidenceInput:new(game_manager, font)
    self.gm = game_manager
    self.font = font
    self.visible = false
    self.condition_id = nil
    self.condition = nil
    self.input_text = ""
    self.feedback = nil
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

    love.graphics.setColor(Colors.DIM_OVERLAY)
    love.graphics.rectangle("fill", 0, 0, sw, sh)

    local px = (sw - self.panel_w) / 2 + self.shake_offset
    local py = (sh - self.panel_h) / 2

    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", px, py, self.panel_w, self.panel_h, 8, 8)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", px, py, self.panel_w, self.panel_h, 8, 8)

    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    local desc = self.condition and self.condition.description or "Enter evidence:"
    love.graphics.printf(desc, px + 20, py + 20, self.panel_w - 40, "center")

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

    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.printf("Press Enter to submit, Escape to cancel", px + 20, py + 125, self.panel_w - 40, "center")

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
    return true
end

function EvidenceInput:mousepressed(mx, my, button)
    if not self.visible then return false end
    return true
end

return EvidenceInput
