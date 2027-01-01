-- SPDX-License-Identifier: GPL-2.0-only
-- RaidWishlist's BIS tab (FR-RW-016, wow-addons#59): recommended items for the player's
-- spec, slot by slot, with the raid they drop in, whether the player has them, and a
-- button that puts one on the wishlist. Only a recommendation: an item listed here
-- opens no prompt and is shared with nobody until the player adds it.
-- The lists are in BisLists.lua; this file reaches the window through ns.wl.
local _, ns = ...
local L = ns.L
local wl = ns.wl
local look = ns.look
local EPIC = "|cffa335ee[%s]|r"
local WORN_SLOTS = 19          -- INVSLOT_LAST_EQUIPPED
local SLOT_WIDTH = 84

local _, CLASS = UnitClass("player")
local specs = ns.bisLists[CLASS] or {}
local catalogue = {}           -- item ID -> its catalogue record, for listed items
local shown = {}               -- the rows of the shown list: { itemID, slot = name, choice = place in the slot }
local dirty

-- The player's choices: char.bis = { spec = key or nil (detected), part, size }.
local function choices()
    local _, char = wl.ensureDatabase()
    if type(char.bis) ~= "table" then char.bis = {} end
    return char.bis
end

local function specByKey(key)
    for index, spec in ipairs(specs) do
        if spec[1] == key then return spec, index end
    end
end

-- The talent tree with the most points in the active talent set; nil without points.
-- The druid's Feral tree holds two lists: the first (cat) is shown, a click the other.
local function detected()
    local best, points = nil, 0
    for tree = 1, GetNumTalentTabs() or 0 do
        local _, _, spent = GetTalentTabInfo(tree, false, false, GetActiveTalentGroup())
        if (spent or 0) > points then best, points = tree, spent end
    end
    for _, spec in ipairs(specs) do
        if spec.tree == best then return spec end
    end
end

local function current()
    local chosen = choices()
    local spec = specByKey(chosen.spec)
    return spec or detected(), chosen.part == "bis" and "bis" or "pre", chosen.size == 10 and 10 or 25, spec ~= nil
end

local function record(itemID)
    if not next(catalogue) then
        for _, entry in ipairs(ns.catalogue) do catalogue[entry[1]] = entry end
    end
    return catalogue[itemID]
end

-- The name comes from the catalogue, so a row is never empty for an item the client
-- has not seen yet.
local function itemText(itemID)
    local link = select(2, GetItemInfo(itemID))
    if link then return link end
    local entry = record(itemID)
    return entry and string.format(EPIC, GetLocale() == "deDE" and entry[4] or entry[3]) or wl.itemLink(itemID)
end

-- "ICC 25", "ICC 25 HC" or "RS 10 HC". Everything in a list drops in its size and mode
-- (bis_data.spec.lua); only the raid differs.
local function source(itemID, part, size)
    local entry = record(itemID)
    local raid = entry and string.find(entry[2], "ICC", 1, true) and "ICC" or "RS"
    return raid .. " " .. size .. (part == "bis" and " HC" or "")
end

local function worn()
    local items = {}
    for slot = 1, WORN_SLOTS do
        local id = tonumber(string.match(GetInventoryItemLink("player", slot) or "", "item:(%d+)"))
        if id then items[id] = true end
    end
    return items
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local list = wl.addList("bis", "RaidWishlistBis", function() return "BIS" end,
    { { "source", 56, "soft", "LEFT" }, { "status", 84 } },
    L["No talent points found.\nChoose your spec with the button above."])
list.tabWidth = 48
list.heading:SetText(L["RECOMMENDED"])
list.heading:SetWidth(90)
list.heading:SetJustifyH("LEFT")

local sizeButton = wl.flatButton(list.pane, "RaidWishlistBisSize", "", 64, 18)
sizeButton:SetPoint("TOPRIGHT", list.pane, "TOPRIGHT", -10, -6)
local partButton = wl.flatButton(list.pane, "RaidWishlistBisPart", "", 64, 18)
partButton:SetPoint("RIGHT", sizeButton, "LEFT", -4, 0)
local specButton = wl.flatButton(list.pane, "RaidWishlistBisSpec", "", 190, 18)
specButton:SetPoint("RIGHT", partButton, "LEFT", -4, 0)

