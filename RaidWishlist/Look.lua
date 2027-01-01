-- SPDX-License-Identifier: GPL-2.0-only
-- RaidWishlist's looks (FR-RW-015, wow-addons#47): how windows, buttons, tabs, rows
-- and texts are drawn. SETTINGS and /wish look switch between them at once:
--   flat     RaidWishlist's own look (the default): every color derives from one
--            accent the player picks (color button, /wish color)
--   classic  Blizzard's own 3.3.5a windows, tabs and red buttons
-- A look changes no size, place or text, except that the grip and the scale buttons
-- in the lower right corner sit inside CLASSIC's wider border. Item colors and the colors of a result
-- (won, rolling, received) are the same in both. Only file names of textures the
-- client has are used. RaidLedger has its own Look.lua: neither addon needs the other.
local _, ns = ...
local look = { DEFAULT_ACCENT = { 0.40, 0.88, 0.48 }, palette = {} }
ns.look = look

local DARK = "Interface\\ChatFrame\\ChatFrameBackground"
local BUTTONS = "Interface\\Buttons\\"
local DIALOG = "Interface\\DialogFrame\\UI-DialogBox-"

local function backdrop(background, edge, edgeSize, inset)
    return { bgFile = background, edgeFile = edge, tile = true, tileSize = 16, edgeSize = edgeSize,
        insets = { left = inset, right = inset, top = inset, bottom = inset } }
end
local ROUNDED = backdrop(DARK, "Interface\\Tooltips\\UI-Tooltip-Border", 12, 3)
-- What a frame of each key gets instead in CLASSIC; false: no backdrop, Blizzard's textures.
local CLASSIC_SHAPES = {
    frame = { bgFile = DIALOG .. "Background", edgeFile = DIALOG .. "Border", tile = true, tileSize = 32,
        edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } },
    -- Solid: the roll prompt covers other windows, and Blizzard's dialog background is see-through.
    popup = backdrop(DARK, DIALOG .. "Border", 16, 5),
    button = false, tab = false, close = false,
}
local GOLD, WHITE = { 1.00, 0.82, 0.00 }, { 1, 1, 1 }
local CLASSIC = {
    accent = GOLD, frame = WHITE, popup = { 0.05, 0.05, 0.05 }, pane = { 0.04, 0.04, 0.04 }, back = { 0, 0, 0 },
    button = { 0.10, 0.10, 0.10 }, buttonOn = { 0.30, 0.24, 0.02 }, close = { 0.10, 0.10, 0.10 },
    swatch = { 0.05, 0.05, 0.05 }, row = { 0.18, 0.14, 0.02 }, rowMine = { 0.08, 0.24, 0.09 },
    title = GOLD, buttonText = GOLD, text = WHITE, soft = { 0.85, 0.85, 0.85 }, dim = { 0.75, 0.75, 0.75 },
    faint = { 0.70, 0.70, 0.70 },
}

-- The flat look's colors; too dark a pick is brightened so the text stays readable.
local function flatPalette(red, green, blue)
    local top = math.max(red, green, blue)
    if top < 0.05 then red, green, blue = 1, 1, 1 else red, green, blue = red / top, green / top, blue / top end
    local function scale(k, add)
        add = add or 0
        return { red * k + add, green * k + add, blue * k + add }
    end
    local function mix(t, base)
        base = base or 1
        return { red + (base - red) * t, green + (base - green) * t, blue + (base - blue) * t }
    end
    return {
        accent = { red, green, blue }, border = scale(0.81),
        frame = scale(0.045, 0.007), popup = scale(0.045, 0.007), pane = scale(0.085, 0.012), back = scale(0.02, 0.005),
        button = scale(0.30, 0.01), buttonOn = scale(0.50, 0.02), close = scale(0.14, 0.05), swatch = scale(0.14, 0.05),
        row = scale(0.24), rowMine = scale(0.36),
        title = mix(0.4), buttonText = mix(0.65), text = mix(0.78), soft = mix(0.5, 0.55),
        dim = mix(0.6, 0.5), faint = mix(0.68, 0.42),
    }
end

local current = "flat"
local frames, texts, textures, rows = {}, {}, {}, {}
local follow = {}
look.palette = flatPalette(unpack(look.DEFAULT_ACCENT))

---------------------------------------------------------------------------
-- Blizzard's art, made when CLASSIC first needs it
---------------------------------------------------------------------------
-- slices: a texture in three parts, so that a wide button keeps its corners.
-- cutRight and cutBottom: how far the picture reaches in its file.
local function slices(frame, layer, side, width, file, cutRight, cutBottom, blend)
    local set, x = {}, { 0, side, cutRight - side, cutRight }
    for i = 1, 3 do
        set[i] = frame:CreateTexture(nil, layer)
        set[i]:SetTexCoord(x[i], x[i + 1], 0, cutBottom)
        if blend then set[i]:SetBlendMode(blend) end
    end
    set[1]:SetWidth(width)
    set[3]:SetWidth(width)
    set[2]:SetPoint("TOPLEFT", set[1], "TOPRIGHT", 0, 0)
    set[2]:SetPoint("BOTTOMRIGHT", set[3], "BOTTOMLEFT", 0, 0)
    function set.file(name) for i = 1, 3 do set[i]:SetTexture(name) end end
    function set.show(on) for i = 1, 3 do if on then set[i]:Show() else set[i]:Hide() end end end
    set.file(file)
    return set
