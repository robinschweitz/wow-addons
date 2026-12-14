-- FR-RL-085 (robinschweitz/wow-addons#29): a hello carries the ledger's raid; the group grid in
-- SETTINGS marks members whose ledger holds another raid than the master looter's, and hovering
-- a member shows their ledger's raid ("unknown" for an older version or a malformed hello).
local START, MINE

before_load(function()
    START = time() - 600
    MINE = "Tester-" .. START
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true, session = MINE, raidID = 77 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    forge.advance(0.5, 0.25)
end

local function when(at) return date(GetLocale() == "deDE" and "%d.%m. %H:%M" or "%m/%d %H:%M", at) end

-- tooltipOf: the tooltip's text (English) while the cell of `name` is hovered.
local function tooltipOf(name)
    for column = 1, 5 do
        for row = 1, 5 do
            local cell = forge.frame("RaidLedgerGroupCell" .. column .. "_" .. row)
            if cell and cell:IsShown() and cell.name == name then
                forge.hover(cell)
                local lines = {}
                for _, l in ipairs(forge.tooltip()) do
                    table.insert(lines, type(l) == "table" and (l.text or l[1] or "") or tostring(l))
                end
                forge.hover(cell, true)
                return forge.english(table.concat(lines, "\n"))
            end
        end
    end
end

test("FR-RL-085 a ledger's hello carries its raid and raid ID", function()
    forge.raid({ "Tester", "Bob", "Cara", "Dave", "Eve" })
    forge.masterLoot({ "Tester", "Bob", "Cara", "Dave", "Eve" })   -- Tester is the master looter
    local from = #forge.addonMessages()
    receive("HQ;Bob", "Bob")                                     -- Bob asks the group for hellos
    forge.advance(10, 0.25)
    local hello
    for i = from + 1, #forge.addonMessages() do
        local m = forge.addonMessages()[i].message
        if string.sub(m, 1, 2) == "H;" then hello = m end
    end
    expect(hello).toBeTruthy()
    expect(string.sub(hello, -string.len(MINE) - 4)).toBe(";" .. MINE .. ";77")
end)

test("FR-RL-085 AC-01 a member on another raid is marked and its tooltip names that raid", function()
    receive("H;2.13.0;0;" .. MINE .. ";77", "Bob")
    receive("H;2.13.0;0;Cara-" .. (START - 86400) .. ";", "Cara")
    receive("H;2.12.0;0", "Dave")
    receive("H;2.13.0;0;|cffff0000Eve|r-1;x", "Eve")
    local before = forge.saved("RaidLedgerDB")
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerSettingsButton")
    expect(forge.findText("! Cara", true)).toBeTruthy()
    expect(forge.findText("! Bob", true)).toBeFalsy()
    expect(tooltipOf("Cara")).toContain("Raid of Cara since " .. when(START - 86400))
    expect(tooltipOf("Cara")).toContain("not on the master looter's raid")
    expect(forge.findText("! 1 not on the master looter's raid", true)).toBeTruthy()
    expect(tooltipOf("Bob")).toContain("Raid of Tester since " .. when(START) .. " (#77)")
    expect(forge.findText("Raid of", true)).toBeFalsy()      -- the grid itself shows only the mark
end)

test("FR-RL-085 AC-02 AC-03 an older or malformed hello shows unknown and is not marked", function()
    expect(tooltipOf("Dave")).toContain("raid unknown")
    expect(tooltipOf("Eve")).toContain("raid unknown")
    expect(forge.findText("! Dave", true)).toBeFalsy()
    expect(forge.findText("! Eve", true)).toBeFalsy()
end)

test("FR-RL-085 AC-04 the grid fits 25 members", function()
    local names = { "Tester" }
    for i = 2, 25 do names[i] = { name = "Äöüßäöüßä" .. string.char(96 + i), subgroup = math.floor((i - 1) / 5) + 1 } end
    forge.raid(names)
    forge.advance(1, 0.25)
    for i = 2, 25 do receive("H;2.13.0;0;Other-" .. (START - i) .. ";", names[i].name) end
    forge.click("RaidLedgerSettingsButton")
    forge.sketch("group-raids", forge.frame("RaidLedgerFrame"))
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)
