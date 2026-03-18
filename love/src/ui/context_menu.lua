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
    self.items = {}
    self.hovered_index = nil
    self.on_select = nil
    self.block_id = nil
end

function ContextMenu:show(block_id, mx, my, characters, current_speaker, on_select)
    self.block_id = block_id
    self.on_select = on_select
    self.items = {}
    self.visible = true
    self.hovered_index = nil

    for _, char in ipairs(characters) do
        local name = char.is_revealed and char.display_name or char.redacted_name
        table.insert(self.items, {
            text = name,
            id = char.id,
            disabled = (char.id == current_speaker),
            color = char.color_table,
        })
    end

    if current_speaker then
        table.insert(self.items, {
            text = "Remove assignment",
            id = nil,
            disabled = false,
            color = Colors.ERROR_RED,
        })
    end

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

    love.graphics.setColor(0, 0, 0, 0.3)
    love.graphics.rectangle("fill", self.x + 3, self.y + 3, ContextMenu.WIDTH, menu_h, 4, 4)

    love.graphics.setColor(Colors.PANEL)
    love.graphics.rectangle("fill", self.x, self.y, ContextMenu.WIDTH, menu_h, 4, 4)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", self.x, self.y, ContextMenu.WIDTH, menu_h, 4, 4)

    for i, item in ipairs(self.items) do
        local iy = self.y + ContextMenu.PADDING + (i - 1) * ContextMenu.ITEM_HEIGHT

        if i == self.hovered_index and not item.disabled then
            love.graphics.setColor(0.25, 0.25, 0.30, 1)
            love.graphics.rectangle("fill", self.x + 2, iy, ContextMenu.WIDTH - 4, ContextMenu.ITEM_HEIGHT, 2, 2)
        end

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
    return true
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
