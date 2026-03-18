local Timer = require("lib.hump.timer")

local Tween = {}

Tween._timer = Timer.new()

function Tween.update(dt)
    Tween._timer:update(dt)
end

function Tween.to(target, duration, props, easing, callback)
    return Tween._timer:tween(duration, target, props, easing or "out-quad", callback)
end

function Tween.after(delay, fn)
    return Tween._timer:after(delay, fn)
end

function Tween.every(interval, fn)
    return Tween._timer:every(interval, fn)
end

return Tween
