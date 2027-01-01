-- FR-RL-084 (robinschweitz/wow-addons#28): the status bar names the current raid: whose raid,
-- since when, its raid ID and who reset it; a status message shows for 10 seconds first.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Bob" }, editorsRaid = true })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    forge.advance(0.5, 0.25)
end

local function when(at) return forge.ns().lootTime.show(at, GetLocale() == "deDE" and "%d.%m. %H:%M" or "%m/%d %H:%M") end

test("FR-RL-084 before any raid the status bar keeps its hint", function()
    forge.frame("RaidLedgerFrame"):Show()
    expect(forge.findText("Pick a tab above  |  /ledger help")).toBeTruthy()
end)

test("FR-RL-084 AC-01 the status bar names the master looter's raid, since when and its raid ID", function()
    forge.raid({ "Bob", "Tester", "Cara" })
    forge.masterLoot({ "Bob", "Tester", "Cara" })
    forge.advance(1, 0.25)
    local start = time() - 600
    receive(table.concat({ "A", "Bob-" .. start, "Bob", 1, 1, start + 60, 20513, "", "Cara", "given", 1,
        "ms", 50, 1, 100, "Cara", 1, "", "21:00" }, ";"), "Bob")
    expect(db().session).toBe("Bob-" .. start)
    forge.slash("/ledger raid 77")
    forge.advance(11, 0.5)
    expect(forge.findText("Raid of Bob since " .. when(start) .. " (#77)", true)).toBeTruthy()
end)

test("FR-RL-084 AC-04 a status message shows for 10 seconds, then the raid line comes back", function()
    forge.slash("/ledger export")                          -- "Export selected: press Ctrl+C ..."
    forge.advance(1, 0.25)
    expect(forge.findText("Export selected", true)).toBeTruthy()
    expect(forge.findText("Raid of Bob since", true)).toBeFalsy()
    forge.advance(11, 0.5)
    expect(forge.findText("Raid of Bob since", true)).toBeTruthy()
end)

test("FR-RL-084 AC-02 after a reset the status bar names who reset the raid", function()
    receive("N;Bob-" .. time(), "Bob")
    forge.advance(11, 0.5)
    expect(forge.findText("New raid, no loot yet, reset by Bob", true)).toBeTruthy()
end)

test("FR-RL-084 AC-03 the line fits with long German names and a raid ID", function()
    local long = "Äöüßäöüßäöüß"
    forge.raid({ long, "Tester" })
    forge.masterLoot({ long, "Tester" })
    forge.advance(1, 0.25)
    receive("N;" .. long .. "-" .. (time() + 30), long)
    local start = time() + 31
    receive(table.concat({ "A", long .. "-" .. (time() + 30), long, 1, 1, start, 20513, "", long, "given", 1,
        "ms", 50, 1, 100, long, 1, "", "21:00" }, ";"), long)
    forge.slash("/ledger raid 123456")
    forge.advance(11, 0.5)
    expect(forge.findText("reset by " .. long, true)).toBeTruthy()
    forge.sketch("status-line", forge.frame("RaidLedgerFrame"))
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)
