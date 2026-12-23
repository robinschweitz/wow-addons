-- SPDX-License-Identifier: GPL-2.0-only
-- FR-RW-012: a roll chosen in advance for an item in OPEN (robinschweitz/wow-addons#18).
-- A click on an OPEN row opens a small menu; the choice holds for the item ID in the
-- followed raid and is rolled when a ledger starts the roll (RaidWishlist.lua onRollStart).
local _, ns = ...
local L = ns.L
local wl = ns.wl

local MAX_POINTS = 50
local FOCUS_ROLLS = 2      -- focus wins per player and raid (RaidLedger FR-RL-073)
local preselect = {}
ns.preselect = preselect

-- choices: the character's choices for the followed raid; a new raid has none.
local function choices()
    local db, char = wl.ensureDatabase()
    local session = db.raid.session or ""
    if not char.preselect or char.preselect.session ~= session then
        char.preselect = { session = session, items = {} }
    end
    return char.preselect.items
end

local function mode() return wl.ensureDatabase().raid.mode or "e" end

-- focusWins: items this player won with a focus roll in the followed raid.
local function focusWins()
    local n = 0
    for _, award in ipairs(ns.awards.sortedAwards()) do
        if award.spec == "fr" and award.state ~= "deleted" and wl.isPlayer(ns.awards.awardOwner(award)) then n = n + 1 end
    end
    return n
end

-- allowed: does a choice count in roll mode `m`?
local function allowed(kind, m)
    if kind == "ms" or kind == "os" then return true end
    if kind == "enh" then return m == "e" end
    if kind == "fr" then return m == "f" and focusWins() < FOCUS_ROLLS end
    return false
end

local function range(choice)
    if choice.kind == "os" then return 1, 99 end
    if choice.kind == "enh" then return 1 + choice.points, 100 + choice.points end
    if choice.kind == "fr" then return 101, 200 end
    return 1, 100
end

-- preselect.label: the row's text for the choice, in words (never colour alone).
function preselect.label(itemID)
    local choice = choices()[itemID]
    if not choice then return "" end
    -- Without rolls by themselves the choice only prepares the prompt (FR-RW-014): PICK, not AUTO.
    local auto = ns.autoRollAllowed
    if choice.kind == "os" then return auto and L["AUTO OS"] or L["PICK OS"] end
    if choice.kind == "fr" then return auto and L["AUTO FOCUS"] or L["PICK FOCUS"] end
    if choice.kind == "enh" then
        local low, high = range(choice)
        return string.format(auto and L["AUTO MS %d-%d"] or L["PICK MS %d-%d"], low, high)
    end
    return auto and L["AUTO MS"] or L["PICK MS"]
end

-- preselect.entryFor: the roll to make for `itemID` in roll mode `m`, or nil.
-- A choice the mode does not allow is not rolled, and the player is told.
function preselect.entryFor(itemID, m)
    local choice = choices()[itemID]
    if not choice then return nil end
    if not allowed(choice.kind, m) then
        wl.status:SetText(L["Your choice for this item does not count in this raid's roll mode."])
        return nil
    end
    local low, high = range(choice)
    local label = choice.kind == "fr" and string.format(L["FOCUS %d-%d"], low, high)
        or string.format(choice.kind == "os" and "OS %d-%d" or "MS %d-%d", low, high)
    return { itemID = itemID, low = low, high = high, label = label, chosen = true, priority = 0, note = "" }
end

---------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------
-- On UIParent like a drop-down: it lies over the list on purpose.
local menu = CreateFrame("Frame", "RaidWishlistPreselect", UIParent)
menu:SetWidth(172)
menu:SetFrameStrata("DIALOG")
menu:SetToplevel(true)
menu:EnableMouse(true)
menu:SetPoint("TOPRIGHT", wl.window, "TOPRIGHT", -14, -78)
wl.makeBackdrop(menu, "pane", 0.99)
menu:Hide()
wl.openPane:HookScript("OnHide", function() menu:Hide() end)   -- the menu belongs to OPEN

local title = wl.label(menu, "GameFontNormalSmall", 10, {1.00, 0.82, 0.32}, "RaidWishlistPreselectTitle")
title:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -9)
title:SetPoint("RIGHT", menu, "RIGHT", -10, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)
title:SetText(L["ROLL AUTOMATICALLY"])

local OPTIONS = {
    { "None", L["NONE"] }, { "MS", L["MAIN SPEC 1-100"] }, { "OS", L["OFF SPEC 1-99"] },
    { "Enhanced", L["ENHANCED ..."] }, { "Focus", L["FOCUS 101-200"] },
}
local KINDS = { MS = "ms", OS = "os", Enhanced = "enh", Focus = "fr" }
local buttons = {}
for _, option in ipairs(OPTIONS) do
    local button = wl.flatButton(menu, "RaidWishlistPreselect" .. option[1], option[2], 152, 20)
    button.option = option[1]
    buttons[option[1]] = button
