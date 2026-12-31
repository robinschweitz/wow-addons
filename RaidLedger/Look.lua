-- RaidLedger's looks (FR-RL-092, wow-addons#47): every colour, border and font
-- of the addon is in this file. The other files only say what a frame or a
-- text is (its role: "window", "button", "hint", ...); a look says how each
-- role is drawn. EINSTELLUNGEN's DESIGN menu switches between the looks at once:
--   blue     RaidLedger's own look (the default)
--   elvui    flat and grey, like the ElvUI interface addon
--   classic  Blizzard's own 3.3.5a windows, tabs and red buttons
-- A look changes no size, place or text. Colours that mean something (class
-- colours, item quality, a roll's result) are the same in every look.
local _, ns = ...
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8X8"
local DARK = "Interface\\ChatFrame\\ChatFrameBackground"
local BUTTONS = "Interface\\Buttons\\"

local function backdrop(background, edge, edgeSize, inset, tileSize)
    return { bgFile = background, edgeFile = edge, tile = true, tileSize = tileSize or 16, edgeSize = edgeSize,
        insets = { left = inset, right = inset, top = inset, bottom = inset } }
end
local ROUNDED = backdrop(DARK, "Interface\\Tooltips\\UI-Tooltip-Border", 12, 3)
local FLAT = backdrop(WHITE, WHITE, 1, 1)
local DIALOG = "Interface\\DialogFrame\\UI-DialogBox-"

-- Colours with a meaning, the same in every look.
local MEANING = {
    good = {0.45, 0.85, 0.55}, bad = {0.95, 0.45, 0.45}, warning = {1.00, 0.60, 0.25}, alarm = {1.00, 0.35, 0.30},
    refused = {1.00, 0.40, 0.40}, roll = {1.00, 0.79, 0.31}, waiting = {1.00, 0.85, 0.30}, held = {1.00, 0.82, 0.30},
    open = {0.85, 0.62, 1.00}, disenchant = {0.75, 0.55, 1.00}, bank = {0.95, 0.85, 0.45},
    wishlist = {0.45, 0.70, 1.00}, off = {0.45, 0.45, 0.45}, grey = {0.50, 0.50, 0.50}, faint = {0.55, 0.55, 0.55},
    plain = {0.85, 0.85, 0.85}, chosen = {0.55, 1.00, 0.65}, primary = {1.00, 1.00, 1.00},
}

-- text: colours by role. fill: backgrounds by role or tone ("primary",
-- "selected", ...), with an optional opacity. border: edges, the same way.
-- backdrops: textures by role. `art` turns on what only this look draws.
local LOOKS = {
    blue = {
        text = {
            title = {0.54, 0.88, 1.00}, section = {0.54, 0.88, 1.00}, heading = {1.00, 0.80, 0.32},
            strong = {0.94, 0.97, 1.00}, text = {0.82, 0.91, 0.96}, value = {0.75, 0.85, 0.92},
            info = {0.45, 0.68, 0.80}, column = {0.55, 0.72, 0.80}, count = {0.58, 0.72, 0.80}, hint = {0.45, 0.60, 0.68},
            empty = {0.42, 0.61, 0.70}, status = {0.42, 0.60, 0.68}, neutral = {0.58, 0.79, 0.88},
            zero = {0.45, 0.55, 0.62}, accent = {1.00, 0.86, 0.45}, button = {0.70, 0.93, 1.00},
            tab = {0.60, 0.80, 0.90}, active = {1.00, 0.86, 0.45}, close = {0.72, 0.84, 0.90},
        },
        fill = {
            window = {0.018, 0.031, 0.055, 0.97}, pane = {0.035, 0.070, 0.105, 0.97}, popup = {0.025, 0.052, 0.078, 0.99},
            field = {0.01, 0.02, 0.03}, bar = {0.03, 0.06, 0.09, 0.95}, list = {0.02, 0.045, 0.07},
            row = {0.045, 0.09, 0.13}, selected = {0.10, 0.21, 0.29}, winner = {0.07, 0.20, 0.12},
            open = {0.16, 0.10, 0.22}, muted = {0.03, 0.05, 0.07}, heading = {0, 0, 0, 0},
            button = {0.08, 0.25, 0.34}, primary = {0.10, 0.42, 0.20}, chosen = {0.12, 0.36, 0.20},
            alarm = {0.55, 0.10, 0.08}, later = {0.20, 0.12, 0.30}, danger = {0.28, 0.10, 0.10},
            trade = {0.10, 0.26, 0.14}, special = {0.16, 0.12, 0.24}, chip = {0.06, 0.16, 0.22},
            close = {0.10, 0.16, 0.21, 0.95}, tab = {0.05, 0.13, 0.19}, active = {0.12, 0.30, 0.42},
        },
        border = { default = {0.20, 0.63, 0.82, 0.92}, primary = {1.00, 0.82, 0.00, 0.95}, row = {0, 0, 0, 0} },
        backdrops = { default = ROUNDED },
        art = { accent = {0.25, 0.78, 1.00, 0.95}, box = "blizzard" },
    },
    elvui = {
        font = "Fonts\\ARIALN.TTF",
        text = {
            title = {0.31, 0.66, 1.00}, section = {1.00, 0.82, 0.00}, heading = {1.00, 0.82, 0.00},
            strong = {1.00, 1.00, 1.00}, text = {0.92, 0.92, 0.92}, value = {0.88, 0.88, 0.88},
            info = {0.72, 0.72, 0.72}, column = {0.72, 0.72, 0.72}, count = {0.72, 0.72, 0.72}, hint = {0.62, 0.62, 0.62},
            empty = {0.62, 0.62, 0.62}, status = {0.62, 0.62, 0.62}, neutral = {0.80, 0.80, 0.80},
            zero = {0.55, 0.55, 0.55}, accent = {1.00, 0.82, 0.00}, button = {0.95, 0.95, 0.95},
            tab = {0.95, 0.95, 0.95}, active = {0.31, 0.66, 1.00}, close = {0.31, 0.66, 1.00},
        },
        fill = {
            window = {0.06, 0.06, 0.06, 0.96}, pane = {0.10, 0.10, 0.10, 0.96}, popup = {0.08, 0.08, 0.08, 0.99},
            field = {0.04, 0.04, 0.04}, bar = {0.07, 0.07, 0.07}, list = {0.07, 0.07, 0.07},
            row = {0.13, 0.13, 0.13}, selected = {0.11, 0.25, 0.37}, winner = {0.10, 0.22, 0.13},
            open = {0.20, 0.14, 0.25}, muted = {0.08, 0.08, 0.08}, heading = {0, 0, 0, 0},
            button = {0.17, 0.17, 0.17}, primary = {0.09, 0.36, 0.60}, chosen = {0.11, 0.25, 0.37},
            alarm = {0.55, 0.10, 0.08}, later = {0.21, 0.15, 0.28}, danger = {0.30, 0.11, 0.11},
            trade = {0.12, 0.27, 0.15}, special = {0.19, 0.16, 0.25}, chip = {0.17, 0.17, 0.17},
            close = {0.17, 0.17, 0.17}, tab = {0.13, 0.13, 0.13}, active = {0.17, 0.17, 0.17},
            switch = {0, 0, 0, 0},
        },
        border = { default = {0, 0, 0, 1}, primary = {0.31, 0.66, 1.00, 1}, row = {0, 0, 0, 0}, switch = {0, 0, 0, 0} },
        backdrops = { default = FLAT },
        art = { box = "flat", hover = true, underline = true, flatEdit = true },
    },
    classic = {
        text = {
            title = {1.00, 0.82, 0.00}, section = {1.00, 0.82, 0.00}, heading = {1.00, 0.82, 0.00},
            strong = {1.00, 1.00, 1.00}, text = {1.00, 1.00, 1.00}, value = {1.00, 1.00, 1.00},
            info = {0.80, 0.80, 0.80}, column = {1.00, 0.82, 0.00}, count = {0.80, 0.80, 0.80}, hint = {0.68, 0.68, 0.68},
            empty = {0.68, 0.68, 0.68}, status = {0.68, 0.68, 0.68}, neutral = {0.80, 0.80, 0.80},
            zero = {0.55, 0.55, 0.55}, accent = {1.00, 0.82, 0.00}, button = {1.00, 0.82, 0.00},
            tab = {1.00, 0.82, 0.00}, active = {1.00, 1.00, 1.00}, close = {1.00, 0.82, 0.00},
            switch = {1.00, 1.00, 1.00}, menu = {1.00, 1.00, 1.00}, chosen = {1.00, 1.00, 1.00},
        },
        fill = {
            window = {1, 1, 1, 1}, dialog = {0.05, 0.05, 0.05, 1}, pane = {0.04, 0.04, 0.04, 0.92}, popup = {0.05, 0.05, 0.05, 1},
            field = {0, 0, 0, 0.90}, bar = {0, 0, 0, 0.60}, list = {0, 0, 0, 0.60},
            row = {0, 0, 0, 0}, selected = {0.18, 0.14, 0.02}, winner = {0.08, 0.24, 0.09},
            open = {0.19, 0.12, 0.24}, muted = {0, 0, 0, 0}, heading = {0, 0, 0, 0},
            menu = {0, 0, 0, 0.90}, chip = {0, 0, 0, 0.90}, switch = {0, 0, 0, 0},
        },
        border = { default = {0.62, 0.62, 0.62, 1}, window = {1, 1, 1, 1}, dialog = {1, 1, 1, 1}, row = {0, 0, 0, 0},
            switch = {0, 0, 0, 0} },
        backdrops = {
            default = ROUNDED,
            window = { bgFile = DIALOG .. "Background", edgeFile = DIALOG .. "Border", tile = true, tileSize = 32,
                edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } },
            -- Solid: a small window covers texts, and Blizzard's dialog background is see-through.
            dialog = backdrop(DARK, DIALOG .. "Border", 16, 5),
            button = false, tab = false, close = false,   -- drawn with Blizzard's textures below
        },
        art = { box = "blizzard", red = true, tabs = true, closeCross = true, plate = true },
    },
}
local ORDER = { "blue", "elvui", "classic" }

