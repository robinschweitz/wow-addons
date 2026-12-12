-- A raider's own RaidLedger (no loot of its own) must not start a raid of its
-- own when it answers a wishlist's sync: its empty raid was newer than the
-- master looter's, so wishlists followed it and lost BEUTE (owner report
-- 2026-12-07: "ich bekomme in 2.12 mit der aktuellen Wishlist nicht mit, welche
-- Items vom Plündermeister gelootet wurden").
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function sentSince(before, start)
    local out = {}
    for i, m in ipairs(forge.addonMessages()) do
        if i > before and string.sub(m.message, 1, string.len(start)) == start then table.insert(out, m.message) end
    end
    return out
end

local function awardFrom(session, id)
    receive(table.concat({ "A", session, "Lead", id, 1, time() - 300 + id, 20513, "", "Wisher", "given", 1,
        "ms", 50, 1, 100, "Wisher", 1, "", "21:00" }, ";"), "Lead")
end

test("FR-RL-026 a ledger with no raid of its own shares no empty raid when it answers a sync", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Wisher" })
    forge.advance(12, 0.25)                    -- the login sync and its answers go first
    local before = #forge.addonMessages()
    receive("Q;-;Wisher", "Wisher")
    forge.advance(10, 0.25)
    expect(#sentSince(before, "O;")).toBe(0)
    expect(db().session).toBeNil()
end)

test("FR-RL-026 after answering a sync the ledger still follows the master looter's raid", function()
    awardFrom("Lead-" .. (time() - 600), 1)
    expect(db().session).toBe("Lead-" .. (time() - 600))
    expect(#db().history).toBe(1)
end)

test("FR-RL-026 an empty raid of its own does not hold back an older raid with loot", function()
    -- A ledger that made such an empty raid before this fix still follows.
    forge.slash("/ledger newraid confirm")
    db().session = "Tester-" .. (time() + 60)
    local session = "Lead-" .. (time() - 120)
    awardFrom(session, 2)
    expect(db().session).toBe(session)
    expect(#db().history).toBe(1)
end)
