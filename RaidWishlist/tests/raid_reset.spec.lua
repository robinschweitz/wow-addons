-- FR-RW-013 (robinschweitz/wow-addons#26): RaidLedger's whole-raid reset (N) reaches the
-- wishlist at once: the current raid becomes a past raid and THIS RAID and OPEN start empty.
-- Only the master looter or the raid leader is followed.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local OLD

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidWishlistDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    forge.advance(0.5, 0.25)
end

local function said(text)
    for _, line in ipairs(forge.chat()) do
        if string.find(forge.english(line), text, 1, true) then return true end
    end
end

test("FR-RW-013 AC-01 the master looter's reset empties THIS RAID and OPEN at once", function()
    forge.raid({ "Lead", "Tester", "Alice" })
    forge.masterLoot({ "Lead", "Tester", "Alice" })          -- Lead is the master looter
    OLD = "Lead-" .. (time() - 3600)
    receive("A;" .. OLD .. ";Lead;7;1;" .. (time() - 3000) .. ";20513;;Tester;given;1;ms;50;1;100;Tester;1;;21:07", "Lead")
    receive("O;" .. OLD .. ";Lead;20513:o:c:", "Lead")
    expect(db().raid.session).toBe(OLD)
    expect(next(db().raid.awards)).toBeTruthy()
    local new = "Lead-" .. time()
    receive("N;" .. new, "Lead")
    expect(db().raid.session).toBe(new)
    expect(next(db().raid.awards)).toBeNil()
    expect(next(db().raid.corpse or {})).toBeNil()
    expect(db().pastRaids[1].session).toBe(OLD)
    expect(said("Lead started a new raid for the whole group")).toBe(true)
end)

test("FR-RW-013 AC-02 a raider who is neither master looter nor raid leader changes nothing", function()
    local current = db().raid.session
    receive("N;Alice-" .. (time() + 10), "Alice")
    expect(db().raid.session).toBe(current)
end)

test("FR-RW-013 the raid leader may reset the raid too", function()
    forge.raid({ "Lead", { name = "Alice", rank = 2 }, "Tester" })
    local new = "Alice-" .. (time() + 20)
    receive("N;" .. new, "Alice")
    expect(db().raid.session).toBe(new)
end)
