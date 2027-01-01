-- FR-RL-092 (wow-addons#47): the DESIGN menu switches between three looks. Each
-- look is checked on every tab with a full raid, long names and real lists, in
-- both languages; the drawings are in .forge-runs/sketches.
local NAMES = {
    "Test", "Schattenherz", "Morgenröte", "Eisenfaust", "Lichtbringer", "Donnerhuf", "Nachtfalke",
    "Feuerherz", "Sturmwind", "Blutmond", "Grimmbart", "Silberpfeil", "Frostbeule", "Dunkelwald",
    "Kriegsschrei", "Heiligenlied", "Steinhaut", "Waldläuferin", "Zornesglut", "Mondsichel",
    "Knochenmann", "Seelenfänger", "Glutfaust", "Runenwächter", "Elfenstaub",
}
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ITEMS = { [50415] = "Bryntroll, der Knochenarbiter", [50416] = "Schulterschutz des unerschütterlichen Wächters",
    [50419] = "Halskette der gefallenen Sterne", [52027] = "Weiheabzeichen des Eroberers" }
local function linkOf(id) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. ITEMS[id] .. "]|h|r" end
local LOOKS = { "blue", "elvui", "classic" }
local TABS = { "RaidLedgerTabButtonLoot", "RaidLedgerTabButtonAwards", "RaidLedgerTabButtonTally", "RaidLedgerTabButtonHistory",
    "RaidLedgerTabButtonLog", "RaidLedgerRaidButton", "RaidLedgerRulesButton", "RaidLedgerSettingsButton" }

before_load(function()
    forge.unit("player", { name = "Test" })
    for id, name in pairs(ITEMS) do forge.item(id, { name = name, link = linkOf(id), quality = 4 }) end
end)

local function db() return forge.saved("RaidLedgerDB") end
local function text(name) return forge.english(forge.text(name)) end
local function backdrop(frame) return (forge.frame(frame):GetBackdrop() or {}).edgeFile end
local function shows(frame, file)
    for _, region in ipairs({ forge.frame(frame):GetRegions() }) do
        if region:GetObjectType() == "Texture" and region:IsShown() and region:GetTexture() == file then return true end
    end
    return false
end
-- issues: what overlaps or sticks out. Blizzard's title plate sits on the
-- window's upper edge, so the title alone may stick out there, only in CLASSIC.
local function issues(id, frame)
    local out = {}
    for _, issue in ipairs(forge.layoutIssues(frame)) do
        if not (id == "classic" and string.find(issue, 'FontString "RaidLedger" sticks out of RaidLedgerFrame', 1, true)) then
            table.insert(out, issue)
        end
    end
    return out
end
local function pick(entry)
    forge.click("RaidLedgerSettingsButton")
    forge.click("RaidLedgerDesign")
    forge.click("RaidLedgerNameMenu" .. entry)
end

-- places: where every visible named frame of the window is.
local function places()
    local out = {}
    -- The grip alone moves: in CLASSIC the border is wider.
    local function walk(frame)
        for _, child in ipairs({ frame:GetChildren() }) do
            if child:IsVisible() then
                if child:GetName() and child ~= RaidLedgerResize then
                    out[child:GetName()] = string.format("%.1f %.1f %.1f %.1f", child:GetLeft() or -1, child:GetTop() or -1,
                        child:GetWidth(), child:GetHeight())
                end
                if child.GetChildren then walk(child) end   -- a texture or a text has no children
            end
        end
    end
    walk(RaidLedgerFrame)
    return out
end

test("FR-RL-092 AC-01 without a choice RaidLedger looks as before", function()
    forge.frame("RaidLedgerFrame"):Show()
    expect(db().look).toBeNil()
    local r, g, b = RaidLedgerFrame:GetBackdropColor()
    expect({ r, g, b }).toEqual({ 0.018, 0.031, 0.055 })
    expect(backdrop("RaidLedgerFrame")).toBe("Interface\\Tooltips\\UI-Tooltip-Border")
end)

test("FR-RL-092 AC-02 DESIGN is the last line of the settings and lists the three looks", function()
    forge.click("RaidLedgerSettingsButton")
    expect(text("RaidLedgerDesign")).toBe("LOOK: BLUE")
    for _, name in ipairs({ "RaidLedgerMinimapToggle", "RaidLedgerLootButtonOption", "RaidLedgerScaleUp", "RaidLedgerSync" }) do
        expect(forge.frame(name):GetBottom() > RaidLedgerDesign:GetTop()).toBe(true)
    end
    forge.click("RaidLedgerDesign")
    expect(text("RaidLedgerNameMenu1Text")).toBe("BLUE")
    expect(text("RaidLedgerNameMenu2Text")).toBe("ELVUI")
    expect(text("RaidLedgerNameMenu3Text")).toBe("CLASSIC")
    expect("RaidLedgerNameMenu4").toBeHidden()
    forge.click("RaidLedgerDesign")
end)

test("FR-RL-092 AC-03 a full raid fits every tab in every look, and nothing moves", function()
    local members = {}
    for i, name in ipairs(NAMES) do
        members[i] = { name = name, subgroup = math.ceil(i / 5), classToken = CLASSES[(i - 1) % 10 + 1], rank = i == 1 and 2 or 0 }
    end
    forge.raid(members)
    forge.leader(true)
    forge.masterLoot(NAMES)
    forge.slash("/ledger newraid confirm")
    forge.click("RaidLedgerTabButtonLoot")
    forge.openLoot({ { id = 50419 } })
    forge.slash("/ledger start")
    forge.roll(NAMES[2], 88)
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.25)
    forge.closeLoot()
    forge.openLoot({ { id = 50415 }, { id = 50416 }, { id = 52027 }, { id = 52027 } })
    forge.slash("/ledger start")
    for i = 2, 10 do forge.roll(NAMES[i], 10 * i - 7) end
    forge.advance(35, 0.25)
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardLine1")
    local language = GetLocale()
    local before = {}
    for number, id in ipairs(LOOKS) do
        pick(number)
        expect(db().look).toBe(id ~= "blue" and id or nil)
        for _, tab in ipairs(TABS) do
            forge.click(tab)
            expect({ id, tab, issues(id, RaidLedgerFrame) }).toEqual({ id, tab, {} })
            local now = places()
            before[tab] = before[tab] or now
            expect(now).toEqual(before[tab])
            forge.sketch("look-" .. id .. "-" .. string.gsub(tab, "RaidLedger", "") .. "-" .. language, RaidLedgerFrame)
        end
        forge.click("RaidLedgerDesign")
        expect({ id, forge.layoutIssues(RaidLedgerNameMenu) }).toEqual({ id, {} })
        forge.click("RaidLedgerDesign")
    end
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-092 AC-04 a switch redraws the open window at once, and back", function()
    pick(2)
    expect(text("RaidLedgerDesign")).toBe("LOOK: ELVUI")
    expect(backdrop("RaidLedgerFrame")).toBe("Interface\\Buttons\\WHITE8X8")
    expect(shows("RaidLedgerRollSeconds", "Interface\\Buttons\\WHITE8X8")).toBe(true)
    pick(3)
    expect(text("RaidLedgerDesign")).toBe("LOOK: CLASSIC")
    expect(backdrop("RaidLedgerFrame")).toBe("Interface\\DialogFrame\\UI-DialogBox-Border")
    expect(shows("RaidLedgerFrame", "Interface\\DialogFrame\\UI-DialogBox-Header")).toBe(true)
    expect(shows("RaidLedgerSync", "Interface\\Buttons\\UI-Panel-Button-Up")).toBe(true)
    expect(shows("RaidLedgerSettingsButton", "Interface\\OptionsFrame\\UI-OptionsFrame-ActiveTab")).toBe(true)
    expect(shows("RaidLedgerTabButtonLoot", "Interface\\OptionsFrame\\UI-OptionsFrame-InActiveTab")).toBe(true)
    expect(shows("RaidLedgerRollSeconds", "Interface\\Buttons\\WHITE8X8")).toBe(false)
    expect(shows("RaidLedgerMinimapToggle", "Interface\\Buttons\\UI-CheckBox-Check")).toBe(true)
    forge.click("RaidLedgerMinimapToggle")
    expect(shows("RaidLedgerMinimapToggle", "Interface\\Buttons\\UI-CheckBox-Check")).toBe(false)
    forge.click("RaidLedgerMinimapToggle")
    pick(1)
    expect(text("RaidLedgerDesign")).toBe("LOOK: BLUE")
    expect(backdrop("RaidLedgerSync")).toBe("Interface\\Tooltips\\UI-Tooltip-Border")
    expect(shows("RaidLedgerSync", "Interface\\Buttons\\UI-Panel-Button-Up")).toBe(false)
    expect(shows("RaidLedgerFrame", "Interface\\DialogFrame\\UI-DialogBox-Header")).toBe(false)
    local r, g, b = RaidLedgerSync:GetBackdropColor()
    expect({ r, g, b }).toEqual({ 0.08, 0.25, 0.34 })
end)

