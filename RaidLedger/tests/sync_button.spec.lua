-- FR-RL-089 (WEM1, 2026-12-30): a SYNC button in VERGABEN asks for every award of
-- the raid again, e.g. after a logout, and says what came.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local WEEK = 7 * 86400
local OLD

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    local at = time() - WEEK
    OLD = "Tester-" .. at
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Lead") end
local function mark() return #forge.addonMessages() end
local function sentSince(before, start)
    local out = {}
    for i, m in ipairs(forge.addonMessages()) do
        if i > before and string.sub(m.message, 1, string.len(start)) == start then table.insert(out, m.message) end
    end
    return out
end
local function chat(text) return string.find(table.concat(forge.english(forge.chat()), "\n"), text, 1, true) ~= nil end
local function awardFrom(session, id, sender, item)
    receive(table.concat({ "A", session, sender, id, 1, time() - 1000 + id, item or 20513, "", "Bob", "given", 1,
        "ms", 50, 1, 100, "Bob", 1, "", "21:00" }, ";"), sender)
end

test("FR-RL-089 SYNC asks for the group's raid and its awards and reports the new ones", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    forge.advance(15, 0.25)
    local raid = "Lead-" .. (time() - 600)
    awardFrom(raid, 1, "Lead")
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonAwards")
    local before = mark()
    forge.click("RaidLedgerSyncAwards")
    forge.advance(2, 0.25)
    expect(#sentSince(before, "HQ;")).toBe(1)
    expect(sentSince(before, "Q;")).toEqual({ "Q;" .. raid .. ";Tester" })
    awardFrom(raid, 1, "Lead")                               -- known already
    awardFrom(raid, 2, "Lead")
    awardFrom(raid, 3, "Lead", 21281)
    forge.advance(10, 0.25)
    expect(chat("sync done: 2 awards new or changed, 3 in this raid.")).toBe(true)
end)

test("FR-RL-089 awards asked for three times already are asked for again", function()
    local raid = db().session
    for _ = 1, 4 do receive("V;" .. raid .. ";Lead;;9:1:0") end
    forge.advance(3, 0.25)
    local before = mark()
    receive("V;" .. raid .. ";Lead;;9:1:0")
    forge.advance(2, 0.25)
    expect(#sentSince(before, "M;")).toBe(0)
    forge.click("RaidLedgerSyncAwards")
    receive("V;" .. raid .. ";Lead;;9:1:0")
    forge.advance(2, 0.25)
    expect(#sentSince(before, "M;")).toBe(1)
end)

test("FR-RL-089 when nobody answers it says so", function()
    forge.advance(20, 0.25)
    forge.click("RaidLedgerSyncAwards")
    forge.advance(12, 0.25)
    expect(chat("sync: no other editor's ledger answered.")).toBe(true)
end)

test("FR-RL-089 the button fits and is hidden while a saved raid is shown", function()
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.sketch("sync-button", "RaidLedgerFrame")
end)