end

-- Blizzard's red button (UIPanelButtonTemplate); a switched-on one glows.
local function redButton(frame, style, on, lit)
    if not style.red then
        if not on then return end
        local function part(layer, name, blend)
            local set = slices(frame, layer, 0.09375, 8, BUTTONS .. name, 0.625, 0.6875, blend)
            set[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            set[1]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
            set[3]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
            set[3]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
            return set
        end
        local face = part("BORDER", "UI-Panel-Button-Up")
        style.red = { face = face, glow = part("ARTWORK", "UI-Panel-Button-Highlight", "ADD"),
            hover = part("HIGHLIGHT", "UI-Panel-Button-Highlight", "ADD") }
        frame:HookScript("OnMouseDown", function(self)
            if self:IsEnabled() then face.file(BUTTONS .. "UI-Panel-Button-Down") end
        end)
        frame:HookScript("OnMouseUp", function() face.file(BUTTONS .. "UI-Panel-Button-Up") end)
    end
    style.red.face.show(on)
    style.red.hover.show(on)
    style.red.glow.show(on and lit)
end

-- Blizzard's tab (OptionsFrameTabButtonTemplate). Its picture is empty for 8 px at
-- each side, so it reaches past the button to keep its drawn edge off the caption.
local TAB_OUT = 6
local function tabArt(frame, style, on, active)
    local file = "Interface\\OptionsFrame\\UI-OptionsFrame-" .. (active and "ActiveTab" or "InActiveTab")
    if not style.tab then
        if not on then return end
        style.tab = slices(frame, "BORDER", 0.15625, 20, file, 1, 1)
        style.tab[1]:SetHeight(24)
        style.tab[3]:SetHeight(24)
        style.tab[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", -TAB_OUT, 0)
        style.tab[3]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", TAB_OUT, 0)
    end
    style.tab.file(file)
    style.tab.show(on)
    local text = frame:GetFontString()
    text:ClearAllPoints()
    text:SetPoint("CENTER", frame, "CENTER", 0, on and -3 or 0)
end

local function closeCross(frame, style, on)
    if not style.cross then
        if not on then return end
        style.cross = {}
        for i, part in ipairs({ { "ARTWORK", "Up", "BLEND" }, { "HIGHLIGHT", "Highlight", "ADD" } }) do
            local texture = frame:CreateTexture(nil, part[1])
            texture:SetTexture(BUTTONS .. "UI-Panel-MinimizeButton-" .. part[2])
            texture:SetBlendMode(part[3])
            texture:SetWidth(30)
            texture:SetHeight(30)
            texture:SetPoint("CENTER", frame, "CENTER", 0, 0)
            style.cross[i] = texture
        end
    end
    for _, texture in ipairs(style.cross) do if on then texture:Show() else texture:Hide() end end
    frame:GetFontString():SetAlpha(on and 0 or 1)
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------
local function paintFrame(frame, style)
    local classic = current == "classic"
    local shape = ROUNDED
    if classic and CLASSIC_SHAPES[style.key] ~= nil then shape = CLASSIC_SHAPES[style.key] end
    if style.shape ~= shape then
        frame:SetBackdrop(shape or nil)
        style.shape = shape
    end
    if shape then
        local fill = look.palette[style.on and "buttonOn" or style.key == "tab" and "button" or style.key]
        frame:SetBackdropColor(fill[1], fill[2], fill[3], style.alpha)
        if not classic then
            local edge = look.palette.border
            frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], 0.92)
        elseif shape == ROUNDED then
            frame:SetBackdropBorderColor(0.62, 0.62, 0.62, 1)
        else
            frame:SetBackdropBorderColor(1, 1, 1, 1)
        end
    end
    if style.key == "button" then redButton(frame, style, classic, style.on) end
    if style.key == "tab" then tabArt(frame, style, classic, style.on) end
    if style.key == "close" then closeCross(frame, style, classic) end
    if style.key == "button" or style.key == "tab" then
        local color = classic and style.on and WHITE or look.palette.buttonText
        frame:GetFontString():SetTextColor(color[1], color[2], color[3])
    end
end