-- A row of this tab also names its slot on the left and has the button to add the item.
local function furnish(row)
    if row.add then return end
    row.slotText = look.label(row, "GameFontNormalSmall", 9, "dim", row:GetName() .. "Slot")
    row.slotText:SetPoint("LEFT", row, "LEFT", 5, 0)
    row.slotText:SetWidth(SLOT_WIDTH - 8)
    row.slotText:SetJustifyH("LEFT")
    row.slotText:SetWordWrap(false)
    row:GetFontString():SetPoint("LEFT", row, "LEFT", SLOT_WIDTH, 0)
    row.add = wl.flatButton(row, row:GetName() .. "Add", L["ADD"], 84, 15)
    row.add:SetPoint("RIGHT", row, "RIGHT", -5, 0)
    row.add:SetScript("OnClick", function()
        if row.itemID then wl.addWish(row.itemID) end
    end)
    wl.buttonTip(row.add, L["Put this item on your wishlist (main spec). Only then does a roll on it ask you."])
    row:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        wl.showTooltip(self, "item:" .. self.itemID, self.tip)
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function collect(spec, part, size)
    shown = {}
    for index, items in ipairs(spec and spec[part .. size] or {}) do
        for choice, itemID in ipairs(items) do
            table.insert(shown, { itemID, slot = ns.bisSlots[index], choice = choice })
        end
    end
end

function list.draw()
    dirty = nil
    local spec, part, size, byHand = current()
    collect(spec, part, size)
    specButton:SetText(not spec and L["CHOOSE SPEC"]
        or byHand and L[spec[1]] or string.format(L["%s (detected)"], L[spec[1]]))
    partButton:SetText(part == "bis" and "BIS" or "PRE-BIS")
    sizeButton:SetText(string.format(L["%d PLAYERS"], size))
    wl.place(list, table.getn(shown))
    local has = worn()
    for i, row in ipairs(list.rows) do
        furnish(row)
        local entry = shown[i + list.offset]
        row.itemID = entry and entry[1]
        if entry then
            local itemID = entry[1]
            local status = has[itemID] and L["WORN"] or (GetItemCount(itemID, true) or 0) > 0 and L["OWNED"]
                or wl.findWish(itemID) and L["ON LIST"]
            -- The slot stands on its first item, and on the first row when scrolled.
            row.slotText:SetText((entry.choice == 1 or i == 1) and L[entry.slot] or "")
            row:SetText(itemText(itemID))
            row.columns.source:SetText(source(itemID, part, size))
            row.columns.status:SetText(status or "")
            row.tip = string.format(L["Choice %d for this slot"], entry.choice)
                .. (wl.findWish(itemID) and " - " .. L["ON LIST"] or "")
            if status then row.add:Hide() else row.add:Show() end
            row:Show()
        else
            row:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Switches
---------------------------------------------------------------------------
local function changed()
    list.offset = 0
    list.draw()
end

-- Detected spec, then each spec of the class, then the detected one again.
specButton:SetScript("OnClick", function()
    local chosen = choices()
    local _, index = specByKey(chosen.spec)
    local nextSpec = specs[(index or 0) + 1]
    chosen.spec = nextSpec and nextSpec[1] or nil
    changed()
end)
partButton:SetScript("OnClick", function()
    local chosen = choices()
    chosen.part = chosen.part ~= "bis" and "bis" or nil
    changed()
end)
sizeButton:SetScript("OnClick", function()
    local chosen = choices()
    chosen.size = chosen.size ~= 10 and 10 or nil
    changed()
end)
wl.buttonTip(specButton, L["Click: the next spec of your class. After the last one the tab follows your talents again."])
wl.buttonTip(partButton, L["PRE-BIS: Icecrown Citadel normal. BIS: Icecrown Citadel and Ruby Sanctum heroic."])
wl.buttonTip(sizeButton, L["Items of the 10-player or the 25-player raid"])
wl.buttonTip(list.tab, L["Recommended items for your spec. Nothing here asks you to roll until you add it to your wishlist."])

-- Bags and equipment change in bursts: an open tab is redrawn once per frame.
list.pane:SetScript("OnShow", list.draw)
list.pane:SetScript("OnUpdate", function() if dirty then list.draw() end end)
list.pane:SetScript("OnEvent", function() dirty = true end)
for _, event in ipairs({ "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "BAG_UPDATE",
    "PLAYER_EQUIPMENT_CHANGED" }) do
    list.pane:RegisterEvent(event)
end

-- The live plan clicks the switches and the first row's button.
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
    if not (ForgeTestBridge and ForgeTestBridge.RegisterFrame) then return end
    furnish(list.rows[1])
    ForgeTestBridge:RegisterFrame("RaidWishlistBis1", list.rows[1])
    ForgeTestBridge:RegisterFrame("RaidWishlistBis1Add", list.rows[1].add)
    ForgeTestBridge:RegisterFrame("RaidWishlistBis1Status", list.rows[1].columns.status)
    ForgeTestBridge:RegisterFrame("RaidWishlistBisSpec", specButton)
    ForgeTestBridge:RegisterFrame("RaidWishlistBisPart", partButton)
    ForgeTestBridge:RegisterFrame("RaidWishlistBisSize", sizeButton)
end)
