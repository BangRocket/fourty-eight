local Colors = {}

function Colors.fromHex(hex)
    hex = hex:gsub("#", "")
    return {
        tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255,
        1
    }
end

-- Block type colors
Colors.BLOCK_BLUE   = {0.40, 0.56, 0.80, 1}
Colors.BLOCK_PURPLE = {0.60, 0.40, 0.80, 1}
Colors.BLOCK_YELLOW = {0.80, 0.72, 0.40, 1}
Colors.BLOCK_LOCKED = {0.40, 0.40, 0.40, 1}

-- UI colors
Colors.BG            = {0.12, 0.12, 0.15, 1}
Colors.PANEL         = {0.18, 0.18, 0.22, 1}
Colors.PANEL_BORDER  = {0.30, 0.30, 0.35, 1}
Colors.TEXT           = {0.90, 0.90, 0.90, 1}
Colors.TEXT_DIM       = {0.55, 0.55, 0.60, 1}
Colors.CORRECT_GREEN = {0.30, 0.75, 0.40, 1}
Colors.ERROR_RED     = {0.85, 0.30, 0.30, 1}
Colors.INFO_BLUE     = {0.40, 0.65, 0.90, 1}
Colors.WARNING_ORANGE = {0.90, 0.65, 0.25, 1}

-- Overlay
Colors.DIM_OVERLAY = {0, 0, 0, 0.5}

return Colors
