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

    love.graphics.setColor(bg)
    love.graphics.rectangle("fill", self.x, self.y, self.w, self.h, 4, 4)

    love.graphics.setColor(self.border_color)
    love.graphics.rectangle("line", self.x, self.y, self.w, self.h, 4, 4)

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
