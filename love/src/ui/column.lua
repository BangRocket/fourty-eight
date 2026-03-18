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
