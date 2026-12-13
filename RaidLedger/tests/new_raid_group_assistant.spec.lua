-- NEW RAID in a group, seen from an assistant's ledger that holds awards of
-- its own from last week's raid (owner question 2026-12-07). Since 2026-12-13
-- the newer raid is followed by itself (FR-RL-080; before, it was asked,
-- OQ-RL-4), and its own raid is kept under HISTORY.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- the assistant is an editor; Lead leads the raid (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function awardFrom(session, origin, id, item, recipient)
    receive(table.concat({ "A", session, origin, id, 1, time() - 1000 + id, item, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";"), origin)
end

test("FR-RL-080 an assistant with awards of its own follows the new raid and keeps its own", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob" })
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.roll("Bob", 70)
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    local mine = db().session
    expect(#db().history).toBe(1)

    local TODAY = "Lead-" .. (time() + 60)
    awardFrom(TODAY, "Lead", 1, 20513, "Lead")
    expect(db().session).toBe(TODAY)
    expect(#db().history).toBe(1)
    expect(db().history[1].recipient).toBe("Lead")
    expect(db().raids[1].session).toBe(mine)
    expect(#db().raids[1].history).toBe(1)
end)
