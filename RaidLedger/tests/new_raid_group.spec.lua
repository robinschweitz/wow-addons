-- NEW RAID in a group where every ledger holds another raid (owner question
-- 2026-12-07: "bei unterschiedlichen Ständen bei verschiedenen Usern in einem
-- Raid der Reset des Raids alles cleart und neu anfängt"). Each test file is
-- one player's ledger: the master looter who presses NEW RAID, a raider
-- without awards of its own, and an assistant with awards of its own.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Bob", "Cara" }, editorsRaid = true })   -- every ledger in this group is an editor's, so their syncs count (FR-RL-055)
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

-- The player's ledger is the one that presses NEW RAID. Until its first new
-- loot its raid is empty, and the other ledgers still hold last week's raid:
-- their sync answers must not bring that raid back.
test("FR-RL-023 after NEW RAID another ledger's sync answer does not bring the old raid back", function()
    forge.raid({ "Tester", "Bob", "Cara" })
    local old = "Bob-" .. (time() - 7 * 86400)
    awardFrom(old, "Bob", 1, 20513, "Cara")
    expect(db().session).toBe(old)

    forge.slash("/ledger newraid confirm")
    expect(#db().history).toBe(0)
    expect(saved(old)).toBeTruthy()

    awardFrom(old, "Bob", 2, 21281, "Bob")          -- Bob's ledger answers a sync
    expect(db().session == old).toBe(false)
    expect(#db().history).toBe(0)
    expect(#saved(old).history).toBe(2)             -- kept with the old raid
end)

test("FR-RL-023 after NEW RAID an even older raid stays under HISTORY too", function()
    local older = "Cara-" .. (time() - 14 * 86400)
    awardFrom(older, "Cara", 1, 20513, "Cara")
    expect(db().session == older).toBe(false)
    expect(#db().history).toBe(0)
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

test("FR-RL-023 after NEW RAID a raid started later is followed", function()
    local newer = "Bob-" .. (time() + 60)
    awardFrom(newer, "Bob", 3, 20513, "Cara")
    expect(db().session).toBe(newer)
    expect(#db().history).toBe(1)
end)
