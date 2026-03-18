local Object = require("lib.classic")
local Camera = require("lib.hump.camera")
local Timer = require("lib.hump.timer")
local Colors = require("src.util.colors")
local Column = require("src.ui.column")
local Block = require("src.ui.block")
local EventBus = require("src.event_bus")

local Board = Object:extend()

Board.UNASSIGNED_WIDTH = 320
Board.COLUMN_GAP = 20

function Board:new(case_data, game_manager, font)
    self.case_data = case_data
    self.game_manager = game_manager
    self.font = font

    self.camera = Camera(0, 0)
    self.zoom = 1.0
    self.zoom_min = 0.3
    self.zoom_max = 1.5

    self.is_panning = false
    self.pan_speed = 400

    self.columns = {}
    self.column_order = {}
    self.block_uis = {}
    self.unassigned_blocks = {}

    self.timer = Timer.new()

    EventBus.on("block_unlocked", function(block_id)
        self:_on_block_unlocked(block_id)
    end)
    EventBus.on("minimap_focus_requested", function(block_id)
        self:panToBlock(block_id)
    end)
end

function Board:initialize()
    local char_list = {}
    for id, char in pairs(self.case_data.characters) do
        table.insert(char_list, char)
    end
    table.sort(char_list, function(a, b) return a.id < b.id end)

    local col_x = Board.UNASSIGNED_WIDTH + Board.COLUMN_GAP
    for _, char in ipairs(char_list) do
        local col = Column(char, self.font)
        col:setPosition(col_x, 0)
        self.columns[char.id] = col
        table.insert(self.column_order, char.id)
        col_x = col_x + Column.WIDTH + Board.COLUMN_GAP
    end

    self.block_uis = {}
    self.unassigned_blocks = {}

    for _, block_id in ipairs(self.case_data.block_order) do
        local block_data = self.case_data.blocks[block_id]
        local bui = Block(block_data, self.font)
        self.block_uis[block_id] = bui

        if block_data.assigned_speaker and self.columns[block_data.assigned_speaker] then
            self.columns[block_data.assigned_speaker]:addBlock(bui)
        elseif block_data.is_unlocked then
            table.insert(self.unassigned_blocks, bui)
        end
    end

    self:_layout_unassigned()
    self.camera:lookAt(col_x / 2, love.graphics.getHeight() / 2)
end

function Board:_layout_unassigned()
    local y = 10
    for _, bui in ipairs(self.unassigned_blocks) do
        bui.x = 10
        bui.y = y
        y = y + Block.HEIGHT + 8
    end
end

function Board:_on_block_unlocked(block_id)
    local bui = self.block_uis[block_id]
    if bui and not bui.data.assigned_speaker then
        local found = false
        for _, b in ipairs(self.unassigned_blocks) do
            if b.id == block_id then found = true; break end
        end
        if not found then
            table.insert(self.unassigned_blocks, bui)
            self:_layout_unassigned()
        end
    end
end

function Board:assignBlock(block_id, char_id)
    local bui = self.block_uis[block_id]
    if not bui then return end

    if bui.data.assigned_speaker then
        local old_col = self.columns[bui.data.assigned_speaker]
        if old_col then old_col:removeBlock(block_id) end
    else
        for i, b in ipairs(self.unassigned_blocks) do
            if b.id == block_id then
                table.remove(self.unassigned_blocks, i)
                self:_layout_unassigned()
                break
            end
        end
    end

    if char_id then
        bui.data.assigned_speaker = char_id
        self.columns[char_id]:addBlock(bui)
        EventBus.emit("block_assigned", block_id, char_id)
    else
        bui.data.assigned_speaker = nil
        table.insert(self.unassigned_blocks, bui)
        self:_layout_unassigned()
        EventBus.emit("block_assigned", block_id, nil)
    end
end

function Board:panToBlock(block_id)
    local bui = self.block_uis[block_id]
    if not bui then return end
    local tx = bui.x + Block.WIDTH / 2
    local ty = bui.y + Block.HEIGHT / 2
    self.timer:tween(0.4, self.camera, {x = tx, y = ty}, "out-quad")