test("FR-RL-092 AC-07 a small window hides what is behind it, and rows stay readable", function()
    local function light(r, g, b)
        local function part(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * part(r) + 0.7152 * part(g) + 0.0722 * part(b)
    end
    pick(3)
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerAddItemOpen")
    -- Blizzard's dialog background is see-through; the chat frame's is solid.
    expect(RaidLedgerAddItem:GetBackdrop().bgFile).toBe("Interface\\ChatFrame\\ChatFrameBackground")
    local _, _, _, opacity = RaidLedgerAddItem:GetBackdropColor()
    expect(opacity).toBe(1)
    forge.click("RaidLedgerAddItemOpen")
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardLine1")
    local row = forge.frame("RaidLedgerAwardLine1")
    while row and not row:GetBackdrop() do row = row:GetParent() end
    local r, g, b = row:GetBackdropColor()
    expect((light(0.64, 0.21, 0.93) + 0.05) / (light(r, g, b) + 0.05) >= 3).toBe(true)
end)

test("FR-RL-092 AC-07 an empty check box has a visible edge in every look", function()
    for number, id in ipairs(LOOKS) do
        pick(number)
        expect({ id, shows("RaidLedgerBench", "Interface\\Buttons\\WHITE8X8") }).toEqual({ id, true })
    end
end)

test("FR-RL-092 AC-05 class and item colours are the same in every look", function()
    for number in ipairs(LOOKS) do
        pick(number)
        forge.click("RaidLedgerTabButtonTally")
        local row = forge.frame("RaidLedgerTallyRow1")
        local class
        for i, name in ipairs(NAMES) do
            if name == row.playerName then class = RAID_CLASS_COLORS[CLASSES[(i - 1) % 10 + 1]] end
        end
        local r, g, b = row.text:GetTextColor()
        expect({ r, g, b }).toEqual({ class.r, class.g, class.b })
        forge.click("RaidLedgerTabButtonAwards")
        expect(forge.text("RaidLedgerAwardLine1")).toContain("|cffa335ee")
    end
end)

test("FR-RL-092 AC-06 /ledger look sets a look too and refuses an unknown one", function()
    forge.slash("/ledger look classic")
    expect(db().look).toBe("classic")
    forge.slash("/ledger look pink")
    expect(db().look).toBe("classic")
    expect(forge.english(forge.chat()[#forge.chat()])).toContain("usage: /ledger look blue|elvui|classic")
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-092 AC-06 the test mode's line fits beside the title in every look", function()
    forge.raid({})
    forge.slash("/ledger test")
    for number, id in ipairs(LOOKS) do
        pick(number)
        expect({ id, issues(id, RaidLedgerFrame) }).toEqual({ id, {} })
        -- CLASSIC's title plate is 128 wide in the middle of the upper edge.
        expect(RaidLedgerTestRolls:GetRight() < RaidLedgerFrame:GetLeft() + RaidLedgerFrame:GetWidth() / 2 - 64).toBe(true)
    end
    forge.slash("/ledger test off")
end)

-- Found live on 2026-12-31 (run 7c335883b6b0): Blizzard's tab picture is empty
-- for 8 px at each side, so a long caption ran over the drawn edge.
test("FR-RL-092 AC-08 a CLASSIC tab's drawn edge stays clear of its caption", function()
    pick(3)
    for _, name in ipairs(TABS) do
        local button, left, right = forge.frame(name), nil, nil
        for _, region in ipairs({ button:GetRegions() }) do
            if region:GetObjectType() == "Texture" and region:IsShown()
                and string.find(region:GetTexture() or "", "UI-OptionsFrame-", 1, true) then
                left = math.min(left or region:GetLeft(), region:GetLeft())
                right = math.max(right or region:GetRight(), region:GetRight())
            end
        end
        local half = (button:GetTextWidth()) / 2
        local middle = (button:GetLeft() + button:GetRight()) / 2
        expect({ name, middle - half - (left + 8) >= 4, (right - 8) - (middle + half) >= 4 }).toEqual({ name, true, true })
    end
    pick(1)
end)
