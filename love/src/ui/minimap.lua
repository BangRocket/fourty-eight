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
    self.dots = {}

    self.x = 0
    self.y = 0

    self.column_positions = {}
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

    local chars = {}
    for id, _ in pairs(self.case_data.characters) do
        table.insert(chars, id)
    end
    table.sort(chars)

    local col_count = #chars + 1
    local col_width = (Minimap.WIDTH - 20) / col_count

    self.unassigned_x = 10
    self.column_positions = {}
    for i, char_id in ipairs(chars) do
        self.column_positions[char_id] = 10 + i * col_width
    end

    local unassigned_y = 0
    local col_y_counts = {}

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

    love.graphics.setColor(Colors.PANEL[1], Colors.PANEL[2], Colors.PANEL[3], 0.85)
    love.graphics.rectangle("fill", self.x, self.y, Minimap.WIDTH, Minimap.HEIGHT, 6, 6)
    love.graphics.setColor(Colors.PANEL_BORDER)
    love.graphics.rectangle("line", self.x, self.y, Minimap.WIDTH, Minimap.HEIGHT, 6, 6)

    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.setFont(self.font)
    local progress = math.floor(self.gm:get_progress() * 100)
    love.graphics.print("Map " .. progress .. "%", self.x + 8, self.y + 4)

    for _, cx in pairs(self.column_positions) do
        love.graphics.setColor(Colors.PANEL_BORDER)
        love.graphics.line(self.x + cx, self.y + 20, self.x + cx, self.y + Minimap.HEIGHT - 5)
    end

    for _, dot in ipairs(self.dots) do
        if dot.is_correct then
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

    local best_dot = nil
    local best_dist = math.huge
    for _, dot in ipairs(self.dots) do
        local dx = mx - (self.x + dot.x)
        local dy = my - (self.y + dot.y)
        local dist = dx * dx + dy * dy
        if dist < best_dist and dist < 200 then
            best_dist = dist
            best_dot = dot
        end
    end

    if best_dot then
        EventBus.emit("minimap_focus_requested", best_dot.block_id)
        return true
    end

    return true
end

function Minimap:containsPoint(mx, my)
    return mx >= self.x and mx <= self.x + Minimap.WIDTH
       and my >= self.y and my <= self.y + Minimap.HEIGHT
end

return Minimap
