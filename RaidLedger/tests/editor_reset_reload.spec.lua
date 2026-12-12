-- FR-RL-055 rule 2 (wow-addons#44, decided 2026-12-12): the editor list belongs to one raid. After a
-- login the client learns its raid only a moment later: that is the same raid, not a new one.
local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Lead", "Tester" }, editorsAt = 5, editorsRaid = true })
end)

test("FR-RL-055 AC-13 a login in the middle of a raid keeps the list", function()
    forge.fire("PARTY_MEMBERS_CHANGED")        -- no group yet
    forge.advance(2, 0.25)
    forge.raid({ { name = "Lead", rank = 2 }, { name = "Tester" }, "Bob" })
    forge.advance(15, 0.25)
    expect(db().editors).toEqual({ "Lead", "Tester" })
end)

test("FR-RL-055 AC-13 a reload keeps the list", function()
    forge.reload()
    forge.advance(1, 0.25)
    forge.raid({ { name = "Lead", rank = 2 }, { name = "Tester" }, "Bob" })   -- the emulator drops the raid on a reload
    forge.advance(15, 0.25)
    expect(db().editors).toEqual({ "Lead", "Tester" })
end)

test("FR-RL-055 AC-11 who left the raid while logged out starts a new list in the next raid", function()
    forge.raid({})
    forge.setSaved("RaidLedgerDB", { editors = { "Lead", "Tester" }, editorsAt = 5, editorsRaid = true })
    forge.reload()
    forge.advance(15, 0.25)                    -- still no raid: the old one is over
    forge.raid({ { name = "Mona", rank = 2 }, { name = "Tester" } })
    expect(db().editors).toEqual({ "Mona" })
end)
