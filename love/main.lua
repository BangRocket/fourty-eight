local Colors = require("src.util.colors")
local EventBus = require("src.event_bus")

function love.load()
    love.graphics.setBackgroundColor(Colors.BG)
end

function love.draw()
    love.graphics.setColor(Colors.TEXT)
    love.graphics.print("UNSOLVED — LÖVE Engine", 20, 20)
end

function love.keypressed(key)
    if key == "escape" then
        love.event.quit()
    end
end
