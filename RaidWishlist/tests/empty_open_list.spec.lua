-- BEUTE in the OPEN tab comes from the master looter's ledger (O lists). An
-- empty list of another raid (a raider's own ledger answering a sync) must not
-- take the wishlist away from it (owner report 2026-12-07).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local LEAD = "Lead-1792131000"
local RAIDER = "Raider-1792139000"   -- newer, and empty

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function wishRaid() return forge.saved("RaidWishlistDB").raid end

test("FR-RW-008 an empty open list of a newer raid does not hide the master looter's loot", function()
    forge.raid({ "Lead", "Raider", "Tester" })
    receive("O;" .. LEAD .. ";Lead;20513:o:c:", "Lead")
    receive("O;" .. RAIDER .. ";Raider;", "Raider")
    expect(wishRaid().session).toBe(LEAD)
    expect(#wishRaid().corpse.lead).toBe(1)
end)

test("FR-RW-008 an empty open list first does not keep the master looter's list out", function()
    forge.slash("/wish")
    receive("O;Raider-1792199000;Raider;", "Raider")
    receive("O;Lead-1792190000;Lead;20513:o:c:", "Lead")
    expect(wishRaid().session).toBe("Lead-1792190000")
    forge.click("RaidWishlistTabopen")
    expect(forge.findText(CREST)).toBeTruthy()
end)