local function paintRow(row, style)
    local color = look.palette[style.key or "row"]
    row:SetBackdropColor(color[1], color[2], color[3], style.key and 0.9 or 0)
    if current == "classic" then
        if not style.bar then   -- Blizzard's highlight bar, as in the quest log
            style.bar = row:CreateTexture(nil, "HIGHLIGHT")
            style.bar:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            style.bar:SetBlendMode("ADD")
            style.bar:SetAllPoints(row)
        end
        style.bar:Show()
    elseif style.bar then
        style.bar:Hide()
    end
end

local function paintText(text, key)
    local color = look.palette[key]
    text:SetTextColor(color[1], color[2], color[3])
end

local function paintTexture(texture, style)
    local color = look.palette[style.key]
    texture:SetVertexColor(color[1], color[2], color[3], style.alpha or 1)
end

-- look.backdrop draws a frame as its key says: "frame" (the window), "popup", "pane",
-- "back" (a text field), "close" or "swatch".
function look.backdrop(frame, key, alpha)
    frames[frame] = { key = key, alpha = alpha }
    paintFrame(frame, frames[frame])
end

-- look.texture gives a texture a color of the look.
function look.texture(texture, key, alpha)
    textures[texture] = { key = key, alpha = alpha }
    paintTexture(texture, textures[texture])
end

-- look.label: color is a color of the look (its name) or a fixed {r, g, b}.
function look.label(parent, template, size, color, name)
    local text = parent:CreateFontString(name, "OVERLAY", template)
    if size then text:SetFont(STANDARD_TEXT_FONT, size) end
    if type(color) == "string" then
        texts[text] = color
        paintText(text, color)
    elseif color then
        text:SetTextColor(color[1], color[2], color[3])
    end
    return text
end

function look.button(parent, name, caption, width, height)
    local button = CreateFrame("Button", name, parent)
    button:SetWidth(width)
    button:SetHeight(height or 22)
    local text = look.label(button, "GameFontNormal", 10)
    text:SetPoint("CENTER", button, "CENTER", 0, 0)
    button:SetFontString(text)
    look.backdrop(button, "button", 0.98)
    button:SetText(caption)
    return button
end

-- look.asTab turns a button into one of the window's tabs.
function look.asTab(button)
    look.backdrop(button, "tab", 0.98)
end

-- look.setOn shows a button as switched on, or a tab as the open one.
function look.setOn(button, on)
    local style = frames[button]
    on = on and true or false
    if (style.on or false) == on then return end
    style.on = on
    paintFrame(button, style)
end

-- look.row is one line of a list: the item on the left, then `columns`
-- ({ key, width, color, justify }) on the right; row.columns[key] holds their
-- texts (named <row name><Key>, e.g. RaidWishlistRaid1Recipient).
function look.row(parent, index, columns, name)
    local row = CreateFrame("Button", name, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -28 - (index - 1) * 17)
    row:SetPoint("RIGHT", parent, "RIGHT", -8, 0)
    row:SetHeight(16)
    row:SetBackdrop({ bgFile = DARK })
    row.columns = {}
    local right = -5
    for i = table.getn(columns), 1, -1 do
        local column = columns[i]
        local key = column[1]
        local text = look.label(row, "GameFontNormalSmall", 9, column[3] or { 1.00, 0.82, 0.30 },
            name .. string.upper(string.sub(key, 1, 1)) .. string.sub(key, 2))
        text:SetPoint("RIGHT", row, "RIGHT", right, 0)
        text:SetWidth(column[2])
        text:SetJustifyH(column[4] or "RIGHT")
        text:SetWordWrap(false)
        row.columns[key] = text
        right = right - column[2] - 8
    end
    local text = look.label(row, "GameFontNormalSmall", 10, "text")
    text:SetPoint("LEFT", row, "LEFT", 5, 0)
    text:SetPoint("RIGHT", row, "RIGHT", right, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    row:SetFontString(text)
    rows[row] = {}
    paintRow(row, rows[row])
    return row
end

-- look.fill colors a row: "row" (on the wishlist), "rowMine" (won by the player) or nil.
function look.fill(row, key)
    rows[row].key = key
    paintRow(row, rows[row])
end

-- look.follow runs fn(classic) now and after every switch.
function look.follow(fn)
    table.insert(follow, fn)
    fn(current == "classic")
end

function look.current() return current end

-- look.apply draws everything in a look ("classic", or flat with this accent color).
function look.apply(name, color)
    current = name == "classic" and "classic" or "flat"   -- a saved look this version does not know: flat
    color = color or look.DEFAULT_ACCENT
    look.palette = current == "classic" and CLASSIC or flatPalette(color[1], color[2], color[3])
    for frame, style in pairs(frames) do paintFrame(frame, style) end
    for row, style in pairs(rows) do paintRow(row, style) end
    for text, key in pairs(texts) do paintText(text, key) end
    for texture, style in pairs(textures) do paintTexture(texture, style) end
    for _, fn in ipairs(follow) do fn(current == "classic") end
end