end

local pointsLabel = wl.label(menu, "GameFontNormalSmall", 10, "soft")
pointsLabel:SetText(L["Points (1-50)"])
local points = CreateFrame("EditBox", "RaidWishlistPreselectPoints", menu, "InputBoxTemplate")
points:SetWidth(40)
points:SetHeight(20)
points:SetAutoFocus(false)
points:SetNumeric(true)
points:SetMaxLetters(2)
local setButton = wl.flatButton(menu, "RaidWishlistPreselectSet", L["SET"], 60, 20)
local hint = wl.label(menu, "GameFontNormalSmall", 9, "faint", "RaidWishlistPreselectHint")
hint:SetPoint("LEFT", menu, "LEFT", 10, 0)
hint:SetPoint("RIGHT", menu, "RIGHT", -10, 0)
hint:SetJustifyH("LEFT")
hint:SetWordWrap(false)

-- layout stacks the offered buttons and, while enhanced is being set, the points row.
local function layout(askPoints)
    local m, y = mode(), -26
    for _, option in ipairs(OPTIONS) do
        local button = buttons[option[1]]
        local kind = KINDS[option[1]]
        if not kind or allowed(kind, m) then
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y)
            button:Show()
            y = y - 22
        else
            button:Hide()
        end
    end
    if askPoints then
        pointsLabel:ClearAllPoints()
        pointsLabel:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y - 8)
        points:ClearAllPoints()
        points:SetPoint("TOPLEFT", menu, "TOPLEFT", 82, y - 3)
        setButton:ClearAllPoints()
        setButton:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -10, y - 3)
        pointsLabel:Show()
        points:Show()
        setButton:Show()
        y = y - 26
    else
        pointsLabel:Hide()
        points:Hide()
        setButton:Hide()
        points:ClearFocus()
    end
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y - 4)
    hint:SetPoint("RIGHT", menu, "RIGHT", -10, 0)
    menu:SetHeight(-y + 20)
end

local function choose(kind, value)
    local list = choices()
    list[menu.itemID] = kind and { kind = kind, points = value } or nil
    menu:Hide()
    wl.refresh()
end

for name, button in pairs(buttons) do
    button:SetScript("OnClick", function()
        if name == "None" then return choose(nil) end
        if name == "Enhanced" then
            local _, char = wl.ensureDatabase()
            local current = choices()[menu.itemID]
            local prefill = current and current.kind == "enh" and current.points or ns.rollRange.enhancedPoints(char)
            points:SetText(prefill and prefill > 0 and tostring(prefill) or "")
            hint:SetText("")
            layout(true)
            return
        end
        choose(KINDS[name])
    end)
end

setButton:SetScript("OnClick", function()
    local value = tonumber(points:GetText())
    if not value or value < 1 or value > MAX_POINTS or value ~= math.floor(value) then
        hint:SetText(L["Points must be 1-50."])
        return
    end
    points:ClearFocus()
    choose("enh", value)
end)
points:SetScript("OnEnterPressed", function() setButton:Click() end)
points:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

-- preselect.onRowClick: a click on an OPEN row opens the menu for its item;
-- a second click on the same row closes it.
function preselect.onRowClick(row)
    if not row.open then return end
    if menu:IsShown() and menu.itemID == row.open.itemID and menu.row == row then
        menu:Hide()
        return
    end
    menu.itemID, menu.row = row.open.itemID, row
    hint:SetText("")
    layout(false)
    menu:Show()
    menu:Raise()
end

-- Addon Forge's test bridge (test client only) may observe and click the menu.
local bridge = CreateFrame("Frame")
bridge:RegisterEvent("PLAYER_LOGIN")
bridge:SetScript("OnEvent", function()
    if not (ForgeTestBridge and ForgeTestBridge.RegisterFrame) then return end
    ForgeTestBridge:RegisterFrame("RaidWishlistPreselect", menu)
    for _, option in ipairs(OPTIONS) do
        ForgeTestBridge:RegisterFrame("RaidWishlistPreselect" .. option[1], buttons[option[1]])
    end
    ForgeTestBridge:RegisterFrame("RaidWishlistPreselectPoints", points)
    ForgeTestBridge:RegisterFrame("RaidWishlistPreselectSet", setButton)
    ForgeTestBridge:RegisterFrame("RaidWishlistOpen1Auto", _G.RaidWishlistOpen1Auto)
end)
