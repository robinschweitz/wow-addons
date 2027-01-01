-- RaidLedger name menu (FR-RL-061) and raid picker (FR-RL-062): a small drop-down list of the group's
-- members for every box that takes a player name - the recipient in BEUTE
-- and VERGABEN, the holder of an item added by hand, and an item rule's
-- player. A ▼ button inside the box's right edge opens it below the box; a
-- click on a name writes it into the box. Typing still works, so players
-- outside the group can be named too.
-- Blizzard's UIDropDownMenu is not used: it holds at most 32 entries (a raid
-- has 40) and the offline emulator does not model it.
-- The same list serves the drop-downs with fixed choices (ns.choiceButton,
-- FR-RL-091): one entry per choice, the current one with a check mark.
-- The raid picker shows the whole raid by group, like ALLE and WÄHLEN in
-- BEUTE, for the boxes outside BEUTE (a second button beside the ▼).
local _, ns = ...
local L = ns.L

local ROWS, ROW_HEIGHT, WIDTH = 12, 16, 160

-- Above the ledger and all its windows (raid feedback 2026-12-04: the list
-- was hidden behind the item rules, also with FULLSCREEN_DIALOG). bringToFront
-- sets it again on every open, since the client may move a frame's level.
local menu = CreateFrame("Frame", "RaidLedgerNameMenu", UIParent)
local function bringToFront(frame)
    frame:SetFrameStrata("TOOLTIP")
    frame:SetFrameLevel(100)
    frame:Raise()
end
bringToFront(menu)
menu:SetWidth(WIDTH)
menu:SetClampedToScreen(true)
ns.style(menu, "popup")
menu:EnableMouse(true)
menu:EnableMouseWheel(true)
menu:Hide()

local names, offset = {}, 0

local rows = {}
for i = 1, ROWS do
    local row = CreateFrame("Button", "RaidLedgerNameMenu" .. i, menu)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (i - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT", menu, "RIGHT", -4, 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.text = ns.label(row, "GameFontNormalSmall", 10, nil, "RaidLedgerNameMenu" .. i .. "Text")
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    row.mark:SetWidth(16)
    row.mark:SetHeight(16)
    row.mark:SetPoint("LEFT", row, "LEFT", 1, 0)
    row.mark:Hide()
    row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        local box, pick = menu.box, menu.pick
        menu:Hide()
        if menu.choices then
            pick(self.value)
        elseif pick then
            pick(self.name)
        elseif box and self.name then
            box:SetText(self.name)
            box:ClearFocus()
        end
    end)
    rows[i] = row
end

local empty = ns.label(menu, "GameFontNormalSmall", 10, "faint", "RaidLedgerNameMenuEmpty")
empty:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -6)
empty:SetText(L["Nobody in the group."])

local function draw()
    offset = math.max(0, math.min(offset, table.getn(names) - ROWS))
    for i, row in ipairs(rows) do
        local member = names[i + offset]
        row.name, row.value = member and member.name, member and member.value
        if member then
            row.text:SetText(member.name or member.caption)
            local color = member.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.class]
            local chosen = menu.choices and member.value == menu.value
            if color then row.text:SetTextColor(color.r, color.g, color.b) else ns.color(row.text, chosen and "accent" or "text") end
            if chosen then row.mark:Show() else row.mark:Hide() end
            row:Show()
        else
            row:Hide()
        end
    end
    local shown = math.max(1, math.min(ROWS, table.getn(names)))
    menu:SetHeight(shown * ROW_HEIGHT + 8)
    if names[1] then empty:Hide() else empty:Show() end
end

menu:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta
    draw()
end)

local picker   -- the raid picker (below); only one of the two is open at a time

