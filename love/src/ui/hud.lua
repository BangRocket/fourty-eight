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

    self.check_btn = Button("Check Solution", w - 270, 6, 130, 32, {
        font = font,
        on_click = function() self:_check_solution() end,
    })
    self.save_btn = Button("Save", w - 130, 6, 80, 32, {
        font = font,
        on_click = function()
            self.gm:save_game()
        end,
    })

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

    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", 0, 0, w, HUD.HEIGHT)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.line(0, HUD.HEIGHT, w, HUD.HEIGHT)

    love.graphics.setColor(Colors.TEXT)
    love.graphics.setFont(self.font)
    love.graphics.print(self.gm.case_data.case_info.title or "UNSOLVED", 12, 12)

    local progress = self.gm:get_progress()
    local correct = self.gm.correctly_placed_count
    local total = self.gm.total_block_count
    local prog_text = correct .. " / " .. total .. " correct"
    local ptw = self.font:getWidth(prog_text)
    love.graphics.setColor(Colors.TEXT)
    love.graphics.print(prog_text, (w - ptw) / 2, 14)

    local bar_w = 150
    local bar_h = 6
    local bar_x = (w - bar_w) / 2
    local bar_y = 32
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("fill", bar_x, bar_y, bar_w, bar_h, 3, 3)
    love.graphics.setColor(Colors.CORRECT_GREEN)
    love.graphics.rectangle("fill", bar_x, bar_y, bar_w * progress, bar_h, 3, 3)

    self.check_btn.x = w - 270
    self.save_btn.x = w - 130
    self.check_btn:draw()
    self.save_btn:draw()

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
