-- FR-RL-041: test mode tries rolls without a raid. The real raid's awards are
-- put aside while it runs and come back unchanged; nothing is sent, handed out
-- by master loot or exported. It runs only outside a group.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local WILL = "|cffa335ee|Hitem:50363:0:0:0:0:0:0:0:80|h[Deathbringer's Will]|h|r"

local chats = {}

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(50363, { name = "Deathbringer's Will", link = WILL, quality = 4 })
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true, raidID = 42, nextID = 2, history = {
        { id = 2, item = CREST, itemID = 20513, recipient = "Bob", state = "manual", confirmed = true, at = 200, time = "21:10", spec = "ms" },
        { id = 1, item = CREST, itemID = 20513, recipient = "Alice", state = "manual", confirmed = true, at = 100, time = "21:00", spec = "ms" },
    } })
    local send = SendChatMessage
    forge.stub("SendChatMessage", function(text, kind, ...)
        table.insert(chats, kind)
        return send(text, kind, ...)
    end)
end)

local function db() return forge.saved("RaidLedgerDB") end

-- The award lines of the export (the header carries the export time).
local function export()
    forge.slash("/ledger export")
    local text = forge.text("RaidLedgerExportText")
    forge.click("RaidLedgerTabButtonLoot")
    return (string.gsub(text, "^[^\n]*\n?", ""))
end

local sentBefore

local realExport

test("FR-RL-041 the real raid's export, before test mode", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    realExport = export()
    expect(forge.english(realExport)).toContain("1;100;-;20513;Alice;manual;-;ms;-;-")
    expect(forge.english(realExport)).toContain("2;200;-;20513;Bob;manual;-;ms;-;-")
end)

test("FR-RL-041 test mode needs to be outside a group", function()
    forge.party({ "Alice" })
    forge.slash("/ledger test")
    expect(forge.english(forge.chat())).toContain("test mode works only outside a group.")
    expect(forge.shown("RaidLedgerTestMode")).toBe(false)
    forge.party({})
end)

-- Changed 2026-12-11 (FR-RL-055, wow-addons#44): outside a group a ledger is its own player's, and test
-- mode runs only outside a group, so an editor list without you no longer stops it.
test("FR-RL-041 FR-RL-055 outside a group test mode starts whatever the editor list says", function()
    db().editors = { "Bob" }
    forge.slash("/ledger test")
    expect(forge.shown("RaidLedgerTestMode")).toBe(true)
    forge.slash("/ledger test off")
    expect(forge.shown("RaidLedgerTestMode")).toBe(false)
    db().editors = { "Tester" }
end)

test("FR-RL-041 test mode lists test items and puts the real awards aside", function()
    chats, sentBefore = {}, #forge.addonMessages()
    forge.slash("/ledger test")
    expect(forge.shown("RaidLedgerTestMode")).toBe(true)
    expect(forge.english(forge.text("RaidLedgerTestMode"))).toBe("TEST MODE")
    expect(forge.shown("RaidLedgerTestRolls")).toBe(true)
    expect(forge.findText(WILL)).toBeTruthy()
    expect(#db().history).toBe(0)
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)

test("FR-RL-041 made-up rolls follow the real rules; a re-roll is ignored", function()
    forge.click("RaidLedgerTestRolls")             -- no roll running yet
    expect(forge.findText(forge.L("Start a roll first (ROLL), then add test rolls."))).toBeTruthy()
    forge.slash("/ledger start")
    forge.click("RaidLedgerTestRolls")
    expect(forge.findText(forge.L("Testcharlie"), true)).toBeTruthy()
    expect(forge.errors()).toEqual({})
    forge.advance(31, 0.25)
    expect(forge.findText(forge.L("Testcharlie won (104)."))).toBeTruthy()   -- enhanced main spec beats the rest
end)

test("FR-RL-041 a test award is kept apart; nothing is sent, handed out or exported", function()
    forge.click("RaidLedgerAward")
    expect(#db().history).toBe(1)
    expect(forge.english(db().history[1].recipient)).toBe("Testcharlie")
    expect(db().history[1].id).toBe(3)
    local reroll
    for _, r in ipairs(db().history[1].rollLog or {}) do
        if r.name == "Testalpha" and r.value == 99 then reroll = r end
    end
    expect(#db().history[1].rollLog).toBe(6)
    expect(forge.english(reroll.note)).toBe("re-roll")             -- the second roll of a player is ignored
    expect(chats).toEqual({})
    expect(#forge.addonMessages()).toBe(sentBefore)
    expect(forge.awards()).toEqual({})
    forge.slash("/ledger export")
    expect(forge.text("RaidLedgerExportText")).toBe("")
    expect(forge.findText(forge.L("No export in test mode."))).toBeTruthy()
    forge.slash("/ledger newraid confirm")
    expect(forge.english(forge.chat())).toContain("not in test mode: end it first (/ledger test off).")
    expect(#db().history).toBe(1)
end)

test("FR-RL-041 ending test mode brings the real raid back unchanged", function()
    forge.slash("/ledger test off")
    expect(forge.shown("RaidLedgerTestMode")).toBe(false)
    expect(#db().history).toBe(2)
    expect(db().nextID).toBe(2)
    expect(export()).toBe(realExport)
    expect(forge.findText(WILL)).toBeFalsy()
end)

test("FR-RL-041 joining a group ends test mode", function()
    forge.slash("/ledger test")
    expect(#db().history).toBe(0)
    forge.party({ "Alice" })
    expect(forge.english(forge.chat())).toContain("test mode ended: you joined a group.")
    expect(#db().history).toBe(2)
    forge.party({})
end)

test("FR-RL-041 /reload saves the real raid, never the test", function()
    forge.slash("/ledger test")
    forge.slash("/ledger start")
    forge.click("RaidLedgerTestRolls")
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    expect(#db().history).toBe(1)
    forge.reload()
    expect(#db().history).toBe(2)
    expect(forge.english(db().history[1].recipient)).toBe("Bob")
    expect(forge.shown("RaidLedgerTestMode")).toBe(false)
    expect(#forge.errors()).toBe(0)
end)
