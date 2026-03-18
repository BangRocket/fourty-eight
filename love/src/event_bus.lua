local Signal = require("lib.hump.signal")

local EventBus = {}

local registry = Signal.new()

function EventBus.emit(name, ...)
    registry:emit(name, ...)
end

function EventBus.on(name, fn)
    registry:register(name, fn)
    return fn
end

function EventBus.off(name, fn)
    registry:remove(name, fn)
end

function EventBus.clear(name)
    registry:clear(name)
end

return EventBus
