-- UNSOLVED — LÖVE Engine
local CaseData = require("src.case_data")
local GameManager = require("src.game_manager")
local EventBus = require("src.event_bus")
local Input = require("src.input")
local Colors = require("src.util.colors")

local Board = require("src.ui.board")
local HUD = require("src.ui.hud")
local Minimap = require("src.ui.minimap")
local ContextMenu = require("src.ui.context_menu")
local EvidenceInput = require("src.ui.evidence_input")
local Dialogue = require("src.ui.dialogue")
local Button = require("src.ui.button")

-- Systems
local case_data
local game_manager
local board
local hud
local minimap
local context_menu
local evidence_input
local dialogue

-- Title screen
local title_buttons = {}
local game_font

function love.load()
    love.graphics.setBackgroundColor(Colors.BG)
    game_font = love.graphics.newFont(14)
    love.graphics.setFont(game_font)

    -- Core systems
    case_data = CaseData()
    game_manager = GameManager(case_data)

    -- UI systems
    board = Board(case_data, game_manager, game_font)
    hud = HUD(game_manager, game_font)
    minimap = Minimap(case_data, game_manager, game_font)
    context_menu = ContextMenu(game_font)
    evidence_input = EvidenceInput(game_manager, game_font)
    dialogue = Dialogue(case_data, game_font)

    -- Wire input router
    Input.game_manager = game_manager
    Input.board = board
    Input.hud = hud
    Input.minimap = minimap
    Input.context_menu = context_menu
    Input.evidence_input = evidence_input
    Input.dialogue = dialogue

    -- Title screen buttons
    local sw, sh = love.graphics.getDimensions()
    title_buttons.new_game = Button("New Investigation", sw/2 - 100, sh/2, 200, 40, {
        font = game_font,
        on_click = function()
            game_manager:start_new_game("data/sample_case.json")
            board:initialize()
            minimap:rebuild()
            -- Play intro narrative
            dialogue:play("intro")
            game_manager:set_state(GameManager.STATE.DIALOGUE)
        end,
    })
    Input.title_screen = {
        mousepressed = function(_, mx, my, button)
            return title_buttons.new_game:mousepressed(mx, my, button)
        end
    }

    -- Event wiring: right-click on block -> show context menu
    EventBus.on("block_right_clicked", function(block_id, mx, my)
        local block = case_data.blocks[block_id]
        if not block or not block.is_unlocked then return end

        -- Build character list for menu
        local chars = {}
        for _, char_id in ipairs({"detective", "father", "mother", "neighbor", "teacher"}) do
            local char = case_data.characters[char_id]
            if char then table.insert(chars, char) end
        end

        context_menu:show(block_id, mx, my, chars, block.assigned_speaker, function(char_id)
            board:assignBlock(block_id, char_id)
        end)
    end)

    -- Narrative complete -> return to board or menu
    EventBus.on("narrative_complete", function(narr_id, next_state)
        if next_state == "board" then
            game_manager:set_state(GameManager.STATE.BOARD)
        elseif next_state == "menu" then
            game_manager:set_state(GameManager.STATE.MENU)
        end
    end)

    -- Case solved -> play ending
    EventBus.on("case_solved", function()
        dialogue:play("ending")
        game_manager:set_state(GameManager.STATE.DIALOGUE)
    end)
end

function love.update(dt)
    local state = game_manager.current_state

    if state == GameManager.STATE.BOARD then
        board:update(dt)
        hud:update(dt)
        evidence_input:update(dt)
    elseif state == GameManager.STATE.DIALOGUE then
        dialogue:update(dt)
    end
end

function love.draw()
    local state = game_manager.current_state

    if state == GameManager.STATE.MENU then
        -- Title screen
        love.graphics.setColor(Colors.TEXT)
        love.graphics.setFont(game_font)
        local sw = love.graphics.getWidth()
        love.graphics.printf("UNSOLVED", 0, love.graphics.getHeight() / 2 - 60, sw, "center")
        love.graphics.setColor(Colors.TEXT_DIM)
        love.graphics.printf("A Mystery Investigation Engine", 0, love.graphics.getHeight() / 2 - 30, sw, "center")
        title_buttons.new_game.x = sw/2 - 100
        title_buttons.new_game:draw()

    elseif state == GameManager.STATE.BOARD or state == GameManager.STATE.DIALOGUE then
        -- Board (always drawn as background)
        board:draw()

        -- HUD (screen space)
        hud:draw()

        -- Minimap (screen space)
        minimap:draw()

        -- Context menu overlay
        context_menu:draw()

        -- Evidence input overlay
        evidence_input:draw()

        -- Dialogue overlay (on top of everything)
        dialogue:draw()
    end
end

-- Input callbacks -> route through Input module
function love.mousepressed(x, y, button)
    Input.mousepressed(x, y, button)
end

function love.mousereleased(x, y, button)
    Input.mousereleased(x, y, button)
end

function love.mousemoved(x, y, dx, dy)
    Input.mousemoved(x, y, dx, dy)
    -- Title screen hover
    if game_manager and game_manager.current_state == GameManager.STATE.MENU then
        title_buttons.new_game:mousemoved(x, y)
    end
end

function love.wheelmoved(x, y)
    Input.wheelmoved(x, y)
end

function love.keypressed(key)
    Input.keypressed(key)
end

function love.textinput(t)
    Input.textinput(t)
end

function love.resize(w, h)
    if minimap then minimap:rebuild() end
end
