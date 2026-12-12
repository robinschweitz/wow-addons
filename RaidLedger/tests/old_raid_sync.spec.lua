-- An older raid from another ledger never replaces the current one (owner
-- report 2026-12-07: awards from other players' addons brought old raid states
-- back). A ledger without awards of its own follows only a newer raid; an
-- older one is kept under HISTORY beside it.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local CURRENT = "Lead-1796000000"
local OLD = "Bob-1795000000"
local NEWER = "Cara-1797000000"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Bob", "Cara" }, editorsRaid = true })   -- Bob's and Cara's ledgers count; Lead leads the raid (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function awardFrom(session, origin, id, item, recipient)
    receive(table.concat({ "A", session, origin, id, 1, 1796000000 + id, item, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";"), origin)
end

local function holds(session)
    for _, raid in ipairs(db().raids or {}) do
        if raid.session == session then return true end
    end
    return false
end

test("FR-RL-026 a ledger without awards follows the current raid", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    awardFrom(CURRENT, "Lead", 1, 20513, "Cara")
    expect(db().session).toBe(CURRENT)
    expect(#db().history).toBe(1)
end)

test("FR-RL-026 an award of an older raid does not replace the current raid", function()
    awardFrom(OLD, "Bob", 1, 21281, "Bob")
    expect(db().session).toBe(CURRENT)
    expect(#db().history).toBe(1)
    expect(db().history[1].itemID).toBe(20513)
    expect(holds(OLD)).toBe(true)          -- kept under HISTORY
end)

test("FR-RL-026 a newer raid still replaces the current one", function()
    awardFrom(NEWER, "Cara", 1, 21281, "Bob")
    expect(db().session).toBe(NEWER)
    expect(db().history[1].itemID).toBe(21281)
end)
