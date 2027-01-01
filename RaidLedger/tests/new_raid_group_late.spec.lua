-- A raider's NEW RAID (no editor) resets only the raider's own ledger, so the
-- group's raid is followed again unless it is the closed one or older.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Bob", "Cara" }, editorsRaid = true })   -- Tester only watches (FR-RL-055)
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

test("FR-RL-023 a raider's NEW RAID does not bring the closed raid back", function()
    forge.raid({ "Tester", { name = "Bob", rank = 2 }, "Cara" })
    local old = "Bob-" .. (time() - 7 * 86400)
    awardFrom(old, "Bob", 1, 20513, "Cara")
    forge.slash("/ledger newraid confirm")
    awardFrom(old, "Bob", 2, 21281, "Bob")
    expect(#db().history).toBe(0)
    expect(#saved(old).history).toBe(2)
end)

-- Robin's review of PR #23 (2026-12-08): no 6-hour limit. A raid newer than
-- the closed one is followed, however old; the instance ID will decide later.
test("FR-RL-023 after NEW RAID a raid started after the closed one is followed, with no 6-hour limit", function()
    local twoDays = "Cara-" .. (time() - 2 * 86400)
    awardFrom(twoDays, "Cara", 1, 21281, "Cara")
    expect(db().session).toBe(twoDays)
    expect(#db().history).toBe(1)
end)

test("FR-RL-023 a raid that started tonight before NEW RAID is still followed (a raider who joined late)", function()
    local tonight = "Cara-" .. (time() - 3600)
    awardFrom(tonight, "Cara", 2, 21281, "Cara")
    expect(db().session).toBe(tonight)
    expect(#db().history).toBe(1)
end)
