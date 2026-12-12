-- FR-RL-055 rule 2 (wow-addons#44, decided 2026-12-12): the editor list belongs to one raid.
local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local function sharedSince(n)   -- the editor lists this ledger sent after the n-th message
    local out, all = {}, forge.addonMessages()
    for i = n + 1, #all do
        if string.sub(all[i].message, 1, 2) == "E;" then table.insert(out, all[i].message) end
    end
    return table.concat(out, "\n")
end

test("FR-RL-055 AC-11 a party that becomes a raid starts with only the raid leader", function()
    forge.slash("/ledger allow Xeno")          -- solo: your own list
    expect(db().editors).toEqual({ "Xeno", "Tester" })
    forge.advance(15, 0.25)
    forge.party({ "Xeno" })
    forge.advance(1, 0.25)
    expect(db().editors).toEqual({ "Xeno", "Tester" })
    local before = #forge.addonMessages()
    forge.leader(true)
    forge.raid({ { name = "Tester", rank = 2 }, "Xeno" })
    forge.advance(7, 0.25)
    expect(db().editors).toEqual({ "Tester" })
    local asked = false
    for i = before + 1, #forge.addonMessages() do
        if forge.addonMessages()[i].message == "HQ;Tester" then asked = true end
    end
    expect(asked).toBe(true)                   -- it asks the raid for its list
end)

test("FR-RL-055 AC-12 editors of an earlier raid are not passed on to the next one", function()
    forge.leader(false)
    forge.party({})
    forge.raid({})
    -- Xeno's own raid: Xeno makes Yara an editor there, and you as well.
    forge.raid({ { name = "Xeno", rank = 2 }, { name = "Yara" }, { name = "Tester" } })
    receive("E;" .. (time() + 500) .. ";Xeno,Yara,Tester", "Xeno")
    expect(db().editors).toEqual({ "Xeno", "Yara", "Tester" })
    forge.raid({})
    forge.advance(1, 0.25)
    -- The main raid, with Lead as raid leader.
    local before = #forge.addonMessages()
    forge.raid({ { name = "Lead", rank = 2 }, { name = "Tester" }, { name = "Xeno" }, { name = "Yara" } })
    receive("H;2.12.0;1", "Lead")
    forge.advance(7, 0.25)
    expect(db().editors).toEqual({ "Lead" })
    expect(sharedSince(before)).toBe("")
    receive("E;" .. (time() + 900) .. ";Xeno,Yara", "Yara")
    expect(db().editors).toEqual({ "Lead" })
    -- The raid's own list counts, although Xeno's was newer.
    receive("E;" .. time() .. ";Lead,Tester", "Lead")
    expect(db().editors).toEqual({ "Lead", "Tester" })
end)

test("FR-RL-055 AC-13 a new raid leader and NEW RAID keep the list", function()
    forge.raid({ { name = "Lead" }, { name = "Tester" }, { name = "Xeno" }, { name = "Yara", rank = 2 } })
    expect(db().editors).toEqual({ "Lead", "Tester", "Yara" })
    forge.slash("/ledger newraid confirm")
    forge.advance(1, 0.25)
    expect(db().editors).toEqual({ "Lead", "Tester", "Yara" })
end)

test("FR-RL-055 AC-13 a battleground neither resets the list nor adds its leader", function()
    forge.stub("IsInInstance", function() return 1, "pvp" end)
    forge.raid({})
    forge.raid({ { name = "Zug", rank = 2 }, { name = "Tester" } })
    forge.advance(12, 0.25)
    expect(db().editors).toEqual({ "Lead", "Tester", "Yara" })
    forge.stub("IsInInstance", function() return nil, "none" end)
    forge.raid({ { name = "Lead" }, { name = "Tester" }, { name = "Yara", rank = 2 } })
    expect(db().editors).toEqual({ "Lead", "Tester", "Yara" })
end)
