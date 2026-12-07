-- FR-RL-065/068 (live run c71bb0403d5e, 2026-12-07): a second Festergut kill
-- dropped another Acidic Blood beside the Shadowfrost Shard. The server refuses
-- a second blood to the player who already has one, so its hand-out is never
-- answered; its retries must not hold back the shard behind it. An item that
-- was not tried yet goes out before a retry.
local SHARD = "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Shadowfrost Shard]|h|r"
local BLOOD = "|cffa335ee|Hitem:50226:0:0:0:0:0:0:0:80|h[Festergut's Acidic Blood]|h|r"
local slots = {}

before_load(function()
    forge.item(50274, { name = "Shadowfrost Shard", link = SHARD, quality = 4 })
    forge.item(50226, { name = "Festergut's Acidic Blood", link = BLOOD, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    -- Not answered, like the server's refusal of a second blood.
    forge.stub("GiveMasterLoot", function(slot) table.insert(slots, slot) end)
end)

test("FR-RL-068 FR-RL-065 an unanswered blood does not hold back the shard behind it", function()
    forge.raid({ "Tester", "Heiler" })
    forge.masterLoot({ "Tester", "Heiler" })
    forge.slash("/ledger rule add 50274 Tester")
    forge.slash("/ledger rule on")
    forge.unit("target", { name = "Festergut", guid = "0xF130009E0A000001", dead = true, isPlayer = false })
    forge.openLoot({ { id = 50226 }, { id = 50274 } })
    forge.advance(2, 0.25)
    expect(slots).toEqual({ 1 })                -- the blood first, as it comes first
    forge.advance(3, 0.25)
    expect(slots).toEqual({ 1, 2 })             -- no answer: the shard next, not the blood again
    forge.advance(15, 0.25)
    local tries = { 0, 0 }                      -- then both are tried again, 3 times each
    for _, slot in ipairs(slots) do tries[slot] = tries[slot] + 1 end
    expect(tries).toEqual({ 3, 3 })
    expect(#forge.errors()).toBe(0)
end)