local current, look = "blue", LOOKS.blue
local frames, texts, edits = {}, {}, {}   -- frame -> its style; text -> its style; name boxes
local follow = {}                         -- run after every switch (the window's own art)

local function rgb(role)
    return look.text[role] or MEANING[role] or look.text.text
end

---------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------
-- ns.color gives a text the colour of a role, now and after a switch.
function ns.color(text, role)
    local c = rgb(role)
    texts[text] = texts[text] or {}
    texts[text].role = role
    text:SetTextColor(c[1], c[2], c[3])
end

function ns.label(parent, template, size, role, name)
    local text = parent:CreateFontString(name, "OVERLAY", template)
    texts[text] = { size = size }
    if size then text:SetFont(look.font or STANDARD_TEXT_FONT, size) end
    if role then ns.color(text, role) end
    return text
end

---------------------------------------------------------------------------
-- Art: textures a look adds to a frame. Each is made once, when first needed.
---------------------------------------------------------------------------
-- slices: a texture in three parts, so that a wide button keeps round corners.
local function slices(frame, layer, side, width)
    local left, middle, right = frame:CreateTexture(nil, layer), frame:CreateTexture(nil, layer), frame:CreateTexture(nil, layer)
    left:SetWidth(width)
    right:SetWidth(width)
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    local set = { left, middle, right }
    -- cut: how far the picture reaches right and down in its file.
    function set.draw(file, cutRight, cutBottom)
        local x = { 0, side, cutRight - side, cutRight }
        for i, part in ipairs(set) do
            part:SetTexture(file)
            part:SetTexCoord(x[i], x[i + 1], 0, cutBottom)
        end
    end
    function set.show(on)
        for _, part in ipairs(set) do if on then part:Show() else part:Hide() end end
    end
    return set
end

-- Blizzard's red button (UIPanelButtonTemplate).
local function redButton(frame, style, on)
    local art = style.red
    if not art then
        if not on then return end
        art = { face = slices(frame, "BORDER", 0.09375, 8), glow = slices(frame, "ARTWORK", 0.09375, 8),
            hover = slices(frame, "HIGHLIGHT", 0.09375, 8) }
        for _, set in pairs(art) do
            set[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            set[1]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
            set[3]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
            set[3]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        end
        art.face.draw(BUTTONS .. "UI-Panel-Button-Up", 0.625, 0.6875)
        for _, set in ipairs({ art.glow, art.hover }) do
            set.draw(BUTTONS .. "UI-Panel-Button-Highlight", 0.625, 0.6875)
            for _, part in ipairs(set) do part:SetBlendMode("ADD") end
        end
        frame:HookScript("OnMouseDown", function(self)
            if self:IsEnabled() then art.face.draw(BUTTONS .. "UI-Panel-Button-Down", 0.625, 0.6875) end
        end)
        frame:HookScript("OnMouseUp", function() art.face.draw(BUTTONS .. "UI-Panel-Button-Up", 0.625, 0.6875) end)
        style.red = art
    end
    art.face.show(on)
    art.hover.show(on)
    art.glow.show(on and (style.tone == "primary" or style.tone == "chosen" or style.tone == "alarm"))
end

-- Blizzard's tab (OptionsFrameTabButtonTemplate). Its picture is empty for 8 px at
-- each side, so it reaches past the button to keep its drawn edge off the caption.
local TAB_OUT = 6
local function classicTab(frame, style, on)
    local art = style.tabArt
    if not art then
        if not on then return end
        art = slices(frame, "BORDER", 0.15625, 20)
        style.tabArt = art
    end
    art.show(on)
    local text = frame:GetFontString()
    if text then
        text:ClearAllPoints()
        text:SetPoint("CENTER", frame, "CENTER", 0, on and -3 or 0)
    end
    if not on then return end
    local active = style.tone == "active"
    local top = active and -1 or 0
    art[1]:ClearAllPoints()
    art[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", -TAB_OUT, top)
    art[1]:SetHeight(24)
    art[3]:ClearAllPoints()
    art[3]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", TAB_OUT, top)
    art[3]:SetHeight(24)
    art.draw("Interface\\OptionsFrame\\UI-OptionsFrame-" .. (active and "ActiveTab" or "InActiveTab"), 1, 1)
end

-- one: a single texture, made when `on` first asks for it.
local function one(frame, style, key, on, layer, make)
    if not style[key] then
        if not on then return end
        style[key] = frame:CreateTexture(nil, layer)
        make(style[key])
    end
    if on then style[key]:Show() else style[key]:Hide() end
end

local function flatArt(frame, style)
    one(frame, style, "hover", look.art.hover and true, "HIGHLIGHT", function(t)
        t:SetTexture(WHITE)
        t:SetVertexColor(1, 1, 1, 0.08)
        t:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    end)
    one(frame, style, "underline", look.art.underline and style.tone == "active", "ARTWORK", function(t)
        t:SetTexture(WHITE)
        t:SetVertexColor(0.31, 0.66, 1.00, 1)
        t:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
        t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        t:SetHeight(2)
    end)
end

local function closeCross(frame, style, on)
    local function cross(file, blend)
        return function(t)
            t:SetTexture(BUTTONS .. "UI-Panel-MinimizeButton-" .. file)
            t:SetBlendMode(blend)
            t:SetWidth(30)
            t:SetHeight(30)
            t:SetPoint("CENTER", frame, "CENTER", 0, 0)
        end
    end
    one(frame, style, "cross", on, "ARTWORK", cross("Up", "BLEND"))
    one(frame, style, "crossHover", on, "HIGHLIGHT", cross("Highlight", "ADD"))
    local text = frame:GetFontString()
    if text then text:SetAlpha(on and 0 or 1) end
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local CLICKABLE = { button = true, tab = true, close = true, switch = true, menu = true }

-- how: a look's entry for a frame, by its tone or else its role (nil: the default).
local function how(kind, style)
    local entries = look[kind]
    return style.tone and entries[style.tone] or entries[style.role]
end

local function paint(frame, style)
    local shape = look.backdrops[style.role]
    if shape == nil then shape = look.backdrops.default end   -- false: no backdrop at all
    if style.shape ~= shape then
        frame:SetBackdrop(shape or nil)
        style.shape = shape
    end
    if shape then
        -- Unless the look says more, a check box or menu is a button and a small window a window.
        local base = CLICKABLE[style.role] and look.fill.button or look.fill.window
        local fill = how("fill", style) or base
        local edge = how("border", style) or look.border.default
        frame:SetBackdropColor(fill[1], fill[2], fill[3], fill[4] or 0.98)
        frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
    end
    if not CLICKABLE[style.role] then return end
    redButton(frame, style, look.art.red and style.role == "button" or false)
    if style.role == "tab" then classicTab(frame, style, look.art.tabs or false) end
    if style.role == "close" then closeCross(frame, style, look.art.closeCross or false) end
    flatArt(frame, style)
    local text = frame:GetFontString()
    if text then
        local toned = (style.tone == "primary" or style.tone == "chosen" or style.tone == "active") and style.tone
        ns.color(text, toned or look.text[style.role] and style.role or "button")
    end
end

-- ns.style draws a frame as a role ("window", "pane", "button", ...); `tone`
-- is its own shade, for example "danger" for a button that deletes.
function ns.style(frame, role, tone)
    local style = frames[frame] or {}
    style.role, style.base, style.tone = role, tone, tone
    frames[frame] = style
    paint(frame, style)
end

-- ns.tone changes the shade for now ("primary", "selected", ...); nil goes
-- back to the frame's own.
function ns.tone(frame, tone)
    local style = frames[frame]
    tone = tone or style.base
    if style.tone == tone then return end
    style.tone = tone
    paint(frame, style)
end

---------------------------------------------------------------------------
-- Check boxes, drop-down arrows and name boxes
---------------------------------------------------------------------------
local function paintBox(frame, style)
    local flat = look.art.box == "flat"
    local box, check, size = style.box, style.check, style.boxSize
    if flat then
        box:SetTexture(WHITE)
        box:SetVertexColor(0.30, 0.30, 0.30, 1)
        check:SetTexture(WHITE)
        if style.on then check:SetVertexColor(0.31, 0.66, 1.00, 1) else check:SetVertexColor(0.04, 0.04, 0.04, 1) end
    else
        box:SetTexture(BUTTONS .. "UI-CheckBox-Up")
        box:SetVertexColor(1, 1, 1, 1)
        check:SetTexture(BUTTONS .. "UI-CheckBox-Check")
        check:SetVertexColor(1, 1, 1, 1)
    end
    -- Blizzard's picture has a wide empty edge, the flat one has none.
    box:SetWidth(flat and size - 8 or size)
    box:SetHeight(flat and size - 8 or size)
    check:SetWidth(flat and size - 10 or size)
    check:SetHeight(flat and size - 10 or size)
    if style.on or flat then check:Show() else check:Hide() end
    -- Blizzard's empty box is black on black: a grey edge around its visible part.
    style.rim:SetWidth(size * 0.75)
    style.rim:SetHeight(size * 0.75)
    if flat then style.rim:Hide() else style.rim:Show() end
end

local function leftText(frame, left, right)
    local text = frame:GetFontString()
    text:ClearAllPoints()
    text:SetPoint("LEFT", frame, "LEFT", left, 0)
    text:SetPoint("RIGHT", frame, "RIGHT", right, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
end

-- ns.asSwitch makes a button a check box with its text beside it (FR-RL-091);
-- ns.setSwitch(button, on, lit) ticks it, and `lit` also colours it like the next step.
function ns.asSwitch(button, size)
    ns.style(button, "switch")
    local style = frames[button]
    style.boxSize = size or 20
    style.box, style.check = button:CreateTexture(nil, "ARTWORK"), button:CreateTexture(nil, "OVERLAY")
    style.box:SetPoint("CENTER", button, "LEFT", style.boxSize / 2, 0)
    style.rim = button:CreateTexture(nil, "BORDER")
    style.rim:SetTexture(WHITE)
    style.rim:SetVertexColor(0.55, 0.55, 0.55, 1)
    style.rim:SetPoint("CENTER", style.box, "CENTER", 0, 0)
    style.check:SetPoint("CENTER", style.box, "CENTER", 0, 0)
    leftText(button, style.boxSize, -3)
    paintBox(button, style)
end
function ns.setSwitch(button, on, lit)
    local style = frames[button]
    style.on = on and true or false
    paintBox(button, style)
    ns.tone(button, on and lit and "primary" or nil)
end
function ns.switchedOn(button) return frames[button].on end

local function paintArrow(style)
    local flat = look.art.box == "flat"
    style.arrow:SetDesaturated(flat)
    if flat then style.arrow:SetVertexColor(0.31, 0.66, 1.00, 1) else style.arrow:SetVertexColor(1, 1, 1, 1) end
end

-- ns.asMenu makes a button a drop-down: its text on the left, an arrow on the right (FR-RL-091).
function ns.asMenu(button)
    ns.style(button, "menu")
    local style = frames[button]
    style.arrow = button:CreateTexture(nil, "ARTWORK")
    style.arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    style.arrow:SetWidth(16)
    style.arrow:SetHeight(16)
    style.arrow:SetPoint("RIGHT", button, "RIGHT", -1, 0)
    leftText(button, 5, -17)
    paintArrow(style)
end

-- ns.divider: a thin line across a panel, `y` below its top edge.
function ns.divider(panel, y)
    local line = panel:CreateTexture(nil, "BORDER")
    line:SetTexture(WHITE)
    line:SetVertexColor(1, 1, 1, 0.10)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, y)
    line:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
end

local function paintEdit(box, style)
    local flat = look.art.flatEdit
    if flat and not style.fill then
        style.edge, style.fill = box:CreateTexture(nil, "BACKGROUND"), box:CreateTexture(nil, "BORDER")
        style.edge:SetTexture(WHITE)
        style.edge:SetVertexColor(0.26, 0.26, 0.26, 1)
        style.edge:SetPoint("TOPLEFT", box, "TOPLEFT", -5, -1)
        style.edge:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 1)
        style.fill:SetTexture(WHITE)
        style.fill:SetVertexColor(0.04, 0.04, 0.04, 1)
        style.fill:SetPoint("TOPLEFT", style.edge, "TOPLEFT", 1, -1)
        style.fill:SetPoint("BOTTOMRIGHT", style.edge, "BOTTOMRIGHT", -1, 1)
    end
    for _, texture in ipairs(style.own) do if flat then texture:Hide() else texture:Show() end end
    if style.fill then
        if flat then style.edge:Show() style.fill:Show() else style.edge:Hide() style.fill:Hide() end
    end
end

-- ns.inputBox: a one-line text field.
function ns.inputBox(name, parent)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    local own = {}   -- InputBoxTemplate's three textures
    for _, region in ipairs({ box:GetRegions() }) do
        if region:GetObjectType() == "Texture" then table.insert(own, region) end
    end
    edits[box] = { own = own }
    paintEdit(box, edits[box])
    return box
end

---------------------------------------------------------------------------
-- Switching
---------------------------------------------------------------------------
local looks = {}
ns.looks = looks

-- looks.follow(fn) runs fn(art) now and after every switch.
function looks.follow(fn)
    table.insert(follow, fn)
    fn(look.art)
end

function looks.current() return current end
function looks.caption(id)
    return ({ blue = L["BLUE"], elvui = "ELVUI", classic = L["CLASSIC"] })[id]
end
function looks.choices()
    local out = {}
    for _, id in ipairs(ORDER) do table.insert(out, { value = id, caption = looks.caption(id) }) end
    return out
end

-- looks.set draws everything in another look and saves it for the account;
-- false for a look that does not exist.
function looks.set(id)
    if not LOOKS[id or ""] then return false end
    ns.ensureDatabase().look = id ~= "blue" and id or nil
    if id == current then return true end
    current, look = id, LOOKS[id]
    for text, style in pairs(texts) do
        if style.size then text:SetFont(look.font or STANDARD_TEXT_FONT, style.size) end
        if style.role then ns.color(text, style.role) end
    end
    for frame, style in pairs(frames) do
        paint(frame, style)
        if style.box then paintBox(frame, style) end
        if style.arrow then paintArrow(style) end
    end
    for box, style in pairs(edits) do paintEdit(box, style) end
    for _, fn in ipairs(follow) do fn(look.art) end
    ns.ui.refresh()
    return true
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    -- A saved look this version does not know: the default.
    if not looks.set(ns.ensureDatabase().look or "blue") then looks.set("blue") end
end)
