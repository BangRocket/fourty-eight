local Object = require("lib.classic")
local Colors = require("src.util.colors")

local RichText = Object:extend()

function RichText:new(text, keywords, keyword_color, font, max_width)
    self.raw_text = text
    self.keywords = keywords or {}
    self.keyword_color = keyword_color or Colors.BLOCK_BLUE
    self.font = font or love.graphics.getFont()
    self.max_width = max_width or 260
    self.normal_color = Colors.TEXT
    self.hover_keyword = nil

    self.words = {}
    self.height = 0

    self:_parse()
end

function RichText:_parse()
    self.words = {}

    local raw_words = {}
    for word in self.raw_text:gmatch("%S+") do
        table.insert(raw_words, word)
    end

    -- Build keyword lookups
    local multi_keywords = {}
    local single_keywords = {}
    for _, kw in ipairs(self.keywords) do
        if kw:find(" ") then
            table.insert(multi_keywords, kw)
        else
            single_keywords[kw:lower()] = kw
        end
    end

    -- First pass: mark multi-word keyword matches
    local word_keyword_map = {}
    for _, kw in ipairs(multi_keywords) do
        local kw_words = {}
        for w in kw:gmatch("%S+") do table.insert(kw_words, w) end

        for i = 1, #raw_words - #kw_words + 1 do
            local match = true
            for j = 1, #kw_words do
                local clean = raw_words[i + j - 1]:gsub("[%.,!?;:\"'%(%)%[%]]", "")
                if clean:lower() ~= kw_words[j]:lower() then
                    match = false
                    break
                end
            end
            if match then
                for j = 0, #kw_words - 1 do
                    word_keyword_map[i + j] = kw
                end
            end
        end
    end

    -- Second pass: single keyword matches
    for i, word in ipairs(raw_words) do
        if not word_keyword_map[i] then
            local clean = word:gsub("[%.,!?;:\"'%(%)%[%]]", "")
            if single_keywords[clean:lower()] then
                word_keyword_map[i] = single_keywords[clean:lower()]
            end
        end
    end

    -- Layout: word wrap
    local x = 0
    local y = 0
    local line_height = self.font:getHeight() * 1.3
    local space_width = self.font:getWidth(" ")

    for i, word_text in ipairs(raw_words) do
        local w = self.font:getWidth(word_text)

        if x > 0 and x + w > self.max_width then
            x = 0
            y = y + line_height
        end

        local entry = {
            text = word_text,
            is_keyword = word_keyword_map[i] ~= nil,
            keyword_str = word_keyword_map[i],
            x = x,
            y = y,
            w = w,
            h = self.font:getHeight(),
        }
        table.insert(self.words, entry)

        x = x + w + space_width
    end

    self.height = y + line_height
end

function RichText:draw(ox, oy)
    local prev_font = love.graphics.getFont()
    love.graphics.setFont(self.font)

    for _, word in ipairs(self.words) do
        if word.is_keyword then
            local is_hovered = self.hover_keyword == word.keyword_str
            love.graphics.setColor(self.keyword_color)
            love.graphics.print(word.text, ox + word.x, oy + word.y)
            if is_hovered then
                local uy = oy + word.y + word.h
                love.graphics.line(ox + word.x, uy, ox + word.x + word.w, uy)
            end
        else
            love.graphics.setColor(self.normal_color)
            love.graphics.print(word.text, ox + word.x, oy + word.y)
        end
    end

    love.graphics.setFont(prev_font)
end

function RichText:hitTest(mx, my, ox, oy)
    local lx = mx - ox
    local ly = my - oy

    for _, word in ipairs(self.words) do
        if word.is_keyword then
            if lx >= word.x and lx <= word.x + word.w
               and ly >= word.y and ly <= word.y + word.h then
                return word.keyword_str
            end
        end
    end
    return nil
end

function RichText:updateHover(mx, my, ox, oy)
    self.hover_keyword = self:hitTest(mx, my, ox, oy)
    return self.hover_keyword ~= nil
end

function RichText:getHeight()
    return self.height
end

return RichText
