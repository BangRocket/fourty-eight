local Input = {}

-- Systems will be set from main.lua
Input.dialogue = nil
Input.evidence_input = nil
Input.context_menu = nil
Input.hud = nil
Input.board = nil
Input.minimap = nil
Input.title_screen = nil
Input.game_manager = nil

function Input.mousepressed(x, y, button)
    local state = Input.game_manager and Input.game_manager.current_state or "menu"

    -- Modal overlays first (consume everything)
    if Input.evidence_input and Input.evidence_input.visible then
        return Input.evidence_input:mousepressed(x, y, button)
    end
    if Input.context_menu and Input.context_menu.visible then
        return Input.context_menu:mousepressed(x, y, button)
    end
    if Input.dialogue and Input.dialogue.active then
        return Input.dialogue:mousepressed(x, y, button)
    end

    if state == "menu" then
        if Input.title_screen then
            return Input.title_screen:mousepressed(x, y, button)
        end
    elseif state == "board" then
        if Input.hud and Input.hud:mousepressed(x, y, button) then return true end
        if Input.minimap and Input.minimap:mousepressed(x, y, button) then return true end
        if Input.board then return Input.board:mousepressed(x, y, button) end
    end

    return false
end

function Input.mousereleased(x, y, button)
    if Input.board then Input.board:mousereleased(x, y, button) end
end

function Input.mousemoved(x, y, dx, dy)
    if Input.evidence_input and Input.evidence_input.visible then return end
    if Input.context_menu and Input.context_menu.visible then
        Input.context_menu:mousemoved(x, y)
        return
    end

    local state = Input.game_manager and Input.game_manager.current_state or "menu"
    if state == "board" then
        if Input.hud then Input.hud:mousemoved(x, y) end
        if Input.board then Input.board:mousemoved(x, y, dx, dy) end
    end
end

function Input.wheelmoved(x, y)
    local state = Input.game_manager and Input.game_manager.current_state or "menu"
    if state == "board" then
        local mx, my = love.mouse.getPosition()
        if Input.minimap and Input.minimap:containsPoint(mx, my) then
            return
        end
        if Input.board then Input.board:wheelmoved(mx, my, x, y) end
    end
end

function Input.keypressed(key)
    -- Modal overlays first
    if Input.evidence_input and Input.evidence_input.visible then
        return Input.evidence_input:keypressed(key)
    end
    if Input.context_menu and Input.context_menu.visible then
        return Input.context_menu:keypressed(key)
    end
    if Input.dialogue and Input.dialogue.active then
        return Input.dialogue:keypressed(key)
    end

    -- Global
    if key == "escape" then
        love.event.quit()
    end
end

function Input.textinput(t)
    if Input.evidence_input and Input.evidence_input.visible then
        return Input.evidence_input:textinput(t)
    end
end

return Input
