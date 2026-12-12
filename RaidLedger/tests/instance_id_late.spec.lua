-- FR-RL-077 AC-03 (Robin's review of robinschweitz/wow-addons#34, 2026-12-10):
-- a late raider whose current raid is last week's, recorded without an
-- instance ID (an older RaidLedger, or the open world), enters the lead's
-- saved instance tonight. The current raid must not take tonight's lock: it
-- did not run in that lock's week. Otherwise NEW RAID stores the lock as the
-- closed raid's, and the lead's raid in it looks old and is not followed.
-- A fresh world of its own: the tests in instance_id.spec.lua share theirs.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local ICC = "Icecrown Citadel"
local locks, inside = {}, nil

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Lead" }, editorsRaid = true })   -- this player and the mates whose ledgers send are editors (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.stub("INSTANCE_SAVED", "You are now saved to this instance")
    forge.stub("RequestRaidInfo", function() end)
    forge.stub("GetNumSavedInstances", function() return #locks end)
    forge.stub("GetSavedInstanceInfo", function(i)
        local l = locks[i]
        if not l then return nil, 0, nil, 0, false, false, 0, false, 0, "" end
        return ICC, l.low, 3 * 86400, 2, true, false, l.high, true, 25, ""
    end)
    forge.stub("GetInstanceInfo", function()
        if not inside then return nil, "none", 0, "", 0, 0, nil end
        return ICC, "raid", 2, "", 25, 0, true
    end)
    forge.stub("IsInInstance", function()
        if inside then return 1, "raid" end
        return nil, "none"
    end)
end)

local function db() return forge.saved("RaidLedgerDB") end

local function awardFrom(session, origin, id, recipient, instance)
    local line = table.concat({ "A", session, origin, id, 1, time() - 100 + id, 20513, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";")
    if instance then line = line .. ";;" .. instance end
    forge.fire("CHAT_MSG_ADDON", "FLLedger", line, "RAID", origin)
end

test("FR-RL-077 AC-03 a late raider whose current raid is last week's (no ID) follows the lead's raid in its lock", function()
    forge.raid({ "Tester", "Lead", "Cara" })
    local lastWeek = "Lead-" .. (time() - 7 * 86400)
    awardFrom(lastWeek, "Lead", 1, "Cara")               -- last week, an older RaidLedger: no ID
    expect(db().session).toBe(lastWeek)
    forge.advance(10, 1)
    inside = {}                                          -- tonight: inside the lead's saved instance
    locks = { { high = 7, low = 4242 } }
    forge.fire("PLAYER_ENTERING_WORLD")
    forge.fire("UPDATE_INSTANCE_INFO")
    expect(db().instance).toBeNil()                      -- last week's raid did not run in tonight's lock
    forge.slash("/ledger newraid confirm")
    local tonight = "Lead-" .. (time() - 600)            -- the lead started 10 minutes ago
    awardFrom(tonight, "Lead", 2, "Tester", "7:4242")
    expect(db().session).toBe(tonight)
    expect(db().instance).toBe("7:4242")
end)

test("FR-RL-077 AC-03 a raid that started in the lock's week still takes the lock", function()
    forge.slash("/ledger newraid confirm")               -- a new raid tonight, no ID yet
    expect(db().instance).toBeNil()
    forge.fire("UPDATE_INSTANCE_INFO")
    expect(db().instance).toBe("7:4242")
end)
