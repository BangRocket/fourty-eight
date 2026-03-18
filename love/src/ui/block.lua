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

    self.x = 0
    self.y = 0

    self.alpha = block_data.is_unlocked and 1 or 0
    self.target_alpha = block_data.is_unlocked and 1 or 0
    self.border_color = Colors.PANEL_BORDER
    self.is_hovered = false
    self.is_dragging = false
    self.drag_offset_y = 0

    self.rich_text = nil
    if block_data.is_unlocked then
        self:_build_rich_text()
    end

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
    if self.alpha ~= self.target_alpha then
        local speed = 2.0
        if self.alpha < self.target_alpha then
            self.alpha = math.min(self.alpha + speed * dt, self.target_alpha)
        else
            self.alpha = math.max(self.alpha - speed * dt, self.target_alpha)
        end
    end

    if self.data.is_unlocked and self.data.assigned_speaker then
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

    local x, y = self.x, self.y

    love.graphics.setColor(Colors.PANEL[1], Colors.PANEL[2], Colors.PANEL[3], self.alpha)
    love.graphics.rectangle("fill", x, y, Block.WIDTH, Block.HEIGHT, 6, 6)

    love.graphics.setColor(self.border_color[1], self.border_color[2], self.border_color[3], self.alpha)
    love.graphics.rectangle("line", x, y, Block.WIDTH, Block.HEIGHT, 6, 6)

    local dot_color = self:_get_type_color()
    love.graphics.setColor(dot_color[1], dot_color[2], dot_color[3], self.alpha)
    love.graphics.circle("fill", x + 16, y + Block.HEADER_HEIGHT / 2, 5)

    love.graphics.setColor(Colors.TEXT[1], Colors.TEXT[2], Colors.TEXT[3], self.alpha)
    love.graphics.setFont(self.font)
    local label = self:_get_speaker_label()
    if self.data.current_order then
        label = "#" .. (self.data.current_order + 1) .. " " .. label
    end
    love.graphics.print(label, x + 28, y + 6)

    if not self.data.is_unlocked then
        love.graphics.setColor(0, 0, 0, 0.5 * self.alpha)
        love.graphics.rectangle("fill", x + 2, y + Block.HEADER_HEIGHT, Block.WIDTH - 4, Block.HEIGHT - Block.HEADER_HEIGHT - 2, 0, 0)
        love.graphics.setColor(Colors.TEXT_DIM[1], Colors.TEXT_DIM[2], Colors.TEXT_DIM[3], self.alpha)
        local lock_text = "Locked"
        if self.data.block_type == "purple" then
            lock_text = "Evidence required"
        elseif self.data.block_type == "yellow" then
            lock_text = "Arrange timeline correctly"
        else
            lock_text = "Find keywords to unlock"
        end
        local tw = self.font:getWidth(lock_text)
        love.graphics.print(lock_text, x + (Block.WIDTH - tw) / 2, y + Block.HEIGHT / 2)
    elseif self.rich_text then
        self.rich_text:draw(x + Block.PADDING, y + Block.HEADER_HEIGHT + 4)
    end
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
        if self.rich_text then
            local text_ox = self.x + Block.PADDING
            local text_oy = self.y + Block.HEADER_HEIGHT + 4
            local keyword = self.rich_text:hitTest(mx, my, text_ox, text_oy)
            if keyword then
                EventBus.emit("keyword_clicked", keyword, self.id)
                return true
            end
        end
        self.is_dragging = true
        self.drag_offset_y = my - self.y
        return true
    elseif button == 2 then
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
