function love.load()
    love.graphics.setBackgroundColor(0.12, 0.12, 0.15)
end

function love.draw()
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("UNSOLVED — LÖVE Engine", 20, 20)
end

function love.keypressed(key)
    if key == "escape" then
        love.event.quit()
    end
end