-- open shows `list` below `box`; a second click on the same box closes it again.
local ruler = ns.label(menu, "GameFontNormalSmall", 10, "text")   -- measures the choices
ruler:Hide()
local function open(box, list, pick, choices, value)
    picker:Hide()
    if menu:IsShown() and menu.box == box then
        menu:Hide()
        return
    end
    names, offset = list, 0
    menu.box, menu.pick, menu.choices, menu.value = box, pick, choices, value
    local width = WIDTH
    for _, choice in ipairs(choices and list or {}) do
        ruler:SetText(choice.caption)
        width = math.max(width, math.ceil(ruler:GetStringWidth()) + 34)
    end
    menu:SetWidth(width)
    for _, row in ipairs(rows) do row.text:SetPoint("LEFT", row, "LEFT", choices and 19 or 4, 0) end
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", box, "BOTTOMLEFT", choices and 0 or -6, -2)
    draw()
    menu:Show()
    bringToFront(menu)
end

-- ns.openNameMenu shows the group's members below `box` (a second click on
-- the same box's button closes it again). `caption` and `pick` serve a
-- button instead of a box: `caption` is a first entry without a name, and
-- pick(name or nil) gets the choice (the raid's master looter, FR-RL-086).
function ns.openNameMenu(box, caption, pick)
    local list = {}
    for _, member in ipairs(ns.members()) do table.insert(list, member) end
    table.sort(list, function(a, b) return ns.lower(a.name) < ns.lower(b.name) end)
    if caption then table.insert(list, 1, { caption = caption }) end
    open(box, list, pick)
end

-- ns.choiceButton makes `button` a drop-down (FR-RL-091): `choices` are its
-- entries ({ value, caption }), get() is the current value and pick(value)
-- takes a new one. allowed() may refuse to open it (and say why).
function ns.choiceButton(button, choices, get, pick, allowed)
    ns.asMenu(button)
    button:SetScript("OnClick", function(self)
        if allowed and not allowed() then return end
        open(self, choices, pick, true, get())
    end)
    button:HookScript("OnHide", function(self) ns.closeNameMenu(self) end)
end

---------------------------------------------------------------------------
-- Raid picker (FR-RL-062): one column per raid group that has members.
---------------------------------------------------------------------------
local GROUPS, PER_GROUP, COLUMN, CELL = 8, 5, 96, 16
picker = CreateFrame("Frame", "RaidLedgerRaidPicker", UIParent)
bringToFront(picker)
picker:SetClampedToScreen(true)
ns.style(picker, "popup")
picker:EnableMouse(true)
picker:Hide()
local caption = ns.label(picker, "GameFontNormalSmall", 10, "strong", "RaidLedgerRaidPickerCaption")
caption:SetPoint("TOPLEFT", picker, "TOPLEFT", 8, -6)
caption:SetText(L["Pick a player:"])
local columns = {}
for g = 1, GROUPS do
    local column = { cells = {} }
    column.heading = ns.label(picker, "GameFontNormalSmall", 9, "heading", "RaidLedgerRaidPickerGroup" .. g)
    column.heading:SetText(string.format(L["GROUP %d"], g))
    for r = 1, PER_GROUP do
        local cell = CreateFrame("Button", "RaidLedgerRaidPicker" .. g .. "_" .. r, picker)
        cell:SetWidth(COLUMN - 6)
        cell:SetHeight(CELL)
        cell:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        cell.text = ns.label(cell, "GameFontNormalSmall", 10, nil, "RaidLedgerRaidPicker" .. g .. "_" .. r .. "Text")
        cell.text:SetPoint("LEFT", cell, "LEFT", 2, 0)
        cell.text:SetPoint("RIGHT", cell, "RIGHT", -2, 0)
        cell.text:SetJustifyH("LEFT")
        cell.text:SetWordWrap(false)
        cell:SetScript("OnClick", function(self)
            local box = picker.box
            picker:Hide()
            if box and self.name then
                box:SetText(self.name)
                box:ClearFocus()
            end
        end)
        column.cells[r] = cell
    end
    columns[g] = column
end

-- ns.openRaidPicker shows the raid by group below `box` (a second click on
-- the same box's button closes it again).
function ns.openRaidPicker(box)
    menu:Hide()
    if picker:IsShown() and picker.box == box then
        picker:Hide()
        return
    end
    local byGroup = {}
    for _, member in ipairs(ns.members()) do
        local g = math.max(1, math.min(GROUPS, member.group or 1))
        byGroup[g] = byGroup[g] or {}
        table.insert(byGroup[g], member)
    end
    local x, rows = 8, 1
    for g, column in ipairs(columns) do
        local members = byGroup[g]
        if members then
            column.heading:ClearAllPoints()
            column.heading:SetPoint("TOPLEFT", picker, "TOPLEFT", x + 2, -22)
            column.heading:Show()
            rows = math.max(rows, math.min(PER_GROUP, table.getn(members)))
        else
            column.heading:Hide()
        end
        for r, cell in ipairs(column.cells) do
            local member = members and members[r]
            cell.name = member and member.name
            if member then
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", picker, "TOPLEFT", x, -36 - (r - 1) * CELL)
                cell.text:SetText(member.name)
                local color = member.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.class]
                if color then cell.text:SetTextColor(color.r, color.g, color.b) else ns.color(cell.text, "text") end
                cell:Show()
            else
                cell:Hide()
            end
        end
        if members then x = x + COLUMN end
    end
    picker:SetWidth(math.max(160, x + 2))
    picker:SetHeight(44 + rows * CELL)
    picker.box = box
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
    picker:Show()
    bringToFront(picker)
end

function ns.closeNameMenu(box)
    if menu.box == box then menu:Hide() end
end

-- ns.attachNameMenu puts the ▼ button into the right edge of a name box, and
-- with `raidName` the raid picker's button left of it (FR-RL-062).
local attached = {}   -- name -> button, for the test bridge below

function ns.attachNameMenu(box, name, raidName)
    local button = CreateFrame("Button", name, box)
    attached[name] = button
    button:SetWidth(16)
    button:SetHeight(16)
    button:SetPoint("RIGHT", box, "RIGHT", -2, 0)
    button:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    button:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
    button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    button:SetScript("OnClick", function() ns.openNameMenu(box) end)
    box:SetTextInsets(0, raidName and 36 or 18, 0, 0)   -- typed names stop before the buttons
    box:HookScript("OnHide", function()
        if menu.box == box then menu:Hide() end
        if picker.box == box then picker:Hide() end
    end)
    ns.tip(button, L["Pick a member of your group (or type any name)"])
    if raidName then
        local raid = CreateFrame("Button", raidName, box)
        raid:SetWidth(16)
        raid:SetHeight(16)
        raid:SetPoint("RIGHT", button, "LEFT", -2, 0)
        raid:SetNormalTexture("Interface\\Icons\\Spell_Holy_PrayerofSpirit")
        raid:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
        raid:SetScript("OnClick", function() ns.openRaidPicker(box) end)
        attached[raidName] = raid
        ns.tip(raid, L["Pick a player from the whole raid, by group"])
    end
    return button
end

-- Addon Forge's test bridge (test client only) may click the menus and read
-- their rows, so live plans can pick a name from them (FR-RL-061, FR-RL-062).
local bridgeEvents = CreateFrame("Frame")
bridgeEvents:RegisterEvent("PLAYER_LOGIN")
bridgeEvents:SetScript("OnEvent", function()
    if not (ForgeTestBridge and ForgeTestBridge.RegisterFrame) then return end
    ForgeTestBridge:RegisterFrame("RaidLedgerNameMenu", menu)
    for i, row in ipairs(rows) do
        ForgeTestBridge:RegisterFrame("RaidLedgerNameMenu" .. i, row)
        if row.text then ForgeTestBridge:RegisterFrame("RaidLedgerNameMenu" .. i .. "Text", row.text) end
    end
    for name, button in pairs(attached) do ForgeTestBridge:RegisterFrame(name, button) end
end)
