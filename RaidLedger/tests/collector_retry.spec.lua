-- FR-RL-065 change of 2026-12-07 (owner decision, review on PR #16): when the
-- server never answers a hand-out by the collector, RaidLedger tries 3 times and
-- then says once in the group's chat that the item has to be handed out by hand.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local given = 0

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    -- Not answered: the server never sends the loot message for these hand-outs.
    forge.stub("GiveMasterLoot", function() given = given + 1 end)
end)

local function gaveUp()
    local found = 0
    for _, m in ipairs(forge.sent()) do
        if string.find(forge.english(m.message), "could not be handed to Heiler after 3 tries; hand it out by hand.", 1, true) then
            found = found + 1
        end
    end
    return found
end

test("FR-RL-065 a hand-out the server never answers is tried 3 times, then the raid is told once", function()
    forge.raid({ "Tester", "Heiler" })
    forge.masterLoot({ "Tester", "Heiler" })
    forge.slash("/ledger collect on")
    forge.slash("/ledger collect Heiler")
    forge.unit("target", { name = "Lord Marrowgar", guid = "0xF130008F04000001", dead = true, isPlayer = false })
    forge.openLoot({ { id = 20513 } })
    forge.advance(2, 0.25)
    expect(given).toBe(1)
    expect(gaveUp()).toBe(0)
    forge.advance(15, 0.25)                     -- two more tries, 3 s apart, then the last one runs out
    expect(given).toBe(3)
    expect(gaveUp()).toBe(1)
    forge.advance(15, 0.25)                     -- said once, never again for this item
    expect(given).toBe(3)
    expect(gaveUp()).toBe(1)
    expect(#forge.errors()).toBe(0)
end)