end

function Board:update(dt)
    self.timer:update(dt)

    local dx, dy = 0, 0
    if love.keyboard.isDown("left", "a") then dx = dx - self.pan_speed * dt end
    if love.keyboard.isDown("right", "d") then dx = dx + self.pan_speed * dt end
    if love.keyboard.isDown("up", "w") then dy = dy - self.pan_speed * dt end
    if love.keyboard.isDown("down", "s") then dy = dy + self.pan_speed * dt end
    if dx ~= 0 or dy ~= 0 then
        self.camera:move(dx / self.zoom, dy / self.zoom)
    end

    for _, bui in pairs(self.block_uis) do
        bui:update(dt)
    end
    for _, col in pairs(self.columns) do
        col:update(dt)
    end
end

function Board:draw()
    self.camera:attach()

    love.graphics.setColor(Colors.PANEL[1], Colors.PANEL[2], Colors.PANEL[3], 0.3)
    love.graphics.rectangle("fill", 0, 0, Board.UNASSIGNED_WIDTH, love.graphics.getHeight() * 3)

    love.graphics.setColor(Colors.TEXT_DIM)
    love.graphics.setFont(self.font)
    love.graphics.print("Unassigned", 10, -20)

    for _, bui in ipairs(self.unassigned_blocks) do
        bui:draw()
    end

    for _, char_id in ipairs(self.column_order) do
        self.columns[char_id]:draw()
    end

    self.camera:detach()
end

function Board:toWorld(sx, sy)
    return self.camera:worldCoords(sx, sy)
end

function Board:mousemoved(sx, sy, sdx, sdy)
    local wx, wy = self:toWorld(sx, sy)

    if self.is_panning then
        self.camera:move(-sdx / self.zoom, -sdy / self.zoom)
        return
    end

    for _, bui in ipairs(self.unassigned_blocks) do
        bui:mousemoved(wx, wy)
    end
    for _, col in pairs(self.columns) do
        col:mousemoved(wx, wy)
    end

    for _, bui in pairs(self.block_uis) do
        if bui.is_dragging then
            bui.y = wy - bui.drag_offset_y
            return
        end
    end
end

function Board:mousepressed(sx, sy, button)
    local wx, wy = self:toWorld(sx, sy)

    if button == 3 then
        self.is_panning = true
        return true
    end

    for _, bui in ipairs(self.unassigned_blocks) do
        if bui:mousepressed(wx, wy, button) then return true end
    end

    for _, char_id in ipairs(self.column_order) do
        if self.columns[char_id]:mousepressed(wx, wy, button) then return true end
    end

    return false
end

function Board:mousereleased(sx, sy, button)
    local wx, wy = self:toWorld(sx, sy)

    if button == 3 then
        self.is_panning = false
        return true
    end

    for block_id, bui in pairs(self.block_uis) do
        if bui.is_dragging then
            bui.is_dragging = false
            if bui.data.assigned_speaker then
                local col = self.columns[bui.data.assigned_speaker]
                if col then
                    local drop_y = wy
                    local best_index = #col.block_uis
                    for i, other in ipairs(col.block_uis) do
                        if other.id ~= block_id and drop_y < other.y + Block.HEIGHT / 2 then
                            best_index = i
                            break
                        end
                    end
                    col:removeBlock(block_id)
                    col:addBlock(bui, best_index)
                    EventBus.emit("block_reordered", block_id, best_index - 1)
                end
            end
            return true
        end
    end

    for _, col in pairs(self.columns) do
        col:mousereleased(wx, wy, button)
    end

    return false
end

function Board:wheelmoved(sx, sy, wx, wy)
    local old_zoom = self.zoom
    self.zoom = math.max(self.zoom_min, math.min(self.zoom_max, self.zoom + wy * 0.1))
    self.camera:zoomTo(self.zoom)
    return true
end

return Board
