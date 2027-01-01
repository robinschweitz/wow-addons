-- Manual corrections and the RS2 website export.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- this ledger's player is an editor (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function exportLines()
    local lines = {}
    for line in string.gmatch(forge.text("RaidLedgerExportText") .. "\n", "([^\n]*)\n") do
        if line ~= "" then table.insert(lines, line) end
    end
    return lines
end

local function awardByHand(id, name)
    forge.click("RaidLedgerTabButtonLoot")
    forge.openLoot({ { id = id } })
    forge.type("RaidLedgerRecipient", name)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
end

test("without master loot an award is recorded by hand", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.party({ "Alice", "Bob" })
    awardByHand(20513, "Alice")
    awardByHand(21281, "Bob")
    expect(forge.english(db().history[1].recipient)).toBe("Bob")
    expect(forge.english(db().history[1].state)).toBe("manual")
    expect(db().history[1].id).toBe(2)
    expect(db().history[2].id).toBe(1)
end)

test("FR-RL-051 /ledger set changes the recipient by award number", function()
    forge.slash("/ledger set 1 Cara")
    expect(forge.english(db().history[2].recipient)).toBe("Cara")
    expect(forge.english(db().history[2].state)).toBe("manual")
    expect(forge.findText(forge.L("Award #1 now goes to Cara."))).toBeTruthy()
end)

test("FR-RL-051 /ledger set without a name uses the targeted player", function()
    forge.unit("target", { name = "Dora", isPlayer = true })
    forge.slash("/ledger set #2")
    expect(forge.english(db().history[1].recipient)).toBe("Dora")
    forge.unit("target", false)
    forge.slash("/ledger set 2")
    expect(forge.english(db().history[1].recipient)).toBe("Dora")
    expect(forge.english(forge.chat())).toContain("give a name or target the recipient.")
end)

test("FR-RL-051 clicking an award in the list lets you change its recipient", function()
    forge.click("RaidLedgerTabButtonAwards")
    forge.click(forge.findText("#1  ", true))
    expect(forge.findText(forge.L("CHANGE RECIPIENT"))).toBeTruthy()
    expect(forge.english(forge.text("RaidLedgerAwardRecipient"))).toBe("Cara")
    forge.type("RaidLedgerAwardRecipient", "Bob")
    forge.clickText(forge.L("CHANGE RECIPIENT"))
    expect(forge.english(db().history[2].recipient)).toBe("Bob")
    expect(forge.findText(forge.L("NOW: Bob"), true)).toBeTruthy()
    expect(forge.findText(forge.L("MANUAL"), true)).toBeNil()
end)

test("/ledger del removes an award but keeps it greyed out in the list", function()
    forge.slash("/ledger del 2")
    expect(forge.english(db().history[1].state)).toBe("deleted")
    expect(forge.findText(forge.L("REMOVED"))).toBeTruthy()
    forge.slash("/ledger del 2")
    expect(forge.english(forge.chat())).toContain("no award #2.")
    forge.slash("/ledger set 99 Bob")
    expect(forge.english(forge.chat())).toContain("no award #99.")
end)

test("FR-RL-057 the export needs no website raid ID: without one it writes 0", function()
    forge.slash("/ledger export")
    expect("RaidLedgerExportPanel").toBeShown()
    expect(db().raidID).toBeNil()
    expect(forge.english(exportLines()[1])).toBe(string.format("RS2;LOOT;0;Tester;%d;%d", db().startedAt, time()))
    expect(#exportLines()).toBe(3)
    expect(RaidLedgerRaidID).toBeNil()   -- the input is gone
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)

test("FR-RL-057 the RS2 export lists every award oldest first, with deleted ones as tombstones", function()
    forge.slash("/ledger raid 42")
    local lines = exportLines()
    local d = db()
    expect(forge.english(lines[1])).toBe(string.format("RS2;LOOT;42;Tester;%d;%d", d.startedAt, time()))
    expect(forge.english(lines[2])).toBe(string.format("1;%d;-;20513;Bob;manual;-;-;-;-", d.history[2].at))
    expect(forge.english(lines[3])).toBe(string.format("2;%d;-;21281;Dora;deleted;-;-;-;-", d.history[1].at))
    expect(#lines).toBe(3)
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)

test("FR-RL-057 names cannot break the export", function()
    forge.slash("/ledger set 1 Evil|;Name")
    forge.slash("/ledger export")
    forge.slash("/ledger export")
    expect(forge.english(exportLines()[2])).toContain(";EvilName;manual;")
end)

test("the raid ID and ledger survive /reload", function()
    forge.reload()
    expect(db().raidID).toBe(42)
    expect(db().nextID).toBe(2)
    forge.slash("/ledger export")
    expect(forge.english(exportLines()[1])).toContain("RS2;LOOT;42;Tester;")
end)

test("a new raid empties the ledger and forgets the raid ID; award numbers keep counting", function()
    forge.slash("/ledger newraid")
    expect(forge.english(forge.popups()[1].which)).toBe("RAIDLEDGER_NEW_RAID")
    StaticPopupDialogs["RAIDLEDGER_NEW_RAID"].OnAccept()
    expect(#db().history).toBe(0)
    expect(db().raidID).toBeNil()
    expect(forge.text("RaidLedgerExportText")).toBe("")
    expect(forge.findText(forge.L("No awards to export yet."))).toBeTruthy()
    forge.clickText(forge.L("BACK"))
    expect("RaidLedgerExportPanel").toBeHidden()
    forge.party({ "Alice", "Bob" })
    awardByHand(20513, "Alice")
    expect(db().history[1].id).toBe(3)
end)
