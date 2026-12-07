-- NEW RAID in a group where the ledgers hold different raids (owner question
-- 2026-12-07), seen from a raider's wishlist: it follows the master looter's
-- new raid with its first loot, and the other ledgers' old raids never bring
-- their awards or BEUTE back.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
end)

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function awardFrom(session, origin, id, item, recipient)
    receive(table.concat({ "A", session, origin, id, 1, time() - 1000 + id, item, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";"), origin)
end

local function wishRaid() return forge.saved("RaidWishlistDB").raid end

local function awards()
    local n = 0
    for _ in pairs(wishRaid().awards) do n = n + 1 end
    return n
end

local LAST_WEEK, OLDER, TODAY

test("FR-RW-008 the wishlist follows last week's raid of the master looter first", function()
    LAST_WEEK, OLDER, TODAY = "Lead-" .. (time() - 7 * 86400), "Raider-" .. (time() - 14 * 86400), "Lead-" .. (time() - 60)
    forge.raid({ "Lead", "Raider", "Tester" })
    awardFrom(LAST_WEEK, "Lead", 1, 21281, "Raider")
    receive("O;" .. LAST_WEEK .. ";Lead;21281:o:c:", "Lead")
    expect(wishRaid().session).toBe(LAST_WEEK)
    expect(awards()).toBe(1)
end)

test("FR-RW-008 after the master looter's NEW RAID only the new raid's loot shows", function()
    awardFrom(TODAY, "Lead", 1, 20513, "Tester")     -- the first loot of the new raid
    receive("O;" .. TODAY .. ";Lead;20513:o:c:", "Lead")
    expect(wishRaid().session).toBe(TODAY)
    expect(awards()).toBe(1)
    forge.slash("/wish")
    forge.click("RaidWishlistTabopen")
    expect(forge.findText(CREST)).toBeTruthy()
    expect(forge.findText(TOME)).toBeFalsy()
end)

test("FR-RW-008 the other ledgers' old raids do not bring their loot back", function()
    awardFrom(LAST_WEEK, "Lead", 2, 21281, "Lead")   -- the lead's old raid, from a sync answer
    awardFrom(OLDER, "Raider", 1, 21281, "Raider")   -- a raider who missed last week
    receive("O;" .. LAST_WEEK .. ";Lead;21281:o:c:", "Lead")
    receive("O;" .. OLDER .. ";Raider;21281:o:c:", "Raider")
    expect(wishRaid().session).toBe(TODAY)
    expect(awards()).toBe(1)
    forge.click("RaidWishlistTabopen")
    expect(forge.findText(CREST)).toBeTruthy()
    expect(forge.findText(TOME)).toBeFalsy()
end)
