-- NEW RAID in a group, seen from a raider's ledger (no awards of its own)
-- that holds another raid than the master looter (owner question 2026-12-07).
-- The master looter's NEW RAID reaches it with the first loot of the new raid.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Cara" }, editorsRaid = true })   -- Cara's ledger counts; Lead leads the raid; Tester only watches (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function awardFrom(session, origin, id, item, recipient)
    receive(table.concat({ "A", session, origin, id, 1, time() - 1000 + id, item, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";"), origin)
end

local function saved(session)
    for _, raid in ipairs(db().raids or {}) do
        if raid.session == session then return raid end
    end
end

local LAST_WEEK, OLDER, TODAY

test("FR-RL-026 a raider holding an older raid follows the master looter's new raid", function()
    LAST_WEEK, OLDER, TODAY = "Lead-" .. (time() - 7 * 86400), "Cara-" .. (time() - 14 * 86400), "Lead-" .. (time() - 60)
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Cara" })
    awardFrom(OLDER, "Cara", 1, 21281, "Cara")
    awardFrom(LAST_WEEK, "Lead", 1, 20513, "Cara")
    expect(db().session).toBe(LAST_WEEK)

    awardFrom(TODAY, "Lead", 2, 20513, "Tester")    -- the first loot after NEW RAID
    expect(db().session).toBe(TODAY)
    expect(#db().history).toBe(1)
    expect(db().history[1].recipient).toBe("Tester")
    expect(#saved(LAST_WEEK).history).toBe(1)        -- last week stays under HISTORY
end)

test("FR-RL-026 old raids from the other ledgers never bring the old state back", function()
    awardFrom(OLDER, "Cara", 1, 21281, "Cara")
    awardFrom(LAST_WEEK, "Lead", 1, 20513, "Cara")
    receive("O;" .. LAST_WEEK .. ";Lead;21281:o:c:", "Lead")
    expect(db().session).toBe(TODAY)
    expect(#db().history).toBe(1)
    expect(db().history[1].recipient).toBe("Tester")
end)
